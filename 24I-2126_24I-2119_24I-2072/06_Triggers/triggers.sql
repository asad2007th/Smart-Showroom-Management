USE SmartShowroom_24I2126;
GO

-- Track consultant lifecycle and inquiry stages
CREATE OR ALTER TRIGGER TR_INQUIRY_Status ON INQUIRY
AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON i.Inquiry_Id = d.Inquiry_Id
        WHERE i.Status <> d.Status AND NOT (
            (d.Status = 'New' AND i.Status IN ('Contacted','Lost')) OR
            (d.Status = 'Contacted' AND i.Status IN ('Test Drive','Lost')) OR
            (d.Status = 'Test Drive' AND i.Status IN ('Negotiation','Lost')) OR
            (d.Status = 'Negotiation' AND i.Status IN ('Booked','Lost')) OR
            (d.Status = 'Booked' AND i.Status IN ('Delivered','Lost'))
        )
    )
        THROW 51001, 'This inquiry cannot move to that stage.', 1;

    INSERT INTO CONSULTANT_ACTIVITY (Consultant_Id, Inquiry_Id, Status)
    SELECT i.Consultant_Id, i.Inquiry_Id, 'Assigned'
    FROM inserted i JOIN deleted d ON i.Inquiry_Id = d.Inquiry_Id
    WHERE i.Consultant_Id IS NOT NULL AND d.Consultant_Id IS NULL;

    UPDATE s SET Status = 'Assigned'
    FROM SALES_CONSULTANT s JOIN inserted i ON i.Consultant_Id = s.Consultant_Id
    JOIN deleted d ON i.Inquiry_Id = d.Inquiry_Id
    WHERE d.Consultant_Id IS NULL AND s.Status = 'Available';

    INSERT INTO CONSULTANT_ACTIVITY (Consultant_Id, Inquiry_Id, Status)
    SELECT i.Consultant_Id, i.Inquiry_Id,
           CASE WHEN i.Status IN ('Delivered','Lost') THEN 'Completed' ELSE 'Busy' END
    FROM inserted i JOIN deleted d ON i.Inquiry_Id = d.Inquiry_Id
    WHERE i.Consultant_Id IS NOT NULL AND i.Status <> d.Status
          AND (i.Status IN ('Delivered','Lost') OR i.Status = 'Contacted');

    UPDATE s
    SET Status = CASE WHEN i.Status IN ('Delivered','Lost') THEN 'Completed' ELSE 'Busy' END
    FROM SALES_CONSULTANT s JOIN inserted i ON i.Consultant_Id = s.Consultant_Id
    JOIN deleted d ON i.Inquiry_Id = d.Inquiry_Id
    WHERE i.Status <> d.Status AND (i.Status IN ('Delivered','Lost') OR i.Status = 'Contacted');
END;
GO

-- Reserve, sell, deliver and release a vehicle through its booking
CREATE OR ALTER TRIGGER TR_BOOKING_Vehicle ON BOOKING
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON i.Booking_Id = d.Booking_Id
        JOIN VEHICLE v WITH (UPDLOCK, HOLDLOCK) ON v.Vehicle_Id = i.Vehicle_Id
        JOIN INQUIRY q ON q.Inquiry_Id = i.Inquiry_Id
        WHERE d.Booking_Id IS NULL AND (
            i.Status <> 'Reserved' OR v.Status <> 'Available' OR q.Status <> 'Negotiation' OR
            q.Model_Id <> v.Model_Id OR q.Branch_Id <> i.Pickup_Branch_Id OR i.Agreed_Price <> v.Sale_Price
        )
    )
        THROW 51002, 'Vehicle is unavailable, or the inquiry is not ready for this vehicle.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON i.Booking_Id = d.Booking_Id
        WHERE i.Vehicle_Id <> d.Vehicle_Id OR i.Inquiry_Id <> d.Inquiry_Id OR
              i.Pickup_Branch_Id <> d.Pickup_Branch_Id OR i.Agreed_Price <> d.Agreed_Price OR
              (i.Status <> d.Status AND NOT (
                  (d.Status = 'Reserved' AND i.Status IN ('Sold','Cancelled')) OR
                  (d.Status = 'Sold' AND i.Status = 'Delivered')
              ))
    )
        THROW 51003, 'Booking details or status cannot change that way.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON i.Booking_Id = d.Booking_Id
        WHERE i.Discount <> d.Discount AND (
            i.Status <> 'Reserved' OR
            (i.Discount > i.Agreed_Price * 0.02 AND NOT EXISTS (
                SELECT 1 FROM DISCOUNT_REQUEST r
                JOIN APPROVAL_REQUEST a ON a.Approval_Id = r.Approval_Id
                WHERE r.Booking_Id = i.Booking_Id AND r.Amount = i.Discount
                      AND r.Applied_At IS NULL AND a.Action_Type = 'Discount' AND a.Status = 'Approved'
            ))
        )
    )
        THROW 51004, 'This booking or discount needs an approved request.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON i.Booking_Id = d.Booking_Id
        JOIN VEHICLE v ON v.Vehicle_Id = i.Vehicle_Id
        WHERE i.Status <> d.Status AND i.Status = 'Sold' AND (
            v.Status <> 'Reserved' OR NOT EXISTS (
                SELECT 1 FROM ALLOCATION a WHERE a.Booking_Id = i.Booking_Id AND a.Status = 'Active'
            ) OR ISNULL((
                SELECT SUM(Amount) FROM PAYMENT WHERE Booking_Id = i.Booking_Id
            ),0) - ISNULL((
                SELECT SUM(r.Amount) FROM REFUND r JOIN PAYMENT p ON p.Payment_Id = r.Payment_Id
                WHERE p.Booking_Id = i.Booking_Id AND r.Status = 'Refunded'
            ),0) < i.Agreed_Price - i.Discount
        )
    )
        THROW 51005, 'Sale requires this booking reservation and full net payment.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON i.Booking_Id = d.Booking_Id
        JOIN VEHICLE v ON v.Vehicle_Id = i.Vehicle_Id
        WHERE i.Status <> d.Status AND i.Status = 'Delivered' AND (
            v.Status <> 'Sold' OR v.Branch_Id <> i.Pickup_Branch_Id OR i.Delivered_At IS NULL OR
            ISNULL((SELECT SUM(p.Amount) FROM PAYMENT p WHERE p.Booking_Id = i.Booking_Id), 0)
            - ISNULL((SELECT SUM(r.Amount) FROM REFUND r JOIN PAYMENT p ON p.Payment_Id = r.Payment_Id
                      WHERE p.Booking_Id = i.Booking_Id AND r.Status = 'Refunded'), 0)
            < i.Agreed_Price - i.Discount
        )
    )
        THROW 51006, 'Delivery requires full payment and the vehicle at the pickup branch.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON i.Booking_Id = d.Booking_Id
        WHERE d.Status <> i.Status AND i.Status = 'Cancelled'
              AND ISNULL((SELECT SUM(Amount) FROM PAYMENT WHERE Booking_Id = i.Booking_Id), 0)
                  > ISNULL((SELECT SUM(r.Amount) FROM REFUND r JOIN PAYMENT p ON p.Payment_Id = r.Payment_Id
                            WHERE p.Booking_Id = i.Booking_Id AND r.Status = 'Refunded'), 0)
    )
        THROW 51007, 'Refund outstanding payments before cancelling the booking.', 1;

    INSERT INTO ALLOCATION (Booking_Id, Vehicle_Id)
    SELECT i.Booking_Id, i.Vehicle_Id FROM inserted i LEFT JOIN deleted d ON i.Booking_Id = d.Booking_Id
    WHERE d.Booking_Id IS NULL;

    UPDATE a SET Status = CASE WHEN i.Status = 'Cancelled' THEN 'Released' ELSE 'Fulfilled' END,
                 Released_At = SYSDATETIME()
    FROM ALLOCATION a JOIN inserted i ON i.Booking_Id = a.Booking_Id
    JOIN deleted d ON d.Booking_Id = i.Booking_Id
    WHERE a.Status = 'Active' AND i.Status <> d.Status AND i.Status IN ('Cancelled','Sold');

    UPDATE v SET Status = CASE WHEN i.Status = 'Cancelled' THEN 'Available' ELSE i.Status END
    FROM VEHICLE v JOIN inserted i ON i.Vehicle_Id = v.Vehicle_Id
    LEFT JOIN deleted d ON d.Booking_Id = i.Booking_Id
    WHERE d.Booking_Id IS NULL OR d.Status <> i.Status;

    UPDATE q SET Status = CASE WHEN i.Status = 'Delivered' THEN 'Delivered'
                               WHEN i.Status = 'Cancelled' THEN 'Lost' ELSE 'Booked' END,
                 Delivered_At = i.Delivered_At
    FROM INQUIRY q JOIN inserted i ON i.Inquiry_Id = q.Inquiry_Id
    LEFT JOIN deleted d ON d.Booking_Id = i.Booking_Id
    WHERE d.Booking_Id IS NULL OR (d.Status <> i.Status AND i.Status IN ('Delivered','Cancelled'));
END;
GO

-- Maintain the low-stock alert for each affected branch and model
CREATE OR ALTER TRIGGER TR_VEHICLE_Stock ON VEHICLE
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Stock TABLE (Branch_Id INT, Model_Id INT, Available_Qty INT, Threshold_Qty INT);

    INSERT INTO @Stock
    SELECT x.Branch_Id, x.Model_Id, COUNT(v.Vehicle_Id), m.Low_Stock_Level
    FROM (SELECT Branch_Id, Model_Id FROM inserted UNION SELECT Branch_Id, Model_Id FROM deleted) x
    JOIN VEHICLE_MODEL m ON m.Model_Id = x.Model_Id
    LEFT JOIN VEHICLE v ON v.Branch_Id = x.Branch_Id AND v.Model_Id = x.Model_Id AND v.Status = 'Available'
    GROUP BY x.Branch_Id, x.Model_Id, m.Low_Stock_Level;

    UPDATE a SET Available_Qty = s.Available_Qty, Threshold_Qty = s.Threshold_Qty,
                 Cleared_At = CASE WHEN s.Available_Qty >= s.Threshold_Qty THEN SYSDATETIME() END
    FROM STOCK_ALERT a JOIN @Stock s ON s.Branch_Id = a.Branch_Id AND s.Model_Id = a.Model_Id
    WHERE a.Cleared_At IS NULL;

    INSERT INTO STOCK_ALERT (Branch_Id, Model_Id, Available_Qty, Threshold_Qty)
    SELECT s.Branch_Id, s.Model_Id, s.Available_Qty, s.Threshold_Qty
    FROM @Stock s WHERE s.Available_Qty < s.Threshold_Qty AND NOT EXISTS (
        SELECT 1 FROM STOCK_ALERT a WITH (UPDLOCK, HOLDLOCK)
        WHERE a.Branch_Id = s.Branch_Id AND a.Model_Id = s.Model_Id AND a.Cleared_At IS NULL
    );
END;
GO

-- Open, refresh and clear low item stock alerts
CREATE OR ALTER TRIGGER TR_INVENTORY_Alert ON INVENTORY
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    UPDATE a SET Available_Qty = i.Quantity, Threshold_Qty = i.Reorder_Level,
                 Cleared_At = CASE WHEN i.Quantity >= i.Reorder_Level THEN SYSDATETIME() END
    FROM STOCK_ALERT a JOIN inserted i ON i.Branch_Id = a.Branch_Id AND i.Item_Id = a.Item_Id
    WHERE a.Cleared_At IS NULL;

    INSERT INTO STOCK_ALERT (Branch_Id, Item_Id, Available_Qty, Threshold_Qty)
    SELECT i.Branch_Id, i.Item_Id, i.Quantity, i.Reorder_Level
    FROM inserted i WHERE i.Quantity < i.Reorder_Level AND NOT EXISTS (
        SELECT 1 FROM STOCK_ALERT a WITH (UPDLOCK, HOLDLOCK)
        WHERE a.Branch_Id = i.Branch_Id AND a.Item_Id = i.Item_Id AND a.Cleared_At IS NULL
    );
END;
GO

-- Deduct parts at issue and preserve the issued quantity on consumption
CREATE OR ALTER TRIGGER TR_SERVICE_PART_Issue ON SERVICE_PART
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Issues TABLE (Inventory_Id INT PRIMARY KEY, Qty INT);

    IF EXISTS (
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON i.Service_Part_Id = d.Service_Part_Id
        JOIN SERVICE_JOB j ON j.Job_Id = i.Job_Id
        JOIN INVENTORY n ON n.Inventory_Id = i.Inventory_Id
        JOIN STOCK_ITEM s ON s.Item_Id = n.Item_Id
        LEFT JOIN SERVICE_BAY b ON b.Bay_Id = j.Bay_Id
        LEFT JOIN WORKSHOP w ON w.Workshop_Id = b.Workshop_Id
        WHERE (d.Service_Part_Id IS NULL AND (i.Status <> 'Issued' OR j.Status <> 'In Service' OR
               s.Item_Type <> 'Part' OR w.Branch_Id IS NULL OR w.Branch_Id <> n.Branch_Id))
           OR (d.Service_Part_Id IS NOT NULL AND (i.Inventory_Id <> d.Inventory_Id OR i.Job_Id <> d.Job_Id OR
               i.Qty <> d.Qty OR (d.Status = 'Consumed' AND i.Status <> 'Consumed')))
    )
        THROW 51008, 'Issue a part from the workshop branch to an active job.', 1;

    INSERT INTO @Issues
    SELECT i.Inventory_Id, SUM(i.Qty) FROM inserted i
    LEFT JOIN deleted d ON d.Service_Part_Id = i.Service_Part_Id
    WHERE d.Service_Part_Id IS NULL GROUP BY i.Inventory_Id;

    IF EXISTS (
        SELECT 1 FROM @Issues x JOIN INVENTORY n WITH (UPDLOCK, HOLDLOCK) ON n.Inventory_Id = x.Inventory_Id
        WHERE n.Quantity < x.Qty
    )
        THROW 51009, 'Quantity exceeds current parts stock.', 1;

    UPDATE n SET Quantity = n.Quantity - x.Qty
    FROM INVENTORY n JOIN @Issues x ON n.Inventory_Id = x.Inventory_Id;
END;
GO

-- Apply vehicle and item transfers only after approval
CREATE OR ALTER TRIGGER TR_TRANSFER_Stock ON INVENTORY_TRANSFER
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.Transfer_Id = i.Transfer_Id
        LEFT JOIN APPROVAL_REQUEST a ON a.Approval_Id = i.Approval_Id
        WHERE i.Status = 'Moved' AND (d.Transfer_Id IS NULL OR d.Status <> i.Status)
              AND (a.Status <> 'Approved' OR a.Action_Type <> 'Transfer' OR a.Branch_Id <> i.From_Branch_Id)
    )
        THROW 51010, 'The transfer needs an approved request.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.Transfer_Id = i.Transfer_Id
        JOIN VEHICLE v WITH (UPDLOCK, HOLDLOCK) ON v.Vehicle_Id = i.Vehicle_Id
        WHERE i.Status = 'Moved' AND (d.Transfer_Id IS NULL OR d.Status <> i.Status)
              AND (v.Branch_Id <> i.From_Branch_Id OR v.Status NOT IN ('Available','Reserved','Sold'))
    )
        THROW 51011, 'Vehicle is no longer eligible at the sending branch.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.Transfer_Id = i.Transfer_Id
        WHERE d.Status = 'Moved' AND (
            i.Status <> d.Status OR i.Approval_Id <> d.Approval_Id OR
            i.From_Branch_Id <> d.From_Branch_Id OR i.To_Branch_Id <> d.To_Branch_Id OR
            ISNULL(i.Vehicle_Id, 0) <> ISNULL(d.Vehicle_Id, 0) OR ISNULL(i.Item_Id, 0) <> ISNULL(d.Item_Id, 0) OR i.Quantity <> d.Quantity
        )
    )
        THROW 51012, 'A completed transfer is final.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.Transfer_Id = i.Transfer_Id
        WHERE i.Status = 'Moved' AND d.Status = 'Pending' AND
              (i.Approval_Id <> d.Approval_Id OR i.From_Branch_Id <> d.From_Branch_Id OR
               i.To_Branch_Id <> d.To_Branch_Id OR ISNULL(i.Vehicle_Id, 0) <> ISNULL(d.Vehicle_Id, 0) OR
               ISNULL(i.Item_Id, 0) <> ISNULL(d.Item_Id, 0) OR i.Quantity <> d.Quantity)
    )
        THROW 51013, 'The movement must match the original transfer request.', 1;

    UPDATE v SET Branch_Id = i.To_Branch_Id
    FROM VEHICLE v JOIN inserted i ON i.Vehicle_Id = v.Vehicle_Id
    LEFT JOIN deleted d ON d.Transfer_Id = i.Transfer_Id
    WHERE i.Status = 'Moved' AND (d.Transfer_Id IS NULL OR d.Status <> 'Moved');

    DECLARE @Items TABLE (Branch_Id INT, Item_Id INT, Delta INT, PRIMARY KEY (Branch_Id, Item_Id));
    INSERT INTO @Items
    SELECT m.Branch_Id, m.Item_Id, SUM(m.Delta)
    FROM (
        SELECT i.From_Branch_Id AS Branch_Id, i.Item_Id, -i.Quantity AS Delta
        FROM inserted i LEFT JOIN deleted d ON d.Transfer_Id = i.Transfer_Id
        WHERE i.Status = 'Moved' AND (d.Transfer_Id IS NULL OR d.Status <> 'Moved') AND i.Item_Id IS NOT NULL
        UNION ALL
        SELECT i.To_Branch_Id, i.Item_Id, i.Quantity
        FROM inserted i LEFT JOIN deleted d ON d.Transfer_Id = i.Transfer_Id
        WHERE i.Status = 'Moved' AND (d.Transfer_Id IS NULL OR d.Status <> 'Moved') AND i.Item_Id IS NOT NULL
    ) m GROUP BY m.Branch_Id, m.Item_Id;

    IF EXISTS (
        SELECT 1 FROM @Items x LEFT JOIN INVENTORY n WITH (UPDLOCK, HOLDLOCK)
             ON n.Branch_Id = x.Branch_Id AND n.Item_Id = x.Item_Id
        WHERE ISNULL(n.Quantity, 0) + x.Delta < 0
    )
        THROW 51014, 'The sending branch has insufficient stock.', 1;

    INSERT INTO INVENTORY (Branch_Id, Item_Id, Quantity, Received_Date)
    SELECT x.Branch_Id, x.Item_Id, 0, CAST(GETDATE() AS DATE)
    FROM @Items x WHERE x.Delta > 0 AND NOT EXISTS (
        SELECT 1 FROM INVENTORY n WITH (UPDLOCK, HOLDLOCK)
        WHERE n.Branch_Id = x.Branch_Id AND n.Item_Id = x.Item_Id
    );

    UPDATE n SET Quantity = n.Quantity + x.Delta,
                 Received_Date = CASE WHEN x.Delta > 0 THEN CAST(GETDATE() AS DATE) ELSE n.Received_Date END
    FROM INVENTORY n JOIN @Items x ON x.Branch_Id = n.Branch_Id AND x.Item_Id = n.Item_Id;
END;
GO

-- Record payment and expense changes
CREATE OR ALTER TRIGGER TR_PAYMENT_Audit ON PAYMENT
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AUDIT_LOG (User_Id, Entity_Name, Record_Id, Action_Name, Details)
    SELECT COALESCE(TRY_CAST(SESSION_CONTEXT(N'User_Id') AS INT), i.Received_By, d.Received_By),
           'PAYMENT', COALESCE(i.Payment_Id, d.Payment_Id),
           CASE WHEN d.Payment_Id IS NULL THEN 'Created' WHEN i.Payment_Id IS NULL THEN 'Deleted' ELSE 'Updated' END,
           'PKR ' + CAST(COALESCE(i.Amount,d.Amount) AS VARCHAR(30))
    FROM inserted i FULL JOIN deleted d ON d.Payment_Id = i.Payment_Id;
END;
GO

CREATE OR ALTER TRIGGER TR_EXPENSE_Audit ON EXPENSE
AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO AUDIT_LOG (User_Id, Entity_Name, Record_Id, Action_Name, Details)
    SELECT COALESCE(TRY_CAST(SESSION_CONTEXT(N'User_Id') AS INT), i.Recorded_By, d.Recorded_By),
           'EXPENSE', COALESCE(i.Expense_Id, d.Expense_Id),
           CASE WHEN d.Expense_Id IS NULL THEN 'Created' WHEN i.Expense_Id IS NULL THEN 'Deleted' ELSE 'Updated' END,
           COALESCE(i.Expense_Type, d.Expense_Type)
    FROM inserted i FULL JOIN deleted d ON d.Expense_Id = i.Expense_Id;
END;
GO

-- Gate refunds and prevent paying back more than the original payment
CREATE OR ALTER TRIGGER TR_REFUND_Approval ON REFUND
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.Refund_Id = i.Refund_Id
        JOIN APPROVAL_REQUEST a ON a.Approval_Id = i.Approval_Id
        WHERE i.Status = 'Refunded' AND (d.Refund_Id IS NULL OR d.Status <> 'Refunded')
          AND (a.Status <> 'Approved' OR a.Action_Type <> 'Refund' OR i.Refunded_At IS NULL)
    )
        THROW 51015, 'Refund requires approval before execution.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN PAYMENT p WITH (UPDLOCK, HOLDLOCK) ON p.Payment_Id = i.Payment_Id
        WHERE i.Status = 'Refunded' AND (
            SELECT SUM(r.Amount) FROM REFUND r WHERE r.Payment_Id = i.Payment_Id AND r.Status = 'Refunded'
        ) > p.Amount
    )
        THROW 51016, 'Refund would exceed the original payment.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.Refund_Id = i.Refund_Id
        WHERE i.Payment_Id <> d.Payment_Id OR i.Approval_Id <> d.Approval_Id OR i.Amount <> d.Amount OR
              (d.Status = 'Refunded' AND i.Status <> 'Refunded')
    )
        THROW 51017, 'Refund details are fixed when the request is created.', 1;

    INSERT INTO AUDIT_LOG (User_Id, Entity_Name, Record_Id, Action_Name, Details)
    SELECT TRY_CAST(SESSION_CONTEXT(N'User_Id') AS INT), 'REFUND', i.Refund_Id, 'Refunded',
           'PKR ' + CAST(i.Amount AS VARCHAR(30))
    FROM inserted i LEFT JOIN deleted d ON d.Refund_Id = i.Refund_Id
    WHERE i.Status = 'Refunded' AND (d.Refund_Id IS NULL OR d.Status <> i.Status);
END;
GO

-- Require approval and increase stock for received procurement orders
CREATE OR ALTER TRIGGER TR_PROCUREMENT_Receipt ON PROCUREMENT_ORDER
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @Receipts TABLE (Branch_Id INT, Item_Id INT, Qty INT, PRIMARY KEY (Branch_Id, Item_Id));

    IF EXISTS (
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.Order_Id = i.Order_Id
        WHERE i.Status = 'Received' AND (d.Order_Id IS NULL OR d.Status <> i.Status)
          AND (i.Received_At IS NULL OR ((i.Unit_Price * i.Quantity > 250000 OR i.Approval_Id IS NOT NULL)
               AND NOT EXISTS (SELECT 1 FROM APPROVAL_REQUEST a WHERE a.Approval_Id = i.Approval_Id
                   AND a.Status = 'Approved' AND a.Action_Type = 'Procurement' AND a.Branch_Id = i.Branch_Id)))
    )
        THROW 51018, 'Large procurement needs approval before receipt.', 1;

    IF EXISTS (
        SELECT 1 FROM inserted i JOIN deleted d ON d.Order_Id = i.Order_Id
        WHERE d.Status = 'Received' AND i.Status <> d.Status OR
              i.Branch_Id <> d.Branch_Id OR i.Item_Id <> d.Item_Id OR i.Quantity <> d.Quantity OR
              i.Unit_Price <> d.Unit_Price OR ISNULL(i.Approval_Id, 0) <> ISNULL(d.Approval_Id, 0)
    )
        THROW 51019, 'The receipt must match the original procurement order.', 1;

    INSERT INTO @Receipts
    SELECT i.Branch_Id, i.Item_Id, SUM(i.Quantity)
    FROM inserted i LEFT JOIN deleted d ON d.Order_Id = i.Order_Id
    WHERE i.Status = 'Received' AND (d.Order_Id IS NULL OR d.Status <> i.Status)
    GROUP BY i.Branch_Id, i.Item_Id;

    INSERT INTO INVENTORY (Branch_Id, Item_Id, Quantity, Received_Date)
    SELECT x.Branch_Id, x.Item_Id, 0, CAST(GETDATE() AS DATE)
    FROM @Receipts x WHERE NOT EXISTS (
        SELECT 1 FROM INVENTORY n WITH (UPDLOCK, HOLDLOCK)
        WHERE n.Branch_Id = x.Branch_Id AND n.Item_Id = x.Item_Id
    );

    UPDATE n SET Quantity = n.Quantity + x.Qty, Received_Date = CAST(GETDATE() AS DATE)
    FROM INVENTORY n JOIN @Receipts x ON x.Branch_Id = n.Branch_Id AND x.Item_Id = n.Item_Id;

    INSERT INTO AUDIT_LOG (User_Id, Entity_Name, Record_Id, Action_Name, Details)
    SELECT TRY_CAST(SESSION_CONTEXT(N'User_Id') AS INT), 'PROCUREMENT_ORDER', i.Order_Id, 'Received', i.Supplier
    FROM inserted i LEFT JOIN deleted d ON d.Order_Id = i.Order_Id
    WHERE i.Status = 'Received' AND (d.Order_Id IS NULL OR d.Status <> i.Status);
END;
GO

-- Keep an approval history and a timestamped audit trail
CREATE OR ALTER TRIGGER TR_APPROVAL_History ON APPROVAL_REQUEST
AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1 FROM inserted i LEFT JOIN deleted d ON d.Approval_Id = i.Approval_Id
        WHERE (d.Approval_Id IS NULL AND i.Status <> 'Pending') OR
              (d.Approval_Id IS NOT NULL AND i.Status <> d.Status AND NOT (
                (d.Status = 'Pending' AND i.Status IN ('Approved','Rejected')) OR
                (d.Status = 'Approved' AND i.Status = 'Executed')
              ))
    )
        THROW 51020, 'Invalid approval status change.', 1;

    INSERT INTO APPROVAL_HISTORY (Approval_Id, Changed_By, Status, Note)
    SELECT i.Approval_Id, COALESCE(TRY_CAST(SESSION_CONTEXT(N'User_Id') AS INT), i.Decision_By, i.Requested_By),
           i.Status, CASE WHEN d.Approval_Id IS NULL THEN i.Reason ELSE i.Status END
    FROM inserted i LEFT JOIN deleted d ON d.Approval_Id = i.Approval_Id
    WHERE d.Approval_Id IS NULL OR d.Status <> i.Status;

    INSERT INTO AUDIT_LOG (User_Id, Entity_Name, Record_Id, Action_Name, Details)
    SELECT COALESCE(TRY_CAST(SESSION_CONTEXT(N'User_Id') AS INT), i.Decision_By, i.Requested_By),
           'APPROVAL_REQUEST', i.Approval_Id, i.Status, i.Action_Type
    FROM inserted i LEFT JOIN deleted d ON d.Approval_Id = i.Approval_Id
    WHERE d.Approval_Id IS NULL OR d.Status <> i.Status;
END;
GO
