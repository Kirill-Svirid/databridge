package internals

// ---- libc supplements ----

@(export)
strchr :: proc "contextless" (s: cstring, c: int) -> rawptr {
	if s == nil {return nil}
	ch := u8(c)
	p := uintptr(rawptr(s))
	for {
		if (^u8)(p)^ == ch {return rawptr(p)}
		if (^u8)(p)^ == 0 {return nil}
		p += 1
	}
}


@(export)
strncmp :: proc "contextless" (a, b: cstring, n: u32) -> i32 {
	if a == nil || b == nil {return 1}
	pa := uintptr(rawptr(a))
	pb := uintptr(rawptr(b))
	for i in 0 ..< n {
		ca := (^u8)(pa + uintptr(i))^
		cb := (^u8)(pb + uintptr(i))^
		if ca != cb {return i32(ca) - i32(cb)}
		if ca == 0 {return 0}
	}
	return 0
}

@(export)
strcspn :: proc "contextless" (s, reject: cstring) -> u32 {
	if s == nil {return 0}
	if reject == nil {return strlen(s)}
	ps := uintptr(rawptr(s))
	for i: u32 = 0;; i += 1 {
		c := (^u8)(ps + uintptr(i))^
		if c == 0 {return i}
		pr := uintptr(rawptr(reject))
		for {
			r := (^u8)(pr)^
			if r == 0 {break}
			if r == c {return i}
			pr += 1
		}
	}
}

@(export)
strspn :: proc "contextless" (s, accept: cstring) -> u32 {
	if s == nil {return 0}
	ps := uintptr(rawptr(s))
	for i: u32 = 0;; i += 1 {
		c := (^u8)(ps + uintptr(i))^
		if c == 0 {return i}
		found := false
		if accept != nil {
			pa := uintptr(rawptr(accept))
			for {
				a := (^u8)(pa)^
				if a == 0 {break}
				if a == c {found = true; break}
				pa += 1
			}
		}
		if !found {return i}
	}
}

@(export)
memchr :: proc "contextless" (s: rawptr, c: i32, n: u32) -> rawptr {
	if s == nil {return nil}
	p := uintptr(s)
	ch := u8(c)
	for i: u32 = 0; i < n; i += 1 {
		if (^u8)(p + uintptr(i))^ == ch {
			return rawptr(p + uintptr(i))
		}
	}
	return nil
}

@(export)
strlen :: proc "contextless" (s: cstring) -> u32 {
	if s == nil {return 0}
	p := uintptr(rawptr(s))
	n: u32 = 0
	for (^u8)(p)^ != 0 {
		n += 1
		p += 1
	}
	return n
}

@(export)
strcmp :: proc "contextless" (a, b: cstring) -> i32 {
	if a == nil || b == nil {return 1}
	pa := uintptr(rawptr(a))
	pb := uintptr(rawptr(b))
	for {
		ca := (^u8)(pa)^
		cb := (^u8)(pb)^
		if ca != cb {return i32(ca) - i32(cb)}
		if ca == 0 {return 0}
		pa += 1
		pb += 1
	}
}

@(export)
memcmp :: proc "contextless" (a, b: rawptr, n: u32) -> i32 {
	pa := uintptr(a)
	pb := uintptr(b)
	for i: u32 = 0; i < n; i += 1 {
		ca := (^u8)(pa + uintptr(i))^
		cb := (^u8)(pb + uintptr(i))^
		if ca != cb {return i32(ca) - i32(cb)}
	}
	return 0
}

// same pattern for strncmp, strchr, strrchr, strcspn, strspn, memchr


// ---- strrchr ----
@(export)
strrchr :: proc "contextless" (s: cstring, c: i32) -> rawptr {
	if s == nil {return nil}
	ch := u8(c)
	p := uintptr(rawptr(s))
	last: rawptr = nil
	for {
		cur := (^u8)(p)^
		if cur == ch {last = rawptr(p)}
		if cur == 0 {break}
		p += 1
	}
	return last
}
