package main

import "base:runtime"
import "core:bytes"
import sa "core:container/small_array"
import "core:encoding/endian"
import "core:encoding/json"
import "core:fmt"
import "core:hash"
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


wasm_protocol_panic_printf :: proc(format: string, args: ..any, newline := false) {
    str: strings.Builder
    strings.builder_init(&str, context.temp_allocator)
    fmt.sbprint(&str, "Wasm panic!\n")
    fmt.sbprintf(&str, format, ..args, newline = newline)
    wasm_minimal_protocol_send_result_to_host(raw_data(str.buf), i32(strings.builder_len(str)))
}


wasm_protocol_send_tprintf :: proc(format: string, args: ..any, newline := false) {
    str := fmt.tprintf(format, ..args, newline = newline)
    wasm_minimal_protocol_send_result_to_host(rawptr(raw_data(transmute([]byte)str)), i32(len(str)))
}

wasm_protocol_send_str :: proc "contextless" (s: string) {
    wasm_minimal_protocol_send_result_to_host(rawptr(raw_data(transmute([]byte)s)), i32(len(s)))
}

wasm_protocol_send_bytes :: proc "contextless" (data: []byte) {
    wasm_minimal_protocol_send_result_to_host(rawptr(raw_data(data)), i32(len(data)))
}

wasm_protocol_send_arena :: proc "contextless" (a: mem.Arena) {
    wasm_minimal_protocol_send_result_to_host(rawptr(raw_data(a.data)), i32(a.offset))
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

SQLITE_VALUE :: struct {
    tag: SQLITE_DTYPE,
    v: struct #raw_union {
        i: i64,
        f: f64,
        b: SQLITE_SECTION_BLOB,
    },
}


arena_buf: [8 * mem.Megabyte]byte
temp_buf: [0.5 * mem.Megabyte]byte


query_sqlite_and_build_arena :: proc(db: rawptr, sql: cstring, buffer: []byte, max_rows: i32) -> (ok: bool) {

    Metadata :: struct {
        row_count: int,
        value_section_len: int,
        blob_section_len: int,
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

    if rc := sqlite3_prepare_v2(db, sql, -1, &stmt, nil); rc != SQLITE_OK {
        wasm_protocol_panic_printf("%v\n%v", sqlite3_errstr(rc), sqlite3_errmsg(db))
        return
    }
    defer _ = sqlite3_finalize(stmt)

    column_count := sqlite3_column_count(stmt)


    hdr, _ := new(HEADER)
    column_names := make([]SQLITE_SECTION_BLOB, column_count)

    values := make(#soa[]SQLITE_VALUE, length = column_count * max_rows)
    remaining := len(arena.data) - arena.offset - 10 * mem.Kilobyte
    sb, sb_err := strings.builder_make(0, remaining)

    if sb_err != .None {
        wasm_protocol_panic_printf("string builder error %v", sb_err)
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

    blob_section_length: int
    i: i32
    for sqlite3_step(stmt) == SQLITE_ROW {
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
                            wasm_protocol_panic_printf("Data buffer out of memory")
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
                        blob_section_length += bytes_written
                    }
                } else {

                    write_offset := strings.builder_len(sb)
                    bytes_written, err := strings.write_bytes(&sb, value_bytes)
                    if err != .None {
                        wasm_protocol_panic_printf("Data buffer out of memory")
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
                    blob_section_length += bytes_written
                    sa.append_elem(&dedup, blob_entry)
                }
            case .NULL:
            }
            values[i * column_count + j] = section_value
        }
        i += 1
        if i == max_rows do break
    }

    hdr.row_count = int(i)
    metadata.blob_section_len = arena.offset - hdr.blob_section_offset
    metadata.value_section_len = int(uintptr(rawptr(raw_data(sb.buf[:]))) - uintptr(rawptr(raw_data(values.tag))))
    data, _ := json.marshal(metadata, allocator = context.temp_allocator)
    write_offset := strings.builder_len(sb)
    bytes_written, err := strings.write_bytes(&sb, data)
    hdr.json_metadata = {
        offset = i32(write_offset + hdr.blob_section_offset),
        len    = i32(bytes_written),
    }
    blob_section_length += bytes_written
    hdr.blob_section_length = blob_section_length

    return true
}


@(export)
db_static_query :: proc "contextless" (query_len: i32, max_rows_len: i32) -> i32 {
    context = runtime.default_context()
    temp_arena: mem.Arena
    mem.arena_init(&temp_arena, temp_buf[:])
    context.temp_allocator = mem.arena_allocator(&temp_arena)

    input_buf := make([]byte, 4 * mem.Kilobyte, context.temp_allocator)
    wasm_minimal_protocol_write_args_to_buffer(raw_data(input_buf[:]))

    query := strings.string_from_ptr(raw_data(input_buf[:]), int(query_len))
    max_rows, max_rows_ok := endian.get_i32(input_buf[query_len:][:max_rows_len], .Little)
    if !max_rows_ok {
        wasm_protocol_panic_printf("max_row must be a positive number")
        return 1
    }
    if max_rows <= 0 {
        wasm_protocol_panic_printf("max_row=[%v] must be greater than 0", max_rows)
        return 1
    }

    if !init_sqlite() { return 1 }


    if !typst_call_transition {
        wasm_protocol_send_tprintf("WASM panic! In order to call this function db bytes must be loaded before call!")
        return 1
    }


    db, ok := open_database_static()
    defer _ = sqlite3_close(db)
    err_msg, err_str: string

    cbuf: [256]byte
    csb := strings.builder_from_slice(cbuf[:])
    fmt.sbprint(&csb, query)
    cquery := strings.to_cstring(&csb)
    if !query_sqlite_and_build_arena(db, cquery, arena_buf[:], max_rows) {
        return 1
    }

    wasm_protocol_send_bytes(arena_buf[:])
    // wasm_protocol_send_arena(result_arena)
    return 0
}


// @(export)
// db_query :: proc "contextless" (db_len: i32, query_len: i32, max_rows_len: i32) -> i32 {
//     result_arena, temp_arena: mem.Arena

//     context = runtime.default_context()
//     mem.arena_init(&result_arena, arena_buf[:])
//     mem.arena_init(&temp_arena, temp_buf[:])
//     defer mem.arena_free_all(&result_arena)
//     context.temp_allocator = mem.arena_allocator(&temp_arena)
//     context.allocator = mem.arena_allocator(&result_arena)

//     if db_len > len(sqlite_db_buffer) {
//         wasm_protocol_send_tprintf("WASM error. DB size is too large")
//         return 1
//     }

//     wasm_minimal_protocol_write_args_to_buffer(raw_data(sqlite_db_buffer[:]))
//     sqlite_db_bytes := sqlite_db_buffer[:db_len]
//     query := string(sqlite_db_buffer[db_len:][:query_len])
//     max_rows, _ := endian.get_i32(sqlite_db_buffer[db_len + query_len:][:max_rows_len], .Little)

//     if max_rows <= 0 {
//         wasm_protocol_send_tprintf("WASM panic!\n max_row=[%v] must be greater than 0", max_rows)
//         return 1
//     }


//     if !init_sqlite() { return 1 }
//     db, ok := load_database(sqlite_mem_state.data)
//     defer _ = sqlite3_close(db)
//     err_msg, err_str: string

//     cbuf: [256]byte
//     csb := strings.builder_from_slice(cbuf[:])
//     fmt.sbprint(&csb, query)
//     cquery := strings.to_cstring(&csb)
//     stmt: rawptr
//     if rc := sqlite3_prepare_v2(db, cquery, -1, &stmt, nil); rc != SQLITE_OK {
//         wasm_protocol_send_tprintf("WASM panic!\n%v\n%v", sqlite3_errstr(rc), sqlite3_errmsg(db))
//         return 1
//     }
//     defer _ = sqlite3_finalize(stmt)

//     column_count := sqlite3_column_count(stmt)

//     hdr, _ := new(HEADER)
//     column_names := make([]SQL_TEXT, column_count)

//     // Convert it to SOA (it costs like 1/3 of allocated buffer), and consider limiting size to 8 bytes
//     // value_types:=
//     values := make([]SQLITE_VALUE, column_count * max_rows * size_of(SQLITE_VALUE))
//     sb := strings.builder_make(0, len(result_arena.data) - result_arena.offset)

//     hdr.kind = .table
//     hdr.column_count = int(column_count)
//     hdr.column_section_idx = int(uintptr(rawptr(raw_data(column_names[:]))) - uintptr(rawptr(hdr)))
//     hdr.value_section_idx = int(uintptr(rawptr(raw_data(values[:]))) - uintptr(rawptr(hdr)))
//     hdr.data_section_idx = int(uintptr(rawptr(raw_data(sb.buf[:]))) - uintptr(rawptr(hdr)))

//     for j: i32 = 0; j < column_count; j += 1 {
//         column_name := string(cstring(sqlite3_column_name(stmt, j)))
//         write_offset := strings.builder_len(sb)
//         bytes_written := strings.write_string(&sb, column_name)

//         column_names[j] = {
//             offset = write_offset + hdr.data_section_idx,
//             len    = bytes_written,
//         }
//     }


//     i: i32
//     for sqlite3_step(stmt) == SQLITE_ROW {
//         for j: i32 = 0; j < column_count; j += 1 {
//             value: SQLITE_VALUE
//             switch value_type := sqlite3_column_type(stmt, j); value_type {
//             case .INTEGER: value = SQL_INTEGER(sqlite3_column_int64(stmt, j))
//             case .FLOAT: value = SQL_FLOAT(sqlite3_column_double(stmt, j))
//             case .TEXT:
//                 str := string(cstring(sqlite3_column_text(stmt, j)))
//                 write_offset := strings.builder_len(sb)
//                 bytes_written, err := strings.write_string(&sb, str)
//                 if err != .None {
//                     wasm_protocol_send_tprintf("WASM panic!\nData buffer out of memory")
//                     return 1
//                 }
//                 value = SQL_TEXT({offset = write_offset + hdr.data_section_idx, len = bytes_written})
//             case .BLOB:
//                 bytes := transmute(^byte)sqlite3_column_blob(stmt, j)
//                 len := sqlite3_column_bytes(stmt, j)
//                 write_offset := strings.builder_len(sb)
//                 bytes_written, err := strings.write_bytes(&sb, slice.from_ptr(bytes, int(len)))
//                 if err != .None {
//                     wasm_protocol_send_tprintf("WASM panic!\nData buffer out of memory")
//                     return 1
//                 }
//                 value = SQL_BLOB({offset = write_offset + hdr.data_section_idx, len = bytes_written})
//             case .NULL:
//             }
//             values[i * column_count + j] = value
//         }
//         i += 1
//         if i == max_rows do break
//     }
//     hdr.row_count = int(i)
//     wasm_protocol_send_arena(result_arena)
//     return 0
// }


@(export)
load_db_transition :: proc "contextless" (db_len: i32) -> i32 {
    context = runtime.default_context()
    result_arena, temp_arena: mem.Arena

    mem.arena_init(&result_arena, arena_buf[:])
    mem.arena_init(&temp_arena, temp_buf[:])
    defer mem.arena_free_all(&result_arena)
    context.temp_allocator = mem.arena_allocator(&temp_arena)
    context.allocator = mem.arena_allocator(&result_arena)

    if db_len > len(sqlite_db_buffer) {
        wasm_protocol_send_tprintf("WASM error. DB size is too large")
        return 1
    }

    wasm_minimal_protocol_write_args_to_buffer(raw_data(sqlite_db_buffer[:]))
    sqlite_db_bytes := sqlite_db_buffer[:db_len]


    if !init_sqlite() { return 1 }
    _, ok := load_database(sqlite_db_bytes, true)
    if !ok do return 1
    return 0
}


main :: proc() {  }
