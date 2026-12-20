package main

foreign import sqlite3 "bin/sqlite3_wasm.o"
import "core:mem"


sqlite_initialized: bool

// Typst protocol — set once
typst_call_transition: bool


sqlite_db: rawptr
sqlite_db_mode: SQLITE_MODE
sqlite_mem_state: MemState
sqlite_db_backing_buffer: [16 * mem.Megabyte]byte // Load db into this buffer

SQLITE_MODE :: enum {
    VOID,
    DYNAMIC,
    STATIC_PENDING,
    STATIC_FINALIZED,
}

@(default_calling_convention = "c")
foreign sqlite3 {
    // ---- library ----
    sqlite3_initialize :: proc() -> i32 ---
    sqlite3_libversion :: proc() -> cstring ---
    sqlite3_vfs_register :: proc(vfs: ^sqlite3_vfs, make_default: i32) -> i32 ---
    sqlite3_free :: proc(ptr: rawptr) ---

    // ---- connection ----
    sqlite3_open :: proc(filename: cstring, ppDb: ^rawptr) -> i32 ---
    sqlite3_open_v2 :: proc(filename: cstring, ppDb: ^rawptr, flags: i32, vfs: cstring) -> i32 ---
    sqlite3_close :: proc(db: rawptr) -> i32 ---
    sqlite3_errmsg :: proc(db: rawptr) -> cstring ---
    sqlite3_errstr :: proc(rc: i32) -> cstring ---

    sqlite3_db_readonly :: proc(db: rawptr, zDbName: cstring) -> i32 ---
    sqlite3_db_name :: proc(db: rawptr, N: i32) -> cstring ---
    sqlite3_db_status :: proc(db: rawptr, op: i32, pCur: ^i32, pHiwtr: ^i32, resetFlg: i32) -> i32 ---
    sqlite3_db_filename :: proc(db: rawptr, zDbName: cstring) -> cstring ---
    sqlite3_table_column_metadata :: proc(db: rawptr, zDbName: cstring, zTableName: cstring, zColumnName: cstring, pzDataType: ^cstring, pzCollSeq: ^cstring, pNotNull: ^i32, pPrimaryKey: ^i32, pAutoinc: ^i32) -> i32 ---

    // Transaction state of a schema (0=idle, 1=read txn, 2=write txn)
    sqlite3_txn_state :: proc(db: rawptr, zSchema: cstring) -> i32 ---


    // ---- one-shot execution ----
    sqlite3_exec :: proc(db: rawptr, sql: cstring, cb: rawptr, arg: rawptr, errmsg: ^cstring) -> i32 ---

    // ---- statement lifecycle ----
    sqlite3_prepare_v2 :: proc(db: rawptr, sql: cstring, n: i32, stmt: ^rawptr, tail: ^cstring) -> i32 ---
    sqlite3_step :: proc(stmt: rawptr) -> i32 ---
    sqlite3_finalize :: proc(stmt: rawptr) -> i32 ---

    // ---- result schema ----
    sqlite3_column_count :: proc(stmt: rawptr) -> i32 ---
    sqlite3_column_name :: proc(stmt: rawptr, col: i32) -> ^byte ---
    sqlite3_column_decltype :: proc(stmt: rawptr, col: i32) -> cstring ---
    sqlite3_column_database_name :: proc(stmt: rawptr, col: i32) -> cstring ---
    sqlite3_column_table_name :: proc(stmt: rawptr, col: i32) -> cstring ---
    sqlite3_column_origin_name :: proc(stmt: rawptr, col: i32) -> cstring ---

    // ---- result values ----
    sqlite3_column_type :: proc(stmt: rawptr, col: i32) -> SQLITE_DTYPE ---
    sqlite3_column_int64 :: proc(stmt: rawptr, col: i32) -> i64 ---
    sqlite3_column_double :: proc(stmt: rawptr, col: i32) -> f64 ---
    sqlite3_column_text :: proc(stmt: rawptr, col: i32) -> ^byte ---
    sqlite3_column_blob :: proc(stmt: rawptr, col: i32) -> rawptr ---
    sqlite3_column_bytes :: proc(stmt: rawptr, col: i32) -> i32 ---

    // ---- in-memory mount ----
    sqlite3_deserialize :: proc(db: rawptr, zSchema: cstring, pData: ^byte, szDb: i64, szBuf: i64, mFlags: u32) -> i32 ---
}


SQLITE_DESERIALIZE_FREEONCLOSE :: 0x00000001
SQLITE_DESERIALIZE_READONLY :: 0x00000002
SQLITE_IOERR_SHORT_READ :: 522


SQLITE_OK :: 0 /* Successful result */
/* beginning-of-error-codes */
SQLITE_ERROR :: 1 /* Generic error */
SQLITE_INTERNAL :: 2 /* Internal logic error in SQLite */
SQLITE_PERM :: 3 /* Access permission denied */
SQLITE_ABORT :: 4 /* Callback routine requested an abort */
SQLITE_BUSY :: 5 /* The database file is locked */
SQLITE_LOCKED :: 6 /* A table in the database is locked */
SQLITE_NOMEM :: 7 /* A malloc() failed */
SQLITE_READONLY :: 8 /* Attempt to write a readonly database */
SQLITE_INTERRUPT :: 9 /* Operation terminated by sqlite3_interrupt()*/
SQLITE_IOERR :: 10 /* Some kind of disk I/O error occurred */
SQLITE_CORRUPT :: 11 /* The database disk image is malformed */
SQLITE_NOTFOUND :: 12 /* Unknown opcode in sqlite3_file_control() */
SQLITE_FULL :: 13 /* Insertion failed because database is full */
SQLITE_CANTOPEN :: 14 /* Unable to open the database file */
SQLITE_PROTOCOL :: 15 /* Database lock protocol error */
SQLITE_EMPTY :: 16 /* No content */
SQLITE_SCHEMA :: 17 /* The database schema changed */
SQLITE_TOOBIG :: 18 /* String or BLOB exceeds size limit */
SQLITE_CONSTRAINT :: 19 /* Abort due to constraint violation */
SQLITE_MISMATCH :: 20 /* Data type mismatch */
SQLITE_MISUSE :: 21 /* Library used incorrectly */
SQLITE_NOLFS :: 22 /* Uses OS features not supported on host */
SQLITE_AUTH :: 23 /* Authorization denied */
SQLITE_FORMAT :: 24 /* Not used */
SQLITE_RANGE :: 25 /* 2nd parameter to sqlite3_bind out of range */
SQLITE_NOTADB :: 26 /* File opened that is not a database file */
SQLITE_NOTICE :: 27 /* Notifications from sqlite3_log() */
SQLITE_WARNING :: 28 /* Warnings from sqlite3_log() */
SQLITE_MOVED :: 29 /* Internal use only:  Cursor moved */
SQLITE_ROW :: 100 /* sqlite3_step() has another row ready */
SQLITE_DONE :: 101 /* sqlite3_step() has finished executing */
/* end-of-error-codes */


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


SQLITE_IOCAP_ATOMIC :: 0x00000001
SQLITE_IOCAP_ATOMIC512 :: 0x00000002
SQLITE_IOCAP_ATOMIC1K :: 0x00000004
SQLITE_IOCAP_ATOMIC2K :: 0x00000008
SQLITE_IOCAP_ATOMIC4K :: 0x00000010
SQLITE_IOCAP_ATOMIC8K :: 0x00000020
SQLITE_IOCAP_ATOMIC16K :: 0x00000040
SQLITE_IOCAP_ATOMIC32K :: 0x00000080
SQLITE_IOCAP_ATOMIC64K :: 0x00000100
SQLITE_IOCAP_SAFE_APPEND :: 0x00000200
SQLITE_IOCAP_SEQUENTIAL :: 0x00000400
SQLITE_IOCAP_UNDELETABLE_WHEN_OPEN :: 0x00000800
SQLITE_IOCAP_POWERSAFE_OVERWRITE :: 0x00001000
SQLITE_IOCAP_IMMUTABLE :: 0x00002000
SQLITE_IOCAP_BATCH_ATOMIC :: 0x00004000
SQLITE_IOCAP_SUBPAGE_READ :: 0x00008000


SQLITE_DTYPE :: enum i32 {
    INTEGER = 1,
    FLOAT   = 2,
    TEXT    = 3,
    BLOB    = 4,
    NULL    = 5,
}


@(export)
sqlite3_os_init :: proc "contextless" () -> i32 {
    trace_appendf("%v\n", #procedure)
    // TODO: Error handling?
    init_vfs()
    rc := sqlite3_vfs_register(&mem_vfs, 1)
    return rc
}

@(export)
sqlite3_os_end :: proc "contextless" () -> i32 { return 0 }

init_sqlite :: proc "contextless" () -> (result: bool) {
    if sqlite_mem_state.initialized { return true }
    init_buddy_allocator()

    rc := sqlite3_initialize()
    if rc != SQLITE_OK {
        trace_appendf("SQL panic!\n%v", sqlite3_errstr(rc))
        return
    }
    trace_appendf("%v\n", #procedure)
    sqlite_mem_state.initialized = true
    return true
}


create_emtpty_database :: proc "contextless" () -> (db: rawptr, result: bool) {
    if sqlite_db_mode != .VOID { return }
    if !init_sqlite() { return }
    sqlite_mem_state.data = sqlite_db_backing_buffer[:]
    sqlite_mem_state.cap = uint(len(sqlite_db_backing_buffer))
    sqlite_db_mode = .STATIC_PENDING
    // rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, "mem_vfs")
    rc := sqlite3_open_v2("", &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, "mem_vfs")
    if rc != SQLITE_OK {
        trace_appendf("%v panic!\n%v", #procedure, sqlite3_errstr(rc))
        if db != nil { _ = sqlite3_close(db) }

        return
    }
    return db, true
}


// open_database :: proc(data: []byte) -> (db: rawptr, result: bool) {
//     if !init_sqlite() { return }
//     sqlite_mem_state.data = data
//     sqlite_mem_state.size = uint(len(data))
//     sqlite_mem_state.cap = uint(len(sqlite_db_backing_buffer))
//     rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem_vfs")
//     if rc != SQLITE_OK {
//         trace_appendf("%v panic!\n%v\n%v", #procedure, sqlite3_errstr(rc), #location())
//         if db != nil { _ = sqlite3_close(db) }
//         return
//     }
//     return db, true
// }


load_database :: proc "contextless" (data: []byte, transition: bool = false) -> (result: bool) {
    if !init_sqlite() { return }
    sqlite_mem_state.data = sqlite_db_backing_buffer[:]
    sqlite_mem_state.size = uint(len(data))
    sqlite_mem_state.cap = uint(len(sqlite_db_backing_buffer))
    return true
}


open_database_static :: proc "contextless" () -> (db: rawptr, result: bool) {
    if !init_sqlite() { return }
    sqlite_mem_state.data = sqlite_db_backing_buffer[:]
    if sqlite_mem_state.size == 0 || sqlite_mem_state.cap == 0 {
        trace_appendf("Mem state size error:%v\n", #procedure)
    }
    rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem_vfs")
    if rc != SQLITE_OK {
        trace_appendf("%v panic!\n%v\n", #procedure, sqlite3_errstr(rc))
        if db != nil { _ = sqlite3_close(db) }
        return
    }
    return db, true
}
