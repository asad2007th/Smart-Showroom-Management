# Corrections

| ID | Correction | Regression evidence | Status |
| --- | --- | --- | --- |
| B01 | Seed disabled accounts and configure unique local Argon2 credentials interactively | Fresh seed shows zero active accounts. Integration provisions random accounts and checks logins. | PASS |
| B02 | Fixed database name for SQL verification. Flask integration requires that same name and checks it before provisioning users. | Fresh integration used SmartShowroom_Test. | PASS |
| B03 | Compare UTF-8 bytes for CSRF | Non-ASCII header and incorrect public form token rejected | PASS |
| B04 | Require strings for login and reject booleans or structured action values | Flask and action regression suite | PASS |
| B05 | Require exactly one payment target and both lease fields for a lease | Invalid target and lease cases rejected. Live booking payment succeeds. | PASS |
| B06 | Clear session before recording logout | Mocked SQL outage returns a generic error and subsequent session shows signed out | PASS |
| B07 | Package supplied PDF and PNG diagrams and check ZIP integrity | Packager and extraction check | PASS |
| B08 | Prefer the workspace virtual environment | Reviewed Windows launcher and verified direct Python app via browser runner where available | NOT TESTED for CMD launch |
| B09 | Derive contact time from inquiry time plus a positive minute offset | Fresh seed shows zero negative response times | PASS |
| B10 | Disabled the optimizer row-goal heuristic for top-N lead lists and moved dashboard aggregates to the lean reporting view | Final Edge run passed 31 page combinations including leads and Sales overview | PASS in final run |
| B11 | Create indexes before loading the fixture and seed the large tables in batches of 2,000 | SQL Server 2025 Express installed all six setup scripts from the extracted archive and loaded 10,014 vehicles, 100,012 inquiries and 100,000 transaction logs | PASS |
| B12 | Use serial nested-loop joins for selected lead and audit queries. Select the hot example's 20 inquiry IDs before retrieving display fields. | Repeated live Flask run passed all five roles and the inquiry-to-service workflow | See submission verification for the browser and SQL example outcomes |
