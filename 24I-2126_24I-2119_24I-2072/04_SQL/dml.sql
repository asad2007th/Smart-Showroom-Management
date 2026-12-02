USE SmartShowroom_24I2126;
GO

-- Branches and roles
INSERT INTO BRANCH (Branch_Name, City, Address, Warehouse_Code) VALUES
('Capital Studio', 'Islamabad', 'Plot 17, Sector I-9', 'ISB-W01'),
('Gulberg Motors', 'Lahore', 'Block C, Gulberg III', 'LHE-W01'),
('Harbour Showroom', 'Karachi', 'Plot 22, Clifton Block 4', 'KHI-W01'),
('Twin Cities Annex', 'Rawalpindi', 'Main Peshawar Road, Westridge', 'RWP-W01');

INSERT INTO ROLE (Role_Name) VALUES
('Administrator'), ('Sales Consultant'), ('Workshop Manager'), ('Inventory Manager'), ('Finance Officer');

INSERT INTO PERMISSION (Permission_Code, Permission_Name) VALUES
('lead.read', 'Read leads'), ('lead.write', 'Manage leads and bookings'),
('stock.read', 'Read stock'), ('stock.write', 'Manage stock and procurement'),
('workshop.read', 'Read workshop jobs'), ('workshop.write', 'Manage workshop jobs'),
('finance.read', 'Read financial records'), ('finance.write', 'Record financial entries'),
('approval.read', 'Read approval queue'), ('approval.decide', 'Decide approval requests'),
('report.read', 'Read MIS reports'), ('audit.read', 'Read audit records');

INSERT INTO ROLE_PERMISSION (Role_Id, Permission_Id)
SELECT 1, Permission_Id FROM PERMISSION;
INSERT INTO ROLE_PERMISSION (Role_Id, Permission_Id)
SELECT 2, Permission_Id FROM PERMISSION WHERE Permission_Code IN ('lead.read','lead.write','stock.read','approval.read','report.read');
INSERT INTO ROLE_PERMISSION (Role_Id, Permission_Id)
SELECT 3, Permission_Id FROM PERMISSION WHERE Permission_Code IN ('workshop.read','workshop.write','stock.read','report.read');
INSERT INTO ROLE_PERMISSION (Role_Id, Permission_Id)
SELECT 4, Permission_Id FROM PERMISSION WHERE Permission_Code IN ('stock.read','stock.write','approval.read','report.read');
INSERT INTO ROLE_PERMISSION (Role_Id, Permission_Id)
SELECT 5, Permission_Id FROM PERMISSION WHERE Permission_Code IN ('finance.read','finance.write','approval.read','approval.decide','report.read');
GO

-- Demo accounts stay disabled until passwords are configured.
INSERT INTO APP_USER (Username, Full_Name, Password_Hash, Role_Id, Branch_Id, Is_Active) VALUES
('admin', 'Noor Zaman', 'Setup required', 1, 1, 0),
('sales', 'Hira Naqvi', 'Setup required', 2, 1, 0),
('workshop', 'Daniyal Sheikh', 'Setup required', 3, 1, 0),
('inventory', 'Mahnoor Ansari', 'Setup required', 4, 1, 0),
('finance', 'Sarmad Rafiq', 'Setup required', 5, 1, 0),
('sales.lahore', 'Zimal Abbas', 'Setup required', 2, 2, 0),
('sales.karachi', 'Aliyan Dar', 'Setup required', 2, 3, 0),
('sales.rawalpindi', 'Anum Farid', 'Setup required', 2, 4, 0),
('sales.cover', 'Saad Kazmi', 'Setup required', 2, 1, 0);

INSERT INTO SALES_CONSULTANT (User_Id, Branch_Id, Specialty, Status) VALUES
(2, 1, 'New Cars', 'Available'), (6, 2, 'Used Cars', 'Assigned'),
(7, 3, 'Financing', 'Busy'), (8, 4, 'Commercial', 'Completed'), (9, 1, 'Financing', 'Available');

INSERT INTO CUSTOMER (CNIC, Fname, Lname, Phone, Email, Loyalty_Tier) VALUES
('9000000000101', 'Areeba', 'Salim', '03000000101', 'areeba@example.test', 'Silver'),
('9000000000102', 'Zarak', 'Hasan', '03000000102', 'zarak@example.test', 'Standard'),
('9000000000103', 'Nida', 'Saeed', '03000000103', 'nida@example.test', 'Gold'),
('9000000000104', 'Rayan', 'Aziz', '03000000104', 'rayan@example.test', 'Standard'),
('9000000000105', 'Sehrish', 'Latif', '03000000105', 'sehrish@example.test', 'Standard'),
('9000000000106', 'Arham', 'Raza', '03000000106', 'arham@example.test', 'Silver'),
('9000000000107', 'Maham', 'Iqbal', '03000000107', 'maham@example.test', 'Standard'),
('9000000000108', 'Rehan', 'Sadiq', '03000000108', 'rehan@example.test', 'Silver');

INSERT INTO VEHICLE_MODEL (Make, Model_Name, Variant, Category, Low_Stock_Level) VALUES
('Honda', 'Civic', 'Oriel', 'Passenger', 3),
('Toyota', 'Corolla', 'Altis X', 'Passenger', 3),
('Hyundai', 'Tucson', 'Hybrid Signature', 'Passenger', 2),
('Suzuki', 'Swift', 'GLX CVT', 'Passenger', 3),
('Kia', 'Sportage', 'AWD', 'Passenger', 2),
('Toyota', 'Hilux', 'Revo V', 'Commercial', 2),
('Honda', 'City', 'Aspire', 'Passenger', 3),
('Changan', 'Oshan X7', 'FutureSense', 'Passenger', 2);
GO

-- Showroom vehicles
INSERT INTO VEHICLE (VIN, Model_Id, Branch_Id, Colour, Vehicle_Type, Model_Year, Purchase_Cost, Sale_Price, Received_Date, Status) VALUES
('AU000000000000001', 1, 1, 'Pearl White', 'New', 2026, 7600000, 8650000, DATEADD(DAY,-40,GETDATE()), 'Available'),
('AU000000000000002', 1, 1, 'Graphite', 'New', 2026, 7700000, 8750000, DATEADD(DAY,-28,GETDATE()), 'Available'),
('AU000000000000003', 2, 2, 'Silver', 'Used', 2024, 4400000, 4980000, DATEADD(DAY,-61,GETDATE()), 'Reserved'),
('AU000000000000004', 3, 3, 'Deep Blue', 'New', 2026, 10400000, 11750000, DATEADD(DAY,-49,GETDATE()), 'Sold'),
('AU000000000000005', 4, 1, 'Mineral Grey', 'New', 2026, 3600000, 4325000, DATEADD(DAY,-65,GETDATE()), 'Delivered'),
('AU000000000000006', 6, 4, 'Black', 'New', 2026, 12000000, 13300000, DATEADD(DAY,-44,GETDATE()), 'Delivered'),
('AU000000000000007', 5, 1, 'Copper', 'Trade-in', 2023, 5250000, 6100000, DATEADD(DAY,-18,GETDATE()), 'Available'),
('AU000000000000008', 7, 1, 'Platinum', 'Used', 2024, 4200000, 4950000, DATEADD(DAY,-81,GETDATE()), 'Available'),
('AU000000000000009', 4, 2, 'Black', 'New', 2026, 3550000, 4360000, DATEADD(DAY,-35,GETDATE()), 'Available'),
('AU000000000000010', 3, 3, 'Pearl White', 'New', 2026, 10400000, 11750000, DATEADD(DAY,-12,GETDATE()), 'Available'),
('AU000000000000011', 6, 4, 'Silver', 'New', 2026, 12000000, 13300000, DATEADD(DAY,-72,GETDATE()), 'Available'),
('AU000000000000012', 8, 1, 'Onyx', 'New', 2026, 8200000, 9250000, DATEADD(DAY,-19,GETDATE()), 'Available'),
('AU000000000000013', 5, 2, 'Grey', 'New', 2026, 8000000, 9250000, DATEADD(DAY,-33,GETDATE()), 'Delivered'),
('AU000000000000014', 2, 3, 'Silver', 'New', 2026, 5650000, 6550000, DATEADD(DAY,-75,GETDATE()), 'Delivered');

-- Inquiries and activity
INSERT INTO INQUIRY (Customer_Id, Branch_Id, Model_Id, Consultant_Id, Inquiry_Type, Source, Priority, Status, Inquiry_At, Contacted_At, Delivered_At, Notes) VALUES
(1, 1, 1, NULL, 'Purchase', 'Website', 'Hot', 'New', DATEADD(MINUTE,-30,GETDATE()), NULL, NULL, 'Ready to buy this week'),
(2, 1, 1, 1, 'Test Drive', 'Walk-in', 'Warm', 'Contacted', DATEADD(DAY,-2,GETDATE()), DATEADD(HOUR,-40,GETDATE()), NULL, 'Looking for a white Civic'),
(3, 2, 2, 2, 'Purchase', 'Mobile', 'Hot', 'Booked', DATEADD(DAY,-4,GETDATE()), DATEADD(DAY,-3,GETDATE()), NULL, 'Pickup in Lahore'),
(4, 3, 3, 3, 'Purchase', 'Call Centre', 'Hot', 'Booked', DATEADD(DAY,-11,GETDATE()), DATEADD(DAY,-10,GETDATE()), NULL, 'Paid by lease'),
(5, 1, 4, 1, 'Purchase', 'Website', 'Warm', 'Delivered', DATEADD(DAY,-20,GETDATE()), DATEADD(DAY,-19,GETDATE()), DATEADD(DAY,-12,GETDATE()), 'Delivery complete'),
(6, 4, 6, 4, 'Purchase', 'Walk-in', 'Hot', 'Delivered', DATEADD(DAY,-24,GETDATE()), DATEADD(DAY,-23,GETDATE()), DATEADD(DAY,-8,GETDATE()), 'Fleet owner'),
(7, 1, 5, 1, 'Trade-in', 'Website', 'Warm', 'Negotiation', DATEADD(DAY,-5,GETDATE()), DATEADD(DAY,-4,GETDATE()), NULL, 'Trade-in valuation requested'),
(8, 1, 7, 5, 'Test Drive', 'Mobile', 'Warm', 'Test Drive', DATEADD(DAY,-3,GETDATE()), DATEADD(DAY,-2,GETDATE()), NULL, 'Weekend appointment'),
(2, 2, 4, 2, 'Purchase', 'Walk-in', 'Cold', 'Lost', DATEADD(DAY,-15,GETDATE()), DATEADD(DAY,-14,GETDATE()), NULL, 'Customer postponed purchase'),
(1, 1, 4, NULL, 'Service Appointment', 'Call Centre', 'Hot', 'New', DATEADD(HOUR,-2,GETDATE()), NULL, NULL, 'Requests first service appointment'),
(4, 2, 5, 2, 'Purchase', 'Mobile', 'Warm', 'Delivered', DATEADD(DAY,-17,GETDATE()), DATEADD(DAY,-16,GETDATE()), DATEADD(DAY,-4,GETDATE()), 'Delivered in Lahore'),
(7, 3, 2, 3, 'Purchase', 'Website', 'Hot', 'Delivered', DATEADD(DAY,-15,GETDATE()), DATEADD(DAY,-14,GETDATE()), DATEADD(DAY,-2,GETDATE()), 'Delivered in Karachi');

INSERT INTO CONSULTANT_ACTIVITY (Consultant_Id, Inquiry_Id, Status, Activity_At) VALUES
(1, 5, 'Assigned', DATEADD(DAY,-20,GETDATE())), (1, 5, 'Busy', DATEADD(DAY,-19,GETDATE())),
(1, 5, 'Completed', DATEADD(DAY,-12,GETDATE())), (2, 3, 'Assigned', DATEADD(DAY,-4,GETDATE())),
(3, 4, 'Busy', DATEADD(DAY,-10,GETDATE())), (4, 6, 'Completed', DATEADD(DAY,-8,GETDATE())),
(5, 8, 'Assigned', DATEADD(DAY,-2,GETDATE()));

INSERT INTO TEST_DRIVE (Inquiry_Id, Vehicle_Id, Scheduled_At, Status, Completed_At) VALUES
(5, 5, DATEADD(DAY,-17,GETDATE()), 'Completed', DATEADD(DAY,-17,GETDATE())),
(7, 7, DATEADD(HOUR,24,GETDATE()), 'Scheduled', NULL),
(8, 8, DATEADD(HOUR,48,GETDATE()), 'Scheduled', NULL);

INSERT INTO TRADE_IN_VALUATION (Inquiry_Id, Consultant_Id, VIN, Appraised_Value, Condition_Notes) VALUES
(7, 1, 'AU000000000000107', 3100000, 'Original paint; front tires due for replacement');
GO

-- Bookings and ownership
INSERT INTO BOOKING (Inquiry_Id, Vehicle_Id, Pickup_Branch_Id, Booked_At, Agreed_Price, Discount, Status, Delivered_At, Reference) VALUES
(3, 3, 2, DATEADD(DAY,-2,GETDATE()), 4980000, 0, 'Reserved', NULL, 'BK-AUR-0101'),
(4, 4, 3, DATEADD(DAY,-8,GETDATE()), 11750000, 0, 'Sold', NULL, 'BK-AUR-0102'),
(5, 5, 1, DATEADD(DAY,-15,GETDATE()), 4325000, 0, 'Delivered', DATEADD(DAY,-12,GETDATE()), 'BK-AUR-0103'),
(6, 6, 4, DATEADD(DAY,-12,GETDATE()), 13300000, 0, 'Delivered', DATEADD(DAY,-8,GETDATE()), 'BK-AUR-0104'),
(11, 13, 2, DATEADD(DAY,-9,GETDATE()), 9250000, 0, 'Delivered', DATEADD(DAY,-4,GETDATE()), 'BK-AUR-0105'),
(12, 14, 3, DATEADD(DAY,-6,GETDATE()), 6550000, 0, 'Delivered', DATEADD(DAY,-2,GETDATE()), 'BK-AUR-0106');

INSERT INTO ALLOCATION (Booking_Id, Vehicle_Id, Reserved_At, Status, Released_At) VALUES
(1, 3, DATEADD(DAY,-2,GETDATE()), 'Active', NULL),
(2, 4, DATEADD(DAY,-8,GETDATE()), 'Fulfilled', DATEADD(DAY,-2,GETDATE())),
(3, 5, DATEADD(DAY,-15,GETDATE()), 'Fulfilled', DATEADD(DAY,-12,GETDATE())),
(4, 6, DATEADD(DAY,-12,GETDATE()), 'Fulfilled', DATEADD(DAY,-8,GETDATE())),
(5, 13, DATEADD(DAY,-9,GETDATE()), 'Fulfilled', DATEADD(DAY,-4,GETDATE())),
(6, 14, DATEADD(DAY,-6,GETDATE()), 'Fulfilled', DATEADD(DAY,-2,GETDATE()));

INSERT INTO WARRANTY (Booking_Id, Start_Date, End_Date, Coverage) VALUES
(3, DATEADD(DAY,-12,GETDATE()), DATEADD(YEAR,3,DATEADD(DAY,-12,GETDATE())), 'Powertrain and electrical'),
(4, DATEADD(DAY,-8,GETDATE()), DATEADD(YEAR,3,DATEADD(DAY,-8,GETDATE())), 'Powertrain and electrical');
INSERT INTO INSURANCE (Booking_Id, Insurer, Policy_No, Expires_Date) VALUES
(3, 'Crescent Motor Cover', 'DEMO-POLICY-103', DATEADD(YEAR,1,GETDATE()));
INSERT INTO SERVICE_REMINDER (Booking_Id, Due_Date, Reason) VALUES
(3, DATEADD(DAY,18,GETDATE()), 'First 1,000 km inspection'),
(4, DATEADD(DAY,22,GETDATE()), 'First 1,000 km inspection');
GO

-- Parts, accessories and workshops
INSERT INTO STOCK_ITEM (SKU, Item_Name, Item_Type, Unit_Cost) VALUES
('PT-OF-26', 'Oil filter cartridge', 'Part', 1850),
('PT-BP-12', 'Ceramic front brake pads', 'Part', 8700),
('PT-AF-07', 'Cabin air filter', 'Part', 2900),
('PT-SP-04', 'Iridium spark plug', 'Part', 3500),
('AC-DC-21', 'Dual-channel dash camera', 'Accessory', 28400),
('AC-FM-31', 'All-weather floor mat set', 'Accessory', 11200),
('AC-AR-17', '17-inch alloy rim', 'Accessory', 24600);

INSERT INTO PART (Item_Id, Part_No, Service_Category) VALUES
(1, 'OF-26A', 'Lubrication'), (2, 'BP-12K', 'Brakes'),
(3, 'AF-07D', 'Climate'), (4, 'SP-04V', 'Ignition');

INSERT INTO ACCESSORY (Item_Id, Fitment, Warranty_Months) VALUES
(5, 'Universal', 12), (6, 'Hatchback and sedan', 12), (7, 'Compatible 17-inch hub', 24);

INSERT INTO INVENTORY (Branch_Id, Item_Id, Quantity, Reorder_Level, Received_Date)
SELECT b.Branch_Id, s.Item_Id,
       CASE WHEN b.Branch_Id = 1 AND s.Item_Id = 2 THEN 3 ELSE 7 + b.Branch_Id * 4 + s.Item_Id END,
       5, DATEADD(DAY, -4 * s.Item_Id, GETDATE())
FROM BRANCH b CROSS JOIN STOCK_ITEM s;

INSERT INTO STOCK_ALERT (Branch_Id, Item_Id, Model_Id, Available_Qty, Threshold_Qty) VALUES
(1, 2, NULL, 3, 5);

INSERT INTO WORKSHOP (Branch_Id, Workshop_Name) VALUES
(1, 'Capital Service Lab'), (2, 'Gulberg Workshop'), (3, 'Harbour Service Hub'), (4, 'Annex Service Lab');
INSERT INTO SERVICE_BAY (Workshop_Id, Bay_Name, Is_Open) VALUES
(1, 'Capital 01', 1), (1, 'Capital 02', 1), (1, 'Capital 03', 1),
(2, 'Gulberg 01', 1), (2, 'Gulberg 02', 1), (3, 'Harbour 01', 1), (4, 'Annex 01', 1);
INSERT INTO SERVICE_JOB (Booking_Id, Bay_Id, Job_Type, Priority, Status, Opened_At, Due_At, Finished_At, Quoted_Amount, Notes) VALUES
(3, 1, 'Inspection', 'Urgent', 'In Service', DATEADD(HOUR,-15,GETDATE()), DATEADD(HOUR,-1,GETDATE()), NULL, 7500, 'Inspect vibration above 90 km/h'),
(4, 7, 'Warranty', 'Normal', 'Completed', DATEADD(DAY,-5,GETDATE()), DATEADD(DAY,-3,GETDATE()), DATEADD(DAY,-4,GETDATE()), 0, 'Warranty trim adjustment completed'),
(5, NULL, 'Maintenance', 'Normal', 'Queued', DATEADD(HOUR,-1,GETDATE()), DATEADD(HOUR,7,GETDATE()), NULL, 8500, 'First oil change');
INSERT INTO SERVICE_PART (Job_Id, Inventory_Id, Qty, Status)
SELECT 1, Inventory_Id, 1, 'Issued' FROM INVENTORY WHERE Branch_Id = 1 AND Item_Id = 2;
GO

-- Payments, invoices and finance
INSERT INTO PAYMENT (Booking_Id, Job_Id, Received_By, Amount, Payment_Method, Paid_At, Bank_Name, Lease_Details, Reference) VALUES
(1, NULL, 5, 498000, 'Advance', DATEADD(DAY,-2,GETDATE()), NULL, NULL, 'PM-AUR-1001'),
(2, NULL, 5, 11750000, 'Lease', DATEADD(DAY,-2,GETDATE()), 'Example Lease Bank', 'DEMO-LEASE-0217', 'PM-AUR-1002'),
(3, NULL, 5, 4325000, 'Cash', DATEADD(DAY,-13,GETDATE()), NULL, NULL, 'PM-AUR-1003'),
(4, NULL, 5, 4000000, 'Installment', DATEADD(DAY,-10,GETDATE()), NULL, NULL, 'PM-AUR-1004'),
(4, NULL, 5, 9300000, 'Installment', DATEADD(DAY,-9,GETDATE()), NULL, NULL, 'PM-AUR-1005'),
(5, NULL, 5, 9250000, 'Cash', DATEADD(DAY,-5,GETDATE()), NULL, NULL, 'PM-AUR-1006'),
(6, NULL, 5, 6550000, 'Cash', DATEADD(DAY,-4,GETDATE()), NULL, NULL, 'PM-AUR-1007');

INSERT INTO INVOICE (Payment_Id, Invoice_No, Issued_At)
SELECT Payment_Id, 'INV-AUR-' + CAST(Payment_Id + 1000 AS VARCHAR(10)), Paid_At FROM PAYMENT;

INSERT INTO EXPENSE (Branch_Id, Recorded_By, Expense_Type, Amount, Expense_At, Description) VALUES
(1, 5, 'Transport', 48500, DATEADD(DAY,-3,GETDATE()), 'Carrier charges for Twin Cities fleet'),
(2, 5, 'Commission', 122000, DATEADD(DAY,-5,GETDATE()), 'Gulberg October sales incentives'),
(3, 5, 'Workshop', 66000, DATEADD(DAY,-4,GETDATE()), 'Service bay air line repair'),
(4, 5, 'Procurement', 220000, DATEADD(DAY,-7,GETDATE()), 'Manufacturer deposit on workshop supplies');
INSERT INTO BUDGET (Branch_Id, Budget_Year, Budget_Month, Limit_Amount)
SELECT Branch_Id, YEAR(GETDATE()), MONTH(GETDATE()), 700000 + Branch_Id * 50000 FROM BRANCH;
GO

-- Approval examples
INSERT INTO APPROVAL_REQUEST (Action_Type, Branch_Id, Requested_By, Reason, Status, Decision_By, Decision_At, Executed_At) VALUES
('Discount', 2, 2, 'Trade fair discount on Altis', 'Pending', NULL, NULL, NULL),
('Transfer', 2, 4, 'Move Swift to meet Capital display demand', 'Approved', 1, DATEADD(HOUR,-3,GETDATE()), NULL),
('Refund', 2, 5, 'Requested refund of part of the advance', 'Rejected', 1, DATEADD(DAY,-1,GETDATE()), NULL),
('Procurement', 1, 4, 'Annual brake pad supply', 'Executed', 5, DATEADD(DAY,-6,GETDATE()), DATEADD(DAY,-5,GETDATE()));

INSERT INTO APPROVAL_HISTORY (Approval_Id, Changed_By, Status, Note, Changed_At)
SELECT Approval_Id, Requested_By, 'Pending', Reason,
       COALESCE(DATEADD(HOUR,-1,Decision_At),Requested_At) FROM APPROVAL_REQUEST;
INSERT INTO APPROVAL_HISTORY (Approval_Id, Changed_By, Status, Note, Changed_At)
SELECT Approval_Id, Decision_By, CASE WHEN Status = 'Executed' THEN 'Approved' ELSE Status END, 'Example decision', Decision_At
FROM APPROVAL_REQUEST WHERE Decision_By IS NOT NULL;
INSERT INTO APPROVAL_HISTORY (Approval_Id, Changed_By, Status, Note, Changed_At)
VALUES (4, 4, 'Executed', 'Order received', DATEADD(DAY,-5,GETDATE()));

INSERT INTO DISCOUNT_REQUEST (Booking_Id, Approval_Id, Amount) VALUES (1, 1, 100000);
INSERT INTO INVENTORY_TRANSFER (Approval_Id, From_Branch_Id, To_Branch_Id, Vehicle_Id, Quantity) VALUES (2, 2, 1, 9, 1);
INSERT INTO REFUND (Payment_Id, Approval_Id, Amount) VALUES (1, 3, 25000);
INSERT INTO PROCUREMENT_ORDER (Branch_Id, Item_Id, Ordered_By, Approval_Id, Quantity, Unit_Price, Supplier, Status, Ordered_At, Received_At)
VALUES (1, 2, 4, 4, 60, 8700, 'Kohsar Auto Parts Supply', 'Received', DATEADD(DAY,-8,GETDATE()), DATEADD(DAY,-5,GETDATE()));
UPDATE APPROVAL_REQUEST SET Requested_At = DATEADD(HOUR,-1,Decision_At) WHERE Decision_At IS NOT NULL;
GO

-- Number list for one performance batch.
CREATE TABLE #DIGIT (N INT NOT NULL PRIMARY KEY);
INSERT INTO #DIGIT (N) VALUES (0),(1),(2),(3),(4),(5),(6),(7),(8),(9);

SELECT a.N + 10 * b.N + 100 * c.N + 1000 * d.N + 1 AS N
INTO #SEED_NUMBER
FROM #DIGIT a CROSS JOIN #DIGIT b CROSS JOIN #DIGIT c CROSS JOIN #DIGIT d;

-- 10,000 vehicles, 100,000 inquiries and 100,000 log rows in small batches.
DECLARE @Seed_Offset INT = 0, @Batch_Size INT = 2000, @Seed_Time DATETIME = GETDATE();
WHILE @Seed_Offset < 100000
BEGIN
    IF @Seed_Offset < 10000
        INSERT INTO VEHICLE (VIN, Model_Id, Branch_Id, Colour, Vehicle_Type, Model_Year, Purchase_Cost, Sale_Price, Received_Date, Status)
        SELECT 'AU' + RIGHT('000000000000000' + CAST(100000 + Seed_Id AS VARCHAR(15)), 15),
               1 + Seed_Id % 8, 1 + (Seed_Id / 8) % 4, 'Silver',
               CASE WHEN Seed_Id % 10 = 0 THEN 'Used' ELSE 'New' END,
               2024 + Seed_Id % 3, 3200000 + Seed_Id % 5200 * 1100, 3900000 + Seed_Id % 5200 * 1100,
               DATEADD(DAY,-(40 + Seed_Id % 420),@Seed_Time), 'Available'
        FROM #SEED_NUMBER
        CROSS APPLY (VALUES (N + @Seed_Offset)) AS Batch(Seed_Id)
        WHERE N <= @Batch_Size;

    INSERT INTO INQUIRY (Customer_Id, Branch_Id, Model_Id, Inquiry_Type, Source, Priority, Status, Inquiry_At, Contacted_At, Notes)
    SELECT 1 + Seed_Id % 8, 1 + (Seed_Id / 3) % 4, 1 + (Seed_Id / 5) % 8, 'Purchase',
           CASE WHEN Seed_Id % 4 = 0 THEN 'Mobile' ELSE 'Website' END,
           CASE WHEN Seed_Id % 17 = 0 THEN 'Hot' WHEN Seed_Id % 4 = 0 THEN 'Warm' ELSE 'Cold' END,
           CASE WHEN Seed_Id % 13 = 0 THEN 'New' WHEN Seed_Id % 3 = 0 THEN 'Lost' ELSE 'Contacted' END,
           DATEADD(MINUTE,-(95000 + Seed_Id * 2),@Seed_Time),
           CASE WHEN Seed_Id % 13 <> 0 THEN DATEADD(MINUTE,-(95000 + Seed_Id * 2) + 10 + Seed_Id % 25,@Seed_Time) END,
           'Performance seed'
    FROM #SEED_NUMBER
    CROSS APPLY (VALUES (N + @Seed_Offset)) AS Batch(Seed_Id)
    WHERE N <= @Batch_Size;

    INSERT INTO TRANSACTION_LOG (User_Id, Branch_Id, Category, Operation, Record_Id, Result, Logged_At)
    SELECT 1 + Seed_Id % 5, 1 + (Seed_Id / 8) % 4, 'Operations', 'Import inquiry history',
           12 + Seed_Id, 'Committed', DATEADD(MINUTE,-(95000 + Seed_Id * 2),@Seed_Time)
    FROM #SEED_NUMBER
    CROSS APPLY (VALUES (N + @Seed_Offset)) AS Batch(Seed_Id)
    WHERE N <= @Batch_Size;

    SET @Seed_Offset += @Batch_Size;
END;

DROP TABLE #SEED_NUMBER;
DROP TABLE #DIGIT;

SELECT 'Vehicles' AS Table_Name, COUNT(*) AS Total FROM VEHICLE
UNION ALL SELECT 'Inquiries', COUNT(*) FROM INQUIRY
UNION ALL SELECT 'Transaction history', COUNT(*) FROM TRANSACTION_LOG;
GO
