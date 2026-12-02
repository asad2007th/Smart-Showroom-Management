# Smart Car Showroom Management System

Aurel Motor Group is a web-based system for managing customer inquiries, test drives, vehicle bookings, inventory, workshop jobs, payments, approvals, and MIS reports.

## Group Members

| Name | Roll Number |
|---|---|
| M.Mateen | 24I-2126 |
| M.Usman | 24I-2119 |
| Asad Ali | 24I-2072 |

## Technology

- Database: Microsoft SQL Server 2025 Express
- Backend: Python 3.13, Flask, and pyodbc
- Frontend: HTML, CSS, and JavaScript
- Authentication: Argon2 password hashing and role-based access control

## Demo Accounts

Use the following accounts after configuring their passwords in Step 3.

| Role | Username | Demo Password |
|---|---|---|
| Administrator | `admin` | admin1234567 |
| Sales Consultant | `sales` | sales1234567 |
| Workshop Manager | `workshop` | workshop1234567 |
| Inventory Manager | `inventory` | inventory1234567 |
| Finance Officer | `finance` | finance1234567 |

## Setup and Run on Windows

Install Python 3.13, SQL Server 2025 Express, Microsoft ODBC Driver 18 for SQL Server, and `sqlcmd`. Extract the submission ZIP and open PowerShell in the project folder containing `09_Frontend`.

### 1. Connect to SQL Server

```powershell
$env:SHOWROOM_SERVER = '.\SQLEXPRESS'
$env:SHOWROOM_DATABASE = 'SmartShowroom_24I2126'
sqlcmd -S $env:SHOWROOM_SERVER -E -C -b -Q 'SELECT @@VERSION;'
```

If your SQL Server instance has a different name, replace `.\SQLEXPRESS` with that name. The project uses Windows authentication. Run the database setup with a Windows account that can create the database and its objects.

### 2. Create and Seed the Database

Run this step once on a fresh installation. If the project database is already installed and contains demo data, skip this step.

```powershell
sqlcmd -S $env:SHOWROOM_SERVER -E -C -I -b -i '04_SQL\ddl.sql,08_Indexing\indexes.sql,04_SQL\dml.sql,06_Triggers\triggers.sql,07_Views\views.sql,05_Transactions\transactions.sql'
```

The setup creates `SmartShowroom_24I2126`, builds the indexes before loading the sample data, and installs the triggers, views, database roles, and stored procedures. To run the example SQL queries after setup:

```powershell
sqlcmd -S $env:SHOWROOM_SERVER -E -C -I -b -d $env:SHOWROOM_DATABASE -i '04_SQL\queries.sql'
```

### 3. Install Python Dependencies and Configure Accounts

```powershell
py -3.13 -m venv .venv
.\.venv\Scripts\python.exe -m pip install -r .\09_Frontend\requirements.txt
.\.venv\Scripts\python.exe -B .\Extras\configure_demo_accounts.py
```

Enter the five passwords listed in the **Demo Accounts** table when prompted. If the `py` launcher is unavailable and `python --version` reports Python 3.13, use `python -m venv .venv` for the first command.

The Windows account that runs Flask needs database access and permission to impersonate `App_Gateway`, `App_Admin`, `App_Sales`, `App_Workshop`, `App_Inventory`, and `App_Finance`. If using a separate runtime account, have the database owner grant `IMPERSONATE` on each of those database users.

### 4. Start the Frontend

From the project folder, in the same PowerShell window:

```powershell
& '.\09_Frontend\Start Showroom.cmd'
```

The launcher opens the app at [http://127.0.0.1:5000/](http://127.0.0.1:5000/) by default. If it uses a different port, open the address shown in PowerShell. Keep the launcher window open during the demo.

For later demo sessions, open PowerShell in the project folder and run:

```powershell
$env:SHOWROOM_SERVER = '.\SQLEXPRESS'
$env:SHOWROOM_DATABASE = 'SmartShowroom_24I2126'
& '.\09_Frontend\Start Showroom.cmd'
```

## Demo Walkthrough

1. **Sales Consultant** creates an inquiry, assigns a consultant, schedules and completes a test drive, and reserves a vehicle.
2. **Finance Officer** records payment and shows the generated invoice.
3. **Sales Consultant** completes delivery and shows the updated booking status.
4. **Workshop Manager** opens and completes an after-sales service job.
5. **Inventory Manager** requests an inter-branch transfer. **Administrator** approves it, and **Inventory Manager** executes it.
6. **Administrator** opens the MIS dashboard, applies a filter, and drills down to a matching record.

For the full walkthrough, see [Demo.md](12_Demo/Demo.md).

## Tests

Run the Flask regression suite from the project folder:

```powershell
.\.venv\Scripts\python.exe -B -m unittest discover -s Extras/tests -v
```


--------------------------Finally if you run again-------------------------------
Set-Location -LiteralPath 'C:\Users\Hp\Desktop\24I-2072_24I-2119_24I-2126\24I-2126_24I-2119_24I-2072'
$env:SHOWROOM_SERVER = '.\SQLEXPRESS'
& '.\09_Frontend\Start Showroom.cmd'


1. Before submitting, get the latest inquiry ID.
sqlcmd -S '.\SQLEXPRESS' -E -C -b -d 'SmartShowroom_24I2126' -Q "SELECT MAX(Inquiry_Id) AS StartingId FROM dbo.INQUIRY;"
2. Submit requests from the public form. Try Test Drive, Purchase, Trade-in, Service Appointment, and Booking Request. Write down each receipt number.

3. Query the new records. If Step 1 returned 100015, run this. Otherwise replace 100015 with the number you got.
sqlcmd -S '.\SQLEXPRESS' -E -C -b -d 'SmartShowroom_24I2126' -Q "SELECT Inquiry_Id, Inquiry_Type, Status, Branch_Id, Model_Id, Inquiry_At FROM dbo.INQUIRY WHERE Inquiry_Id > 100015 ORDER BY Inquiry_Id;"
Match each receipt number to a row. Fresh requests should show New. You can also find each one under sales → Lead Pipeline → Lead ID.

--------------------------------------------------------------------------------------


For SQL transaction, role, workflow, and browser tests, follow [the integration test instructions](Extras/tests/README.md). These tests need a separate, disposable `SmartShowroom_Test` database because they create test records and change test account passwords. See the [submission verification report](Extras/test_reports/submission-verification.md) for test coverage and known gaps.

## Submission Contents

| Folder | Contents |
|---|---|
| `01_ERD` | Entity relationship diagram |
| `02_Schema` | Relational schema |
| `03_Normalization` | Normalization report |
| `04_SQL` | DDL, sample data, and example queries |
| `05_Transactions` | Stored procedures and transaction report |
| `06_Triggers` | Trigger definitions and use cases |
| `07_Views` | Role-specific and reporting views, with latency comparison |
| `08_Indexing` | Index definitions and performance report |
| `09_Frontend` | Flask app, templates, static assets, launcher, and screenshots |
| `10_Design_Rationale` | Design decisions and trade-offs |
| `11_MIS_Reports` | Report and drill-down screenshots |
| `12_Demo` | Live demonstration walkthrough |
| `Extras` | Test scripts, verification evidence, and viva preparation |





