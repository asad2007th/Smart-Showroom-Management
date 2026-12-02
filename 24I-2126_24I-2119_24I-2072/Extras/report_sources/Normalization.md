# Normalization

Smart Car Showroom Management System · Aurel Motor Group

## Purpose

Normalization keeps each fact in one place. A primary key identifies a row. A functional dependency such as Booking_Id → Vehicle_Id means one booking ID determines exactly one vehicle ID.

## Starting records and keys

The starting sales sheet mixed customer, branch, model and booking details with lists of test drives and payments. The workshop sheet stored several issued parts in a job cell. Repeating branch and item details on each stock row made updates harder.

### First normal form

Keep one value per field. Give each test drive, payment, approval event and issued part its own row. Split customer name into Fname and Lname. SERVICE_PART connects each issued part to its job.

### Second normal form

In a stock sheet keyed by (Branch_Id, Item_Id), quantity and reorder level depend on the full pair. Branch_Name depends only on Branch_Id. SKU, Item_Name and Unit_Cost depend only on Item_Id. Put those details in BRANCH and STOCK_ITEM. INVENTORY keeps one row per branch and item. ROLE_PERMISSION likewise stores the pair of keys, with labels in ROLE and PERMISSION.

### Third normal form

Inquiry_Id determines Customer_Id, which determines the name, CNIC and phone. Move those fields to CUSTOMER. Use separate model and branch tables. Keep the invoice amount in PAYMENT, and find a service job's branch through its assigned bay and workshop. BUDGET stores the limit, while actual spending comes from finance records.

### BCNF where applicable

CUSTOMER has candidate keys Customer_Id and CNIC. VEHICLE has Vehicle_Id and VIN. Each determines its whole row. VEHICLE_MODEL, INVENTORY and BUDGET also enforce the listed keys. ALLOCATION repeats Vehicle_Id to enforce one active reservation per car. A two-column foreign key ensures this value matches its booking.

<!-- page break -->

## Main dependencies

| Table | Determinant | Facts determined |
| --- | --- | --- |
| CUSTOMER | Customer_Id or CNIC | Fname, Lname, Phone, Email, Loyalty_Tier |
| INQUIRY | Inquiry_Id | Customer_Id, Branch_Id, Model_Id, Consultant_Id, type, source, priority, status and times |
| VEHICLE_MODEL | Model_Id or (Make, Model_Name, Variant) | Category, Low_Stock_Level |
| VEHICLE | Vehicle_Id or VIN | Model_Id, Branch_Id, colour, type, model year, prices, received date and status |
| BOOKING | Booking_Id or Reference | Inquiry_Id, Vehicle_Id, Pickup_Branch_Id, agreed price, discount, status and dates |
| INVENTORY | Inventory_Id or (Branch_Id, Item_Id) | Quantity, Reorder_Level, Received_Date |
| SERVICE_JOB | Job_Id | Booking_Id, Bay_Id, type, priority, status, dates, quote and notes |
| PAYMENT | Payment_Id or Reference | Booking_Id or Job_Id, collector, amount, method and payment details |
| INVOICE | Invoice_Id, Invoice_No or Payment_Id | Issue time and reference to the recorded payment |
| APPROVAL_REQUEST | Approval_Id | Action_Type, branch, requester, reason, state, decision maker and dates |
| BUDGET | Budget_Id or (Branch_Id, Budget_Year, Budget_Month) | Limit_Amount |

## Final tables by area

| Area | Tables |
| --- | --- |
| Branch and access | BRANCH, ROLE, PERMISSION, ROLE_PERMISSION, APP_USER, SALES_CONSULTANT |
| Customer and lead | CUSTOMER, INQUIRY, CONSULTANT_ACTIVITY, TEST_DRIVE, TRADE_IN_VALUATION |
| Sales | VEHICLE_MODEL, VEHICLE, BOOKING, ALLOCATION, WARRANTY, INSURANCE, SERVICE_REMINDER |
| Stock and approvals | STOCK_ITEM, PART, ACCESSORY, INVENTORY, STOCK_ALERT, INVENTORY_TRANSFER, APPROVAL_REQUEST, APPROVAL_HISTORY, DISCOUNT_REQUEST |
| Workshop | WORKSHOP, SERVICE_BAY, SERVICE_JOB, SERVICE_PART |
| Finance and monitoring | PAYMENT, INVOICE, REFUND, EXPENSE, PROCUREMENT_ORDER, BUDGET, AUDIT_LOG, TRANSACTION_LOG |

## Conclusion

Each event has a separate row and each shared customer, vehicle, branch, part or payment is referenced by its key. Database constraints preserve the dependencies shown in the diagrams.
