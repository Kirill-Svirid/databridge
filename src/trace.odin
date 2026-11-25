package main

import "core:c"


trace_buf: [1024*8]u8
trace_len: u32 = 0

trace_reset :: proc "contextless" () {
    trace_len = 0
}

trace_bytes :: proc "contextless" (p: [^]u8, n: u32) {
	pb := ([^]u8)(&trace_buf[0])
	for j in 0 ..< n {
		if trace_len >= len(trace_buf) { return }
		pb[trace_len] = p[j]
		trace_len += 1
	}
}

trace_str :: proc "contextless" (s: string) {
    p := ([^]u8)(&trace_buf[0])
    i: u32
    for i in 0 ..< u32(len(s)) {
        if trace_len >= len(trace_buf) {return}
        p[trace_len] = s[i]
        trace_len += 1
    }
}

trace_int :: proc "contextless" (v: i64) {
    v := v
    p := ([^]u8)(&trace_buf[0])
    if v < 0 {
        if trace_len < len(trace_buf) {p[trace_len] = '-'; trace_len += 1}
        v = -v
    }
    rev: [20]u8
    i: u32 = 0
    if v == 0 {
        if trace_len < len(trace_buf) {p[trace_len] = '0'; trace_len += 1}
        return
    }
    for v > 0 {
        rev[i] = u8('0' + (v % 10))
        v /= 10
        i += 1
    }
    for i > 0 {
        i -= 1
        if trace_len >= len(trace_buf) {return}
        p[trace_len] = rev[i]
        trace_len += 1
    }
}

trace_step :: proc "contextless" (step: string, rc: c.int) {
    trace_str(step)
    trace_str(" rc = ")
    trace_int(i64(rc))
    trace_str("; ")
}

trace_flush :: proc "contextless" () {
    if trace_len == 0 {
        send_str("ok")
        return
    }
    wasm_minimal_protocol_send_result_to_host(rawptr(&trace_buf[0]), i32(trace_len))
}
