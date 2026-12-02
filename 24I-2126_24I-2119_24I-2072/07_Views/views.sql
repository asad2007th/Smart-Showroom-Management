USE SmartShowroom_24I2126;
GO

-- V_BRANCHES
CREATE OR ALTER VIEW V_BRANCHES
AS
SELECT Branch_Id, Branch_Name, City FROM BRANCH;
GO

-- V_MODELS
CREATE OR ALTER VIEW V_MODELS
AS
SELECT Model_Id, Make, Model_Name, Variant, Category FROM VEHICLE_MODEL;
GO

-- V_SALES_LEADS
CREATE OR ALTER VIEW V_SALES_LEADS
AS
SELECT q.Inquiry_Id, q.Branch_Id, b.Branch_Name AS Branch, q.Model_Id, q.Consultant_Id,
       c.Fname + ' ' + c.Lname AS Customer, '*********' + RIGHT(c.CNIC,4) AS CNIC_Masked,
       '*******' + RIGHT(c.Phone,4) AS Phone_Masked, c.Loyalty_Tier,
       m.Make + ' ' + m.Model_Name + ' ' + m.Variant AS Model, q.Inquiry_Type,
       q.Source, q.Priority, q.Status, q.Inquiry_At, q.Contacted_At, q.Delivered_At,
       DATEDIFF(MINUTE,q.Inquiry_At,q.Contacted_At) AS Response_Minutes,
       DATEDIFF(DAY,q.Inquiry_At,q.Delivered_At) AS Lead_Delivery_Days, q.Notes,
       u.Full_Name AS Consultant
FROM INQUIRY q
JOIN CUSTOMER c ON c.Customer_Id = q.Customer_Id
JOIN BRANCH b ON b.Branch_Id = q.Branch_Id
JOIN VEHICLE_MODEL m ON m.Model_Id = q.Model_Id
LEFT JOIN SALES_CONSULTANT s ON s.Consultant_Id = q.Consultant_Id
LEFT JOIN APP_USER u ON u.User_Id = s.User_Id;
GO

-- V_CONSULTANTS
CREATE OR ALTER VIEW V_CONSULTANTS
AS
SELECT s.Consultant_Id, u.Full_Name AS Consultant, s.Branch_Id, b.Branch_Name AS Branch,
       s.Specialty, s.Status, COUNT(a.Activity_Id) AS Completed_Leads
FROM SALES_CONSULTANT s JOIN APP_USER u ON u.User_Id = s.User_Id
JOIN BRANCH b ON b.Branch_Id = s.Branch_Id
LEFT JOIN CONSULTANT_ACTIVITY a ON a.Consultant_Id = s.Consultant_Id AND a.Status = 'Completed'
GROUP BY s.Consultant_Id, u.Full_Name, s.Branch_Id, b.Branch_Name, s.Specialty, s.Status;
GO

-- V_TEST_DRIVES
CREATE OR ALTER VIEW V_TEST_DRIVES
AS
SELECT t.Test_Drive_Id, t.Inquiry_Id, v.VIN, q.Branch_Id, q.Model_Id, t.Scheduled_At, t.Status, t.Completed_At
FROM TEST_DRIVE t JOIN VEHICLE v ON v.Vehicle_Id = t.Vehicle_Id
JOIN INQUIRY q ON q.Inquiry_Id = t.Inquiry_Id;
GO

-- V_VEHICLE_STOCK
CREATE OR ALTER VIEW V_VEHICLE_STOCK
AS
SELECT v.Vehicle_Id, v.VIN, v.Branch_Id, b.Branch_Name AS Branch, v.Model_Id, m.Make, m.Model_Name, m.Variant,
       m.Make + ' ' + m.Model_Name + ' ' + m.Variant AS Model, v.Colour, v.Vehicle_Type, v.Model_Year,
       v.Sale_Price, v.Status, v.Received_Date, DATEDIFF(DAY,v.Received_Date,GETDATE()) AS Age_Days
FROM VEHICLE v JOIN VEHICLE_MODEL m ON m.Model_Id = v.Model_Id
JOIN BRANCH b ON b.Branch_Id = v.Branch_Id;
GO

-- V_ADMIN_VEHICLES
CREATE OR ALTER VIEW V_ADMIN_VEHICLES
AS
SELECT v.Vehicle_Id, v.VIN, v.Branch_Id, v.Model_Id, v.Status, v.Purchase_Cost,
       v.Sale_Price, v.Sale_Price - v.Purchase_Cost AS Gross_Margin
FROM VEHICLE v;
GO

-- V_BOOKINGS
CREATE OR ALTER VIEW V_BOOKINGS
AS
SELECT k.Booking_Id, k.Inquiry_Id, k.Reference, k.Vehicle_Id, v.VIN, q.Model_Id,
       m.Make + ' ' + m.Model_Name AS Model, c.Fname + ' ' + c.Lname AS Customer,
       k.Pickup_Branch_Id AS Branch_Id, b.Branch_Name AS Branch, k.Status, k.Booked_At, k.Delivered_At,
       k.Agreed_Price, k.Discount, k.Agreed_Price - k.Discount AS Net_Price,
       ISNULL(p.Total,0) - ISNULL(r.Total,0) AS Paid,
       k.Agreed_Price - k.Discount - ISNULL(p.Total,0) + ISNULL(r.Total,0) AS Balance
FROM BOOKING k JOIN INQUIRY q ON q.Inquiry_Id = k.Inquiry_Id
JOIN CUSTOMER c ON c.Customer_Id = q.Customer_Id
JOIN VEHICLE v ON v.Vehicle_Id = k.Vehicle_Id
JOIN VEHICLE_MODEL m ON m.Model_Id = q.Model_Id
JOIN BRANCH b ON b.Branch_Id = k.Pickup_Branch_Id
LEFT JOIN (SELECT Booking_Id, SUM(Amount) AS Total FROM PAYMENT GROUP BY Booking_Id) p
     ON p.Booking_Id = k.Booking_Id
LEFT JOIN (
    SELECT p.Booking_Id, SUM(r.Amount) AS Total FROM REFUND r
    JOIN PAYMENT p ON p.Payment_Id = r.Payment_Id
    WHERE r.Status = 'Refunded' GROUP BY p.Booking_Id
) r ON r.Booking_Id = k.Booking_Id;
GO

-- V_PART_STOCK
CREATE OR ALTER VIEW V_PART_STOCK
AS
SELECT i.Inventory_Id, i.Branch_Id, b.Branch_Name AS Branch, i.Item_Id, s.SKU, s.Item_Name,
       s.Item_Type, i.Quantity, i.Reorder_Level, i.Received_Date,
       CASE WHEN i.Quantity < i.Reorder_Level THEN 'Low' ELSE 'In Stock' END AS Status
FROM INVENTORY i JOIN STOCK_ITEM s ON s.Item_Id = i.Item_Id
JOIN BRANCH b ON b.Branch_Id = i.Branch_Id;
GO

-- V_STOCK_ALERTS
CREATE OR ALTER VIEW V_STOCK_ALERTS
AS
SELECT a.Alert_Id, a.Branch_Id, b.Branch_Name AS Branch, a.Item_Id, a.Model_Id,
       COALESCE(s.Item_Name, m.Make + ' ' + m.Model_Name + ' ' + m.Variant) AS Alert_For,
       a.Available_Qty, a.Threshold_Qty, a.Opened_At
FROM STOCK_ALERT a JOIN BRANCH b ON b.Branch_Id = a.Branch_Id
LEFT JOIN STOCK_ITEM s ON s.Item_Id = a.Item_Id
LEFT JOIN VEHICLE_MODEL m ON m.Model_Id = a.Model_Id WHERE a.Cleared_At IS NULL;
GO

-- V_TRANSFERS
CREATE OR ALTER VIEW V_TRANSFERS
AS
SELECT t.Transfer_Id, t.Approval_Id, t.From_Branch_Id AS Branch_Id,
       b.Branch_Name AS Origin, z.Branch_Name AS Destination, v.VIN, ISNULL(s.SKU,'') AS SKU,
       t.Quantity, t.Status, a.Status AS Approval_Status, t.Moved_At
FROM INVENTORY_TRANSFER t JOIN BRANCH b ON b.Branch_Id = t.From_Branch_Id
JOIN BRANCH z ON z.Branch_Id = t.To_Branch_Id
JOIN APPROVAL_REQUEST a ON a.Approval_Id = t.Approval_Id
LEFT JOIN VEHICLE v ON v.Vehicle_Id = t.Vehicle_Id
LEFT JOIN STOCK_ITEM s ON s.Item_Id = t.Item_Id;
GO

-- V_PURCHASING
CREATE OR ALTER VIEW V_PURCHASING
AS
SELECT o.Order_Id, o.Branch_Id, b.Branch_Name AS Branch, o.Item_Id, s.SKU, s.Item_Name, o.Supplier,
       o.Quantity, o.Unit_Price, o.Quantity * o.Unit_Price AS Total,
       o.Status, o.Approval_Id, a.Status AS Approval_Status, o.Ordered_At, o.Received_At
FROM PROCUREMENT_ORDER o JOIN STOCK_ITEM s ON s.Item_Id = o.Item_Id
JOIN BRANCH b ON b.Branch_Id = o.Branch_Id
LEFT JOIN APPROVAL_REQUEST a ON a.Approval_Id = o.Approval_Id;
GO

-- V_WORKSHOP_BAYS
CREATE OR ALTER VIEW V_WORKSHOP_BAYS
AS
SELECT b.Bay_Id, w.Branch_Id, r.Branch_Name AS Branch, w.Workshop_Name, b.Bay_Name,
       CASE WHEN b.Is_Open = 0 THEN 'Closed' WHEN j.Job_Id IS NULL THEN 'Available' ELSE 'Occupied' END AS Status,
       j.Job_Id
FROM SERVICE_BAY b JOIN WORKSHOP w ON w.Workshop_Id = b.Workshop_Id
JOIN BRANCH r ON r.Branch_Id = w.Branch_Id
LEFT JOIN SERVICE_JOB j ON j.Bay_Id = b.Bay_Id AND j.Status = 'In Service';
GO

-- V_WORKSHOP_JOBS
CREATE OR ALTER VIEW V_WORKSHOP_JOBS
AS
SELECT j.Job_Id, j.Booking_Id, j.Bay_Id, COALESCE(w.Branch_Id, k.Pickup_Branch_Id) AS Branch_Id,
       r.Branch_Name AS Branch, b.Bay_Name, v.VIN, j.Job_Type, j.Priority, j.Status,
       CASE WHEN j.Status <> 'Completed' AND j.Due_At < SYSDATETIME() THEN 'Overdue'
            WHEN j.Status <> 'Completed' AND j.Priority = 'Urgent' THEN 'Urgent' ELSE 'On Track' END AS Attention,
       j.Opened_At, j.Due_At, j.Finished_At, j.Quoted_Amount, j.Notes
FROM SERVICE_JOB j JOIN BOOKING k ON k.Booking_Id = j.Booking_Id
JOIN VEHICLE v ON v.Vehicle_Id = k.Vehicle_Id
LEFT JOIN SERVICE_BAY b ON b.Bay_Id = j.Bay_Id
LEFT JOIN WORKSHOP w ON w.Workshop_Id = b.Workshop_Id
JOIN BRANCH r ON r.Branch_Id = COALESCE(w.Branch_Id, k.Pickup_Branch_Id);
GO

-- V_SERVICE_PARTS
CREATE OR ALTER VIEW V_SERVICE_PARTS
AS
SELECT p.Service_Part_Id, p.Job_Id, n.Branch_Id, s.SKU, s.Item_Name,
       p.Qty, p.Status, p.Issued_At, p.Consumed_At
FROM SERVICE_PART p JOIN INVENTORY n ON n.Inventory_Id = p.Inventory_Id
JOIN STOCK_ITEM s ON s.Item_Id = n.Item_Id;
GO

-- V_SERVICE_REMINDERS
CREATE OR ALTER VIEW V_SERVICE_REMINDERS
AS
SELECT r.Reminder_Id, r.Booking_Id, k.Pickup_Branch_Id AS Branch_Id,
       k.Reference, r.Due_Date, r.Reason, r.Status
FROM SERVICE_REMINDER r JOIN BOOKING k ON k.Booking_Id = r.Booking_Id;
GO

-- V_PAYMENTS
CREATE OR ALTER VIEW V_PAYMENTS
AS
SELECT p.Payment_Id, p.Booking_Id, p.Job_Id, COALESCE(k.Pickup_Branch_Id,j.Branch_Id) AS Branch_Id,
       p.Reference, i.Invoice_No, p.Amount, p.Payment_Method, p.Paid_At,
       p.Bank_Name, CASE WHEN p.Lease_Details IS NOT NULL THEN '****' + RIGHT(p.Lease_Details,4) END AS Bank_Lease_Masked,
       u.Full_Name AS Received_By
FROM PAYMENT p LEFT JOIN INVOICE i ON i.Payment_Id = p.Payment_Id
LEFT JOIN BOOKING k ON k.Booking_Id = p.Booking_Id
LEFT JOIN V_WORKSHOP_JOBS j ON j.Job_Id = p.Job_Id
JOIN APP_USER u ON u.User_Id = p.Received_By;
GO

-- V_FINANCE_EVENTS
CREATE OR ALTER VIEW V_FINANCE_EVENTS
AS
SELECT p.Branch_Id, CASE WHEN p.Booking_Id IS NULL THEN 'Service' ELSE 'Sale' END AS Category,
       p.Amount, p.Paid_At AS Event_At, p.Reference AS Entry
FROM V_PAYMENTS p
UNION ALL
SELECT Branch_Id, 'Expense', -Amount, Expense_At, Description FROM EXPENSE
UNION ALL
SELECT Branch_Id, 'Procurement', -Quantity * Unit_Price, Received_At, Supplier FROM PROCUREMENT_ORDER WHERE Status = 'Received'
UNION ALL
SELECT p.Branch_Id, 'Refund', -r.Amount, r.Refunded_At, p.Reference FROM REFUND r
JOIN V_PAYMENTS p ON p.Payment_Id = r.Payment_Id WHERE r.Status = 'Refunded';
GO

-- V_BUDGETS
CREATE OR ALTER VIEW V_BUDGETS
AS
SELECT b.Budget_Id, b.Branch_Id, r.Branch_Name AS Branch, b.Budget_Year, b.Budget_Month, b.Limit_Amount,
       ISNULL(SUM(-f.Amount),0) AS Spent, b.Limit_Amount - ISNULL(SUM(-f.Amount),0) AS Available
FROM BUDGET b JOIN BRANCH r ON r.Branch_Id = b.Branch_Id
LEFT JOIN V_FINANCE_EVENTS f ON f.Branch_Id = b.Branch_Id AND f.Category IN ('Expense','Procurement')
      AND YEAR(f.Event_At) = b.Budget_Year AND MONTH(f.Event_At) = b.Budget_Month
GROUP BY b.Budget_Id, b.Branch_Id, r.Branch_Name, b.Budget_Year, b.Budget_Month, b.Limit_Amount;
GO

-- V_APPROVALS
CREATE OR ALTER VIEW V_APPROVALS
AS
SELECT a.Approval_Id, a.Action_Type, a.Branch_Id, b.Branch_Name AS Branch, u.Full_Name AS Requested_By,
       a.Requested_At, a.Reason, a.Status, v.Full_Name AS Decision_By, a.Decision_At, a.Executed_At,
       CASE a.Action_Type WHEN 'Discount' THEN 'Booking ' + CAST(d.Booking_Id AS VARCHAR(12)) +
            ', PKR ' + CAST(d.Amount AS VARCHAR(20))
            WHEN 'Transfer' THEN CONCAT(t.Quantity, ' unit(s) to branch ', t.To_Branch_Id)
            WHEN 'Refund' THEN 'Payment ' + CAST(f.Payment_Id AS VARCHAR(12)) + ', PKR ' + CAST(f.Amount AS VARCHAR(20))
            WHEN 'Procurement' THEN CONCAT(o.Quantity, ' unit(s), PKR ', o.Quantity * o.Unit_Price) END AS Request_Detail
FROM APPROVAL_REQUEST a JOIN BRANCH b ON b.Branch_Id = a.Branch_Id
JOIN APP_USER u ON u.User_Id = a.Requested_By
LEFT JOIN APP_USER v ON v.User_Id = a.Decision_By
LEFT JOIN DISCOUNT_REQUEST d ON d.Approval_Id = a.Approval_Id
LEFT JOIN INVENTORY_TRANSFER t ON t.Approval_Id = a.Approval_Id
LEFT JOIN REFUND f ON f.Approval_Id = a.Approval_Id
LEFT JOIN PROCUREMENT_ORDER o ON o.Approval_Id = a.Approval_Id;
GO

-- V_APPROVAL_HISTORY
CREATE OR ALTER VIEW V_APPROVAL_HISTORY
AS
SELECT h.History_Id, h.Approval_Id, a.Branch_Id, u.Full_Name AS Changed_By, h.Status, h.Note, h.Changed_At
FROM APPROVAL_HISTORY h JOIN APP_USER u ON u.User_Id = h.Changed_By
JOIN APPROVAL_REQUEST a ON a.Approval_Id = h.Approval_Id;
GO

-- V_SALES_REPORT
CREATE OR ALTER VIEW V_SALES_REPORT
AS
SELECT k.Booking_Id, k.Branch_Id, k.Branch, k.Model_Id, k.Model, k.Status,
       k.Booked_At, k.Delivered_At, k.Net_Price, DATEDIFF(DAY,k.Booked_At,k.Delivered_At) AS Delivery_Days
FROM V_BOOKINGS k WHERE k.Status IN ('Sold','Delivered');
GO

-- V_STOCK_REPORT
CREATE OR ALTER VIEW V_STOCK_REPORT
AS
SELECT Branch_Id, Branch, Model_Id, Model, COUNT(*) AS Total_Vehicles,
       SUM(CASE WHEN Status = 'Available' THEN 1 ELSE 0 END) AS Available,
       SUM(CASE WHEN Status = 'Reserved' THEN 1 ELSE 0 END) AS Reserved,
       SUM(CASE WHEN Status IN ('Sold','Delivered') THEN 1 ELSE 0 END) AS Sold,
       AVG(CASE WHEN Status = 'Available' THEN Age_Days END) AS Avg_Available_Age
FROM V_VEHICLE_STOCK GROUP BY Branch_Id, Branch, Model_Id, Model;
GO

-- V_LEAD_REPORT
CREATE OR ALTER VIEW V_LEAD_REPORT
AS
SELECT q.Inquiry_Id, q.Branch_Id, b.Branch_Name AS Branch, q.Model_Id, q.Status,
       q.Inquiry_At, DATEDIFF(MINUTE,q.Inquiry_At,q.Contacted_At) AS Response_Minutes,
       DATEDIFF(DAY,q.Inquiry_At,q.Delivered_At) AS Lead_Delivery_Days, q.Priority
FROM INQUIRY q JOIN BRANCH b ON b.Branch_Id = q.Branch_Id;
GO

-- V_REPORT_APPROVALS
CREATE OR ALTER VIEW V_REPORT_APPROVALS
AS
SELECT Approval_Id, Branch_Id, Action_Type, Status, Requested_At, Decision_At
FROM APPROVAL_REQUEST;
GO

-- V_AUDIT
CREATE OR ALTER VIEW V_AUDIT
AS
SELECT a.Audit_Id, COALESCE(u.Username, 'System') AS Actor, a.Entity_Name, a.Record_Id,
       a.Action_Name, a.Details, a.Logged_At
FROM AUDIT_LOG a LEFT JOIN APP_USER u ON u.User_Id = a.User_Id;
GO

-- V_TRANSACTIONS
CREATE OR ALTER VIEW V_TRANSACTIONS
AS
SELECT t.Transaction_Id, t.Branch_Id, b.Branch_Name AS Branch, COALESCE(u.Username,'System') AS Actor,
       t.Category, t.Operation, t.Record_Id, t.Result, t.Amount, t.Logged_At
FROM TRANSACTION_LOG t LEFT JOIN BRANCH b ON b.Branch_Id = t.Branch_Id
LEFT JOIN APP_USER u ON u.User_Id = t.User_Id;
GO

-- Read access through role-specific views
IF DATABASE_PRINCIPAL_ID('Showroom_Admin') IS NULL CREATE ROLE Showroom_Admin;
IF DATABASE_PRINCIPAL_ID('App_Admin') IS NULL CREATE USER App_Admin WITHOUT LOGIN;
IF IS_ROLEMEMBER('Showroom_Admin', 'App_Admin') = 0 ALTER ROLE Showroom_Admin ADD MEMBER App_Admin;
GRANT SELECT ON V_BRANCHES TO Showroom_Admin;
GRANT SELECT ON V_MODELS TO Showroom_Admin;
GRANT SELECT ON V_SALES_REPORT TO Showroom_Admin;
GRANT SELECT ON V_STOCK_REPORT TO Showroom_Admin;
GRANT SELECT ON V_LEAD_REPORT TO Showroom_Admin;
GRANT SELECT ON V_REPORT_APPROVALS TO Showroom_Admin;
GRANT SELECT ON V_SALES_LEADS TO Showroom_Admin;
GRANT SELECT ON V_CONSULTANTS TO Showroom_Admin;
GRANT SELECT ON V_TEST_DRIVES TO Showroom_Admin;
GRANT SELECT ON V_VEHICLE_STOCK TO Showroom_Admin;
GRANT SELECT ON V_ADMIN_VEHICLES TO Showroom_Admin;
GRANT SELECT ON V_BOOKINGS TO Showroom_Admin;
GRANT SELECT ON V_PART_STOCK TO Showroom_Admin;
GRANT SELECT ON V_STOCK_ALERTS TO Showroom_Admin;
GRANT SELECT ON V_TRANSFERS TO Showroom_Admin;
GRANT SELECT ON V_PURCHASING TO Showroom_Admin;
GRANT SELECT ON V_WORKSHOP_BAYS TO Showroom_Admin;
GRANT SELECT ON V_WORKSHOP_JOBS TO Showroom_Admin;
GRANT SELECT ON V_SERVICE_PARTS TO Showroom_Admin;
GRANT SELECT ON V_SERVICE_REMINDERS TO Showroom_Admin;
GRANT SELECT ON V_PAYMENTS TO Showroom_Admin;
GRANT SELECT ON V_FINANCE_EVENTS TO Showroom_Admin;
GRANT SELECT ON V_BUDGETS TO Showroom_Admin;
GRANT SELECT ON V_APPROVALS TO Showroom_Admin;
GRANT SELECT ON V_APPROVAL_HISTORY TO Showroom_Admin;
GRANT SELECT ON V_AUDIT TO Showroom_Admin;
GRANT SELECT ON V_TRANSACTIONS TO Showroom_Admin;
IF DATABASE_PRINCIPAL_ID('Showroom_Sales') IS NULL CREATE ROLE Showroom_Sales;
IF DATABASE_PRINCIPAL_ID('App_Sales') IS NULL CREATE USER App_Sales WITHOUT LOGIN;
IF IS_ROLEMEMBER('Showroom_Sales', 'App_Sales') = 0 ALTER ROLE Showroom_Sales ADD MEMBER App_Sales;
GRANT SELECT ON V_BRANCHES TO Showroom_Sales;
GRANT SELECT ON V_MODELS TO Showroom_Sales;
GRANT SELECT ON V_SALES_REPORT TO Showroom_Sales;
GRANT SELECT ON V_STOCK_REPORT TO Showroom_Sales;
GRANT SELECT ON V_LEAD_REPORT TO Showroom_Sales;
GRANT SELECT ON V_REPORT_APPROVALS TO Showroom_Sales;
GRANT SELECT ON V_SALES_LEADS TO Showroom_Sales;
GRANT SELECT ON V_CONSULTANTS TO Showroom_Sales;
GRANT SELECT ON V_TEST_DRIVES TO Showroom_Sales;
GRANT SELECT ON V_BOOKINGS TO Showroom_Sales;
GRANT SELECT ON V_VEHICLE_STOCK TO Showroom_Sales;
GRANT SELECT ON V_PART_STOCK TO Showroom_Sales;
GRANT SELECT ON V_STOCK_ALERTS TO Showroom_Sales;
GRANT SELECT ON V_APPROVALS TO Showroom_Sales;
GRANT SELECT ON V_APPROVAL_HISTORY TO Showroom_Sales;
IF DATABASE_PRINCIPAL_ID('Showroom_Workshop') IS NULL CREATE ROLE Showroom_Workshop;
IF DATABASE_PRINCIPAL_ID('App_Workshop') IS NULL CREATE USER App_Workshop WITHOUT LOGIN;
IF IS_ROLEMEMBER('Showroom_Workshop', 'App_Workshop') = 0 ALTER ROLE Showroom_Workshop ADD MEMBER App_Workshop;
GRANT SELECT ON V_BRANCHES TO Showroom_Workshop;
GRANT SELECT ON V_MODELS TO Showroom_Workshop;
GRANT SELECT ON V_SALES_REPORT TO Showroom_Workshop;
GRANT SELECT ON V_STOCK_REPORT TO Showroom_Workshop;
GRANT SELECT ON V_LEAD_REPORT TO Showroom_Workshop;
GRANT SELECT ON V_REPORT_APPROVALS TO Showroom_Workshop;
GRANT SELECT ON V_WORKSHOP_BAYS TO Showroom_Workshop;
GRANT SELECT ON V_WORKSHOP_JOBS TO Showroom_Workshop;
GRANT SELECT ON V_SERVICE_PARTS TO Showroom_Workshop;
GRANT SELECT ON V_SERVICE_REMINDERS TO Showroom_Workshop;
GRANT SELECT ON V_BOOKINGS TO Showroom_Workshop;
GRANT SELECT ON V_VEHICLE_STOCK TO Showroom_Workshop;
GRANT SELECT ON V_PART_STOCK TO Showroom_Workshop;
GRANT SELECT ON V_STOCK_ALERTS TO Showroom_Workshop;
IF DATABASE_PRINCIPAL_ID('Showroom_Inventory') IS NULL CREATE ROLE Showroom_Inventory;
IF DATABASE_PRINCIPAL_ID('App_Inventory') IS NULL CREATE USER App_Inventory WITHOUT LOGIN;
IF IS_ROLEMEMBER('Showroom_Inventory', 'App_Inventory') = 0 ALTER ROLE Showroom_Inventory ADD MEMBER App_Inventory;
GRANT SELECT ON V_BRANCHES TO Showroom_Inventory;
GRANT SELECT ON V_MODELS TO Showroom_Inventory;
GRANT SELECT ON V_SALES_REPORT TO Showroom_Inventory;
GRANT SELECT ON V_STOCK_REPORT TO Showroom_Inventory;
GRANT SELECT ON V_LEAD_REPORT TO Showroom_Inventory;
GRANT SELECT ON V_REPORT_APPROVALS TO Showroom_Inventory;
GRANT SELECT ON V_VEHICLE_STOCK TO Showroom_Inventory;
GRANT SELECT ON V_PART_STOCK TO Showroom_Inventory;
GRANT SELECT ON V_STOCK_ALERTS TO Showroom_Inventory;
GRANT SELECT ON V_TRANSFERS TO Showroom_Inventory;
GRANT SELECT ON V_PURCHASING TO Showroom_Inventory;
GRANT SELECT ON V_APPROVALS TO Showroom_Inventory;
GRANT SELECT ON V_APPROVAL_HISTORY TO Showroom_Inventory;
IF DATABASE_PRINCIPAL_ID('Showroom_Finance') IS NULL CREATE ROLE Showroom_Finance;
IF DATABASE_PRINCIPAL_ID('App_Finance') IS NULL CREATE USER App_Finance WITHOUT LOGIN;
IF IS_ROLEMEMBER('Showroom_Finance', 'App_Finance') = 0 ALTER ROLE Showroom_Finance ADD MEMBER App_Finance;
GRANT SELECT ON V_BRANCHES TO Showroom_Finance;
GRANT SELECT ON V_MODELS TO Showroom_Finance;
GRANT SELECT ON V_SALES_REPORT TO Showroom_Finance;
GRANT SELECT ON V_STOCK_REPORT TO Showroom_Finance;
GRANT SELECT ON V_LEAD_REPORT TO Showroom_Finance;
GRANT SELECT ON V_REPORT_APPROVALS TO Showroom_Finance;
GRANT SELECT ON V_PAYMENTS TO Showroom_Finance;
GRANT SELECT ON V_FINANCE_EVENTS TO Showroom_Finance;
GRANT SELECT ON V_BUDGETS TO Showroom_Finance;
GRANT SELECT ON V_BOOKINGS TO Showroom_Finance;
GRANT SELECT ON V_WORKSHOP_JOBS TO Showroom_Finance;
GRANT SELECT ON V_APPROVALS TO Showroom_Finance;
GRANT SELECT ON V_APPROVAL_HISTORY TO Showroom_Finance;
GRANT SELECT ON V_PURCHASING TO Showroom_Finance;
GRANT SELECT ON V_ADMIN_VEHICLES TO Showroom_Finance;
GO

IF DATABASE_PRINCIPAL_ID('App_Gateway') IS NULL CREATE USER App_Gateway WITHOUT LOGIN;
GO
