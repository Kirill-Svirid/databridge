#import "src.typ": *

#let db_plugin = plugin("../bin/sqlite_plugin.wasm")
#let csv_bytes = read("/src/assets/data.csv", encoding: none)

#let db_mut = static_load_csv(db_plugin, csv_bytes)
#let db_mut = finalize(db_mut)


#let data = static_query(db_mut,"SELECT * FROM csv_table limit 5").data

#data
