# Submission verification

27 November 2026. Tested from a separate extraction using Python 3.13.5, Microsoft Edge and SQL Server 2025 Express 17.0.1000.7. All writes used `SmartShowroom_Test` on this machine. The group database was outside the test target.

| Area | Status | Evidence |
| --- | --- | --- |
| Archive and media | PASS | The archive passed CRC and path checks. Eight PDFs opened and all 29 pages rendered. All 18 supplied PNGs decoded. |
| Fresh SQL setup | PASS | All six setup scripts ran in the documented order. The fixture loaded 10,014 vehicles, 100,012 inquiries and 100,000 transaction log records. The optional SQL examples ran after the lead-query changes. |
| Flask unit tests | PASS | Six tests passed for payment validation, login validation, assets, unauthenticated requests, session handling and logout during a simulated database failure. |
| Five-role API and workflow | PASS | The allowed screens returned pages for all five roles. Forbidden page and action requests were rejected within the exercised matrix. A live workflow persisted an inquiry, test drive, reservation, payment, invoice, delivery and completed service job. Admin MIS reports and the booking drill-down were exercised. |
| Microsoft Edge | PASS | The final run rendered and refreshed 31 allowed role/page combinations. A mobile-width public booking request returned a receipt and created a New inquiry. |
| SQL transactions, triggers and grants | PASS within verified scope | The second session waited for an update lock and failed with error 51113. Only one booking remained. A forced invoice failure rolled back the attempted payment. The verifier also exercised consultant state, delivery, transfers, procurement, parts stock, refunds, expense audit and a representative view per role. |
| View and index benchmarks | PASS | Two view/base comparisons produced matching rows. Five indexed/unindexed comparisons produced matching results and ten actual execution plans. The benchmark also timed batch insert and update overhead. |
| Administration, finance and isolation gaps | NOT IMPLEMENTED | General-purpose administrative CRUD for users, branches and the catalog, a dedicated installment schedule, and general branch-level access isolation are absent. |
| Wider verification | NOT TESTED | Exhaustive CRUD and form combinations, all denied grants, deadlock recovery, cross-branch enforcement, and every multi-row trigger path have incomplete coverage. |

The first SQL setup stalled on a memory grant for the large inquiry insert. An index build after seeding hit the same limit. The seed now uses batches of 2,000 and the README creates indexes on empty tables. Selected lead and audit queries use serial nested-loop joins against the lookup tables. The hot-leads example limits the candidate inquiry IDs before retrieving their display fields. The first live Flask and Edge runs timed out on different pages. Both passed on the revised code.

The mean transaction timestamp query dropped from 18.720 ms to 0.559 ms with indexes. Mean time to insert 1,500 inquiries rose from 114.533 ms to 246.399 ms, and the update rose from 1,765.228 ms to 1,902.305 ms. The two views averaged 2.315 ms and 31.200 ms, against 2.185 ms and 28.892 ms for the corresponding base-table queries. These timings describe this machine and dataset. The numbered PDFs retain their original experimental runs.

[Live SQL evidence](submission-sql-verification.json) · [Flask workflow evidence](submission-app-verification.json) · [Edge evidence](submission-browser-verification.json) · [Benchmark measurements](submission-performance.json) · [Execution plans](submission-execution-plans/) · [Defect log](bugs_found.md) · [Corrections](bugs_fixed.md)
