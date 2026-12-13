#import "src.typ": *
#import "@preview/codly:2.0.0"


#show raw.where(block: true): codly.new.with(number-enabled: false)
#set page(numbering: "1", margin: 20mm)
#set text(fill: color.navy)
#set par(justify: true)
#show table.cell.where(y: 0): set text(weight: "bold")
#show figure: set block(breakable: true)
#show figure.where(kind: table): set figure.caption(position: top)


#let db_plugin = plugin("../bin/sqlite_plugin.wasm")


#let ddl_chinook = read("../src/assets/chinook.sql")
#let db_mut = static_query_exec(db_plugin, ddl_chinook)
#let db_mut = finalize(db_mut)


#let tbl_invoice = static_query(
  db_mut,
  "SELECT 
  BillingCountry as Country, BillingCity as City,  BillingAddress as Address, Total 
  FROM invoice
  ORDER BY Total DESC
  LIMIT 50",
).data



#let tbl_customer = static_query(
  db_mut,
  "SELECT 
  Country, City, LastName || ' ' || FirstName AS Name, Email
  FROM Customer
  ORDER BY Country, City
  LIMIT 50",
).data


#let schema = static_query(db_mut, QRY_SCHEMA_NAMES)


= Генерация БД Sqlite с помощью запроса и формирование таблиц
Ориентировочное время генерации этого документав в `Typst` из исходного состояния #sym.approx 800-900~мс.
Время генерации при изменениях менее 60~мс.

База данных создаёется путём выполнения DDL-скрипта, который читается из файла напрямую.
Длина скрипта #sym.approx  #[#calc.round(ddl_chinook.len() / (1024 * 1024), digits: 2)]~МБ.
```typst
#let ddl_chinook = read("../src/assets/chinook.sql")
#let db_mut = static_query_exec(db_plugin,ddl_chinook)
#let db_mut = finalize(db_mut)
```


Таблица `Invoices` сформирована при помощи следующего запроса:
```typst
#let tbl_invoice = static_query(
  db_mut,
  "SELECT 
  BillingCountry as Country, BillingCity as City, BillingAddress as Address, Total 
  FROM Invoice
  ORDER BY Total DESC
  LIMIT 50",
).data
```

Таблица `Customers` сформирована при помощи следующего запроса:
```typst
#let tbl_customer = static_query(
  db_mut,
  "SELECT 
  Country, City, LastName || ' ' || FirstName AS Name, Email
  FROM Customer
  ORDER BY Country, City
  LIMIT 50",
).data
```


#let data_to_table(data, caption, columns: auto) = {
  let l = data.values().at(0).len()
  figure(
    table(
      // columns: data.keys().len() + 1,
      columns: columns,
      table.header([№], ..data.keys()),
      ..for i in range(1, l) {
        ([#i],)
        for k in data.keys() {
          ([#data.at(k).at(i)],)
        }
      },
    ),
    caption: caption,
  )
}


#data_to_table(tbl_invoice, "Invoices", columns: (auto, auto, auto, 1fr, auto))

#pagebreak()

#data_to_table(tbl_customer, "Customers", columns: (auto, auto, auto, 1fr, auto))
