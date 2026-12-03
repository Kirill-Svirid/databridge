#import "src.typ": *
#set page(fill: color.hsl(221.25deg, 28.57%, 10.98%))
#set text(fill: color.hsl(221.46deg, 84.83%, 71.57%))

#let db = plugin("../bin/sqlite_plugin.wasm")
#let db_bytes = read("sample.sqlite", encoding: none)

// Implementation of state transition on load db
#let db_stat = plugin.transition(db.load_db_transition, db_bytes)

#let qry_arr = (
  "SELECT t.* FROM Track AS t 
  order by milliseconds desc",

  "SELECT t.* FROM Track AS t limit 50",

  "SELECT name FROM sqlite_schema 
  WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",

  "SELECT * FROM genre;",

  "SELECT type, name, tbl_name, sql FROM sqlite_schema;",
)

#let qry = qry_arr.at(0)

#let max = 10.to-bytes(size: 4, endian: "little")

#let bytes_output_load = db_stat.db_static_query(bytes(qry), max)



#let result = parse_query_output(bytes_output_load)

#result

// #result.data.Name.join(parbreak())