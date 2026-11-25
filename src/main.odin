package main

import "base:runtime"
import "core:c"
import "core:mem"
import "core:strings"
import "intenals"

db_local :: #load("assets/sample.db3", []u8)

foreign import typst_env "typst_env"

@(default_calling_convention = "c")
foreign typst_env {
    wasm_minimal_protocol_write_args_to_buffer :: proc(ptr: rawptr) ---
    wasm_minimal_protocol_send_result_to_host :: proc(ptr: rawptr, len: i32) ---
}


send_str :: proc "contextless" (s: string) {
    wasm_minimal_protocol_send_result_to_host(rawptr(raw_data(transmute([]u8)s)), i32(len(s)))
}


init_sqlite :: proc "contextless" () -> bool {
    if !mem_state.initialized {
        if sqlite3_initialize() != SQLITE_OK {
            trace_str("Cannot be initialized\n")
        }
        if sqlite3_vfs_register(&mem_vfs, 1) != SQLITE_OK {
            trace_str("VFS register failed")
        }
        buf: [64]u8
        b := ([^]u8)(&buf[0])
        n: u32 = 0
        mem_state.initialized = true
        return true
    }
    return false
}

open_database :: proc "contextless" (data: [^]u8, size: uint) -> rawptr {
    if !init_sqlite() {
        return nil
    }
    mem_state.data = data
    mem_state.size = size

    db: rawptr
    rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem")
    if rc != SQLITE_OK {
        if db != nil {_ = sqlite3_close(db)}
        return nil
    }
    return db
}


@(export)
sqlite3_os_init :: proc "contextless" () -> c.int {
    init_vfs()
    if rc := sqlite3_vfs_register(&mem_vfs, 1); rc != SQLITE_OK {return rc}
    return SQLITE_OK
}

@(export)
sqlite3_os_end :: proc "contextless" () -> int {return 0}


@(export)
get_version :: proc() -> i32 {
    version := sqlite3_libversion()
    if version == nil {
        return 1
    }
    send_str(string(version))
    return 0
}


input_buf: [2 * 1024 * 1024]u8


@(export)
hello_world :: proc "contextless" (arg_len: i32) -> i32 {
    send_str("Hello world!")
    return 0
}


@(export)
check_db :: proc "contextless" () -> i32 {
    trace_reset()

    if !init_sqlite() {return 1}

    mem_state.data = raw_data(db_local)
    mem_state.size = uint(len(db_local))

    db: rawptr
    if rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem"); rc != SQLITE_OK {
        trace_step("open_v2", rc); return 1
    }
    defer _ = sqlite3_close(db)

    stmt: rawptr
    if rc := sqlite3_prepare_v2(db, "SELECT name FROM sqlite_master WHERE type='table';", -1, &stmt, nil);
       rc != SQLITE_OK {
        trace_step("prepare", rc); return 1
    }
    defer _ = sqlite3_finalize(stmt)

    for {
        rc := sqlite3_step(stmt)
        if rc == SQLITE_DONE {break}
        if rc != SQLITE_ROW {trace_step("step", rc); return 1}
        p := sqlite3_column_text(stmt, 0)
        n := sqlite3_column_bytes(stmt, 0)
        if p != nil && n > 0 {
            trace_bytes(([^]u8)(p), u32(n))
        }
        trace_str("\n")
    }
    trace_flush()
    return 0
}


@(export)
check_db_v0 :: proc "contextless" (arg_len: i32) -> i32 {
    if arg_len <= 0 {
        trace_step("arg_len", c.int(arg_len))
        trace_flush()
        return 1
    }

    p := ([^]u8)(malloc(u32(arg_len)))
    if p == nil {
        trace_str("malloc failed")
        trace_flush()
        return 1
    }
    wasm_minimal_protocol_write_args_to_buffer(rawptr(p))

    if !init_sqlite() {
        trace_flush()
        return 1
    }

    mem_state.data = p
    mem_state.size = uint(arg_len)

    db: rawptr
    if rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem"); rc != SQLITE_OK {
        trace_step("open_v2", rc)
        if db != nil {
            msg := sqlite3_errmsg(db)
            mp := ([^]u8)(rawptr(msg))
            i: u32 = 0
            for mp[i] != 0 {i += 1}
            trace_str(" msg=")
            pb := ([^]u8)(&trace_buf[0])
            for j in 0 ..< i {
                if trace_len >= len(trace_buf) {break}
                pb[trace_len] = mp[j]
                trace_len += 1
            }
            sqlite3_close(db)
        }
        trace_flush()
        return 1
    }

    sqlite3_close(db)
    trace_str("close ok")
    trace_str(";\n")
    trace_flush()
    return 0
}


main :: proc() {}
