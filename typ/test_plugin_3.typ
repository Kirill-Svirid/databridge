#import "src.typ": *
#import "@preview/codly:2.0.0"
#import "@preview/lilaq:0.6.0" as lq

#show "Typst": emph([Typst])

#show raw.where(block: true): codly.new.with(number-enabled: false)
#set page(numbering: "1", margin: 20mm, number-align: bottom + right)
#set text(fill: color.navy, font: "Times New Roman")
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


= Демонстрация работы с БД Sqlite в Typst
Ориентировочное время генерации этого документа в Typst из исходного состояния #sym.approx 800-900~мс.
Время генерации при изменениях менее 60~мс.

База данных создается путём выполнения DDL-скрипта, который читается из файла напрямую.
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

// #pagebreak()


#let tbl_invoice_agg = static_query(
  db_mut,
  "SELECT 
  BillingCountry, SUM( Total ) as Total
  FROM Invoice
  GROUP BY BillingCountry
  HAVING SUM( Total )>50
  ORDER BY Total DESC
  ",
).data


График `Invoice` сформирован при помощи следующего запроса:

#grid(
  columns: 1,
  rows: (auto, 1fr),
  row-gutter: 0.5cm,
  [
    ```typst
    #let tbl_invoice_agg = static_query(
      db_mut,
      "SELECT 
      BillingCountry, SUM( Total ) as Total
      FROM Invoice
      GROUP BY BillingCountry
      HAVING SUM( Total )>50
      ORDER BY Total DESC
      ",
    ).data
    ```
  ],

  [#lq.diagram(
    width: 100%,
    height: 10cm,
    title: [Invoice (Total)],
    ylabel: [Amount],
    yaxis: (exponent: 0),
    margin: (bottom: 20%),
    legend: (position: left + top),
    bounds: "strict",

    xaxis: (
      ticks: tbl_invoice_agg.BillingCountry.map(rotate.with(-90deg, reflow: true)).enumerate(),
      subticks: none,
    ),
    lq.bar(
      range(tbl_invoice_agg.BillingCountry.len()),
      tbl_invoice_agg.Total,
      fill: color.navy.lighten(40%).transparentize(50%),
    ),
  )],
)
