// TODO: Implement byte-view in hex?

#let wasm_plugin = plugin("../bin/sqlite_plugin.wasm")

// HEADER layout (all u32 little-endian, 24 bytes total):
//   0   kind
//   4   column_count
//   8   row_count
//   12  offset of SQLITE_SECTION_BLOB[] (column names)
//   16  offset of tag/value section
//   20  offset of text/blob tail
#let _parse_header(byte_data) = {
  let hdr = (:)
  hdr.kind = int.from-bytes(byte_data.slice(0, count: 4))
  hdr.column_count = int.from-bytes(byte_data.slice(4, count: 4))
  hdr.row_count = int.from-bytes(byte_data.slice(8, count: 4))
  hdr.columns_section_offset = int.from-bytes(byte_data.slice(12, count: 4))
  hdr.tag_section_offset = int.from-bytes(byte_data.slice(16, count: 4))
  hdr.value_section_offset = int.from-bytes(byte_data.slice(20, count: 4))
  hdr.blob_section_offset = int.from-bytes(byte_data.slice(24, count: 4))
  hdr.blob_length = int.from-bytes(byte_data.slice(28, count: 4))
  let metadata = byte_data.slice(32, count: 8)
  hdr.metedata = json(byte_data.slice(
    int.from-bytes(metadata.slice(0, count: 4)),
    count: int.from-bytes(metadata.slice(4, count: 4)),
  ))
  return hdr
}

#let parse_query_output(byte_data) = {
  let hdr = _parse_header(byte_data)
  let C = hdr.column_count
  let R = hdr.row_count
  // ---- column names ----
  // SQLITE_SECTION_BLOB: { offset: u32, len: u32 }
  let columns = range(C).map(i => {
    let base = hdr.columns_section_offset + i * 8
    let off = int.from-bytes(byte_data.slice(base, count: 4))
    let len = int.from-bytes(byte_data.slice(base + 4, count: 4))
    str(byte_data.slice(off, count: len))
  })

  let data = columns.map(name => (name, (none,) * R)).to-dict()

  let tags_base = hdr.tag_section_offset
  let values_base_aligned = hdr.value_section_offset

  for j in range(C) {
    for i in range(R) {
      let idx = i * C + j
      let tag = int.from-bytes(byte_data.slice(tags_base + idx * 4, count: 4))
      let raw = byte_data.slice(values_base_aligned + idx * 8, count: 8)

      let value = if tag == 1 {
        // INTEGER
        int.from-bytes(raw)
      } else if tag == 2 {
        // FLOAT
        float.from-bytes(raw)
      } else if tag == 3 {
        // TEXT
        let offset = int.from-bytes(raw.slice(0, count: 4))
        let len = int.from-bytes(raw.slice(4, count: 4))
        str(byte_data.slice(offset, count: len))
      } else if tag == 4 {
        // BLOB
        let offset = int.from-bytes(raw.slice(0, count: 4))
        let len = int.from-bytes(raw.slice(4, count: 4))
        byte_data.slice(offset, count: len)
      } else {
        // NULL
        none
      }
      data.at(columns.at(j)).at(i) = value
    }
  }
  return (row_count: R, column_count: C, data: data)
}


#let bytes_array_of_int(byte_data, base: 4) = {
  let size = int((byte_data.len()) / base)
  let chunk
  let result = ()
  for i in range(size) {
    chunk = byte_data.slice(i * base, count: base)
    result.push(int.from-bytes(chunk, endian: "little"))
  }
  return result
}


#let static_query(plugin_state, query, max_rows: 1024) = {
  let result = plugin_state._internal_static_query_select(
    bytes(query),
    max_rows.to-bytes(size: 4, endian: "little"),
  )
  return parse_query_output(result)
}


#let dynamic_query(db_bytes, query, max_rows: 1024) = {
  assert(type(query) == str)
  let result = wasm_plugin._internal_dynamic_query_select(
    db_bytes,
    bytes(query),
    max_rows.to-bytes(size: 4, endian: "little"),
  )
  return parse_query_output(result)
}



#let static_query_exec(plugin_state, query_or_bytes) = {
  if type(query_or_bytes) == str { query_or_bytes = bytes(query_or_bytes) }
  return plugin.transition(plugin_state._internal_static_query_exec, query_or_bytes)
}


#let static_load_csv(plugin_state, csv_bytes) = {
  return plugin.transition(plugin_state._internal_load_csv, csv_bytes)
}

#let finalize(plugin_state) = {
  return plugin.transition(plugin_state._internal_finalize)
}

#let QRY_SCHEMA_NAMES = "SELECT name FROM sqlite_schema WHERE type = 'table' AND name NOT LIKE 'sqlite_%';"

