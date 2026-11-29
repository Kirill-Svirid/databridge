package main

import "base:runtime"
import "core:encoding/endian"
import "core:fmt"
import "core:mem"
import "core:slice"
import "core:strings"
import "intenals"

db_local :: #load("assets/sample.db3", []byte)

foreign import typst_env "typst_env"

@(default_calling_convention = "c")
foreign typst_env {
    wasm_minimal_protocol_write_args_to_buffer :: proc(ptr: rawptr) ---
    wasm_minimal_protocol_send_result_to_host :: proc(ptr: rawptr, len: i32) ---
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


SQL_BLOB :: struct {
    offset, len: int,
}
SQL_TEXT :: distinct SQL_BLOB
SQL_INTEGER :: i64
SQL_FLOAT :: f64


HEADER_KIND :: enum {
    error,
    table,
    str,
    array,
}

HEADER :: struct {
    kind: HEADER_KIND,
    column_count, row_count: int,
    column_section_idx: int,
    value_section_idx: int,
    data_section_idx: int,
}

SQLITE_VALUE :: union {
    SQL_INTEGER,
    SQL_FLOAT,
    SQL_TEXT,
    SQL_BLOB,
}

@(export)
check_db :: proc "contextless" () -> i32 {
    // context = runtime.default_context()
    // backing := make([]byte, 64 * mem.Kilobyte)
    // defer delete(backing)

    // arena: mem.Arena
    // mem.arena_init(&arena, backing)
    // arena_alloc := mem.arena_allocator(&arena)
    heap_reset()
    context = runtime.default_context()
    buf: [4096]u8
    scratch_arena: mem.Arena
    scratch_ctx: runtime.Context
    mem.arena_init(&scratch_arena, buf[:])
    scratch_ctx = runtime.default_context()
    scratch_ctx.allocator = mem.arena_allocator(&scratch_arena)

    // scratch_arena:mem.Arena
    // mem.arena_init(&scratch_arena, scratch_buf[:])
    // scratch_ctx = runtime.default_context()
    sb := strings.builder_make(allocator = scratch_ctx.allocator)
    defer strings.builder_destroy(&sb)
    // if !init_sqlite() {return 1}

    // fmt.sbprintfln(&sb, "heap used=%v/%v\n", heap_ptr - heap_base, heap_end - heap_base)
    // s := fmt.bprintf(buf[:], "Value: %v", 25)
    strings.write_string(&sb, "Hello, ")
    strings.write_string(&sb, "Odin!")
    strings.write_int(&sb, 25)
    s := strings.to_string(sb)
    // send_str(s)
    wasm_protocol_send_str(strings.to_string(sb))
    // wasm_minimal_protocol_send_result_to_host(rawptr(&buf), i32(len(buf)))

    return 0
}

arena_buf: [16 * mem.Megabyte]byte
temp_buf: [10 * mem.Kilobyte]byte

@(export)
query :: proc "contextless" (query_len: i32, max_rows_len: i32) -> i32 {
    context = runtime.default_context()
    result_arena, temp_arena: mem.Arena

    mem.arena_init(&result_arena, arena_buf[:])
    mem.arena_init(&temp_arena, temp_buf[:])
    defer mem.arena_free_all(&result_arena)
    context.temp_allocator = mem.arena_allocator(&temp_arena)
    context.allocator = mem.arena_allocator(&result_arena)


    input_buf := make([]byte, 1024, context.temp_allocator)
    wasm_minimal_protocol_write_args_to_buffer(raw_data(input_buf[:]))

    query := strings.string_from_ptr(raw_data(input_buf[:]), int(query_len))
    max_rows, _ := endian.get_i32(input_buf[query_len:][:max_rows_len], .Little)
    if max_rows <= 0 {
        wasm_protocol_send_tprintf("WASM panic!\n max_row=[%v] must be greater than 0", max_rows)
        return 1
    }
    if !init_sqlite() {return 1}
    db, ok := open_database((raw_data(db_local)), len(db_local))
    defer _ = sqlite3_close(db)
    err_msg, err_str: string

    cbuf: [256]byte
    csb := strings.builder_from_slice(cbuf[:])
    fmt.sbprint(&csb, query)
    cquery := strings.to_cstring(&csb)
    stmt: rawptr
    if rc := sqlite3_prepare_v2(db, cquery, -1, &stmt, nil); rc != SQLITE_OK {
        err_msg = string(sqlite3_errmsg(db))
        err_str = string(sqlite3_errstr(rc))
        wasm_protocol_send_tprintf("WASM panic!\n%v\n%v", sqlite3_errstr(rc), sqlite3_errmsg(db))
        return 1
    }
    defer _ = sqlite3_finalize(stmt)

    column_count := sqlite3_column_count(stmt)

    hdr, _ := new(HEADER)
    column_names := make([]SQL_TEXT, column_count)

    // Convert it to SOA (it costs like 1/3 of allocated buffer), and consider limiting size to 8 bytes
    // value_types
    values := make([]SQLITE_VALUE, column_count * max_rows * size_of(SQLITE_VALUE))
    sb := strings.builder_make(0, len(result_arena.data) - result_arena.offset)

    hdr.kind = .table
    hdr.column_count = int(column_count)
    hdr.column_section_idx = int(uintptr(rawptr(raw_data(column_names[:]))) - uintptr(rawptr(hdr)))
    hdr.value_section_idx = int(uintptr(rawptr(raw_data(values[:]))) - uintptr(rawptr(hdr)))
    hdr.data_section_idx = int(uintptr(rawptr(raw_data(sb.buf[:]))) - uintptr(rawptr(hdr)))

    for j: i32 = 0; j < column_count; j += 1 {
        column_name := string(cstring(sqlite3_column_name(stmt, j)))
        write_offset := strings.builder_len(sb)
        bytes_written := strings.write_string(&sb, column_name)

        column_names[j] = {
            offset = write_offset + hdr.data_section_idx,
            len = bytes_written,
        }
    }


    i: i32
    for sqlite3_step(stmt) == SQLITE_ROW {
        for j: i32 = 0; j < column_count; j += 1 {
            value: SQLITE_VALUE
            switch value_type := sqlite3_column_type(stmt, j); value_type {
            case .INTEGER:
                value = SQL_INTEGER(sqlite3_column_int64(stmt, j))
            case .FLOAT:
                value = SQL_FLOAT(sqlite3_column_double(stmt, j))
            case .TEXT:
                str := string(cstring(sqlite3_column_text(stmt, j)))
                write_offset := strings.builder_len(sb)
                bytes_written, err := strings.write_string(&sb, str)
                if err != .None {
                    wasm_protocol_send_tprintf("WASM panic!\nData buffer out of memory")
                    return 1
                }
                value = SQL_TEXT({offset = write_offset + hdr.data_section_idx, len = bytes_written})
            case .BLOB:
                bytes := transmute(^byte)sqlite3_column_blob(stmt, j)
                len := sqlite3_column_bytes(stmt, j)
                write_offset := strings.builder_len(sb)
                bytes_written, err := strings.write_bytes(&sb, slice.from_ptr(bytes, int(len)))
                if err != .None {
                    wasm_protocol_send_tprintf("WASM panic!\nData buffer out of memory")
                    return 1
                }
                value = SQL_BLOB({offset = write_offset + hdr.data_section_idx, len = bytes_written})
            case .NULL:
            }
            values[i * column_count + j] = value
        }
        i += 1
        if i == max_rows do break
    }
    hdr.row_count = int(i)
    wasm_protocol_send_arena(result_arena)
    return 0
}


@(export)
db_test_query :: proc "contextless" (arg_len: i32) -> i32 {
    arena: mem.Arena

    context = runtime.default_context()
    mem.arena_init(&arena, arena_buf[:])
    defer mem.arena_free_all(&arena)
    context.allocator = mem.arena_allocator(&arena)

    sb := strings.builder_make()
    defer strings.builder_destroy(&sb)

    query_buf: [256]byte
    wasm_minimal_protocol_write_args_to_buffer(raw_data(query_buf[:]))
    query_cstr := cstring(raw_data(query_buf[:]))

    if !init_sqlite() {return 1}
    db, ok := open_database((raw_data(db_local)), len(db_local))
    defer _ = sqlite3_close(db)

    stmt: rawptr
    if rc := sqlite3_prepare_v2(db, query_cstr, -1, &stmt, nil); rc != SQLITE_OK {
        trace_step("prepare", rc); return 1
    }
    defer _ = sqlite3_finalize(stmt)
    sqlite3_step(stmt)
    column_count := sqlite3_column_count(stmt)
    for j: i32 = 0; j < column_count; j += 1 {
        column_type := sqlite3_column_type(stmt, j)
        column_name := string(cstring(sqlite3_column_name(stmt, j)))
        fmt.sbprintf(&sb, "%v (%v)\n", (column_name), column_type)
        // if j < column_count - 1 {strings.write_byte(&sb, '|')} else {strings.write_byte(&sb, '\n')}
    }

    wasm_protocol_send_str(strings.to_string(sb))
    return 0
}


@(export)
db_extract_ids :: proc "contextless" () -> i32 {
    if !init_sqlite() {return 1}
    arena: mem.Arena
    max_rows := 1000
    // current_db_data = (db_local)
    // current_db_size = len(db_local)


    context = runtime.default_context()
    mem.arena_init(&arena, arena_buf[:])
    defer mem.arena_free_all(&arena)

    context.allocator = mem.arena_allocator(&arena)
    results := make([dynamic]i64, len = 0, cap = max_rows)
    sb := strings.builder_make()
    defer strings.builder_destroy(&sb)

    db: rawptr
    if rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem"); rc != SQLITE_OK {
        trace_step("open_v2", rc); return 1
    }
    defer _ = sqlite3_close(db)

    stmt: rawptr
    if rc := sqlite3_prepare_v2(db, "select trackid from track limit 100;", -1, &stmt, nil); rc != SQLITE_OK {
        trace_step("prepare", rc); return 1
    }
    defer _ = sqlite3_finalize(stmt)

    coloumn_count := sqlite3_column_count(stmt)
    for i := 0; i < max_rows; i += 1 {
        rc := sqlite3_step(stmt)
        if rc == SQLITE_DONE {break}
        if rc != SQLITE_ROW {trace_step("step", rc); return 1}
        track_id := sqlite3_column_int64(stmt, 0)
        append(&results, track_id)
    }
    for e, i in results {
        fmt.sbprintf(&sb, "%02v:%v\n", i, e)
    }
    // send_str(strings.to_string(sb))
    // send_str("db_extract_ids")
    wasm_minimal_protocol_send_result_to_host((&results[0]), i32(len(results)) * size_of(results[0]))
    return 0
}


@(export)
check_db_v1 :: proc "contextless" () -> i32 {
    trace_reset()
    arena: mem.Arena
    if !init_sqlite() {return 1}

    // mem_state.data = raw_data(db_local)
    // mem_state.size = uint(len(db_local))


    context = runtime.default_context()
    mem.arena_init(&arena, arena_buf[:])
    defer mem.arena_free_all(&arena)

    context.allocator = mem.arena_allocator(&arena)
    sb := strings.builder_make()
    defer strings.builder_destroy(&sb)

    db: rawptr
    if rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem"); rc != SQLITE_OK {
        trace_step("open_v2", rc); return 1
    }
    defer _ = sqlite3_close(db)

    stmt: rawptr
    if rc := sqlite3_prepare_v2(db, "select trackid from track limit 100;", -1, &stmt, nil); rc != SQLITE_OK {
        trace_step("prepare", rc); return 1
    }
    defer _ = sqlite3_finalize(stmt)
    i := 0
    for {
        rc := sqlite3_step(stmt)
        if rc == SQLITE_NOMEM {return 1}
        if rc == SQLITE_DONE {break}
        if rc != SQLITE_ROW {trace_step("step", rc); return 1}
        track_id := sqlite3_column_int64(stmt, 0)

        // ptr := sqlite3_column_text(stmt, 1)
        // length := sqlite3_column_bytes(stmt, 1)
        // fmt.sbprintf(&sb, "%02v:%v, %s\n", i, track_id, slice.from_ptr(ptr, int(length)))
        fmt.sbprintf(&sb, "%02v:%v\n", i, track_id)

        i += 1
    }
    wasm_protocol_send_str(strings.to_string(sb))
    // send_str("check_db_v1")
    return 0
}


@(export)
check_db_v0 :: proc "contextless" () -> i32 {
    trace_reset()

    if !init_sqlite() {return 1}

    // mem_state.data = raw_data(db_local)
    // mem_state.size = uint(len(db_local))

    db: rawptr
    if rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem"); rc != SQLITE_OK {
        trace_step("open_v2", rc); return 1
    }
    defer _ = sqlite3_close(db)

    stmt: rawptr
    if rc := sqlite3_prepare_v2(db, "select name from track limit 100;", -1, &stmt, nil); rc != SQLITE_OK {
        trace_step("prepare", rc); return 1
    }
    defer _ = sqlite3_finalize(stmt)

    for {
        rc := sqlite3_step(stmt)
        if rc == SQLITE_NOMEM {return 1}
        if rc == SQLITE_DONE {break}
        if rc != SQLITE_ROW {trace_step("step", rc); return 1}
        p := sqlite3_column_text(stmt, 0)
        n := sqlite3_column_bytes(stmt, 0)
        if p != nil && n > 0 {
            if !trace_bytes(([^]u8)(p), u32(n)) {return 1}
            trace_str("\n")
        }
    }
    trace_flush()
    return 0
}

@(export)
call1 :: proc "contextless" () -> i32 {
    arena: mem.Arena

    context = runtime.default_context()
    mem.arena_init(&arena, arena_buf[:])
    defer mem.arena_free_all(&arena)

    context.allocator = mem.arena_allocator(&arena)
    sb := strings.builder_make()
    defer strings.builder_destroy(&sb)


    if !init_sqlite() {return 1}
    db, ok := open_database((raw_data(db_local)), len(db_local))
    defer _ = sqlite3_close(db)

    stmt: rawptr
    if rc := sqlite3_prepare_v2(db, "select trackid from track limit 100;", -1, &stmt, nil); rc != SQLITE_OK {
        trace_step("prepare", rc); return 1
    }
    defer _ = sqlite3_finalize(stmt)
    i := 0
    for {
        rc := sqlite3_step(stmt)
        if rc == SQLITE_NOMEM {return 1}
        if rc == SQLITE_DONE {break}
        if rc != SQLITE_ROW {trace_step("step", rc); return 1}
        track_id := sqlite3_column_int64(stmt, 0)

        fmt.sbprintf(&sb, "%02v:%v\n", i, track_id)

        i += 1
    }
    wasm_protocol_send_str(strings.to_string(sb))
    // send_str("call1_db")
    return 0
}

@(export)
call2 :: proc "contextless" () -> i32 {
    arena: mem.Arena

    context = runtime.default_context()
    mem.arena_init(&arena, arena_buf[:])
    defer mem.arena_free_all(&arena)

    context.allocator = mem.arena_allocator(&arena)
    sb := strings.builder_make()
    defer strings.builder_destroy(&sb)


    if !init_sqlite() {return 1}
    db, ok := open_database((raw_data(db_local)), len(db_local))
    defer _ = sqlite3_close(db)

    stmt: rawptr
    if rc := sqlite3_prepare_v2(db, "select trackid from track limit 10;", -1, &stmt, nil); rc != SQLITE_OK {
        trace_step("prepare", rc); return 1
    }
    defer _ = sqlite3_finalize(stmt)


    i := 0
    for {
        rc := sqlite3_step(stmt)
        if rc == SQLITE_NOMEM {return 1}
        if rc == SQLITE_DONE {break}
        if rc != SQLITE_ROW {trace_step("step", rc); return 1}
        track_id := sqlite3_column_int64(stmt, 0)

        fmt.sbprintf(&sb, "%02v:%v\n", i, track_id)

        i += 1
    }
    wasm_protocol_send_str(strings.to_string(sb))

    // send_str("call2_db")
    return 0
}

main :: proc() {}
