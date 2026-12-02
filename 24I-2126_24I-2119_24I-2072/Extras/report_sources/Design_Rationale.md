# Design rationale

Smart Car Showroom Management System · Aurel Motor Group

## Data design

An inquiry records interest, a test drive records an appointment, and a booking reserves a specific VIN. VEHICLE_MODEL holds shared details, and VEHICLE holds the chassis, branch and status. INVENTORY stores a count per branch and item. Service bays represent workshop capacity, and jobs track each visit. Delivery creates the warranty and first-service reminder.

Each payment links to a booking or service job and has one invoice. BOOKING saves the agreed price. Approval history records the actor and decision at each stage. The audit log traces actions, and the transaction log includes rollbacks.

## Transactions and permissions

Booking locks the selected vehicle before creating a reservation. Related changes commit together for booking, assignment and payment. SQL Server recorded LCK_M_U, a wait for an update lock, and created one booking for the shared VIN. A forced invoice collision left zero matching payment rows after rollback.

The app checks permissions after Argon2 sign-in. SQL Server grants each role its own views and procedures. Sales cannot read base costs or margins. Allowed views mask customer and lease identifiers.

## Automation and approvals

Triggers update related status, stock and audit records. A part is deducted when issued, and consumption records its use. Transfers and refunds require approval, as do discounts above 2% and procurement above PKR 250,000. Workshop routing uses available bays and the occupied share at each workshop.

## Views and indexes

Ordinary views reuse joins and restrict sensitive fields. The available-stock view averaged 2.968 ms and its table query averaged 2.322 ms. Both returned the same rows.

The model/branch/status index took the selective vehicle query from 2.260 to 0.606 ms and 115 to 5 logical reads. The transaction time index cut reads from 1,171 to 72. A broad stock total kept its scan. Optional indexes raised average time for a 1,500-row insert from 74.161 to 137.545 ms because SQL Server also maintained the indexes.

## Verified app integration

The public form created request 130022. The staff flow moved inquiry 130023 through drive 5, booking 10, invoice INV-AUR-1013, delivery, and completed service job 7. The app verified five roles and five MIS areas.

## Conclusion

SQL Server protects coordinated changes across stock, sales, finance and approvals. The web app presents the approved operations and shows the live results by role.
