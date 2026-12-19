package main

import "base:runtime"
import "core:bytes"
import "core:c"
import "core:mem"


buddy_ready: bool
buddy: mem.Buddy_Allocator
@(align = 16)
buddy_buffer: [1 * mem.Megabyte]byte


@(export)
_internal_buddy_test :: proc "contextless" () -> i32 {
    context = runtime.default_context()
    mem.buddy_allocator_init(&buddy, buddy_buffer[:], mem.DEFAULT_ALIGNMENT)


    a, ea := mem.buddy_allocator_alloc(&buddy, 100)
    if ea != .None { return 1 }

    b, eb := mem.buddy_allocator_alloc(&buddy, 200)
    if eb != .None { return 2 }

    _ = mem.buddy_allocator_free(&buddy, a)

    c, ec := mem.buddy_allocator_alloc(&buddy, 100)
    if ec != .None { return 3 }

    if c != a { return 4 }
    if true {
        trace_appendf("Step %v", #location())
        return 1
    }
    return 0
}
