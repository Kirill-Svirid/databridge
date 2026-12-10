package main

import "core:mem"
import "core:c"


trace_buf: [8*mem.Megabyte]u8
trace_len: int = 0

trace_reset :: proc "contextless" () {
    trace_len = 0
}

trace_overflow_marker :: proc "contextless" () {
    pb := ([^]u8)(&trace_buf[0])
    marker := "...[overflow]"
    // back off so the marker fits
    need := len(marker)
    if trace_len + need > len(trace_buf) {
        trace_len = len(trace_buf) - need
        if trace_len < 0 {trace_len = 0}
    }
    for i in 0 ..< len(marker) {
        pb[trace_len] = marker[i]
        trace_len += 1
    }
}

trace_bytes :: proc "contextless" (p: [^]u8, n: u32) -> bool {
    n_int := int(n)
    if trace_len + n_int > len(trace_buf) {
        return false
    }
    pb := ([^]u8)(&trace_buf[0])
    for j in 0 ..< n_int {
        pb[trace_len] = p[j]
        trace_len += 1
    }
    return true
}

trace_str :: proc "contextless" (s: string) -> bool {
    if trace_len + len(s) > len(trace_buf) {
        trace_overflow_marker()
        return false
    }
    pb := ([^]u8)(&trace_buf[0])
    for i in 0 ..< len(s) {
        pb[trace_len] = s[i]
        trace_len += 1
    }
    return true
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

trace_display :: proc "contextless" () {
    if trace_len == 0 {
        wasm_protocol_send_str("ok")
        return
    }
    wasm_minimal_protocol_send_result_to_host(rawptr(&trace_buf[0]), i32(trace_len))
}
