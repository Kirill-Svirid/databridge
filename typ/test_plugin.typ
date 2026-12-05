#import "src.typ": *
#set page(fill: color.hsl(221.25deg, 28.57%, 10.98%))
#set text(fill: color.hsl(221.46deg, 84.83%, 71.57%))

#let db = plugin("../bin/sqlite_plugin.wasm")
#let db_bytes = read("sample.sqlite", encoding: none)

// Implementation of state transition on load db
#let db_stat = plugin.transition(db.load_db_transition, db_bytes)

#let qry_arr = (
  "SELECT t.* FROM Track AS t 
ORDER BY milliseconds desc",

  "SELECT t.* FROM Track AS t limit 50",

  "SELECT name FROM sqlite_schema 
WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",

  "SELECT * FROM genre;",

  "SELECT type, name, tbl_name, sql FROM sqlite_schema;",

  "SELECT 'abcd','dfgh' AS s FROM (
WITH RECURSIVE t(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM t WHERE n < 100)
SELECT n FROM t);",
)

#let qry = qry_arr.at(5)

#let max = 6.to-bytes(size: 4, endian: "little")

#let bytes_output_load = db_stat.db_static_query(bytes(qry), max)

#let hdr = parse_header(bytes_output_load)

#hdr

#let result = parse_query_output(bytes_output_load)

#result

#let dat = bytes_array_of_int(bytes_output_load.slice(hdr.tag_value_section_offset, hdr.blob_section_offset), base: 4)

// #dat
// #result.data.Name.join(parbreak())
