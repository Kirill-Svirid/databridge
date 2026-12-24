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
import "core:strconv"
import "core:strings"

@(export)
_internal_load_csv :: proc "contextless" (csv_data_len: i32) -> (result: Result_Code) {

    context = runtime.default_context()
    arena, temp_arena: mem.Arena
    mem.arena_init(&arena, arena_buf[:])
    mem.arena_init(&temp_arena, temp_buf[:])
    context.allocator = mem.arena_allocator(&arena)
    context.temp_allocator = mem.arena_allocator(&temp_arena)
    csv_data_slice := make_slice([]byte, len = csv_data_len)
    wasm_minimal_protocol_write_args_to_buffer(raw_data(csv_data_slice[:]))
    csv_data := string(arena_buf[:csv_data_len])

    r := csv.Reader {
        trim_leading_space  = true,
        reuse_record        = true, // Without it you have to delete(record)
        reuse_record_buffer = true, // Without it you have to delete each of the fields within it
    }

    csv.reader_init_with_string(&r, csv_data)
    defer csv.reader_destroy(&r)

    column_names, _, err, _ := csv.iterator_next(&r)
    #partial switch e in err {
    case csv.Reader_Error:
        trace_appendf("CSV error: %v", e)
        return .Error
    }

    rc: Result_Code
    if sqlite_db^ == nil {
        sqlite_db, rc = create_empty_database()
        trace_appendf("empty db created\n")
    }

    rc = sqlite3_open_v2("", &sqlite_db, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE, "mem_vfs")
    if rc != .Ok {
        trace_appendf("%v panic!\n%v", #procedure, sqlite3_errstr(rc))
        if sqlite_db != nil { _ = sqlite3_close(sqlite_db) }
        return .Error
    }

    rc = sqlite3_exec(sqlite_db, "BEGIN TRANSACTION;", nil, nil, nil)

    sb: strings.Builder
    strings.builder_init_len_cap(&sb, 0, 1024, allocator = context.temp_allocator)

    table_name := "csv_table"

    // ----
    // Building create_table query
    // ----
    fmt.sbprintf(&sb, "CREATE TABLE IF NOT EXISTS %v", table_name)
    fmt.sbprintln(&sb, " (")
    for name, col_id in column_names {
        fmt.sbprint(&sb, name)
        if has_suffix_fold(name, "id") do fmt.sbprint(&sb, " PRIMARY KEY")
        if col_id < len(column_names) - 1 do fmt.sbprintln(&sb, ",")
    }
    fmt.sbprintln(&sb, " );")
    cquery_create := strings.to_cstring(&sb)

    rc = sqlite3_exec(sqlite_db, cquery_create, nil, nil, nil)
    trace_appendf("%v\n", cquery_create)
    strings.builder_reset(&sb)


    // ----
    // Building insert_values query
    // ----
    fmt.sbprintf(&sb, "INSERT INTO %v (", table_name)
    for name, col_id in column_names {
        fmt.sbprint(&sb, name)
        if col_id < len(column_names) - 1 { fmt.sbprint(&sb, ",") }
    }
    fmt.sbprint(&sb, ") VALUES (")
    for col_id in 0 ..< len(column_names) {
        fmt.sbprint(&sb, "?")
        if col_id < len(column_names) - 1 { fmt.sbprint(&sb, ",") }
    }
    fmt.sbprint(&sb, ");")
    cquery_insert := strings.to_cstring(&sb)

    stmt: ^Stmt
    rc = sqlite3_prepare_v2(sqlite_db, cquery_insert, -1, &stmt, nil)
    trace_appendf("%v\n", cquery_insert)
    strings.builder_reset(&sb)


    SQLITE_STATIC := SQLITE3_Destructor(nil)
    SQLITE_TRANSIENT := transmute(SQLITE3_Destructor)uintptr(max(uintptr))

    for record, line_idx, err in csv.iterator_next(&r) {
        #partial switch e in err {
        case csv.Reader_Error:
            trace_appendf("CSV error: %v", e)
            return .Error
        }
        for str, col_idx in record {
            // TODO(SKO): Add type heuristics
            record_value := classify_record_type(str)
            switch rv in record_value {
            case nil: rc = sqlite3_bind_null(stmt, i32(col_idx) + 1)
            case f64: rc = sqlite3_bind_double(stmt, i32(col_idx) + 1, rv)
            case i64: rc = sqlite3_bind_int64(stmt, i32(col_idx) + 1, rv)
            case bool: rc = sqlite3_bind_int(stmt, i32(col_idx) + 1, i32(rv))
            case string:
                rc = sqlite3_bind_text(stmt, i32(col_idx) + 1, cstring(raw_data(str)), i32(len(str)), SQLITE_TRANSIENT)
            }
        }
        if rc != .Ok {
            trace_appendf("Error: %v", rc)
            return .Error
        }
        rc = sqlite3_step(stmt)
        sqlite3_reset(stmt)
        sqlite3_clear_bindings(stmt)
    }


    rc = sqlite3_finalize(stmt)
    rc = sqlite3_exec(sqlite_db, "COMMIT;", nil, nil, nil)
    return rc
}


SQLITE_CSV_Value :: union {
    f64,
    i64,
    bool,
    string,
}

classify_record_type :: proc(str: string) -> (result: SQLITE_CSV_Value) {
    if len(str) == 0 {
        return
    }
    if n, ok := strconv.parse_i64(str); ok {
        return n
    }
    if f, ok := strconv.parse_f64(str); ok {
        return f
    }
    if b, ok := strconv.parse_bool(str); ok {
        return b
    }
    return str
}

has_suffix_fold :: proc(s, suffix: string) -> bool {
    return len(s) >= len(suffix) && strings.equal_fold(s[len(s) - len(suffix):], suffix)
}
