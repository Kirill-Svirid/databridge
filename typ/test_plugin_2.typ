#import "src.typ": *
#import "@preview/codly:2.0.0"
#show raw.where(block: true): codly.new
// #set text(fill: color.hsl(221.46deg, 84.83%, 71.57%))
#set page(numbering: "1")
#set text(fill: color.hsl(220deg, 60%, 30%))

#let db_plugin = plugin("../bin/sqlite_plugin.wasm")


#let qry_arr = (
  "SELECT t.* FROM Track AS t ORDER BY milliseconds desc",

  "SELECT t.* FROM Track AS t limit 50",

  "SELECT type, name, tbl_name, sql FROM sqlite_schema;",

  "SELECT 'abcd' as a1,'dfgh' AS a2,'ijkl' AS a3 FROM (
WITH RECURSIVE t(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM t WHERE n < 1000)
SELECT n FROM t);",

  "SELECT * FROM album limit 3",
)


#let create_users = `CREATE TABLE tbl_users (
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        name TEXT NOT NULL, 
        email TEXT UNIQUE, 
        age INTEGER
        );`

#let create_items = `CREATE TABLE tbl_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT, 
        name TEXT NOT NULL
        );`


#let ddl_chinook = read("../src/assets/chinook.sql", encoding: none)

#let db_mut = plugin.transition(db_plugin._internal_static_query_exec, bytes(create_users.text))
#let db_mut = plugin.transition(db_plugin._internal_static_query_exec, bytes(create_items.text))

#let db_mut = plugin.transition(db_mut._internal_static_query_exec, ddl_chinook)
#let db_mut = plugin.transition(db_mut._internal_finalize)



#let table_data = static_query(
  db_mut,
  "SELECT 
  BillingAddress, BillingCity, BillingCountry, BillingPostalCode, Total 
  FROM invoice",
).data


База данных сгенерирована при помощи SQL запроса, который читается из файла напрямую


Таблица сгенерирована при помощи следующего запроса:
```typst
#let table_data = static_query(
  db_mut,
  "SELECT 
  BillingAddress, BillingCity, BillingCountry, BillingPostalCode, Total 
  FROM invoice",
).data
```




#let l = table_data.values().at(0).len()

#table(
  columns: table_data.keys().len(),
  table.header(..table_data.keys()),
  ..for i in range(l) {
    for k in table_data.keys() {
      ([#table_data.at(k).at(i)],)
    }
  },
)


