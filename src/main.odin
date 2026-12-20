package main

import "base:runtime"
import "core:bytes"
import sa "core:container/small_array"
import "core:encoding/csv"
import "core:encoding/endian"
import "core:encoding/json"
import "core:fmt"
import "core:hash/xxhash"
import "core:mem"
import "core:slice"
import "core:strings"

foreign import typst_env "typst_env"

@(default_calling_convention = "c")
foreign typst_env {
    wasm_minimal_protocol_write_args_to_buffer :: proc(ptr: rawptr) ---
    wasm_minimal_protocol_send_result_to_host :: proc(ptr: rawptr, len: i32) ---
}


wasm_protocol_send_bytes :: proc "contextless" (data: []byte) {
    wasm_minimal_protocol_send_result_to_host(rawptr(raw_data(data)), i32(len(data)))
}


HEADER_KIND :: enum {
    error,
    table,
    str,
    array,
}

HEADER :: struct {
    kind: HEADER_KIND,
    column_count, row_count: int,
    column_section_offset: int,
    tag_section_offset: int,
    value_section_offset: int,
    blob_section_offset: int,
    blob_section_length: int,
    json_metadata: SQLITE_SECTION_BLOB,
}

SQLITE_SECTION_BLOB :: struct {
    offset, len: i32,
}

// We can store this as SOA to reduce size of value section
SQLITE_VALUE :: struct {
    tag: SQLITE_DTYPE,
    v: struct #raw_union {
        i: i64,
        f: f64,
        b: SQLITE_SECTION_BLOB,
    },
}


arena_buf: [4 * mem.Megabyte]byte
temp_buf: [0.5 * mem.Megabyte]byte


query_sqlite_into_buffer :: proc(db: rawptr, sql: cstring, buffer: []byte, max_rows: i32) -> (ok: bool) {

    Metadata :: struct {
        row_count: int,
        value_section_written: int,
        blob_section_written: int,
        value_section_filled: f64 `fmt:".4"`,
        blob_section_filled: f64 `fmt:".4f"`,
    }

    Blob_Entry :: struct {
        hash: xxhash.xxh_u64,
        section_blob: SQLITE_SECTION_BLOB,
    }

    arena: mem.Arena
    mem.arena_init(&arena, buffer[:])
    dedup: sa.Small_Array(2, Blob_Entry)

    dedup_find :: proc(arr: []Blob_Entry, hash: xxhash.xxh_u64) -> (Blob_Entry, int, bool) {
        for e, i in arr {
            if e.hash == hash { return e, i, true }
        }
        return {}, 0, false
    }

    stmt: rawptr
    metadata: Metadata
    context.allocator = mem.arena_allocator(&arena)
    trace_appendf("prep db=%v ro=%v\n", db, sqlite3_db_readonly(db, "main"))
    trace_appendf("sql=[%s]\n", sql)

    if rc := sqlite3_prepare_v2(db, sql, -1, &stmt, nil); rc != SQLITE_OK {
        trace_appendf("%v\n%v\n%v\n", sqlite3_errstr(rc), sqlite3_errmsg(db), #procedure)
        return
    }
    defer _ = sqlite3_finalize(stmt)

    column_count := sqlite3_column_count(stmt)

    hdr, _ := new(HEADER)
    column_names := make([]SQLITE_SECTION_BLOB, column_count)

    values := make(#soa[]SQLITE_VALUE, length = column_count * max_rows)
    blob_remaining := len(arena.data) - arena.offset - 10 * mem.Kilobyte
    sb, sb_err := strings.builder_make(0, blob_remaining)

    if sb_err != .None {
        trace_appendf("string builder error %v", sb_err)
        return
    }
    hdr.kind = .table
    hdr.column_count = int(column_count)
    hdr.column_section_offset = int(uintptr(rawptr(raw_data(column_names[:]))) - uintptr(rawptr(hdr)))
    hdr.tag_section_offset = int(uintptr(rawptr(raw_data(values.tag))) - uintptr(rawptr(hdr)))
    hdr.value_section_offset = int(uintptr(rawptr(raw_data(values.v))) - uintptr(rawptr(hdr)))
    hdr.blob_section_offset = int(uintptr(rawptr(raw_data(sb.buf[:]))) - uintptr(rawptr(hdr)))

    for j: i32 = 0; j < column_count; j += 1 {
        column_name := string(cstring(sqlite3_column_name(stmt, j)))
        write_offset := strings.builder_len(sb)
        bytes_written := strings.write_string(&sb, column_name)

        column_names[j] = {
            offset = i32(write_offset + hdr.blob_section_offset),
            len    = i32(bytes_written),
        }
    }

    blob_section_written: int
    value_section_written: int
    i: i32


    for {
        step_rc := sqlite3_step(stmt)
        trace_appendf("Step value %v: in %v", step_rc, #procedure)
        if step_rc != SQLITE_ROW do break
        for j: i32 = 0; j < column_count; j += 1 {
            section_value: SQLITE_VALUE
            switch value_type := sqlite3_column_type(stmt, j); value_type {
            case .INTEGER: section_value = {
                        tag = value_type,
                        v = {i = sqlite3_column_int64(stmt, j)},
                    }
            case .FLOAT: section_value = {
                        tag = value_type,
                        v = {f = sqlite3_column_double(stmt, j)},
                    }
            case .TEXT, .BLOB:
                column_len := sqlite3_column_bytes(stmt, j)
                value_bytes := slice.bytes_from_ptr(sqlite3_column_blob(stmt, j), int(column_len))
                hs := xxhash.XXH3_64_with_seed(value_bytes, u64(value_type))
                trace_appendf("Value: %v\n", string(value_bytes))

                blob_entry, blob_index, blob_found := dedup_find(sa.slice(&dedup), hs)
                blob_info := blob_entry.section_blob
                if blob_found {
                    section_bytes := buffer[blob_info.offset:][:blob_info.len]

                    if bytes.equal(value_bytes, section_bytes) {
                        section_value = {
                            tag = value_type,
                            v = {b = blob_info},
                        }
                        dedup.data[blob_index] = blob_entry
                    } else {
                        write_offset := strings.builder_len(sb)
                        bytes_written, err := strings.write_bytes(&sb, value_bytes)
                        if err != .None {
                            trace_appendf("Data buffer out of memory\n%v", #procedure)
                            return
                        }
                        blob_info = {
                            offset = i32(write_offset + hdr.blob_section_offset),
                            len    = i32(bytes_written),
                        }
                        section_value = {
                            tag = value_type,
                            v = {b = blob_info},
                        }
                        blob_section_written += bytes_written
                    }
                } else {
                    write_offset := strings.builder_len(sb)
                    bytes_written, err := strings.write_bytes(&sb, value_bytes)
                    if err != .None {
                        trace_appendf("Data buffer out of memory\n%v", #procedure)
                        return
                    }
                    blob_info = {
                        offset = i32(write_offset + hdr.blob_section_offset),
                        len    = i32(bytes_written),
                    }
                    section_value = {
                        tag = value_type,
                        v = {b = blob_info},
                    }
                    blob_entry.hash = hs
                    blob_entry.section_blob = blob_info
                    blob_section_written += bytes_written
                    sa.append_elem(&dedup, blob_entry)
                }
            case .NULL:
            }
            values[i * column_count + j] = section_value
            value_section_written += size_of(section_value)
        }
        i += 1
        if i == max_rows do break
    }


    hdr.row_count = int(i)
    metadata.row_count = int(i)
    metadata.value_section_written = int(uintptr(rawptr(raw_data(sb.buf[:]))) - uintptr(rawptr(raw_data(values.tag))))
    metadata.blob_section_written = blob_section_written
    metadata.value_section_written = value_section_written
    metadata.blob_section_filled = f64(blob_section_written) / f64(blob_remaining)
    metadata.value_section_filled = f64(value_section_written) / f64(hdr.blob_section_offset - hdr.tag_section_offset)
    json_data, _ := json.marshal(metadata, allocator = context.temp_allocator)
    write_offset := strings.builder_len(sb)
    bytes_written, err := strings.write_bytes(&sb, json_data)
    hdr.json_metadata = {
        offset = i32(write_offset + hdr.blob_section_offset),
        len    = i32(bytes_written),
    }
    blob_section_written += bytes_written
    hdr.blob_section_length = blob_section_written

    trace_appendf("%#v\n", metadata)
    trace_appendf("%v", string(sb.buf[:hdr.blob_section_length]))
    return true
}


@(export)
_internal_static_query_select :: proc "contextless" (query_arglen: i32, max_rows_arglen: i32) -> i32 {

    context = runtime.default_context()
    temp_arena: mem.Arena
    mem.arena_init(&temp_arena, temp_buf[:])
    context.temp_allocator = mem.arena_allocator(&temp_arena)

    a, e := mem.buddy_allocator_alloc(&buddy, 16)

    input_buf := make([]byte, 4 * mem.Kilobyte, context.temp_allocator)
    wasm_minimal_protocol_write_args_to_buffer(raw_data(input_buf[:]))

    query := strings.string_from_ptr(raw_data(input_buf[:]), int(query_arglen))
    max_rows, max_rows_ok := endian.get_i32(input_buf[query_arglen:][:max_rows_arglen], .Little)
    if !max_rows_ok {
        trace_appendf("max_row must be a positive number")
        return 1
    }
    if max_rows <= 0 {
        trace_appendf("max_row=[%v] must be greater than 0", max_rows)
        return 1
    }


    if sqlite_db_mode != .STATIC_FINALIZED {
        trace_appendf("In order to call this function database must be finalized. Call <db_plugin>.finalize before using")
        return 1
    }


    if sqlite_db == nil {
        trace_appendf("DB is nil")
        return 1
    }


    // sqlite_db, ok := open_database_static()
    // defer _ = sqlite3_close(sqlite_db)
    err_msg, err_str: string


    cbuf: [256]byte
    csb := strings.builder_from_slice(cbuf[:])
    fmt.sbprint(&csb, query)
    cquery := strings.to_cstring(&csb)
    mem.zero_slice(arena_buf[:])


    if !query_sqlite_into_buffer(sqlite_db, cquery, arena_buf[:], max_rows) {
        return 1
    }

    wasm_protocol_send_bytes(arena_buf[:])
    return 0
}


@(export)
_internal_dynamic_query_select :: proc "contextless" (db_len, query_len, max_rows_len: i32) -> i32 {
    if sqlite_db_mode != .VOID {
        trace_appendf("DB is initialized. To use this function plugin must be in VOID state")
        return 1
    }

    if db_len > len(sqlite_db_backing_buffer) {
        trace_appendf("WASM error in %v. DB size is too large", #procedure)
        return 1
    }


    context = runtime.default_context()
    temp_arena: mem.Arena
    mem.arena_init(&temp_arena, temp_buf[:])
    context.temp_allocator = mem.arena_allocator(&temp_arena)

    wasm_minimal_protocol_write_args_to_buffer(raw_data(sqlite_db_backing_buffer[:]))
    sqlite_db_bytes := sqlite_db_backing_buffer[:db_len]
    max_rows, max_rows_ok := endian.get_i32(sqlite_db_backing_buffer[query_len:][:max_rows_len], .Little)
    cquery := strings.clone_to_cstring(
        string(sqlite_db_backing_buffer[db_len:][:query_len]),
        allocator = context.temp_allocator,
    )
    slice.zero(sqlite_db_backing_buffer[db_len:])

    ok := load_database(sqlite_db_bytes)


    context.temp_allocator = mem.arena_allocator(&temp_arena)


    sqlite_db: rawptr
    rc := sqlite3_open_v2("memory.db", &sqlite_db, SQLITE_OPEN_READONLY, "mem_vfs")
    if rc != SQLITE_OK {
        trace_appendf("%v panic!\n%v\n", #procedure, sqlite3_errstr(rc))
        if sqlite_db != nil { _ = sqlite3_close(sqlite_db) }
        return 1
    }
    defer sqlite3_close(sqlite_db)

    if !query_sqlite_into_buffer(sqlite_db, cquery, arena_buf[:], max_rows) {
        return 1
    }

    wasm_protocol_send_bytes(arena_buf[:])
    return 0
}


@(export)
_internal_static_query_exec :: proc "contextless" (exec_query_arglen: i32) -> i32 {
    if len(arena_buf) <= exec_query_arglen {
        trace_appendf("query overflow %v", #procedure)
        return 1
    }
    context = runtime.default_context()
    temp_arena: mem.Arena
    mem.arena_init(&temp_arena, temp_buf[:])
    context.temp_allocator = mem.arena_allocator(&temp_arena)
    err_buf := make([]byte, 4 * mem.Kilobyte, context.temp_allocator)
    cstr_err := cstring(rawptr(raw_data(err_buf)))

    mem.zero_slice(arena_buf[:])
    wasm_minimal_protocol_write_args_to_buffer(raw_data(arena_buf[:]))
    exec_query := strings.string_from_ptr(raw_data(arena_buf[:]), int(exec_query_arglen))

    exec_query_c := strings.unsafe_string_to_cstring(exec_query)

    ok: bool
    if sqlite_db == nil {
        sqlite_db, ok = create_emtpty_database()
        trace_appendf("db created\n")
    }

    rc := sqlite3_exec(sqlite_db, exec_query_c, nil, nil, &cstr_err)
    if rc != SQLITE_OK {
        trace_appendf("%v %v\n", sqlite3_errstr(rc), sqlite3_errmsg(sqlite_db))
        return 1
    }

    return 0
}


@(export)
load_db_transition :: proc "contextless" (db_len: i32) -> i32 {
    if db_len > len(sqlite_db_backing_buffer) {
        trace_appendf("WASM error in %v. DB size is too large", #procedure)
        return 1
    }

    wasm_minimal_protocol_write_args_to_buffer(raw_data(sqlite_db_backing_buffer[:]))
    sqlite_db_bytes := sqlite_db_backing_buffer[:db_len]

    if !init_sqlite() { return 1 }

    ok := load_database(sqlite_db_bytes, true)
    // TODO(SKO): Why open db?
    sqlite_db, ok = open_database_static()

    if !ok do return 1
    sqlite_db_mode = .STATIC_PENDING

    return 0
}


@(export)
_internal_finalize :: proc "contextless" () -> (result: i32) {
    switch sqlite_db_mode {
    case .VOID, .DYNAMIC:
        trace_appendf("DB is not initialized or loaded. Mode: %v", sqlite_db_mode)
        result = 1
    case .STATIC_PENDING:
        sqlite_db_mode = .STATIC_FINALIZED
        return 0
    case .STATIC_FINALIZED: return
    }
    return
}

main :: proc() {  }
