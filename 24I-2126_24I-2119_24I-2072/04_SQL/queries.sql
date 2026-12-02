USE SmartShowroom_24I2126;
GO

-- Hot active inquiries
SELECT lead.Inquiry_Id, lead.Customer, lead.Branch, lead.Model, lead.Status, lead.Inquiry_At
FROM (
    SELECT TOP (20) Inquiry_Id
    FROM INQUIRY
    WHERE Priority = 'Hot' AND Status IN ('New','Contacted','Test Drive','Negotiation')
    ORDER BY Inquiry_At DESC, Inquiry_Id DESC
) AS recent
JOIN V_SALES_LEADS AS lead ON lead.Inquiry_Id = recent.Inquiry_Id
ORDER BY lead.Inquiry_At DESC, lead.Inquiry_Id DESC
OPTION (LOOP JOIN, MAXDOP 1);
GO

-- Unassigned leads by branch
SELECT b.Branch_Name, COUNT(*) AS Unassigned_Leads
FROM INQUIRY q JOIN BRANCH b ON b.Branch_Id = q.Branch_Id
WHERE q.Consultant_Id IS NULL AND q.Status = 'New'
GROUP BY b.Branch_Name
OPTION (LOOP JOIN, MAXDOP 1);
GO

-- Average response minutes and number of replies
SELECT Branch, AVG(CAST(Response_Minutes AS DECIMAL(12,2))) AS Average_Minutes,
       COUNT(Response_Minutes) AS Replies
FROM V_LEAD_REPORT GROUP BY Branch
OPTION (LOOP JOIN, MAXDOP 1);
GO

-- Leads slower than the average response
SELECT TOP 20 Inquiry_Id, Branch, Response_Minutes
FROM V_LEAD_REPORT
WHERE Response_Minutes > (SELECT AVG(Response_Minutes) FROM V_LEAD_REPORT)
ORDER BY Response_Minutes DESC, Inquiry_Id
OPTION (LOOP JOIN, MAXDOP 1);
GO

-- Consultants and completed lead assignments
SELECT Consultant, Specialty, Branch, Status, Completed_Leads
FROM V_CONSULTANTS ORDER BY Completed_Leads DESC, Consultant;
GO

-- Upcoming test drives
SELECT TOP 20 Test_Drive_Id, Inquiry_Id, VIN, Scheduled_At
FROM V_TEST_DRIVES WHERE Status = 'Scheduled' ORDER BY Scheduled_At;
GO

-- Branch sales by model
SELECT Branch, Model, COUNT(*) AS Sales, SUM(Net_Price) AS Net_Sales
FROM V_SALES_REPORT GROUP BY Branch, Model ORDER BY Net_Sales DESC;
GO

-- Outstanding booking balances
SELECT Reference, Customer, Model, Balance FROM V_BOOKINGS
WHERE Status IN ('Reserved','Sold') AND Balance > 0 ORDER BY Balance DESC;
GO

-- Delivery elapsed time
SELECT Branch, AVG(CAST(Delivery_Days AS DECIMAL(12,2))) AS Average_Days
FROM V_SALES_REPORT WHERE Status = 'Delivered' GROUP BY Branch;
GO

-- Older available stock at each branch
SELECT TOP 30 VIN, Model, Branch, Received_Date, Age_Days
FROM V_VEHICLE_STOCK WHERE Status = 'Available' AND Age_Days >= 90
ORDER BY Age_Days DESC, VIN; 
GO

-- Stock status by branch and model
SELECT Branch, Model, Available, Reserved, Sold, Avg_Available_Age
FROM V_STOCK_REPORT ORDER BY Branch, Model;
GO

-- Open stock alerts
SELECT Branch, Alert_For, Available_Qty, Threshold_Qty
FROM V_STOCK_ALERTS ORDER BY Available_Qty;
GO

-- Service bay load and attention
SELECT Branch, SUM(CASE WHEN Status = 'Occupied' THEN 1 ELSE 0 END) AS Occupied,
       SUM(CASE WHEN Status = 'Available' THEN 1 ELSE 0 END) AS Available
FROM V_WORKSHOP_BAYS GROUP BY Branch;

SELECT Job_Id, VIN, Job_Type, Priority, Attention, Due_At
FROM V_WORKSHOP_JOBS WHERE Attention IN ('Urgent','Overdue') ORDER BY Due_At;
GO

-- Jobs waiting for parts to be used
SELECT j.Job_Id, j.VIN, p.SKU, p.Item_Name, p.Qty
FROM V_WORKSHOP_JOBS j JOIN V_SERVICE_PARTS p ON p.Job_Id = j.Job_Id
WHERE p.Status = 'Issued' ORDER BY j.Job_Id;
GO

-- Monthly finance by event category
SELECT YEAR(Event_At) AS Entry_Year, MONTH(Event_At) AS Entry_Month,
       Category, SUM(Amount) AS Net_Amount
FROM V_FINANCE_EVENTS
GROUP BY YEAR(Event_At), MONTH(Event_At), Category ORDER BY Entry_Year, Entry_Month, Category;

SELECT Branch, Limit_Amount, Spent, Available FROM V_BUDGETS
WHERE Budget_Year = YEAR(GETDATE()) AND Budget_Month = MONTH(GETDATE());
GO

-- Approval queue and decision turnaround
SELECT Action_Type, Status, COUNT(*) AS Requests,
       AVG(CAST(DATEDIFF(MINUTE,Requested_At,Decision_At) AS DECIMAL(12,2))) AS Average_Decision_Minutes
FROM V_APPROVALS GROUP BY Action_Type, Status;
GO

-- Estimate average trade-in value per consultant
SELECT c.Consultant, COUNT(*) AS Valuations, AVG(v.Appraised_Value) AS Average_Value
FROM TRADE_IN_VALUATION v JOIN V_CONSULTANTS c ON c.Consultant_Id = v.Consultant_Id
GROUP BY c.Consultant;
GO

-- Inventory transfers awaiting action
SELECT Transfer_Id, Origin, Destination, VIN, SKU, Quantity, Approval_Status
FROM V_TRANSFERS WHERE Status = 'Pending' ORDER BY Transfer_Id;
GO

-- Latest transaction and audit entries
SELECT TOP 15 Operation, Result, Record_Id, Logged_At FROM V_TRANSACTIONS ORDER BY Transaction_Id DESC;
SELECT TOP 15 Actor, Entity_Name, Record_Id, Action_Name, Logged_At FROM V_AUDIT ORDER BY Audit_Id DESC;
GO
