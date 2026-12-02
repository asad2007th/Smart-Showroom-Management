# End-to-end integration

Flask test clients authenticated in all five roles against SQL Server. A public visitor filed a request. Sales created and assigned a staff inquiry, contacted the customer, completed a test drive and reserved an available vehicle. Finance paid the balance and obtained an invoice. Sales delivered the vehicle. Workshop opened and completed a job. Administrator opened the five MIS reports and audit trail. Inventory menu and pages were checked in Flask, with transfer and receiving workflows checked separately in SQL.

Direct database assertions checked inquiry, booking, vehicle, invoice and service job after the workflow. The exact IDs are recorded in the evidence. The UI has no user or branch creation flow and no dedicated payment plan.

[Flask and database workflow evidence](app-verification.json)
