# Which supplier do I call first?

A Power BI report on the SCO data: `which-supplier-first.pbix`. It opens with the data of 11 Dec 2026 inside it, so it needs
no connection to look at.

![The report](which-supplier-first.png)

- The line at the top names the supplier to call, and the component that is short.
- The table ranks the suppliers by overdue units of components that are short. Select a supplier: the line, the chart and
  the list follow.
- The list at the bottom is what to ask about on the call.

## Refresh it from your own installation

1. Install [Power BI Desktop](https://www.microsoft.com/power-platform/products/power-bi/desktop) (Windows, free) and the
   InterSystems IRIS ODBC driver.
2. Open the file. If your superserver is not at `localhost:1972`, set `Server` and `Port` under Transform data, Edit
   parameters.
3. Press Refresh. Sign in on the Database tab as `superuser` / `SYS`.

## What it counts

The report reads four views in the package `CrunchCo.BI`, and nothing else.

| View | Holds |
|---|---|
| `CrunchCo_BI.Supplier` | The suppliers, and the number of one that takes requests by telephone only |
| `CrunchCo_BI.Component` | The components, and whether each is Short, Covered or Over: the rule of the Issues screen |
| `CrunchCo_BI.Arrival` | The shipments that arrived, and whether on time: the rule of the KPI `CCSupplierOnTime` |
| `CrunchCo_BI.Outstanding` | The units on the way or not shipped, the day each was due, and the value at the order's price |

Overdue is past the day the carrier last expected it, or past the day it was to ship. `node src/tools/build-bi.mjs` writes the
report's source in `source/`.
