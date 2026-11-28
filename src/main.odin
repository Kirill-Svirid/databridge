package main

import "base:runtime"
import "core:c"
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


send_str :: proc "contextless" (s: string) {
    wasm_minimal_protocol_send_result_to_host(rawptr(raw_data(transmute([]byte)s)), i32(len(s)))
}


@(export)
hello_world :: proc "contextless" (arg_len: i32) -> i32 {
    send_str("Hello world!")
    return 0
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
    send_str(strings.to_string(sb))
    // wasm_minimal_protocol_send_result_to_host(rawptr(&buf), i32(len(buf)))

    return 0
}

arena_buf: [2 * mem.Megabyte]byte
arena: mem.Arena


// For now we will treat column types as strict and skip rows if type mismatches column
@(export)
db_query :: proc "contextless" (arg_len: i32) -> i32 {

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
        fmt.sbprintf(&sb, "%v (%v)\n", (column_name),column_type)
        // if j < column_count - 1 {strings.write_byte(&sb, '|')} else {strings.write_byte(&sb, '\n')}
    }

    send_str(strings.to_string(sb))
    return 0
}


@(export)
db_extract_ids :: proc "contextless" () -> i32 {
    if !init_sqlite() {return 1}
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
    send_str(strings.to_string(sb))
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
    send_str(strings.to_string(sb))
    // send_str("call1_db")
    return 0
}

@(export)
call2 :: proc "contextless" () -> i32 {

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
    send_str(strings.to_string(sb))

    // send_str("call2_db")
    return 0
}

main :: proc() {}
