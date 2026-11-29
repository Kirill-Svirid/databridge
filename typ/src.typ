
#let parse_header(byte_data) = {
  let hdr = (:)
  hdr.kind = int.from-bytes(byte_data.slice(0, count: 4))
  hdr.column_count = int.from-bytes(byte_data.slice(4, count: 4))
  hdr.row_count = int.from-bytes(byte_data.slice(8, count: 4))
  hdr.columns_section_idx = int.from-bytes(byte_data.slice(12, count: 4))
  hdr.value_section_idx = int.from-bytes(byte_data.slice(16, count: 4))
  hdr.data_section_idx = int.from-bytes(byte_data.slice(20, count: 4))
  return hdr
}


#let parse_query_output(byte_data) = {
  let hdr = parse_header(byte_data)
  let names = ()
  let fname = byte_data.slice(hdr.columns_section_idx, count: 8)
  let bs = array(fname)
  let (fname_idx, fname_len) = (int.from-bytes(fname.slice(0, 4)), int.from-bytes(fname.slice(4, 8)))

  for i in range(hdr.column_count) {
    let name_b = byte_data.slice(hdr.columns_section_idx + i * 8, count: 8)
    let name_idx = int.from-bytes(name_b.slice(0, 4))
    let name_len = int.from-bytes(name_b.slice(4, 8))

    let name_s = str(byte_data.slice(name_idx, count: name_len))
    names.push(name_s)
  }
  return names
}
