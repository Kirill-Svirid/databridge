package main

import "core:c"


err_buf: [1024*8]u8
err_len: u32 = 0

trace_reset :: proc "contextless" () {
    err_len = 0
}

trace_bytes :: proc "contextless" (p: [^]u8, n: u32) {
	pb := ([^]u8)(&err_buf[0])
	for j in 0 ..< n {
		if err_len >= len(err_buf) { return }
		pb[err_len] = p[j]
		err_len += 1
	}
}

trace_str :: proc "contextless" (s: string) {
    p := ([^]u8)(&err_buf[0])
    i: u32
    for i in 0 ..< u32(len(s)) {
        if err_len >= len(err_buf) {return}
        p[err_len] = s[i]
        err_len += 1
    }
}

trace_int :: proc "contextless" (v: i64) {
    v := v
    p := ([^]u8)(&err_buf[0])
    if v < 0 {
        if err_len < len(err_buf) {p[err_len] = '-'; err_len += 1}
        v = -v
    }
    rev: [20]u8
    i: u32 = 0
    if v == 0 {
        if err_len < len(err_buf) {p[err_len] = '0'; err_len += 1}
        return
    }
    for v > 0 {
        rev[i] = u8('0' + (v % 10))
        v /= 10
        i += 1
    }
    for i > 0 {
        i -= 1
        if err_len >= len(err_buf) {return}
        p[err_len] = rev[i]
        err_len += 1
    }
}

trace_step :: proc "contextless" (step: string, rc: c.int) {
    trace_str(step)
    trace_str(" rc = ")
    trace_int(i64(rc))
    trace_str("; ")
}

trace_flush :: proc "contextless" () {
    if err_len == 0 {
        send_str("ok")
        return
    }
    wasm_minimal_protocol_send_result_to_host(rawptr(&err_buf[0]), i32(err_len))
}
