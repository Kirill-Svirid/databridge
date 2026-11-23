Some text

#let _plugin = plugin("../bin/plugin.wasm")
#let version = _plugin.get_version(0.to-bytes())
#raw(str(version), lang: "text")


#let db-bytes = read("sample.sqlite", encoding: none)
#let result = _plugin.check_db(db-bytes)
#str(result)  // Normally outputs "ok"

