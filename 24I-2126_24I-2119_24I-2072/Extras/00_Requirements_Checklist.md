# Smart Car Showroom Management System

## Requirements checklist

Group roll numbers: 24I-2126, 24I-2119, 24I-2072  
Deadline: 28 November 2026  
Exact submission name: `24I-2126_24I-2119_24I-2072.zip`

## Source review

- [x] `DB Project.pdf`: read all seven pages, including system requirements 1–19.
- [x] `Deliverables and Rubric.pdf`: read all four pages, including the submission structure, marks and penalties.
- [x] `24i-2126_A_02.pdf`: inspected the diagram style. Use rectangle entities, oval attributes, underlined primary keys, relationship diamonds, and written cardinality labels.
- [x] `24I-2126_A_03.sql`: read the full SQL file. It uses SQL Server Transact-SQL (T-SQL), uppercase table names, mixed-case underscore-separated columns, aligned data types, named constraints, and `GO` batch separators. The queries use direct joins, grouping, subqueries and set operators.
- [x] `24I-2126_A_03.pdf`: reviewed the previous assignment's assumptions, schema, constraints and data, simple and complex queries, schema evolution, and examples of rejected SQL statements.
- [x] `ins.png`: read the visible Google Classroom clarifications.
- [x] `schema.jpeg`: identified as the evolved NovaTech relational schema with Smartwatch. Use the horizontal column boxes, underlined primary keys and arrows from foreign keys to referenced keys as layout guidance.
- [x] Found SQL Server 2019 Express at `.\SQLEXPRESS` and verified a read-only connection and permission to create a database.
- [x] Confirmed SQL Server and received approval for Flask and pyodbc. Both packages were installed in the Windows user profile.

## Official clarifications and project decisions

- [x] The instructor confirmed that the additional features and enhancements are required.
- [x] The instructor allowed a choice of SQL Server or MongoDB and confirmed that teams using MongoDB may substitute MongoDB scripts. Group instructions choose a relational database to demonstrate key constraints, SQL permissions and transactions. SQL Server is installed and matches the prior assignment.
- [x] The visible screenshot contains no ruling about code comments. Follow the group's instruction to use a few short section, table, trigger or procedure headers.
- [x] The rubric lists an optional recorded or live demo and shows a video or README link as submission options. The group's instructions specify only `12_Demo/Demo.md`. Use the written guide for the live walkthrough.
- [ ] Locate both editable draw.io files. The ERD and relational schema each have nine pages. The relational schema includes all 39 SQL tables.
- [x] Supplied diagram exports include an ERD PDF and PNG and a relational schema PDF and PNG.
- [x] Use a reservation to identify the booking entitled to complete a sale. Reject a new sale or competing booking on an already reserved vehicle and reject a second sale of an already sold vehicle.

## System requirements from the project specification

### 1. Customer inquiry and booking

- [x] Accept inquiries and bookings with preferred showroom branch, inquiry type (test drive, purchase, trade-in or service appointment), model and variant, and inquiry time.
- [x] Support frequent inserts and tracking from New → Contacted → Test Drive → Negotiation → Booked → Delivered, with a Lost outcome.
- [x] Filter and prioritize leads, including hot and ready-to-buy leads. Support multiple inquiry sources such as website, mobile, call centre and walk-in.

### 2. Sales team management

- [x] Store consultant specialization (new, used, commercial or financing), branch and availability.
- [x] Assign leads dynamically using branch and lead priority. Track Available → Assigned → Busy → Completed.
- [x] Keep consultant activity and sales performance history.

### 3. Vehicle and inventory management

- [x] Track new, used and trade-in vehicles by make, model, variant, colour and unique chassis/VIN, plus parts and accessories.
- [x] Track stock by branch or warehouse, and alert on low stock for models and parts.
- [x] Support allocation through reservation, inter-branch transfer and delivery. Track allocated, sold and delivered vehicles and issued and consumed parts.

### 4. Service workshop coordination

- [x] Show available bays, vehicles in service, and urgent and warranty jobs.
- [x] Assign jobs automatically based on bay capacity and balance load across branches.
- [x] Escalate urgent and overdue jobs and track after-sales service.

### 5. Financial management

- [x] Record full cash, bank leasing, installments and booking advances.
- [x] Record manufacturer procurement, transport, staff commissions and workshop costs, as well as trade-in valuations, parts procurement and service billing.
- [x] Categorize sales, expenses, procurement and refunds, track budgets by branch, and keep a financial audit trail.

### 6. High-volume transaction processing

- [x] Handle concurrent inquiries, bookings, stock allocations, consultant assignments and financial transactions.
- [x] Prevent inconsistent data and test two overlapping requests for the same chassis number.

### 7. Secure transactions

- [x] Make vehicle booking plus stock reservation, consultant assignment plus availability update, and payment plus invoice generation atomic.
- [x] Use clear isolation and row locking appropriate to SQL Server. Demonstrate ACID, commit, forced failure and rollback, and transaction logging.

### 8. Role-based access control

- [x] Implement Administrator, Sales Consultant, Workshop Manager, Inventory Manager and Finance Officer.
- [x] Define fine-grained create, read, update and delete permissions. Enforce database roles and grants, role-specific visibility, and application permission checks.

### 9. Approval-based workflow

- [x] Require approval for over-limit discounts, inter-branch vehicle transfers, booking refunds and large procurements.
- [x] Create requests as Pending, restrict approval and rejection to authorized roles, require approval before execution, and retain full history.

### 10. Data security and privacy

- [x] Provide secure session login, hash passwords with Argon2 or bcrypt, and check authorization before each critical operation.
- [x] Mask CNIC, phone and bank lease details where appropriate. Use parameterized SQL, where values are passed separately from the command.

### 11. MIS reporting and analytics

- [x] Show sales by branch/model, stock utilization and ageing, lead response and delivery times, financial summaries, and the approval workflow.
- [x] Provide dashboard visuals, interactive filters and links from summaries to individual records.

### 12. Audit and monitoring

- [x] Log user actions, data changes and approval decisions with timestamps and enough context to trace the actor and affected record.
- [x] Make the logs usable for auditing and compliance checks.

### 13. Database automation and views

- [x] Use triggers to update stock after sales, transfers or issues and to maintain vehicle and consultant status.
- [x] Audit financial transactions and enforce approval gates, low-stock rules, valid sales and nonnegative parts stock at the database level.
- [x] Create role-specific and reporting views. Hide vehicle purchase cost and profit margin from consultants.
- [x] Measure views against equivalent direct table queries on the same data. Run repeated tests and record average, minimum and maximum latency and any difference, including when the view mainly helps security or readability.

### 14. Performance optimization and indexing

- [x] Add single-column and composite indexes covering branch/location, make/model, vehicle status, inventory item type, transaction time, and model/branch/status.
- [x] Capture execution plans and comparable query timings with and without the indexes. Measure insert/update overhead and include a case where indexing offers little benefit.

### 15. Frontend

- [x] Build a local web app with login, role-specific dashboards and menus, and forms for inquiries, bookings, vehicle/parts requests, transfers and financial entries.
- [x] Add approval screens, lead filters and priority, consultant assignment, workshop bays and jobs, and stock refresh by branch.
- [x] Use a responsive layout, clear navigation, charts and tables, sensible loading and empty states, and friendly validation and feedback.

### 16. Database design

- [x] Create a complete ERD with all entities, attributes, relationships, primary/foreign keys and cardinalities.
- [x] Include Customer, Inquiry, Branch, Sales Consultant and activity/performance history, Vehicle and Model/Variant, Part, Accessory, branch Inventory, Transfer, Allocation/Reservation, Workshop, Service Bay and Job, Test Drive, Booking, Payment, Invoice, Expense, Trade-in Valuation, Procurement Order, Budget, Approval Request and History, User, Role, Permission, Audit Log and Transaction Log.
- [x] Convert the ERD into a relational schema with matching tables, types, key markings and arrows. Validate both draw.io files as well-formed, uncompressed XML and check spacing and legibility.

### 17. Design rationale

- [x] Explain the database design, entity and relationship choices, transaction strategy, roles and permissions, and indexing.

### 18. Integrated system

- [x] Run the frontend, backend and database together. Verify inquiry → test drive → booking → payment → delivery → after-sales service.
- [x] Test concurrent operations, error handling and validation. Keep the design easy to follow and able to handle the test dataset.

### 19. Advanced design rationale

- [x] Explain trigger automation, views for abstraction and privacy, measured views-versus-tables results, measured indexing results, and the read/write trade-off.

## Graded deliverables

| # | Done | Deliverable in ZIP | Evidence to check | Marks |
|---|---|---|---|---:|
| 1 | [ ] | `01_ERD/ERD.drawio` and `ERD.pdf` and/or `ERD.png` | All entities, attributes, keys, links and cardinalities | 8 |
| 2 | [ ] | `02_Schema/Relational_Schema.drawio` and `Relational_Schema.pdf` | Matching tables, data types, keys and FK arrows | 5 |
| 3 | [x] | `03_Normalization/Normalization.pdf` | Functional dependencies, 1NF → 2NF → 3NF, BCNF where applicable, and final tables matching the schema | 7 |
| 4 | [x] | `04_SQL/ddl.sql`, `dml.sql`, `queries.sql` | Constraints, realistic seeds, 100,000+ inquiries/transactions and 10,000+ vehicles, and queries across business areas | 12 |
| 5 | [x] | `05_Transactions/transactions.sql`, `Transactions_Report.pdf` | Three transaction use cases, real output, commit/rollback, isolation, row locking and a two-session same-chassis test | 10 |
| 6 | [x] | `06_Triggers/triggers.sql`, `Triggers_Report.pdf` | Real before/after results for stock, status, audit and business rules, with use cases | 8 |
| 7 | [x] | `07_Views/views.sql`, `View_Latency_Report.pdf` | Role/reporting views and repeated measured timings versus equivalent table queries | 8 |
| 8 | [x] | `08_Indexing/indexes.sql`, `Indexing_Report.pdf` | Plans, timings with/without indexes, write overhead and a case with little benefit | 8 |
| 9 | [x] | `09_Frontend/` with source code, README and screenshots | Verified local app, working forms and role-specific dashboards, real screenshots | 12 |
| 10 | [x] | `10_Design_Rationale/Design_Rationale.pdf` | Concise explanations with real measured numbers | 6 |
| 11 | [x] | `11_MIS_Reports/` with screenshots or exports | Five reporting areas with filters and drill-down | 6 |
| 12 | [x] | `12_Demo/Demo.md` only | Written walkthrough for the optional demo. The grading row is Viva & Overall Integration | 10 |
| | | **Total** | | **100** |

## Build and submission checks

- [x] Preserve the seven original source files. Keep build work in the specified project folders.
- [x] Use the A-03 SQL style, short comments, readable queries, and the simplest suitable database features. Avoid window functions unless supported by the references.
- [x] Enforce the vehicle lifecycle Available → Reserved → Sold → Delivered, the inquiry and consultant lifecycles, unique VIN/chassis, and valid primary and foreign keys.
- [x] Use original data and design. Include realistic features such as warranty, insurance, loyalty, test-drive scheduling and service reminders.
- [x] Verify the scripts on SQL Server in dependency order, including DDL, DML, triggers, views, indexes, transactions and queries.
- [x] Write reports in Markdown or HTML, then produce plain black-and-white PDFs with clear headings, thin table borders and monospaced SQL/output. Use real measured evidence where applicable.
- [x] Put group member names or clearly marked placeholders, roll numbers, numbered setup/run steps, DBMS and one demo login per role in root `README.md`.
- [x] Write `Extras/VIVA_PREP.md` with a plain-English explanation and 8–10 likely questions and short answers for each deliverable.
- [x] Verify the draft ZIP name, folder paths, integrity and included deliverables. The draft includes six rendered reports, seven frontend screenshots, six MIS screenshots and 10 actual SQL Server execution plans.
- [ ] Save the two diagram exports, rebuild the ZIP and submit it via Google Classroom by 28 November 2026.
- [ ] Confirm that all three group members belong to the same section and can explain every part at the viva.

## Penalties and submission rules

| Issue | Result |
|---|---|
| Late submission | Rejected, zero marks |
| Incorrect ZIP name | −5 marks |
| Corrupt files or scripts that fail to open or run | Marks for the affected deliverable are withheld |
| Group member absent from viva without a valid reason | Zero for that member |
| Cross-section group | Submission rejected |
| A member cannot answer a question about a project component | −5 for that student in the affected part |
| Plagiarism | Zero for students involved |

The project permits AI tools. The group is responsible for checking the archive for corruption or viruses and for attending the viva or follow-up evaluation. The specification says the deadline will not be extended because demos follow the submission week.
