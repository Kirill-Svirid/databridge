package main

foreign import sqlite3 "bin/sqlite3_wasm.o"
import "core:mem"


Connection :: rawptr
Backup :: rawptr
Stmt :: rawptr
Blob :: rawptr


sqlite_db: ^rawptr
sqlite_db_mode: SQLITE_MODE
sqlite_mem_state: MemState
sqlite_db_backing_buffer: [16 * mem.Megabyte]byte // Load db into this buffer

SQLITE_MODE :: enum {
    VOID,
    // DYNAMIC,
    STATIC_PENDING,
    STATIC_FINALIZED,
}


// TODO(SKO): If result type is changed into enum, separate them by its category of return enum type
SQLITE3_Destructor :: proc "c" (p: rawptr)


// @(default_calling_convention = "c")
// foreign sqlite3 {
//     // ---- library ----
//     sqlite3_initialize :: proc() -> Result_Code ---
//     sqlite3_libversion :: proc() -> cstring ---
//     sqlite3_vfs_register :: proc(vfs: ^sqlite3_vfs, make_default: i32) -> Result_Code ---
//     sqlite3_free :: proc(ptr: rawptr) ---

//     // ---- connection ----
//     sqlite3_errmsg :: proc(db: ^Connection) -> cstring ---
//     sqlite3_errstr :: proc(rc: Result_Code) -> cstring ---


//     sqlite3_open_v2 :: proc "c" (filename: cstring, db: ^^Connection, flags: i32, z_vfs: cstring) -> Result_Code ---
//     sqlite3_close :: proc "c" (db: ^Connection) -> Result_Code ---
//     sqlite3_close_v2 :: proc "c" (db: ^Connection) -> Result_Code ---
//     sqlite3_prepare :: proc "c" (db: ^Connection, sql: cstring, n_bytes: i32, statement: ^^Statement, tail: ^^cstring) -> Result_Code ---
//     sqlite3_prepare_v2 :: proc "c" (db: ^Connection, sql: cstring, n_bytes: i32, statement: ^^Statement, tail: ^^cstring) -> Result_Code ---
//     sqlite3_step :: proc "c" (statement: ^Statement) -> Result_Code ---
//     sqlite3_finalize :: proc "c" (statememt: ^Statement) -> Result_Code ---


//     sqlite3_db_readonly :: proc(db: rawptr, zDbName: cstring) -> i32 ---
//     sqlite3_db_name :: proc(db: rawptr, N: i32) -> cstring ---
//     sqlite3_db_status :: proc(db: rawptr, op: i32, pCur: ^i32, pHiwtr: ^i32, resetFlg: i32) -> i32 ---
//     sqlite3_db_filename :: proc(db: rawptr, zDbName: cstring) -> cstring ---
//     sqlite3_table_column_metadata :: proc(db: rawptr, zDbName: cstring, zTableName: cstring, zColumnName: cstring, pzDataType: ^cstring, pzCollSeq: ^cstring, pNotNull: ^i32, pPrimaryKey: ^i32, pAutoinc: ^i32) -> i32 ---

//     // Transaction state of a schema (0=idle, 1=read txn, 2=write txn)
//     sqlite3_txn_state :: proc(db: rawptr, zSchema: cstring) -> i32 ---


//     // ---- one-shot execution ----
//     sqlite3_exec :: proc "c" (db: ^Connection, sql: cstring, cb: proc "c" (ctx: rawptr, argc: i32, argv: [^]cstring, col_names: [^]cstring) -> i32, ctx: rawptr, err: ^cstring) -> Result_Code ---

//     // ---- statement lifecycle ----

//     // ---- result schema ----

//     sqlite3_column_type :: proc "c" (statement: ^Statement, col_idx: i32) -> SQLITE_DTYPE ---
//     sqlite3_column_count :: proc "c" (statement: ^Statement) -> i32 ---
//     sqlite3_column_name :: proc "c" (statement: ^Statement, col_idx: i32) -> cstring ---

//     sqlite3_column_decltype :: proc(stmt: rawptr, col: i32) -> cstring ---
//     sqlite3_column_database_name :: proc(stmt: rawptr, col: i32) -> cstring ---
//     sqlite3_column_table_name :: proc(stmt: rawptr, col: i32) -> cstring ---
//     sqlite3_column_origin_name :: proc(stmt: rawptr, col: i32) -> cstring ---

//     // ---- result values ----

//     @(require_results)
//     sqlite3_column_text :: proc "c" (statement: ^Statement, col_idx: i32) -> cstring ---
//     sqlite3_column_blob :: proc "c" (statement: ^Statement, col_idx: i32) -> rawptr ---
//     sqlite3_column_double :: proc "c" (statement: ^Statement, col_idx: i32) -> f64 ---
//     sqlite3_column_int :: proc "c" (statement: ^Statement, col_idx: i32) -> i32 ---
//     sqlite3_column_int64 :: proc "c" (statement: ^Statement, col_idx: i32) -> i64 ---
//     sqlite3_column_bytes :: proc "c" (statement: ^Statement, col_idx: i32) -> i32 ---

//     // ---- in-memory mount ----
//     sqlite3_deserialize :: proc(db: rawptr, zSchema: cstring, pData: ^byte, szDb: i64, szBuf: i64, mFlags: u32) -> i32 ---


//     // ---- bindings ----
//     sqlite3_bind_blob :: proc(statement: ^Statement, i: i32, data: rawptr, n: i32, destructor: sqlite3_destructor_type) -> Result_Code ---
//     sqlite3_bind_double :: proc(statement: ^Statement, i: i32, v: f64) -> Result_Code ---
//     sqlite3_bind_int :: proc(statement: ^Statement, i: i32, v: i32) -> Result_Code ---
//     sqlite3_bind_int64 :: proc(statement: ^Statement, i: i32, v: i64) -> Result_Code ---
//     sqlite3_bind_null :: proc(statement: ^Statement, i: i32) -> Result_Code ---
//     sqlite3_bind_text :: proc(statement: ^Statement, i: i32, text: cstring, n: i32, destructor: sqlite3_destructor_type) -> Result_Code ---


//     sqlite3_reset :: proc(stmt: rawptr) -> Result_Code ---
//     sqlite3_clear_bindings :: proc(stmt: rawptr) -> Result_Code ---
// }


@(default_calling_convention = "c")
foreign sqlite3 {
    sqlite3_initialize :: proc() -> Result_Code ---
    sqlite3_libversion :: proc() -> cstring ---
    sqlite3_vfs_register :: proc(vfs: ^sqlite3_vfs, make_default: i32) -> Result_Code ---
    sqlite3_free :: proc(ptr: rawptr) ---

    sqlite3_open_v2 :: proc(filename: cstring, db: ^^Connection, flags: i32, z_vfs: cstring) -> Result_Code ---
    sqlite3_close :: proc(db: ^Connection) -> Result_Code ---
    sqlite3_close_v2 :: proc(db: ^Connection) -> Result_Code ---
    sqlite3_errmsg :: proc(db: ^Connection) -> cstring ---
    sqlite3_errstr :: proc(rc: Result_Code) -> cstring ---

    sqlite3_prepare_v2 :: proc(db: ^Connection, sql: cstring, n_bytes: i32, stmt: ^^Stmt, tail: ^^cstring) -> Result_Code ---
    sqlite3_step :: proc(stmt: ^Stmt) -> Result_Code ---
    sqlite3_finalize :: proc(stmt: ^Stmt) -> Result_Code ---
    sqlite3_reset :: proc(stmt: ^Stmt) -> Result_Code ---
    sqlite3_clear_bindings :: proc(stmt: ^Stmt) -> Result_Code ---

    sqlite3_exec :: proc(db: ^Connection, sql: cstring, cb: proc "c" (ctx: rawptr, argc: i32, argv: [^]cstring, col_names: [^]cstring) -> i32, ctx: rawptr, err: ^cstring) -> Result_Code ---

    sqlite3_column_count :: proc(stmt: ^Stmt) -> i32 ---
    sqlite3_column_name :: proc(stmt: ^Stmt, col_idx: i32) -> cstring ---
    sqlite3_column_decltype :: proc(stmt: ^Stmt, col_idx: i32) -> cstring ---

    sqlite3_column_type :: proc(stmt: ^Stmt, col_idx: i32) -> SQLITE_DTYPE ---
    sqlite3_column_text :: proc(stmt: ^Stmt, col_idx: i32) -> cstring ---
    sqlite3_column_blob :: proc(stmt: ^Stmt, col_idx: i32) -> rawptr ---
    sqlite3_column_double :: proc(stmt: ^Stmt, col_idx: i32) -> f64 ---
    sqlite3_column_int :: proc(stmt: ^Stmt, col_idx: i32) -> i32 ---
    sqlite3_column_int64 :: proc(stmt: ^Stmt, col_idx: i32) -> i64 ---
    sqlite3_column_bytes :: proc(stmt: ^Stmt, col_idx: i32) -> i32 ---

    sqlite3_deserialize :: proc(db: ^Connection, zSchema: cstring, pData: ^byte, szDb: i64, szBuf: i64, mFlags: u32) -> Result_Code ---

    sqlite3_bind_blob :: proc(stmt: ^Stmt, i: i32, data: rawptr, n: i32, destructor: SQLITE3_Destructor) -> Result_Code ---
    sqlite3_bind_double :: proc(stmt: ^Stmt, i: i32, v: f64) -> Result_Code ---
    sqlite3_bind_int :: proc(stmt: ^Stmt, i: i32, v: i32) -> Result_Code ---
    sqlite3_bind_int64 :: proc(stmt: ^Stmt, i: i32, v: i64) -> Result_Code ---
    sqlite3_bind_null :: proc(stmt: ^Stmt, i: i32) -> Result_Code ---
    sqlite3_bind_text :: proc(stmt: ^Stmt, i: i32, text: cstring, n: i32, destructor: SQLITE3_Destructor) -> Result_Code ---

    sqlite3_db_readonly :: proc(db: ^Connection, zDbName: cstring) -> i32 ---
    sqlite3_db_name :: proc(db: ^Connection, N: i32) -> cstring ---
    sqlite3_db_filename :: proc(db: ^Connection, zDbName: cstring) -> cstring ---
    sqlite3_txn_state :: proc(db: ^Connection, zSchema: cstring) -> i32 ---
    sqlite3_table_column_metadata :: proc(db: ^Connection, zDbName: cstring, zTableName: cstring, zColumnName: cstring, pzDataType: ^cstring, pzCollSeq: ^cstring, pNotNull: ^i32, pPrimaryKey: ^i32, pAutoinc: ^i32) -> Result_Code ---
}


SQLITE_DESERIALIZE_FREEONCLOSE :: 0x00000001
SQLITE_DESERIALIZE_READONLY :: 0x00000002
SQLITE_IOERR_SHORT_READ :: 522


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


Result_Code :: enum (i32) {
    Ok                      = 0, // Successful result
    Error                   = 1, // Generic error
    Internal                = 2, // Internal logic error in SQLite
    Perm                    = 3, // Access permission denied
    Abort                   = 4, // Callback routine requested an abort
    Busy                    = 5, // The database file is locked
    Locked                  = 6, // A table in the database is locked
    NoMem                   = 7, // A malloc() failed
    ReadOnly                = 8, // Attempt to write a readonly database
    Interrupt               = 9, // Operation terminated by sqlite3_interrupt()
    IoErr                   = 10, // Some kind of disk I/O error occurred
    Corrupt                 = 11, // The database disk image is malformed
    NotFound                = 12, // Unknown opcode in sqlite3_file_control()
    Full                    = 13, // Insertion failed because database is full
    CantOpen                = 14, // Unable to open the database file
    Protocol                = 15, // Database lock protocol error
    Empty                   = 16, // No content
    Schema                  = 17, // The database schema changed
    TooBig                  = 18, // String or BLOB exceeds size limit
    Constraint              = 19, // Abort due to constraint violation
    Mismatch                = 20, // Data type mismatch
    Misuse                  = 21, // Library used incorrectly
    NoLfs                   = 22, // Uses OS features not supported on host
    Auth                    = 23, // Authorization denied
    Format                  = 24, // Not used
    Range                   = 25, // 2nd parameter to sqlite3_bind out of range
    NotA_Db                 = 26, // File opened that is not a database file
    Notice                  = 27, // Notifications from sqlite3_log()
    Warning                 = 28, // Warnings from sqlite3_log()
    Row                     = 100, // sqlite3_step() has another row ready
    Done                    = 101, // sqlite3_step() has finished executing
    Ok_Load_Permanently     = 256,
    Error_Missing_CollSeq   = 257,
    Busy_Recovery           = 261,
    Locked_SharedCache      = 262,
    ReadOnly_Recovery       = 264,
    IoErr_Read              = 266,
    Corrupt_Vtab            = 267,
    CantOpen_NoTempDir      = 270,
    Constraint_Check        = 275,
    Auth_User               = 279,
    Notice_Recover_Wal      = 283,
    Warning_AutoIndex       = 284,
    Error_Retry             = 513,
    Abort_Rollback          = 516,
    Busy_Snapshot           = 517,
    Locked_Vtab             = 518,
    ReadOnly_CantLock       = 520,
    IoErr_Short_Read        = 522,
    Corrupt_Sequence        = 523,
    CantOpen_IsDir          = 526,
    Constraint_CommitHook   = 531,
    Notice_Recover_Rollback = 539,
    Error_Snapshot          = 769,
    Busy_Timeout            = 773,
    ReadOnly_Rollback       = 776,
    IoErr_Write             = 778,
    Corrupt_Index           = 779,
    CantOpen_FullPath       = 782,
    Constraint_ForeignKey   = 787,
    ReadOnly_DbMoved        = 1032,
    IoErr_FSync             = 1034,
    CantOpen_ConvPath       = 1038,
    Constraint_Function     = 1043,
    ReadOnly_CantInit       = 1288,
    IoErr_Dir_FSync         = 1290,
    CantOpen_DirtyWal       = 1294,
    Constraint_NotNull      = 1299,
    ReadOnly_Directory      = 1544,
    IoErr_Truncate          = 1546,
    CantOpen_Symlink        = 1550,
    Constraint_PrimaryKey   = 1555,
    IoErr_FStat             = 1802,
    Constraint_Trigger      = 1811,
    IoErr_Unlock            = 2058,
    Constraint_Unique       = 2067,
    IoErr_RdLock            = 2314,
    Constraint_Vtab         = 2323,
    IoErr_Delete            = 2570,
    Constraint_RowId        = 2579,
    IoErr_Blocked           = 2826,
    Constraint_Pinned       = 2835,
    IoErr_NoMem             = 3082,
    Constraint_DataType     = 3091,
    IoErr_Access            = 3338,
    IoErr_CheckReservedLock = 3594,
    IoErr_Lock              = 3850,
    IoErr_Close             = 4106,
    IoErr_Dir_Close         = 4362,
    IoErr_ShmOpen           = 4618,
    IoErr_ShmSize           = 4874,
    IoErr_ShmLock           = 5130,
    IoErr_ShmMap            = 5386,
    IoErr_Seek              = 5642,
    IoErr_Delete_NoEnt      = 5898,
    IoErr_MMap              = 6154,
    IoErr_GetTempPath       = 6410,
    IoErr_ConvPath          = 6666,
    IoErr_VNode             = 6922,
    IoErr_Auth              = 7178,
    IoErr_Begin_Atomic      = 7434,
    IoErr_Commit_Atomic     = 7690,
    IoErr_Rollback_Atomic   = 7946,
    IoErr_Data              = 8202,
    IoErr_CorruptFS         = 8458,
}


SQLITE_DTYPE :: enum i32 {
    INTEGER = 1,
    FLOAT   = 2,
    TEXT    = 3,
    BLOB    = 4,
    NULL    = 5,
}


@(export)
sqlite3_os_init :: proc "contextless" () -> Result_Code {
    mem_vfs = sqlite3_vfs {
        iVersion      = 1,
        szOsFile      = i32(size_of(MemFile)),
        mxPathname    = 256,
        zName         = "mem_vfs",
        pAppData      = &sqlite_mem_state,
        xOpen         = vfs_open,
        xDelete       = vfs_delete,
        xAccess       = vfs_access,
        xFullPathname = vfs_full_pathname,
        xRandomness   = vfs_randomness,
        xSleep        = vfs_sleep,
        xCurrentTime  = vfs_current_time,
        xGetLastError = vfs_get_last_error,
    }
    return sqlite3_vfs_register(&mem_vfs, 1)
}

@(export)
sqlite3_os_end :: proc "contextless" () -> Result_Code { return .Ok }

init_sqlite :: proc "contextless" () -> (result: bool) {
    if sqlite_mem_state.initialized { return true }
    init_buddy_allocator()

    rc := sqlite3_initialize()
    if rc != .Ok {
        trace_appendf("SQL panic!\n%v", sqlite3_errstr(rc))
        return
    }
    trace_appendf("%v\n", #procedure)
    sqlite_mem_state.initialized = true
    return true
}


create_empty_database :: proc "contextless" () -> (db: ^rawptr, result: bool) {
    if sqlite_db_mode != .VOID { return }
    if !init_sqlite() { return }
    sqlite_mem_state.data = sqlite_db_backing_buffer[:]
    sqlite_mem_state.cap = uint(len(sqlite_db_backing_buffer))
    sqlite_db_mode = .STATIC_PENDING
    rc := sqlite3_open_v2("", &db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, "mem_vfs")
    if rc != .Ok {
        trace_appendf("%v panic!\n%v", #procedure, sqlite3_errstr(rc))
        if db != nil { _ = sqlite3_close(db) }
        return
    }
    return db, true
}


load_database :: proc "contextless" (data: []byte) -> (result: bool) {
    if !init_sqlite() { return }
    sqlite_mem_state.data = sqlite_db_backing_buffer[:]
    sqlite_mem_state.size = uint(len(data))
    sqlite_mem_state.cap = uint(len(sqlite_db_backing_buffer))
    return true
}


open_database_static :: proc "contextless" () -> (db: ^rawptr, result: bool) {
    if !init_sqlite() { return }
    sqlite_mem_state.data = sqlite_db_backing_buffer[:]
    // if sqlite_mem_state.size == 0 || sqlite_mem_state.cap == 0 {
    //     trace_appendf("Mem state size error:%v\n", #procedure)
    // }
    rc := sqlite3_open_v2("memory.db", &db, SQLITE_OPEN_READONLY, "mem_vfs")
    if rc != .Ok {
        trace_appendf("%v panic!\n%v\n", #procedure, sqlite3_errstr(rc))
        if db != nil { _ = sqlite3_close(db) }
        return
    }
    return db, true
}
