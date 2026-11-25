package main

import "core:c"
import "core:mem"


sqlite3_int64 :: c.longlong


BLOCK_HEADER :: 8

free_list: rawptr = nil


static_heap: [32 * mem.Megabyte]u8
heap_offset: uintptr = 0
heap_base: uintptr = 0
heap_ptr: uintptr = 0
heap_end: uintptr = 0

sqlite3_file :: struct {
    pMethods: ^sqlite3_io_methods,
}


sqlite3_io_methods :: struct {
    iVersion:               c.int,
    xClose:                 proc "contextless" (f: ^sqlite3_file) -> c.int,
    xRead:                  proc "contextless" (
        f: ^sqlite3_file,
        buf: rawptr,
        amt: c.int,
        off: sqlite3_int64,
    ) -> c.int,
    xWrite:                 proc "contextless" (
        f: ^sqlite3_file,
        buf: rawptr,
        amt: c.int,
        off: sqlite3_int64,
    ) -> c.int,
    xTruncate:              proc "contextless" (f: ^sqlite3_file, size: sqlite3_int64) -> c.int,
    xSync:                  proc "contextless" (f: ^sqlite3_file, flags: c.int) -> c.int,
    xFileSize:              proc "contextless" (f: ^sqlite3_file, out: ^sqlite3_int64) -> c.int,
    xLock:                  proc "contextless" (f: ^sqlite3_file, level: c.int) -> c.int,
    xUnlock:                proc "contextless" (f: ^sqlite3_file, level: c.int) -> c.int,
    xCheckReservedLock:     proc "contextless" (f: ^sqlite3_file, out: ^c.int) -> c.int,
    xFileControl:           proc "contextless" (f: ^sqlite3_file, op: c.int, arg: rawptr) -> c.int,
    xSectorSize:            proc "contextless" (f: ^sqlite3_file) -> c.int,
    xDeviceCharacteristics: proc "contextless" (f: ^sqlite3_file) -> c.int,
    xShmMap:                proc "contextless" () -> c.int,
    xShmLock:               proc "contextless" () -> c.int,
    xShmBarrier:            proc "contextless" () -> c.int,
    xShmUnmap:              proc "contextless" () -> c.int,
    xFetch:                 proc "contextless" () -> c.int,
    xUnfetch:               proc "contextless" () -> c.int,
}

sqlite3_vfs :: struct {
    iVersion:          c.int,
    szOsFile:          c.int,
    mxPathname:        c.int,
    pNext:             ^sqlite3_vfs,
    zName:             cstring,
    pAppData:          rawptr,
    xOpen:             proc "contextless" (
        vfs: ^sqlite3_vfs,
        name: cstring,
        file: ^sqlite3_file,
        flags: c.int,
        outFlags: ^c.int,
    ) -> c.int,
    xDelete:           proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, syncDir: c.int) -> c.int,
    xAccess:           proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, flags: c.int, out: ^c.int) -> c.int,
    xFullPathname:     proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, n: c.int, out: cstring) -> c.int,
    xDlOpen:           proc "contextless" () -> rawptr,
    xDlError:          proc "contextless" () -> c.int,
    xDlSym:            proc "contextless" () -> rawptr,
    xDlClose:          proc "contextless" () -> c.int,
    xRandomness:       proc "contextless" (vfs: ^sqlite3_vfs, n: c.int, out: cstring) -> c.int,
    xSleep:            proc "contextless" (vfs: ^sqlite3_vfs, us: c.int) -> c.int,
    xCurrentTime:      proc "contextless" (vfs: ^sqlite3_vfs, out: ^c.double) -> c.int,
    xGetLastError:     proc "contextless" (vfs: ^sqlite3_vfs, n: c.int, out: cstring) -> c.int,
    xCurrentTimeInt64: proc "contextless" () -> c.int,
    xSetSystemCall:    proc "contextless" () -> c.int,
    xGetSystemCall:    proc "contextless" () -> c.int,
    xNextSystemCall:   proc "contextless" () -> c.int,
}


MemFile :: struct {
    base: sqlite3_file,
    data: [^]u8,
    size: uint,
}


@(private = "file")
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
    size:        uint,
    initialized: bool,
}
mem_state: MemState

mem_vfs: sqlite3_vfs

init_vfs :: proc "contextless" () {
    mem_vfs = sqlite3_vfs {
        iVersion      = 1,
        szOsFile      = c.int(size_of(MemFile)),
        mxPathname    = 256,
        zName         = "mem",
        pAppData      = &mem_state,
        xOpen         = vfs_open,
        xDelete       = vfs_delete,
        xAccess       = vfs_access,
        xFullPathname = vfs_full_pathname,
        xRandomness   = vfs_randomness,
        xSleep        = vfs_sleep,
        xCurrentTime  = vfs_current_time,
        xGetLastError = vfs_get_last_error,
    }
    trace_str("vfs init proc\n")
}


vfs_open :: proc "contextless" (
    vfs: ^sqlite3_vfs,
    name: cstring,
    file: ^sqlite3_file,
    flags: c.int,
    out_flags: ^c.int,
) -> c.int {
    m := (^MemFile)(file)
    s := (^MemState)(vfs.pAppData)
    m.base.pMethods = &mem_io_methods
    m.data = s.data
    m.size = s.size
    trace_str("vfs_open: size=")
    trace_int(i64(s.size))
    trace_str(" bytes\n")
    return SQLITE_OK

}


vfs_delete :: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, sync: c.int) -> c.int {
    return SQLITE_READONLY
}

vfs_access :: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, flags: c.int, out: ^c.int) -> c.int {
    out^ = 1
    return SQLITE_OK
}

vfs_full_pathname :: proc "contextless" (vfs: ^sqlite3_vfs, name: cstring, n: c.int, out: cstring) -> c.int {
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

vfs_randomness :: proc "contextless" (vfs: ^sqlite3_vfs, n: c.int, out: cstring) -> c.int {
    dst := ([^]u8)(rawptr(out))
    for i in 0 ..< uint(n) {dst[i] = 0}
    return n
}

vfs_sleep :: proc "contextless" (vfs: ^sqlite3_vfs, us: c.int) -> c.int {
    return SQLITE_OK
}

vfs_current_time :: proc "contextless" (vfs: ^sqlite3_vfs, out: ^c.double) -> c.int {
    out^ = 2440587.5
    return SQLITE_OK
}

vfs_get_last_error :: proc "contextless" (vfs: ^sqlite3_vfs, n: c.int, out: cstring) -> c.int {
    return 0
}


heap_init :: proc "contextless" () {
    if heap_base == 0 {
        heap_base = uintptr(rawptr(&static_heap[0]))
        heap_ptr = heap_base
        heap_end = heap_base + uintptr(len(static_heap))
    }
}

@(export)
malloc :: proc "contextless" (size: u32) -> rawptr {
    heap_init()
    aligned := (uintptr(size) + 7) &~ 7
    next := heap_ptr + aligned
    if next > heap_end {
        return nil
    }
    p := rawptr(heap_ptr)
    heap_ptr = next
    return p
}

@(export)
free :: proc "contextless" (ptr: rawptr) {
    // bump allocator: no-op
}

@(export)
realloc :: proc "contextless" (ptr: rawptr, size: u32) -> rawptr {
    if ptr == nil {return malloc(size)}
    if size == 0 {return nil}

    new_ptr := malloc(size)
    if new_ptr == nil {return nil}

    src := ([^]u8)(ptr)
    dst := ([^]u8)(new_ptr)
    for i: u32 = 0; i < size; i += 1 {
        dst[i] = src[i]
    }
    return new_ptr
}


mem_close :: proc "contextless" (f: ^sqlite3_file) -> c.int {
    return SQLITE_OK
}

mem_read :: proc "contextless" (f: ^sqlite3_file, buf: rawptr, amt: c.int, off: sqlite3_int64) -> c.int {
    m := (^MemFile)(f)
    o := uint(off)
    n := uint(amt)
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

mem_write :: proc "contextless" (f: ^sqlite3_file, buf: rawptr, amt: c.int, off: sqlite3_int64) -> c.int {
    return SQLITE_READONLY
}

mem_truncate :: proc "contextless" (f: ^sqlite3_file, size: sqlite3_int64) -> c.int {
    return SQLITE_READONLY
}

mem_sync :: proc "contextless" (f: ^sqlite3_file, flags: c.int) -> c.int {
    return SQLITE_OK
}

mem_file_size :: proc "contextless" (f: ^sqlite3_file, out: ^sqlite3_int64) -> c.int {
    m := (^MemFile)(f)
    out^ = sqlite3_int64(m.size)
    return SQLITE_OK
}

mem_lock :: proc "contextless" (f: ^sqlite3_file, level: c.int) -> c.int {
    return SQLITE_OK
}

mem_unlock :: proc "contextless" (f: ^sqlite3_file, level: c.int) -> c.int {
    return SQLITE_OK
}

mem_check_reserved_lock :: proc "contextless" (f: ^sqlite3_file, out: ^c.int) -> c.int {
    out^ = 0
    return SQLITE_OK
}

mem_file_control :: proc "contextless" (f: ^sqlite3_file, op: c.int, arg: rawptr) -> c.int {
    return SQLITE_NOTFOUND
}

mem_sector_size :: proc "contextless" (f: ^sqlite3_file) -> c.int {
    return 4096
}

mem_device_characteristics :: proc "contextless" (f: ^sqlite3_file) -> c.int {
    return SQLITE_IOCAP_IMMUTABLE
}
