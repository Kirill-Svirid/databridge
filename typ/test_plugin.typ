#import "src.typ": *
// #set page(fill: color.hsl(221.25deg, 28.57%, 10.98%))
#set text(fill: color.hsl(221.46deg, 84.83%, 71.57%),font: "Consolas")

#let db = plugin("../bin/sqlite_plugin.wasm")
#let db_bytes = read("sample.db3", encoding: none)

// Implementation of state transition on load db
#let db_stat = plugin.transition(db.load_db_transition, db_bytes)
#let db_stat = plugin.transition(db_stat.finalize)

#let qry_arr = (
  "SELECT t.* FROM Track AS t ORDER BY milliseconds desc",

  "SELECT t.* FROM Track AS t limit 50",

  "SELECT name FROM sqlite_schema 
WHERE type = 'table' AND name NOT LIKE 'sqlite_%';",

  "SELECT * FROM genre;",

  "SELECT type, name, tbl_name, sql FROM sqlite_schema;",

  "SELECT 'abcd' as a1,'dfgh' AS a2,'ijkl' AS a3 FROM (
WITH RECURSIVE t(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM t WHERE n < 1000)
SELECT n FROM t);",

  "SELECT * FROM album limit 3",
)

#let qry = qry_arr.at(0)

#let max = 3.to-bytes(size: 4, endian: "little")


#table(columns:1fr, ..qry_arr)


#let bytes_output_load = db_stat.db_static_query(bytes(qry), max)


#let result = parse_query_output(bytes_output_load)

#result
