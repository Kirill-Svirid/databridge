package main

import "core:c"
foreign import sqlite3 "bin/sqlite3_wasm.o"


@(default_calling_convention = "c")
foreign sqlite3 {
    sqlite3_initialize :: proc() -> c.int ---
    sqlite3_libversion :: proc() -> cstring ---
    sqlite3_open :: proc(filename: cstring, ppDb: ^rawptr) -> i32 ---
    sqlite3_close :: proc(db: rawptr) -> i32 ---


    sqlite3_vfs_register :: proc(vfs: ^sqlite3_vfs, make_default: c.int) -> c.int ---

    sqlite3_exec :: proc(db: rawptr, sql: cstring, cb: rawptr, arg: rawptr, errmsg: ^cstring) -> i32 ---
    sqlite3_errmsg :: proc(db: rawptr) -> cstring ---
    sqlite3_free :: proc(ptr: rawptr) ---
    sqlite3_open_v2 :: proc(filename: cstring, ppDb: ^rawptr, flags: i32, vfs: cstring) -> i32 ---
    sqlite3_prepare_v2 :: proc(db: rawptr, sql: cstring, n: i32, stmt: ^rawptr, tail: ^cstring) -> i32 ---


    sqlite3_column_int64   :: proc(stmt: rawptr, i: c.int) -> sqlite3_int64 ---
    sqlite3_step :: proc(stmt: rawptr) -> i32 ---
    sqlite3_column_count :: proc(stmt: rawptr) -> i32 ---
    sqlite3_column_text :: proc(stmt: rawptr, i: i32) -> ^u8 ---
    sqlite3_column_bytes :: proc(stmt: rawptr, i: i32) -> i32 ---
    sqlite3_deserialize :: proc(db: rawptr, zSchema: cstring, pData: ^u8, szDb: i64, szBuf: i64, mFlags: u32) -> i32 ---
    sqlite3_finalize :: proc(stmt: rawptr) -> i32 ---
}

SQLITE_OK :: 0
SQLITE_ROW :: 100
SQLITE_DESERIALIZE_FREEONCLOSE :: 0x00000001
SQLITE_DESERIALIZE_READONLY :: 0x00000002

SQLITE_READONLY :: 8
SQLITE_DONE :: 101
SQLITE_IOERR_SHORT_READ :: 522
SQLITE_NOTFOUND :: 12
SQLITE_IOCAP_IMMUTABLE :: 0x00002000


SQLITE_OPEN_READONLY         :: 0x00000001
SQLITE_OPEN_READWRITE        :: 0x00000002
SQLITE_OPEN_CREATE           :: 0x00000004
SQLITE_OPEN_DELETEONCLOSE    :: 0x00000008
SQLITE_OPEN_EXCLUSIVE        :: 0x00000010
SQLITE_OPEN_AUTOPROXY        :: 0x00000020
SQLITE_OPEN_URI              :: 0x00000040
SQLITE_OPEN_MEMORY           :: 0x00000080
SQLITE_OPEN_MAIN_DB          :: 0x00000100
SQLITE_OPEN_TEMP_DB          :: 0x00000200
SQLITE_OPEN_TRANSIENT_DB     :: 0x00000400
SQLITE_OPEN_MAIN_JOURNAL     :: 0x00000800
SQLITE_OPEN_TEMP_JOURNAL     :: 0x00001000
SQLITE_OPEN_SUBJOURNAL       :: 0x00002000
SQLITE_OPEN_SUPER_JOURNAL    :: 0x00004000
SQLITE_OPEN_NOMUTEX          :: 0x00008000
SQLITE_OPEN_FULLMUTEX        :: 0x00010000
SQLITE_OPEN_SHAREDCACHE      :: 0x00020000
SQLITE_OPEN_PRIVATECACHE     :: 0x00040000
SQLITE_OPEN_WAL              :: 0x00080000