#import "src.typ": *
// #set page(fill: color.hsl(221.25deg, 28.57%, 10.98%))
#set text(fill: color.hsl(221.46deg, 84.83%, 71.57%), font: "Consolas")

#let db_plugin = plugin("../bin/sqlite_plugin.wasm")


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


#let exec_qry = `CREATE TABLE users (
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        name TEXT NOT NULL, 
        email TEXT UNIQUE, 
        age INTEGER
        );`

#let exec_qry_1 = `CREATE TABLE items (
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        name TEXT NOT NULL
        );`

#let qry = qry_arr.at(2)

#let max = 30.to-bytes(size: 4, endian: "little")

#let db_mut = plugin.transition(db_plugin.execute_static_query, bytes(exec_qry.text))

#let db_mut = plugin.transition(db_mut.execute_static_query, bytes(exec_qry_1.text))
#let db_mut = plugin.transition(db_mut.finalize)

#let b = db_mut.db_static_query(bytes(qry), max)
#let result = parse_query_output(b)
#let hdr = _parse_header(b)

#result
// #let result = parse_query_output(db_plugin.test_create_table(bytes(qry)))

// #result


