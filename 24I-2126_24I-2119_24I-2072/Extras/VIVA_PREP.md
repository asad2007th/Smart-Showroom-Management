# Viva preparation

Smart Car Showroom Management System · Aurel Motor Group

Practice explaining each answer in your own words. Each group member should be able to follow the demo and explain the database results.

## 1. ERD

The entity relationship diagram shows the people, assets and events the showroom tracks. A relationship connects records, and cardinality tells you how many records can be linked.

1. **What is an entity?** A person, object or event worth its own records, such as CUSTOMER or BOOKING.
2. **How do you spot an entity, attribute and relationship?** A rectangle is an entity, an oval is an attribute, and a diamond describes a link.
3. **What do 1 and N mean?** One and many. A branch can have many vehicles, and a vehicle has one current branch.
4. **What does 0..1 mean?** The related record is optional and there can be at most one.
5. **How are primary and foreign keys shown?** A primary key is underlined. A foreign key has an FK label and points to a related entity.
6. **Why are VEHICLE and VEHICLE_MODEL separate?** Many VINs share the same make, model and variant. Each car has its own branch, condition and status.
7. **Why is ROLE_PERMISSION drawn separately?** Each role has many permissions and each permission can belong to many roles.
8. **Why separate an inquiry from a booking?** Many leads never book. A booking confirms an actual reservation for an identified vehicle.

## 2. Relational schema

The relational schema converts the ERD into tables, columns and data types. A primary key uniquely identifies a row. A foreign key requires a related row to exist.

1. **What does a foreign key arrow show?** It points from a reference column to the table and key that hold its permitted values.
2. **What is the natural key of a car?** Its VIN. Vehicle_Id is a shorter internal key and VIN still has a UNIQUE constraint.
3. **Is a foreign key always required?** It may allow NULL. A new inquiry, for example, can have no assigned consultant.
4. **Why does inventory have a unique branch and item pair?** There should be one current stock count for each item at each branch.
5. **How does an invoice link to a payment?** INVOICE stores Payment_Id as a foreign key with a uniqueness rule.
6. **Why can a payment link to a booking or a job?** The same payment table handles vehicle receipts and service billing. A check constraint requires exactly one target.
7. **Why does ALLOCATION have a composite foreign key?** It requires the Booking_Id and Vehicle_Id combination to match the booked chassis.
8. **What are the dashed boxes in the diagram?** They show the referenced table and key. The complete table is drawn on its own subject page.

## 3. Normalization

Normalization gives each fact a clear home. A functional dependency means one field or group of fields determines another field.

1. **What does Customer_Id determine?** One customer's names, CNIC, phone, email and loyalty tier.
2. **What does first normal form require?** Each cell contains a single value. Store each issued part or payment on its own row.
3. **What does second normal form remove?** A fact depending on only one part of a multi-column key.
4. **What is the inventory example of a partial dependency?** Branch_Name depends only on Branch_Id, while quantity depends on both branch and item.
5. **What does third normal form remove?** A dependency through another non-key field, such as copying customer phone into INQUIRY.
6. **Why keep the agreed price in BOOKING?** It is the price agreed for that specific booking. The catalogue price can change later.
7. **What is a candidate key?** A minimal set of columns that can identify a row, such as VIN or Vehicle_Id.
8. **What is BCNF?** Every determinant in a nontrivial dependency must be a candidate key or contain one. CUSTOMER and VEHICLE meet this for their stated dependencies.

## 4. SQL implementation

DDL defines tables and rules. DML adds or changes data. Queries read and summarize the data. The project runs on Microsoft SQL Server.

1. **What does GO do?** It tells sqlcmd or SQL Server Management Studio to send the preceding statements as one batch.
2. **Why use DECIMAL for money?** It stores exact decimal values, so amounts do not gain floating-point rounding errors.
3. **What do CHECK and UNIQUE enforce?** CHECK tests a value or combination. UNIQUE blocks duplicate entries such as VIN or payment reference.
4. **How is the performance dataset produced?** Cross join five lists of the digits 0 to 9 to make a list of 100,000 numbers, then use it in inserts.
5. **How many rows does the seed make?** 10,014 vehicles, 100,012 inquiries and 100,000 transaction history entries.
6. **Why use LEFT JOIN for optional data?** It keeps the main row when there is no related consultant or payment.
7. **Where is a subquery used?** The slower-leads query compares each lead's response time with the average of all recorded replies.
8. **How do we count completed sales by model?** Group the confirmed sale records by the branch and model, then use COUNT and SUM.

## 5. Transaction handling

A transaction groups changes so that they either all succeed or all roll back. A lock makes concurrent work wait for a row being changed.

1. **Which three operations are demonstrated?** Reserve a vehicle, assign a consultant, and record a payment plus invoice.
2. **What is atomicity?** All changes in the group succeed together or they are undone together.
3. **What does READ COMMITTED mean?** An ordinary read sees committed rows. The booking procedure also locks the selected vehicle for the pending change.
4. **Why use UPDLOCK for a booking?** The transaction intends to change that chassis. A competing booking waits before trying to reserve it.
5. **What happened in the two-session test?** The first session reserved and committed. The second session waited, then received error 51113 and rolled back.
6. **How was payment rollback demonstrated?** We forced an invoice-number collision after payment insertion. The payment row disappeared on rollback, and the vehicle stayed reserved.
7. **Where are failed operations recorded?** The procedure writes Rolled Back in TRANSACTION_LOG after undoing the failed work.
8. **What links the reservation and sale?** ALLOCATION ties the reservation to one booking and vehicle. The sale checks that allocation and full net payment.

## 6. Triggers

A trigger is SQL that runs when table data changes. It keeps key rules in the database even when data changes through an approved procedure.

1. **Which trigger reserves vehicle stock?** TR_BOOKING_Vehicle creates the allocation and changes the vehicle status when a valid booking is created.
2. **How does a consultant become busy?** TR_INQUIRY_Status records activity and changes status when a lead is contacted.
3. **When does parts quantity decrease?** When a part is issued to an active job, through TR_SERVICE_PART_Issue.
4. **What happens when a part is marked consumed?** Its status and timestamp change. Stock was already reduced when the part was issued.
5. **What causes a low-stock alert?** Quantity falls below the reorder threshold. It clears when available stock reaches the threshold again.
6. **How does a stock transfer get blocked before approval?** TR_TRANSFER_Stock requires an Approved request of the correct type and origin before moving stock.
7. **What does the payment audit trigger record?** The payment ID, action, actor, amount and time. The audit row rolls back with a failed payment.
8. **Which other changes have approval gates?** Discounts above 2%, refunds, and procurement above PKR 250,000.

## 7. Views and latency

A view is a saved SELECT query. It can present the information a role needs and hide sensitive fields or simplify a repeated join.

1. **Why would Sales query V_VEHICLE_STOCK?** It shows what can be sold without giving Sales the purchase cost or gross margin.
2. **What do finance users see for lease details?** The bank name and a masked reference that shows only the final four characters.
3. **What is data masking?** Showing only a safe part of sensitive information, such as the last four characters of a CNIC or lease reference.
4. **How were views timed?** Run the equivalent view and base-table queries nine times on the same data and compare minimum, average and maximum latency.
5. **What makes a comparison fair?** Both queries return the same columns and rows, use the same filters, and are timed with the same measurement method.
6. **Did the ordinary view make these queries faster?** The measured average was slightly higher for the views in this run. SQL Server can expand an ordinary view into its underlying query.
7. **Why is V_BOOKINGS still useful?** It gives a reusable balance and payment calculation with one place to apply the rules.
8. **How did we show costs were restricted?** The Sales database user could read its view but received permission error 229 for base costs and the margin view.

## 8. Indexes and performance

An index keeps an ordered copy of selected key columns to speed up lookups. It also uses space and must be updated when indexed data changes.

1. **Which composite index helps a vehicle lookup?** IX_VEHICLE_ModelBranchStatus on Model_Id, Branch_Id and Status.
2. **Why do the column positions matter?** SQL Server can use the leading columns to locate the matching portion of the index.
3. **What is a seek?** The database uses the index key to locate a narrower range of records.
4. **What is a scan?** The database reads a large portion of a table or index to find the needed records.
5. **How did we collect actual execution plans?** Run the real queries with SET STATISTICS XML ON and save SQL Server's returned plans.
6. **Why did the available-stock value query still scan?** Almost every generated vehicle was Available and the query also needed Purchase_Cost.
7. **How did we measure write overhead?** Compare nine batches of 1,500 inserts and branch updates before and after optional indexes, then roll the batches back.
8. **Why keep a unique constraint even if its index is redundant for a benchmark?** The constraint prevents invalid data. The performance experiment removes only the optional indexes.

## 9. Frontend and access control

The browser displays the dashboard, Flask checks the login and permissions, and SQL Server applies database-level grants. The application only listens locally.

1. **Where can customers submit a request?** The staff sign-in screen links to a public customer form for inquiries and booking requests.
2. **Why do roles see different pages?** Each role is assigned permissions for its work, and those permissions control its menu and server checks.
3. **How are passwords stored?** Argon2 stores a salted password hash. A hash is a one-way check value used to verify a password.
4. **What is a session?** A signed browser cookie that identifies the current login to the server. Login is required for staff screens.
5. **What is a CSRF token?** A value stored with the session and checked on form submissions to stop another site from submitting actions as that user.
6. **How does Python pass form data to SQL?** Values are sent as parameters. The query text and data are handled separately.
7. **How does live inventory refresh?** The browser asks for updated stock about every ten seconds while the inventory screen is open.
8. **What happens when someone opens a forbidden screen directly?** Flask denies access, and the database user also lacks the grants needed for protected data.

## 10. Design rationale

The report ties design decisions to showroom operations and test results. It also explains the trade-off between read speed, write cost and protection of records.

1. **Why keep both APPROVAL_REQUEST and APPROVAL_HISTORY?** The request holds the current status. History preserves each decision or execution event.
2. **Why include an invoice for an advance?** Every recorded receipt gets a traceable invoice entry. The balance stays open until enough money has been collected.
3. **Why use both database and app permissions?** The app guides users through allowed actions, and SQL Server controls what the connection can read or run.
4. **Why use a separate transaction log and audit log?** The transaction log shows success or rollback. The audit log identifies committed actions, actors and timestamps.
5. **Why keep workshop bays separate from jobs?** A bay is a resource that can serve many jobs over time, with at most one active job at a time.
6. **How does load balancing pick a bay?** It chooses an available bay in a workshop with a lower occupied share and prefers the pickup branch when loads tie.
7. **Why keep several small role views?** Each role gets familiar fields and consistent calculations, with sensitive columns omitted where appropriate.
8. **What numbers support the indexing choice?** The report shows measured latency and logical reads for the composite vehicle lookup and the transaction time window.

## 11. MIS reports

A management information system report turns stored rows into summaries that help managers make decisions. Drill-down means opening the records behind a summary.

1. **Which five report areas are available?** Sales, stock, leads, finance and approvals.
2. **How is the sale total calculated?** Add the agreed prices less discounts for confirmed sales grouped by branch or model.
3. **How is stock utilisation shown?** The report divides reserved and sold or delivered records by all recorded vehicles for that branch and model.
4. **What does lead response time mean?** The minutes from inquiry to first contact. An uncontacted lead has no response time yet.
5. **What does delivery time mean?** The lead report measures inquiry to delivery. The sales report measures booking to delivery.
6. **What can branch filters do?** They narrow summary calculations and matching records to the chosen branch.
7. **How is the finance net movement found?** Add payments and other positive receipts and subtract refunds, recorded expenses and received procurement costs.
8. **How can you check the numbers behind a report?** Click a linked model, branch, status or record ID to narrow the details, then compare the visible rows.

## 12. Demo and overall integration

The live demo follows one customer from a new inquiry to after-sales service. The integration check records real outputs from both the app and the database.

1. **What starts the demonstration?** A new purchase inquiry with a branch, model, source and lead priority.
2. **When does the lead enter Negotiation?** When its scheduled test drive is marked Completed.
3. **When is the chassis reserved?** When a valid lead in Negotiation is booked and its vehicle is still available.
4. **When is a car marked Sold?** When net receipts reach the agreed price after the discount and the booking owns the active reservation.
5. **What must be true before delivery?** The booking is Sold and fully paid, and the chassis is at the pickup branch.
6. **What is added at delivery?** A warranty record and a first-service reminder.
7. **Which account starts the after-sales job?** The Workshop Manager. An Administrator can also run its procedure.
8. **How do you prove the app and database agree?** Compare the lead, booking, invoice and service job IDs across the screens, real integration output and database logs.

