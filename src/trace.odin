package main

import "base:runtime"
import "core:fmt"
import "core:mem"
import "core:strings"


trace_builder: strings.Builder
trace_arena: mem.Arena
trace_buf: [8 * mem.Megabyte]u8


trace_appendf :: proc "contextless" (format: string, args: ..any, loc := #caller_location) {
    context = runtime.default_context()
    if trace_arena.data == nil {
        mem.arena_init(&trace_arena, trace_buf[:])
    }
    context.allocator = mem.arena_allocator(&trace_arena)
    if trace_builder.buf == nil {
        strings.builder_init(&trace_builder, context.allocator)
    }
    fmt.sbprintf(&trace_builder, "%v ", loc)
    fmt.sbprintf(&trace_builder, format, ..args, newline = false)
    wasm_minimal_protocol_send_result_to_host(raw_data(trace_builder.buf), i32(strings.builder_len(trace_builder)))
}

trace_reset :: proc "contextless" () {
    assert_contextless(trace_arena.data != nil)
    assert_contextless(trace_builder.buf != nil)
    context = runtime.default_context()
    context.allocator = mem.arena_allocator(&trace_arena)
    strings.builder_reset(&trace_builder)
}
