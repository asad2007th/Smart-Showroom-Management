# CRUD and workflow coverage

| Module | Verified scope | Status |
| --- | --- | --- |
| Inquiries, leads and drives | Public and staff creation, lookup, assignment, contacted, scheduled and completed | PASS |
| Booking and vehicle | Reserve, reject concurrent duplicate, payment changes sale state, delivery persists | PASS |
| Finance and invoices | Record payment, invoice, rollback when invoice fails, approved refund, expense audit | PASS |
| Parts and inventory | Approved vehicle and parts transfers, stock receiving, low-stock alerts, reject negative parts stock | PASS |
| Workshop | Create, view, complete, parts issue and consumption | PASS |
| Approvals | Approval and execution plus SQL history | PASS |
| User, branch and catalog CRUD | Frontend management screens and general-purpose CRUD absent. SQL seed and privileged credential provisioning exist. | NOT IMPLEMENTED |
| Payment plans | Installment and Lease exist as payment methods. A dedicated schedule and payment-plan CRUD are absent. | NOT IMPLEMENTED |
| Audit and financial deletion | No staff deletion action. SQL permission metadata showed no relevant DELETE grant for any of the five personas. | PASS for permission metadata |
| Other actions | Budget, reminder, insurance, trade-in, some cancellations and all field combinations lack fresh automated coverage | NOT TESTED |
