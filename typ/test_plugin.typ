#import "src.typ": *
#let _plugin = plugin("../bin/sqlite_plugin.wasm")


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




#let qry = "
select * from track limit 100;
"

#let names = _plugin.db_test_query(bytes("select * from track limit 100;"))
#str(names)

// #let table_names_columns = _plugin.db_test_query(bytes(qry))
// #str(table_names_columns)


// HEADER :: struct {
//     kind: HEADER_KIND,
//     column_count, row_count: int,
//     columns_section_idx: int,
//     value_section_idx: int,
//     data_section_idx: int,
// }



```
HEADER :: struct {
    kind: HEADER_KIND,
    column_count, row_count: int,
    columns_section_idx: int,
    value_section_idx: int,
    data_section_idx: int,
}

```

#let bytes_output = _plugin.get_column_names(bytes(qry))


// #bytes_array_of_int(bytes_output, base: 4).enumerate().map(((i, b)) => (i * 4, b))

#parse_header(bytes_output)

#let names = parse_query_output(bytes_output)

#names

// #int.from-bytes(result.slice(32,count:8))

// #bytes_array_of_int(result)

