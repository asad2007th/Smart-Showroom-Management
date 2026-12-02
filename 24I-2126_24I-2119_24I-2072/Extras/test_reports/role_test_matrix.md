# Role and page access matrix

Every entry below was exercised against live SQL through Flask. Allow means HTTP 200 with a title. Deny means HTTP 403.

| Page | Administrator | Sales Consultant | Workshop Manager | Inventory Manager | Finance Officer |
| --- | --- | --- | --- | --- | --- |
| dashboard | Allow | Allow | Allow | Allow | Allow |
| leads | Allow | Allow | Deny | Deny | Deny |
| drives | Allow | Allow | Deny | Deny | Deny |
| bookings | Allow | Allow | Deny | Deny | Deny |
| inventory | Allow | Allow | Allow | Allow | Deny |
| procurement | Allow | Deny | Deny | Allow | Deny |
| workshop | Allow | Deny | Allow | Deny | Deny |
| finance | Allow | Deny | Deny | Deny | Allow |
| approvals | Allow | Allow | Deny | Allow | Allow |
| reports | Allow | Allow | Allow | Allow | Allow |
| audit | Allow | Deny | Deny | Deny | Deny |

## Action permissions

| Action family | Administrator | Sales | Workshop | Inventory | Finance |
| --- | --- | --- | --- | --- | --- |
| Inquiry, consultant, trade-in, drive, booking, discount | Allowed | Allowed | Denied | Denied | Denied |
| Transfers, procurement, receiving | Allowed | Denied | Denied | Allowed | Denied |
| Service jobs, parts, reminders | Allowed | Denied | Allowed | Denied | Denied |
| Payment, expense, budget, insurance, refund | Allowed | Denied | Denied | Denied | Allowed |
| Decide approval | Allowed | Denied | Denied | Denied | Allowed where type permits |
| Execute approval | Allowed | Denied | Denied | Transfer and procurement | Discount and refund |

Denied action pairs were sent to Flask directly. Allowed entries summarize the configured permissions. Successful mutations were tested for the workflows listed in the CRUD report. SQL additionally validates the approval type and workflow state.

All five SQL personas could read their representative views. SQL Server permission metadata reported no payment, invoice, audit log or transaction log deletion grant and no user-update grant for all five. Branch filters are present, with no general branch-level enforcement.

[Flask evidence](app-verification.json) ? [SQL evidence](database-verification.json) ? [CRUD report](crud_operation_report.md)
