# Database triggers report

Smart Car Showroom Management System · Aurel Motor Group

## Purpose

Triggers run automatically when table rows change. These tests called live SQL procedures and deliberately attempted several forbidden changes. The raw before, after and error values are in Extras/evidence/database-verification.json.

## Status and stock

| Trigger and use case | Before | Measured outcome |
| --- | --- | --- |
| TR_INQUIRY_Status on assignment and first contact | Lead 130020 had no consultant | Consultant 5 became Assigned, then Busy. Closing the lead recorded Completed. |
| TR_BOOKING_Vehicle on reserve, sale and delivery | VIN AUCC976DACDF234C8 was Available | Vehicle reached Reserved, then Sold after full payment, then Delivered. An unpaid sale failed with 51005. Rebooking the sold VIN failed with 51113. |
| TR_VEHICLE_Stock on model availability | Trial model threshold was 2 | An alert opened with 1 vehicle available and cleared when 2 were available. |
| TR_SERVICE_PART_Issue on part issue | Inventory 10 had 49 items | Excess issue failed with 51009. A valid issue of 45 left 4. Completion changed the issue to Consumed with the same stock count. |
| TR_INVENTORY_Alert on part stock | Count 49, reorder threshold 5 | Stock 4 triggered an open alert with threshold 5. |
| TR_TRANSFER_Stock on branch movement | Vehicle at branch 1. Item stocks 11 and 17. | Pending vehicle move failed with 51010. After approval, branch became 2. The parts transfer left 10 and 18 items. |

<!-- page break -->

## Approval gates

| Rule | Before | Measured outcome |
| --- | --- | --- |
| Discount over 2%, TR_BOOKING_Vehicle | Direct discount attempt failed with 51004 | Request began Pending. After approval it was Executed and PKR 190,000.00 was applied. |
| Refund, TR_REFUND_Approval | Direct refund failed with 51015 | Authorized execution produced Refunded, PKR 5,000.00. |
| Procurement over PKR 250,000, TR_PROCUREMENT_Receipt | Direct receipt failed with 51018. Stock was 4. | Approved receipt produced Received and stock rose to 49. The approval became Executed. |
| TR_APPROVAL_History on decision and execution | New transfer request, no earlier history | Pending by user 4, Approved by user 1, Executed by user 4. Audit entries were created for all three events. |

## Audit triggers

| Trigger and use case | Before | Measured outcome |
| --- | --- | --- |
| TR_PAYMENT_Audit on financial receipt | No audit row for the new payment | Created at 2026-11-25 18:44:33, payment 12, PKR 5810000.00. |
| TR_EXPENSE_Audit on transport expense | 0 entries for the new expense | Created at 2026-11-25 18:44:34, type Transport. |

## Conclusion

The database propagated valid changes to allocations, availability, inventory and logs. The deliberate invalid changes were rejected by SQL Server.
