# SQL Server verification

Target SmartShowroom_Test on SQL Server 2025 Express, version 17.0.1000.7. The six setup scripts ran in order and example queries ran separately. Fresh seed counts were 10,014 vehicles, 100,012 inquiries and 100,000 transaction history rows. The seed audit found zero active staff accounts and zero inquiry contact timestamps preceding creation.

**04_SQL/dml.sql** inserts accounts disabled. The provisioning script sets Argon2 hashes. The performance fixture now calculates contact times from the inquiry timestamp plus a positive delay. **07_Views/views.sql** adds priority to the existing lead-report view so the Sales dashboard can count leads without joining customer, consultant and model data. Both files ran on SQL Server 2025. The DDL, transaction procedures, triggers and indexes were retained.

The SQL verifier exercised overlapping reservations on two sessions, consultant assignment, invoice failure rollback, successful payment, delivery guards, transfer gates, parts stock and job completion, stock alerts, refunds, procurement, approval history and an expense audit. It read representative views with each of the five loginless principals. Full per-object behavior, every denied grant, deadlock recovery and multi-row trigger combinations remain untested.

[SQL verification evidence](database-verification.json)

The final database catalog contained 39 tables, 27 views, 28 procedures and 11 enabled triggers.
