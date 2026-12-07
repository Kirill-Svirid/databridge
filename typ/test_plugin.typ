#import "src.typ": *
// #set page(fill: color.hsl(221.25deg, 28.57%, 10.98%))
#set text(fill: color.hsl(221.46deg, 84.83%, 71.57%))

#let db = plugin("../bin/sqlite_plugin.wasm")
#let db_bytes = read("sample.db3", encoding: none)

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

  "SELECT 'abcd' as a1,'dfgh' AS a2,'ijkl' AS a3 FROM (
WITH RECURSIVE t(n) AS (SELECT 1 UNION ALL SELECT n+1 FROM t WHERE n < 1000)
SELECT n FROM t);",

  "SELECT * FROM album limit 3",
)

#let qry = qry_arr.at(6)

#let max = 3.to-bytes(size: 4, endian: "little")


#table(columns:1fr, ..qry_arr)


#let bytes_output_load = db_stat.db_static_query(bytes(qry), max)

#let hdr = _parse_header(bytes_output_load)

#hdr

#let result = parse_query_output(bytes_output_load)

#result

#parbreak()

#let arr = bytes_array_of_int(bytes_output_load.slice(hdr.tag_section_offset, hdr.blob_section_offset))

// #let img = image(result.data.Image.at(2))

#for img in result.data.Image{
  if img != none {
    figure(image(img,width:50%))
    
  }
}

// #img

// #arr.enumerate().map(((i, e)) => (i*4+hdr.tag_section_offset,e))


// #let blob = str(bytes_output_load.slice(hdr.blob_section_offset, count: hdr.blob_length))

// #let dat = bytes_array_of_int(bytes_output_load.slice(hdr.tag_value_section_offset, hdr.blob_section_offset), base: 4)

// #dat
// #result.data.Name.join(parbreak())
