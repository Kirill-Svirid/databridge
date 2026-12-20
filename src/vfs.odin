package main

import "base:runtime"
import "core:bytes"
import "core:c"
import "core:mem"


@(align = 16)
buddy_buffer: [8 * mem.Megabyte]byte
buddy: mem.Buddy_Allocator
buddy_context: runtime.Context

sqlite3_file :: struct {
    pMethods: ^sqlite3_io_methods,
}

sqlite3_io_methods :: struct {
    iVersion: i32,
    xClose: proc "contextless" (f: ^sqlite3_file) -> i32,
    xRead: proc "contextless" (f: ^sqlite3_file, arena_buf: rawptr, amt: i32, off: i64) -> i32,
    xWrite: proc "contextless" (f: ^sqlite3_file, arena_buf: rawptr, amt: i32, off: i64) -> i32,
    xTruncate: proc "contextless" (f: ^sqlite3_file, size: i64) -> i32,
    xSync: proc "contextless" (f: ^sqlite3_file, flags: i32) -> i32,
    xFileSize: proc "contextless" (f: ^sqlite3_file, out: ^i64) -> i32,
    xLock: proc "contextless" (f: ^sqlite3_file, level: i32) -> i32,
    xUnlock: proc "contextless" (f: ^sqlite3_file, level: i32) -> i32,
    xCheckReservedLock: proc "contextless" (f: ^sqlite3_file, out: ^i32) -> i32,
    xFileControl: proc "contextless" (f: ^sqlite3_file, op: i32, arg: rawptr) -> i32,
    xSectorSize: proc "contextless" (f: ^sqlite3_file) -> i32,
    xDeviceCharacteristics: proc "contextless" (f: ^sqlite3_file) -> i32,
    xShmMap: proc "contextless" () -> i32,
    xShmLock: proc "contextless" () -> i32,
    xShmBarrier: proc "contextless" () -> i32,
    xShmUnmap: proc "contextless" () -> i32,
    xFetch: proc "contextless" () -> i32,
    xUnfetch: proc "contextless" () -> i32,
}

sqlite3_vfs :: struct {
    iVersion: i32,
    szOsFile: i32,
    mxPathname: i32,
    pNext: ^sqlite3_vfs,
    zName: cstring,
    pAppData: rawptr,
    xOpen: proc "contextless" (
        vfs: ^sqlite3_vfs,
        name: cstring,
        file: ^sqlite3_file,
        flags: i32,
        outFlags: ^i32,
    ) -> i32,
    xDelete: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, syncDir: i32) -> i32,
    xAccess: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, flags: i32, out: ^i32) -> i32,
    xFullPathname: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, n: i32, out: cstring) -> i32,
    xDlOpen: proc "contextless" () -> rawptr,
    xDlError: proc "contextless" () -> i32,
    xDlSym: proc "contextless" () -> rawptr,
    xDlClose: proc "contextless" () -> i32,
    xRandomness: proc "contextless" (vfs: ^sqlite3_vfs, n: i32, out: cstring) -> i32,
    xSleep: proc "contextless" (vfs: ^sqlite3_vfs, us: i32) -> i32,
    xCurrentTime: proc "contextless" (vfs: ^sqlite3_vfs, out: ^c.double) -> i32,
    xGetLastError: proc "contextless" (vfs: ^sqlite3_vfs, n: i32, out: cstring) -> i32,
    xCurrentTimeInt64: proc "contextless" () -> i32,
    xSetSystemCall: proc "contextless" () -> i32,
    xGetSystemCall: proc "contextless" () -> i32,
    xNextSystemCall: proc "contextless" () -> i32,
}

mem_io_methods := sqlite3_io_methods {
    iVersion               = 1,
    xClose                 = mem_close,
    xRead                  = mem_read,
    xWrite                 = mem_write,
    xTruncate              = mem_truncate,
    xSync                  = mem_sync,
    xFileSize              = mem_file_size,
    xLock                  = mem_lock,
    xUnlock                = mem_unlock,
    xCheckReservedLock     = mem_check_reserved_lock,
    xFileControl           = mem_file_control,
    xSectorSize            = mem_sector_size,
    xDeviceCharacteristics = mem_device_characteristics,
}

MemState :: struct {
    data: []byte, // writable DB buffer
    size: uint, // logical DB size (grows with writes)
    cap: uint, // buffer capacity
    initialized: bool,
}


MemFile :: struct {
    base: sqlite3_file,
    data: [^]byte,
    size: uint,
    pos: uint,
    cap: uint,
}


@(export)
malloc :: proc "contextless" (size: u32) -> rawptr {
    context = buddy_context
    p, e := mem.buddy_allocator_alloc(&buddy, uint(size))
    if e != .None {
        trace_appendf("Error: %v", e)
        return nil
    }
    return p
}

@(export)
free :: proc "contextless" (ptr: rawptr) {
    context = buddy_context
    e := mem.buddy_allocator_free(&buddy, ptr)
    if e != .None {
        trace_appendf("Error: %v", e)
    }
}


@(export)
realloc :: proc "contextless" (ptr: rawptr, size: u32) -> rawptr {
    if ptr == nil { return malloc(size) }
    new_ptr := malloc(size)
    if new_ptr != nil {
        src := ([^]u8)(ptr)
        dst := ([^]u8)(new_ptr)
        mem.copy(dst, src, int(size))
        free(src)
    } else {
        trace_appendf("Error: %v", #procedure)
    }
    return new_ptr
}


init_buddy_allocator :: proc "contextless" () {
    trace_appendf("%v\n", #procedure)
    context = runtime.default_context()
    context.allocator=mem.buddy_allocator(&buddy)
    buddy_context = context
    mem.buddy_allocator_init(&buddy, buddy_buffer[:], mem.DEFAULT_ALIGNMENT)
}

mem_vfs: sqlite3_vfs
vfs_initialized: bool
init_vfs :: proc "contextless" () {
    trace_appendf("%v\n", #procedure)
    init_buddy_allocator()
    if vfs_initialized do return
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
    vfs_initialized = true
}


vfs_open :: proc "contextless" (
    vfs: ^sqlite3_vfs,
    name: cstring,
    file: ^sqlite3_file,
    flags: i32,
    out_flags: ^i32,
) -> i32 {

    trace_appendf("open name=%s flags=%v\n", name, flags)
    trace_appendf("vfs_open flags_in=%v flags_out=%v\n", flags, flags & 7)
    n := ([^]u8)(rawptr(name))
    len := 0
    for n[len] != 0 { len += 1 }
    if len >= 8 && n[len - 8] == '-' {
        return SQLITE_CANTOPEN
    }

    s := (^MemState)(vfs.pAppData)
    f := (^MemFile)(file)
    f.base.pMethods = &mem_io_methods
    f.data = raw_data(s.data)
    f.size = s.size
    f.cap = s.cap
    out_flags^ = flags & (SQLITE_OPEN_READWRITE | SQLITE_OPEN_READONLY | SQLITE_OPEN_CREATE)
    return SQLITE_OK
}

vfs_delete :: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, sync: i32) -> i32 { return SQLITE_READONLY }

vfs_access :: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, flags: i32, out: ^i32) -> i32 {
    n := ([^]u8)(rawptr(name))
    len := 0
    for n[len] != 0 { len += 1 }
    if len >= 8 {
        t := n[len - 8:len]
        if t[0] == '-' {
            // -journal, -wal, -shm: report absent
            out^ = 0
            return SQLITE_OK
        }
    }
    out^ = 1
    return SQLITE_OK
}

vfs_full_pathname :: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, n: i32, out: cstring) -> i32 {
    src := ([^]u8)(rawptr(name))
    dst := ([^]u8)(rawptr(out))
    max := uint(n) - 1
    i: uint
    for i < max && src[i] != 0 {
        dst[i] = src[i]
        i += 1
    }
    dst[i] = 0
    return SQLITE_OK
}

vfs_randomness :: proc "contextless" (vfs: ^sqlite3_vfs, n: i32, out: cstring) -> i32 {
    dst := ([^]u8)(rawptr(out))
    for i in 0 ..< uint(n) { dst[i] = 0 }
    return n
}

vfs_sleep :: proc "contextless" (vfs: ^sqlite3_vfs, us: i32) -> i32 { return SQLITE_OK }

vfs_current_time :: proc "contextless" (vfs: ^sqlite3_vfs, out: ^c.double) -> i32 {
    out^ = 2440587.5
    return SQLITE_OK
}

vfs_get_last_error :: proc "contextless" (vfs: ^sqlite3_vfs, n: i32, out: cstring) -> i32 {
    return 0
}


mem_read :: proc "contextless" (f: ^sqlite3_file, buf: rawptr, amt: i32, off: i64) -> i32 {
    m := (^MemFile)(f)
    o := uint(off)
    n := uint(amt)
    dst := ([^]u8)(buf)
    // trace_appendf("read off=%v amt=%v size=%v cap=%v\n", off, amt, m.size, m.cap)
    if o >= m.size {
        for i in 0 ..< n { dst[i] = 0 }
        return SQLITE_IOERR_SHORT_READ
    }

    avail := m.size - o
    to_read := min(n, avail)
    for i in 0 ..< to_read { dst[i] = m.data[o + i] }

    if to_read < n {
        for i in to_read ..< n { dst[i] = 0 }
        return SQLITE_IOERR_SHORT_READ
    }
    return SQLITE_OK
}

mem_close :: proc "contextless" (f: ^sqlite3_file) -> i32 { return SQLITE_OK }


mem_write :: proc "contextless" (f: ^sqlite3_file, buf: rawptr, amt: i32, off: i64) -> i32 {
    trace_appendf("write off=%v amt=%v\n", off, amt)
    m := (^MemFile)(f)
    o := uint(off)
    n := uint(amt)
    if o + n > m.cap { return SQLITE_FULL }
    dst := ([^]u8)(m.data)
    src := ([^]u8)(buf)
    for i in 0 ..< n { dst[o + i] = src[i] }
    if o + n > m.size { m.size = o + n }
    // trace_appendf("%v\n", #procedure)
    return SQLITE_OK
}

mem_truncate :: proc "contextless" (f: ^sqlite3_file, size: i64) -> i32 {
    m := (^MemFile)(f)
    s := uint(size)
    if s > m.cap { return SQLITE_FULL }
    if s > m.size {
        dst := ([^]u8)(m.data)
        for i in m.size ..< s { dst[i] = 0 }
    }
    m.size = s
    return SQLITE_OK
}

mem_sync :: proc "contextless" (f: ^sqlite3_file, flags: i32) -> i32 { return SQLITE_OK }

mem_file_size :: proc "contextless" (f: ^sqlite3_file, out: ^i64) -> i32 {
    m := (^MemFile)(f)
    out^ = i64(m.size)
    return SQLITE_OK
}

mem_lock :: proc "contextless" (f: ^sqlite3_file, level: i32) -> i32 { return SQLITE_OK }

mem_unlock :: proc "contextless" (f: ^sqlite3_file, level: i32) -> i32 { return SQLITE_OK }

mem_check_reserved_lock :: proc "contextless" (f: ^sqlite3_file, out: ^i32) -> i32 {
    out^ = 0
    return SQLITE_OK
}

mem_file_control :: proc "contextless" (f: ^sqlite3_file, op: i32, arg: rawptr) -> i32 { return SQLITE_NOTFOUND }

mem_sector_size :: proc "contextless" (f: ^sqlite3_file) -> i32 { return 4096 }

mem_device_characteristics :: proc "contextless" (f: ^sqlite3_file) -> i32 {
    m := (^MemFile)(f)
    r := i32(0)
    if m.cap > m.size { r = SQLITE_IOCAP_ATOMIC } else { r = SQLITE_IOCAP_IMMUTABLE }
    return r
}
