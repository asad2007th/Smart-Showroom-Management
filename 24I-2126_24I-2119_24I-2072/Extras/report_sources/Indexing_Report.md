# Indexing and query performance

Smart Car Showroom Management System · Aurel Motor Group

## Purpose and method

The test used 10,018 vehicles, 100,016 inquiries and 100,030 transaction log rows. A SQL Server index can locate matching rows by key. A seek looks up a narrower set of keys. A scan reads a larger part of the table or index.

The script temporarily removed only the seven optional indexes, timed the same queries on the same database, then recreated the indexes and repeated the test. Primary keys, uniqueness rules and other integrity indexes were present throughout. The row results were verified equal. Each timing is local client elapsed time with one warm-up and nine measured runs. Actual execution plans came from SET STATISTICS XML ON. Logical reads count pages SQL Server read from memory.

## Indexes in the script

| Kind | Key columns |
| --- | --- |
| Single-column | Inquiry branch, vehicle status, inventory item type, transaction time |
| Composite | Model make and name, vehicle model/branch/status, inquiry branch/status/time |

## Read results

Each timing cell shows mean / minimum / maximum in milliseconds. Logical reads show without → with optional indexes.

| Query | Rows returned | Without (ms) | With (ms) | Logical reads |
| --- | --- | --- | --- | --- |
| Vehicle model, branch and status | 1 | 2.260 / 1.880 / 2.750 | 0.606 / 0.491 / 0.707 | 115 → 5 |
| Branch and recent new leads | 50 | 13.733 / 11.057 / 16.246 | 12.669 / 9.017 / 19.601 | 1273 → 1491 |
| Transaction time window | 30 | 12.835 / 11.051 / 13.695 | 0.407 / 0.334 / 0.524 | 1171 → 72 |
| Total cost for available vehicles | 1 | 3.957 / 3.816 / 4.126 | 2.623 / 2.362 / 3.039 | 115 → 115 |
| Make and model lookup | 1 | 0.180 / 0.158 / 0.220 | 0.142 / 0.124 / 0.170 | 2 → 2 |

<!-- page break -->

## Actual plan changes

- Vehicle model, branch and status switched from a clustered scan to a seek on IX_VEHICLE_ModelBranchStatus, with a clustered lookup for other selected fields.
- The transaction time query switched from a clustered scan and sort to a seek on IX_TRANSACTION_Time and clustered lookups.
- The lead query still used an inquiry scan and sort on the tested filter. The index added no clear benefit in that shape.
- The available-stock value query still performed a clustered scan. Almost all generated vehicles are available and the query reads Purchase_Cost.
- The engine used the existing UQ_MODEL_Name index in both runs for the small model table. The optional make/model index added no plan improvement for that query.

Saved SQL Server plans are in Extras/evidence/execution_plans.

## Write results

The benchmark inserted 1,500 inquiry rows, then changed their branch and rolled back the batch. Each timing cell shows mean / minimum / maximum in milliseconds from nine measured batches. Timings include the triggers and existing integrity rules in both runs. Local time varied across runs, especially for inserts.

| Operation | Without (ms) | With (ms) |
| --- | --- | --- |
| Insert 1,500 rows | 74.161 / 12.408 / 183.443 | 137.545 / 26.870 / 358.091 |
| Update branch for 1,500 rows | 1285.998 / 1057.346 / 1693.077 | 1409.152 / 1173.776 / 1592.305 |

## Conclusion

The vehicle and transaction-time indexes reduced logical reads substantially. The broad stock calculation kept the same read count. Maintaining the optional indexes increased average write time in these runs. Create indexes for the lookups the showroom uses frequently and remeasure when the data changes.
