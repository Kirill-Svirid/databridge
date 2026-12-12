# DATABRIDGE
Thid library provides ways to utilize SQLite functionality with Typst.
You can:
- load databases
- execute queries and extract results in a structured ways
- work with databases in warious modes: dynamic (one off) and static (you load db and than execute series of queries)



## Usage

Usage in static mode:
```typst
#import "@preview/databridge:0.0.1" as dbg
#let db=dbg.load_static(read("<sqlite3>.db", encoding: none))
#db.finalize()
#let result=db.static_query("<SQL select statement>",max_rows:100).data
```

Usage in dynamic mode:
```typst
#import "@preview/databridge:0.0.1" as dbg
#let db_bytes = read("<sqlite3>.db", encoding: none)
#let result=db.dynamic_query(db_bytes,qry: "<SQL select statement>",max_rows:100).data
```

The core difference: in dynamic mode we load db every time for each query. 
For small databases (less than 1-4 MB) it's more preferable. {max_rows} is needed to determine buffer size for data output (1000 by default).

## Output format
Return format can be column-major or row-major. In column-major we get a dictionary object:

| Type     | Column-major              | Row-major        |
| -------- | ------------------------- | ---------------- |
| Format   | Dictionary: (name:values) | array of arrays  |
| Best fit | Data analyses/plotting    | table generation |


## Internal plugin procedures
Inside plugin we perform type transformations like this:
```typst
#let db_plugin = plugin("../bin/sqlite_plugin.wasm")
#let db_bytes = read("database.db3", encoding: none)
#let db_stat = plugin.transition(db.load_db_transition, db_bytes)
#let qry = ("SELECT type, name, tbl_name, sql FROM sqlite_schema")
#let max = 100.to-bytes(size: 4, endian: "little")
#let bytes_output_load = db_stat.db_static_query(bytes(qry), max)
#let result = parse_query_output(bytes_output_load)
#result
```