

#let parse_header(byte_data) = {
  let hdr = (:)
  hdr.kind = int.from-bytes(byte_data.slice(0, count: 4))
  hdr.column_count = int.from-bytes(byte_data.slice(4, count: 4))
  hdr.row_count = int.from-bytes(byte_data.slice(8, count: 4))
  hdr.columns_section_offset = int.from-bytes(byte_data.slice(12, count: 4))
  hdr.value_section_offset = int.from-bytes(byte_data.slice(16, count: 4))
  hdr.data_section_offset = int.from-bytes(byte_data.slice(20, count: 4))
  // hdr.trace = str(byte_data.slice(24, count: 256))
  return hdr
}


#let parse_query_output(byte_data) = {
  let hdr = parse_header(byte_data)
  let columns = ()
  let column_offset = hdr.columns_section_offset
  for i in range(hdr.column_count) {
    let name_b = byte_data.slice(column_offset + i * 8, count: 8)
    let name_idx = int.from-bytes(name_b.slice(0, 4))
    let name_len = int.from-bytes(name_b.slice(4, 8))

    let name_s = str(byte_data.slice(name_idx, count: name_len))
    columns.push(name_s)
  }

  let value_col = ()
  let row_count = hdr.row_count
  let column_count = hdr.column_count
  let value_offset = hdr.value_section_offset
  let data_offset = hdr.data_section_offset
  let data = columns.map(col => (col, none)).to-dict()

  let value
  // let value_offset
  let column = (none,) * row_count

  let value_index
  let value_data_index
  for (j, col) in columns.enumerate() {
    for i in range(hdr.row_count) {
      value_index = value_offset + i * 16 * column_count + 16 * j
      let value_bytes = byte_data.slice(
        value_index,
        count: 16,
      )
      let value_b = value_bytes.slice(0, count: 8)
      let tag = int.from-bytes(value_bytes.slice(8, count: 1))
      if tag == 1 {
        value = int.from-bytes(value_b.slice(0, count: 8))
      } else if tag == 2 {
        value = float.from-bytes(value_b.slice(0, count: 8))
      } else if tag == 3 {
        let str_idx = int.from-bytes(value_b.slice(0, 4))
        let str_len = int.from-bytes(value_b.slice(4, 8))
        value = str(byte_data.slice(str_idx, count: str_len))
        // value = (value_index)
      } else if tag == 4 {
        let blob_idx = int.from-bytes(value_b.slice(0, 4))
        let blob_len = int.from-bytes(value_b.slice(4, 8))
        value = str(byte_data.slice(blob_idx, count: blob_len))
      } else {
        value = none
      }
      column.at(i) = value
    }
    data.at(col) = column
  }
  // return data

  return (
    row_count: hdr.row_count,
    column_count: hdr.column_count,
    // columns: columns,
    data: data,
  )
}


#let bytes_array_of_int(byte_data, base: 8) = {
  let size = int((byte_data.len()) / base)
  let chunk
  let result = ()
  for i in range(size) {
    chunk = byte_data.slice(i * base, count: base)
    result.push(int.from-bytes(chunk, endian: "little"))
  }
  return result
}
