# Defects and gaps found

| ID | File and object | Severity | Root cause and observed effect |
| --- | --- | --- | --- |
| B01 | README and verify_app.py credentials, dml.sql APP_USER seed | High | Shared passwords shipped with hashes usable on every installation |
| B02 | verify_database.py connection, verify_app.py workflow | High | Write-oriented verification could target group data |
| B03 | app.py require_csrf and customer_request | Medium | String comparison could raise on a non-ASCII token |
| B04 | app.py login and actions.py clean_value | Medium | Coercion of JSON objects and other unexpected types could bypass intended type validation |
| B05 | actions.py Record_Payment form | Medium | Missing or ambiguous payment target was sent to SQL |
| B06 | app.py logout | Medium | An audit database failure prevented session cleanup |
| B07 | package_submission.py REQUIRED and README | High | Packager stopped on missing editable diagrams despite supplied PDF and PNG versions |
| B08 | Start Showroom.cmd and README | Medium | Launcher could pick a global Python when project packages were installed in the workspace virtual environment |
| B09 | dml.sql performance inquiry seed | Medium | The expression could place contact before lead creation |
| B10 | pages.py lead_page, LOOKUPS and overview | Medium | Top-N queries over the full-size lead view intermittently timed out in Flask and failed during real-browser navigation. The list, form lookups and Sales dashboard were affected. |
| B11 | dml.sql and README setup order | High | SQL Server Express waited for more query memory than was available during the bulk inquiry insert and index builds over populated tables. Fresh setup stalled. |
| B12 | pages.py lead and audit queries, queries.sql lead examples | High | The full fixture exposed intermittent query timeouts, including HTTP 503 on the lead pipeline and audit trail. |
