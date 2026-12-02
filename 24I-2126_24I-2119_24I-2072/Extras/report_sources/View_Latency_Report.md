# Views and latency report

Smart Car Showroom Management System · Aurel Motor Group

## Purpose and method

A view is a named SELECT query. The project uses views to provide each role with a suitable set of fields and to give reports consistent joins and calculations. Both forms of each timed query returned the same data. Each timing is measured in milliseconds from the Python client call until it fetched the final row. Each pair used one warm-up and nine measured runs per query, alternating which form ran first.

The benchmark database held 10,018 vehicle rows and 100,016 inquiry rows. The vehicle test filters by branch, model and status. The lead test filters by branch and averages the minutes from inquiry to first contact.

## Measured output

Each timing cell shows mean / minimum / maximum in milliseconds.

| Query | Rows returned | View (ms) | Base tables (ms) |
| --- | --- | --- | --- |
| Available vehicles by branch and model | 314 | 2.968 / 1.907 / 9.293 | 2.322 / 1.883 / 3.234 |
| Lead response by branch | 1 | 18.547 / 13.834 / 22.669 | 18.421 / 14.884 / 23.339 |

## Role and privacy checks

| Database role | Verified view | Observation |
| --- | --- | --- |
| Sales Consultant | V_SALES_LEADS and V_VEHICLE_STOCK | CNIC *********0101, phone *******0101. Cost and margin access denied with SQL Server error 229. |
| Workshop Manager | V_WORKSHOP_JOBS | Can read job and bay data. |
| Inventory Manager | V_PART_STOCK | Can read branch quantity, stock status and reorder level. |
| Finance Officer | V_PAYMENTS | Can read payments and invoice numbers. Lease reference is displayed as ****0217. |
| Administrator | V_AUDIT | Can read action, actor and timestamp. |

The Sales database user also received SQL Server error 229 when attempting to run a payment procedure. Application permission checks were tested separately.

## Conclusion

The base-table form had a lower average for both measured queries. The lead query averages were close. SQL Server can expand an ordinary view into its underlying query and choose a similar plan. In this project the confirmed benefits are consistent results, reusable joins and restricted visibility. Query speed depends on the actual execution plan and indexes.
