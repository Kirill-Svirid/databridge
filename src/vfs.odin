package main

import "core:c"
import "core:mem"


current_db_data: []byte
current_db_size: int



sqlite3_file :: struct {
    pMethods: ^sqlite3_io_methods,
}

sqlite3_io_methods :: struct {
    iVersion:               i32,
    xClose:                 proc "contextless" (f: ^sqlite3_file) -> i32,
    xRead:                  proc "contextless" (f: ^sqlite3_file, arena_buf: rawptr, amt: i32, off: i64) -> i32,
    xWrite:                 proc "contextless" (f: ^sqlite3_file, arena_buf: rawptr, amt: i32, off: i64) -> i32,
    xTruncate:              proc "contextless" (f: ^sqlite3_file, size: i64) -> i32,
    xSync:                  proc "contextless" (f: ^sqlite3_file, flags: i32) -> i32,
    xFileSize:              proc "contextless" (f: ^sqlite3_file, out: ^i64) -> i32,
    xLock:                  proc "contextless" (f: ^sqlite3_file, level: i32) -> i32,
    xUnlock:                proc "contextless" (f: ^sqlite3_file, level: i32) -> i32,
    xCheckReservedLock:     proc "contextless" (f: ^sqlite3_file, out: ^i32) -> i32,
    xFileControl:           proc "contextless" (f: ^sqlite3_file, op: i32, arg: rawptr) -> i32,
    xSectorSize:            proc "contextless" (f: ^sqlite3_file) -> i32,
    xDeviceCharacteristics: proc "contextless" (f: ^sqlite3_file) -> i32,
    xShmMap:                proc "contextless" () -> i32,
    xShmLock:               proc "contextless" () -> i32,
    xShmBarrier:            proc "contextless" () -> i32,
    xShmUnmap:              proc "contextless" () -> i32,
    xFetch:                 proc "contextless" () -> i32,
    xUnfetch:               proc "contextless" () -> i32,
}

sqlite3_vfs :: struct {
    iVersion:          i32,
    szOsFile:          i32,
    mxPathname:        i32,
    pNext:             ^sqlite3_vfs,
    zName:             cstring,
    pAppData:          rawptr,
    xOpen:             proc "contextless" (
        vfs: ^sqlite3_vfs,
        name: cstring,
        file: ^sqlite3_file,
        flags: i32,
        outFlags: ^i32,
    ) -> i32,
    xDelete:           proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, syncDir: i32) -> i32,
    xAccess:           proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, flags: i32, out: ^i32) -> i32,
    xFullPathname:     proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, n: i32, out: cstring) -> i32,
    xDlOpen:           proc "contextless" () -> rawptr,
    xDlError:          proc "contextless" () -> i32,
    xDlSym:            proc "contextless" () -> rawptr,
    xDlClose:          proc "contextless" () -> i32,
    xRandomness:       proc "contextless" (vfs: ^sqlite3_vfs, n: i32, out: cstring) -> i32,
    xSleep:            proc "contextless" (vfs: ^sqlite3_vfs, us: i32) -> i32,
    xCurrentTime:      proc "contextless" (vfs: ^sqlite3_vfs, out: ^c.double) -> i32,
    xGetLastError:     proc "contextless" (vfs: ^sqlite3_vfs, n: i32, out: cstring) -> i32,
    xCurrentTimeInt64: proc "contextless" () -> i32,
    xSetSystemCall:    proc "contextless" () -> i32,
    xGetSystemCall:    proc "contextless" () -> i32,
    xNextSystemCall:   proc "contextless" () -> i32,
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
    data:        [^]u8,
    size:        int,
    initialized: bool,
}


MemFile :: struct {
    base: sqlite3_file,
    data: [^]byte,
    size: int,
    pos:  int,
}


// mem_vfs := sqlite3_vfs {
//     iVersion      = 1,
//     szOsFile      = i32(size_of(MemFile)),
//     mxPathname    = 256,
//     zName         = "mem",
//     xOpen         = vfs_open,
//     xDelete       = vfs_delete,
//     xAccess       = vfs_access,
//     xFullPathname = vfs_full_pathname,
//     xRandomness   = vfs_randomness,
//     xSleep        = vfs_sleep,
//     xCurrentTime  = vfs_current_time,
//     xGetLastError = vfs_get_last_error,
// }

mem_vfs:sqlite3_vfs
vfs_initialized:bool
init_vfs :: proc "contextless" () {
    if !vfs_initialized {
        mem_vfs = sqlite3_vfs{
            iVersion      = 1,
            szOsFile      = i32(size_of(MemFile)),
            mxPathname    = 256,
            zName         = "mem",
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
}


vfs_open :: proc "contextless" (
    vfs: ^sqlite3_vfs,
    name: cstring,
    file: ^sqlite3_file,
    flags: i32,
    out_flags: ^i32,
) -> i32 {
    s := (^MemState)(vfs.pAppData)
    f := (^MemFile)(file)
    f.base.pMethods = &mem_io_methods
    f.data = sqlite_mem_state.data
    f.size = sqlite_mem_state.size
    return SQLITE_OK
}

vfs_delete :: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, sync: i32) -> i32 {return SQLITE_READONLY}

vfs_access :: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, flags: i32, out: ^i32) -> i32 {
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
    for i in 0 ..< uint(n) {dst[i] = 0}
    return n
}

vfs_sleep :: proc "contextless" (vfs: ^sqlite3_vfs, us: i32) -> i32 {return SQLITE_OK}

vfs_current_time :: proc "contextless" (vfs: ^sqlite3_vfs, out: ^c.double) -> i32 {
    out^ = 2440587.5
    return SQLITE_OK
}

vfs_get_last_error :: proc "contextless" (vfs: ^sqlite3_vfs, n: i32, out: cstring) -> i32 {
    return 0
}

heap: [8 * mem.Megabyte]byte
heap_offset: uintptr = 0
heap_initialized :bool

heap_init :: proc "contextless" () {
    if !heap_initialized {
        heap_offset = 0
        heap_initialized = true
    }
}

heap_reset :: proc "contextless" () {
    heap_offset = 0
    reset_sqlite_heap()
}

// @(export)
// malloc :: proc "contextless" (size: u32) -> rawptr {
//     heap_init()
//     aligned := (uintptr(size) + 7) &~ 7
//     if heap_offset + aligned > uintptr(len(heap)) {return nil}
//     p := rawptr(&heap[heap_offset])
//     heap_offset += aligned
//     return p
// }

@(export)
malloc :: proc "contextless" (size: u32) -> rawptr {
    heap_init()
    aligned := (uintptr(size) + 7) &~ 7
    if aligned > uintptr(len(heap)) - heap_offset {
        trace_str("malloc nil")
        return nil
    }
    p := rawptr(&heap[heap_offset])
    heap_offset += aligned
    return p
}

@(export)
free :: proc "contextless" (ptr: rawptr) {}     // bump allocator: no-op, reset via reset_sqlite_heap

@(export)
realloc :: proc "contextless" (ptr: rawptr, size: u32) -> rawptr {
    if ptr == nil {return malloc(size)}
    new_ptr := malloc(size)
    if new_ptr != nil && ptr != nil {
        src := ([^]u8)(ptr)
        dst := ([^]u8)(new_ptr)
        for i in 0 ..< size {
            dst[i] = src[i]
        }
    }
    return new_ptr
}

@(export)
reset_sqlite_heap :: proc "contextless" () {heap_offset = 0}

mem_read :: proc "contextless" (f: ^sqlite3_file, buf: rawptr, amt: i32, off: i64) -> i32 {
    m := (^MemFile)(f)
    o := int(off)
    n := int(amt)
    dst := ([^]u8)(buf)

    if o >= m.size {
        for i in 0 ..< n {dst[i] = 0}
        return SQLITE_IOERR_SHORT_READ
    }

    avail := m.size - o
    to_read := min(n, avail)
    for i in 0 ..< to_read {dst[i] = m.data[o + i]}

    if to_read < n {
        for i in to_read ..< n {dst[i] = 0}
        return SQLITE_IOERR_SHORT_READ
    }
    return SQLITE_OK
}

mem_close :: proc "contextless" (f: ^sqlite3_file) -> i32 {return SQLITE_OK}


mem_write :: proc "contextless" (f: ^sqlite3_file, buf: rawptr, amt: i32, off: i64) -> i32 {
    return SQLITE_READONLY
}

mem_truncate :: proc "contextless" (f: ^sqlite3_file, size: i64) -> i32 {return SQLITE_READONLY}

mem_sync :: proc "contextless" (f: ^sqlite3_file, flags: i32) -> i32 {return SQLITE_OK}

mem_file_size :: proc "contextless" (f: ^sqlite3_file, out: ^i64) -> i32 {
    m := (^MemFile)(f)
    out^ = i64(m.size)
    return SQLITE_OK
}

mem_lock :: proc "contextless" (f: ^sqlite3_file, level: i32) -> i32 {return SQLITE_OK}

mem_unlock :: proc "contextless" (f: ^sqlite3_file, level: i32) -> i32 {return SQLITE_OK}

mem_check_reserved_lock :: proc "contextless" (f: ^sqlite3_file, out: ^i32) -> i32 {
    out^ = 0
    return SQLITE_OK
}

mem_file_control :: proc "contextless" (f: ^sqlite3_file, op: i32, arg: rawptr) -> i32 {return SQLITE_NOTFOUND}

mem_sector_size :: proc "contextless" (f: ^sqlite3_file) -> i32 {return 4096}

mem_device_characteristics :: proc "contextless" (f: ^sqlite3_file) -> i32 {return SQLITE_IOCAP_IMMUTABLE}
