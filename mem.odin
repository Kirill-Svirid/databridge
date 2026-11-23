package main

import "base:runtime"
import "core:mem"
// import _ "vendor:libc-shim"
import "core:c"
import internals "src"

// ---- libc supplements ----


BLOCK_HEADER :: 8

free_list: rawptr = nil

static_heap: [32 * 1024 * 1024]u8
heap_offset: uintptr = 0
heap_base: uintptr = 0
heap_ptr: uintptr = 0
heap_end: uintptr = 0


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