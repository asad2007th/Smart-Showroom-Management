# Aurel Motor Group web app

Double-click `Start Showroom.cmd` in this folder to start the app and open it in your browser. Keep the launcher window open. The root README lists the setup steps and how to configure passwords for the five staff accounts. HTML files in `templates` are source files. Open the address shown by the launcher to sign in or submit a customer request.

| File | Purpose |
| --- | --- |
| app.py | Sessions, sign-in, permission checks, page and form routes |
| Start Showroom.cmd | Windows launcher that starts the app and opens it in the browser |
| database.py | Opens a SQL Server connection and passes values as query parameters |
| actions.py | Defines form fields, validates input and selects the procedure for each action |
| pages.py | Loads role dashboards, tables, filters, charts and form choices |
| templates and static | Dashboard and login interface, JavaScript, styles and local showroom image |
| screenshots | Screenshots captured from the running app |

The inventory, leads and workshop tables refresh every 10 seconds. In MIS reports, choose an area and apply filters. Select a linked value to drill down to its matching records. The Finance report is available to Finance and Administrator accounts.

The sign-in page links to a public form for inquiries and booking requests. This form creates a new lead. A consultant confirms the vehicle reservation through the staff workflow.

The app listens on your computer only. Set `SHOWROOM_SERVER` to use a different project SQL Server instance, `SHOWROOM_PORT` to change the port, or `SHOWROOM_SECRET` to keep sessions across restarts.

