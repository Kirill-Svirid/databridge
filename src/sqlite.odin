package main

foreign import sqlite3 "bin/sqlite3_wasm.o"


@(default_calling_convention = "c")
foreign sqlite3 {
    sqlite3_initialize :: proc() -> i32 ---
    sqlite3_libversion :: proc() -> cstring ---
    sqlite3_open :: proc(filename: cstring, ppDb: ^rawptr) -> i32 ---
    sqlite3_close :: proc(db: rawptr) -> i32 ---


    sqlite3_vfs_register :: proc(vfs: ^sqlite3_vfs, make_default: i32) -> i32 ---

    sqlite3_exec :: proc(db: rawptr, sql: cstring, cb: rawptr, arg: rawptr, errmsg: ^cstring) -> i32 ---
    sqlite3_errmsg :: proc(db: rawptr) -> cstring ---
    sqlite3_free :: proc(ptr: rawptr) ---
    sqlite3_open_v2 :: proc(filename: cstring, ppDb: ^rawptr, flags: i32, vfs: cstring) -> i32 ---
    sqlite3_prepare_v2 :: proc(db: rawptr, sql: cstring, n: i32, stmt: ^rawptr, tail: ^cstring) -> i32 ---


    sqlite3_column_int64 :: proc(sqlite3_stmt: rawptr, iCol: i32) -> i64 ---
    sqlite3_step :: proc(sqlite3_stmt: rawptr) -> i32 ---
    sqlite3_column_count :: proc(sqlite3_stmt: rawptr) -> i32 ---
    sqlite3_column_text :: proc(sqlite3_stmt: rawptr, iCol: i32) -> ^u8 ---
    sqlite3_column_bytes :: proc(sqlite3_stmt: rawptr, iCol: i32) -> i32 ---
    sqlite3_deserialize :: proc(db: rawptr, zSchema: cstring, pData: ^u8, szDb: i64, szBuf: i64, mFlags: u32) -> i32 ---
    sqlite3_finalize :: proc(sqlite3_stmt: rawptr) -> i32 ---
}

SQLITE_OK :: 0
SQLITE_ROW :: 100
SQLITE_DESERIALIZE_FREEONCLOSE :: 0x00000001
SQLITE_DESERIALIZE_READONLY :: 0x00000002
SQLITE_NOMEM :: 7
SQLITE_READONLY :: 8
SQLITE_DONE :: 101
SQLITE_IOERR_SHORT_READ :: 522
SQLITE_NOTFOUND :: 12
SQLITE_IOCAP_IMMUTABLE :: 0x00002000


SQLITE_OPEN_READONLY :: 0x00000001
SQLITE_OPEN_READWRITE :: 0x00000002
SQLITE_OPEN_CREATE :: 0x00000004
SQLITE_OPEN_DELETEONCLOSE :: 0x00000008
SQLITE_OPEN_EXCLUSIVE :: 0x00000010
SQLITE_OPEN_AUTOPROXY :: 0x00000020
SQLITE_OPEN_URI :: 0x00000040
SQLITE_OPEN_MEMORY :: 0x00000080
SQLITE_OPEN_MAIN_DB :: 0x00000100
SQLITE_OPEN_TEMP_DB :: 0x00000200
SQLITE_OPEN_TRANSIENT_DB :: 0x00000400
SQLITE_OPEN_MAIN_JOURNAL :: 0x00000800
SQLITE_OPEN_TEMP_JOURNAL :: 0x00001000
SQLITE_OPEN_SUBJOURNAL :: 0x00002000
SQLITE_OPEN_SUPER_JOURNAL :: 0x00004000
SQLITE_OPEN_NOMUTEX :: 0x00008000
SQLITE_OPEN_FULLMUTEX :: 0x00010000
SQLITE_OPEN_SHAREDCACHE :: 0x00020000
SQLITE_OPEN_PRIVATECACHE :: 0x00040000
SQLITE_OPEN_WAL :: 0x00080000


@(export)
sqlite3_os_init :: proc "contextless" () -> i32 {
    trace_str("os_init; ")
    init_vfs()
    rc := sqlite3_vfs_register(&mem_vfs, 1)
    if rc != SQLITE_OK {
        trace_str("vfs_register rc=")
        trace_int(i64(rc))
    }
    return rc
}

@(export)
sqlite3_os_end :: proc "contextless" () -> i32 {return 0}

init_sqlite :: proc "contextless" () -> (result: bool) {
    if sqlite_mem_state.initialized {return true}
    // if sqlite3_initialize() != SQLITE_OK {trace_str("init fail\n"); return false}
    rc := sqlite3_initialize()
    if rc != SQLITE_OK {
        trace_str("initialize rc=")
        trace_int(i64(rc))
        trace_str("; ")
        return false
    }

    if sqlite3_vfs_register(&mem_vfs, 1) != SQLITE_OK {trace_str("vfs register fail\n"); return false}
    sqlite_mem_state.initialized = true
    return true
}

sqlite_mem_state: MemState

open_database :: proc "contextless" (data: [^]u8, size: int) -> (db: rawptr, result: bool) {
    if !init_sqlite() {return}
    sqlite_mem_state.data = data
    sqlite_mem_state.size = size
    rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem")
    if rc != SQLITE_OK {
        if db != nil {_ = sqlite3_close(db)}
        return
    }
    sqlite_mem_state.initialized = true
    return db, true
}
