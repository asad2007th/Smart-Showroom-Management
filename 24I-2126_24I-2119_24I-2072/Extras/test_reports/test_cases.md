# Executed test cases

| ID | Module | Role | Input | Expected | Actual | Database verification | Status | Evidence |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| T01 | Assets | Guest | Root, JS, CSS, photo, icon | HTTP 200 | HTTP 200 | None | PASS | unittest |
| T02 | Auth | Guest and all roles | Missing/wrong token, malformed login, bad password, logout | 400, 401 or 403 as appropriate | Expected statuses | Live account and logout in integration | PASS | unittest and app-verification.json |
| T03 | Payment validator | Finance | Missing or double target, malformed amount, lease details missing | Rejected before SQL | ValueError | None | PASS | unittest |
| T04 | Staff pages | All five roles | All 11 configured route identifiers | Allowed pages have title. Others are 403. | Expected statuses in the fresh integration run | Live SQL for allowed pages | PASS | app-verification.json |
| T05 | Showroom workflow | Public, Sales, Finance, Workshop, Admin | Demo inquiry, available VIN, full cash, service job | Persist valid transitions | Delivered and completed. Invoice exists. | Direct SQL assertions | PASS | app-verification.json |
| T06 | Reservation race | Sales | Two sessions reserve one vehicle | Exactly one reservation | Wait observed. Second request refused. | Direct SQL | PASS | database-verification.json |
| T07 | Payment transaction | Finance | Forced invoice error | Payment and balance roll back | Rejected with state unchanged | Direct SQL | PASS | database-verification.json |
| T08 | Stock and service triggers | Inventory and Workshop | Transfer, receive parts, issue parts, finish job, overconsumption | Correct stock and rejection | Expected result and history | Direct SQL | PASS | database-verification.json |
| T09 | Approval gates | Administrator, Finance, Inventory | Transfer, procurement and refund | Approval before execution and recorded history | Gates and history verified | Direct SQL | PASS | database-verification.json |
| T10 | SQL persona grants | Five roles | Representative views and forbidden Sales queries | Allowed views, Sales finance restrictions | Expected result | Live EXECUTE AS USER | PASS | database-verification.json |
| T11 | Fresh seed | Installer | Final six setup scripts | 0 enabled seed users and 0 reversed contact timestamps | Both counts 0 | Direct SQL | PASS | Fresh setup console |
| T12 | Staff browser navigation | Five roles | Menu clicks and page refresh | Every allowed page renders with its title, assets and logout working | 31 successful page combinations | SQL-backed pages | PASS | browser-verification.json |
| T13 | Customer request in Edge | Public | Booking request on 390 px viewport | Receipt with saved inquiry ID | Receipt rendered and verified | Direct SQL | PASS | browser-verification.json |
