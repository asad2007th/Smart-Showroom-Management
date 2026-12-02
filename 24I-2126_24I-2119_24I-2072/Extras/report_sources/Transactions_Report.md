# Transaction handling report

Smart Car Showroom Management System · Aurel Motor Group

## Purpose and method

Three stored procedures were tested on SQL Server 15.0.2000.5. The verification script made live database calls and retained the results in Extras/evidence/database-verification.json. Each procedure uses READ COMMITTED. A read under this setting sees committed data. UPDLOCK asks for an update lock on the record being changed, and ROWLOCK asks SQL Server to lock at row level. The lock stays in place until the transaction ends.

On success the procedures log the work and run COMMIT. On errors they run ROLLBACK and record the failure in a separate log entry. The booking, allocation, lead, vehicle, payment and invoice changes participate in their parent transaction.

## Vehicle reservation and concurrent booking

Two real SQL Server connections attempted to reserve the same VIN AUCC976DACDF234C8 for different leads. Session 53 held its transaction open after reserving the vehicle. Session 54 attempted the same chassis while the first transaction was still open. A third connection observed LCK_M_U, SQL Server's wait for an update lock. Session 53 committed, and session 54 was rejected.

```text
Session 53, lead 130018: COMMIT, booking 9
Session 54, lead 130019: LCK_M_U, then error 51113
This chassis is already reserved, sold or unavailable.
Second call elapsed: 10.3 ms. Booking count for VIN: 1.
```

| Field | Before | After commit |
| --- | --- | --- |
| Vehicle status | Available | Reserved |
| Booking status | No booking | Reserved |
| Allocation | No allocation | Active |
| Winning inquiry status | Negotiation | Booked |

## Consultant assignment and availability

Lead 130020 started with no consultant. Assign_Consultant returned consultant 5. The inquiry and activity records changed in the same transaction. Subsequent steps recorded the lifecycle below.

| Step | Inquiry stage | Consultant status |
| --- | --- | --- |
| Before assignment | New | Unassigned |
| Assignment committed | New | Assigned |
| First contact | Contacted | Busy |
| Lead closed | Lost | Completed |
| Returned to pool | Lost | Available |

## Payment and invoice

A test deliberately occupied the next invoice number so invoice creation failed after the payment insert. The test then restored the original invoice number and retried the same payment successfully.

```text
Forced error 2627: invoice number already exists.
After rollback: 0 payments with the submitted reference.
Transaction log: Rolled Back at 2026-11-25 18:44:33.
After retry: payment 12, invoice INV-AUR-1012, PKR 5,810,000.00.
```

| Field | Before payment | After forced rollback | After retry and commit |
| --- | --- | --- | --- |
| Booking status | Reserved | Reserved | Sold |
| Vehicle status | Reserved | Reserved | Sold |
| Payment row for request | 0 | 0 | 1 |
| Invoice for request | None | None | INV-AUR-1012 |

After handover, the booking and chassis recorded Delivered, and the allocation was Fulfilled.

## Captured transaction log

The following captures are from the live Administrator Audit trail. Each panel filters by the procedure operation and reads the real SQL transaction log.

### Vehicle reservation

![Reservation outcomes](../evidence/transaction-reserve.png)

### Consultant assignment

![Consultant assignment outcomes](../evidence/transaction-assignment.png)

### Payment and invoice

![Payment outcomes](../evidence/transaction-payment.png)

## Conclusion

One booking won the race for the VIN. Assignment changed both linked records, and the forced failure left no partial payment or invoice.
