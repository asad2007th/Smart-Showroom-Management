USE SmartShowroom_24I2126;
GO

-- Record committed and failed operations
CREATE OR ALTER PROCEDURE Log_Operation
    @Actor_Id INT, @Branch_Id INT, @Category VARCHAR(20), @Operation VARCHAR(35),
    @Record_Id INT, @Result VARCHAR(12), @Amount DECIMAL(14,2) = NULL
AS
BEGIN
    SET NOCOUNT ON;
    INSERT INTO TRANSACTION_LOG (User_Id, Branch_Id, Category, Operation, Record_Id, Result, Amount)
    VALUES (@Actor_Id, @Branch_Id, @Category, @Operation, @Record_Id, @Result, @Amount);

    IF @Result = 'Committed'
        INSERT INTO AUDIT_LOG (User_Id, Entity_Name, Record_Id, Action_Name)
        VALUES (@Actor_Id, @Category, @Record_Id, @Operation);
END;
GO

-- Read login and permissions through the gateway
CREATE OR ALTER PROCEDURE Get_Login @Username VARCHAR(40)
AS
BEGIN
    SET NOCOUNT ON;
    SELECT User_Id, Password_Hash FROM APP_USER WHERE Username = @Username AND Is_Active = 1;
END;
GO

CREATE OR ALTER PROCEDURE Get_Session_User @Actor_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SELECT u.User_Id, u.Username, u.Full_Name, u.Branch_Id, b.Branch_Name, r.Role_Name, p.Permission_Code
    FROM APP_USER u JOIN BRANCH b ON b.Branch_Id = u.Branch_Id
    JOIN ROLE r ON r.Role_Id = u.Role_Id
    JOIN ROLE_PERMISSION rp ON rp.Role_Id = r.Role_Id
    JOIN PERMISSION p ON p.Permission_Id = rp.Permission_Id
    WHERE u.User_Id = @Actor_Id AND u.Is_Active = 1;
END;
GO

CREATE OR ALTER PROCEDURE Login_Event @Actor_Id INT, @Event VARCHAR(20)
AS
BEGIN
    SET NOCOUNT ON;
    IF @Event IN ('Signed in','Signed out','Failed sign in')
        INSERT INTO AUDIT_LOG (User_Id, Entity_Name, Record_Id, Action_Name)
        VALUES (@Actor_Id, 'APP_USER', @Actor_Id, @Event);
END;
GO

-- Open inquiry
CREATE OR ALTER PROCEDURE Create_Inquiry
    @Actor_Id INT, @Branch_Id INT, @Model_Id INT, @Type VARCHAR(20), @Source VARCHAR(15),
    @Priority VARCHAR(10), @CNIC CHAR(13), @Fname VARCHAR(30), @Lname VARCHAR(30),
    @Phone VARCHAR(15), @Email VARCHAR(80), @Notes VARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Customer_Id INT, @Record_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Customer_Id = Customer_Id FROM CUSTOMER WITH (UPDLOCK, HOLDLOCK) WHERE CNIC = @CNIC;
        IF @Customer_Id IS NULL
        BEGIN
            INSERT INTO CUSTOMER (CNIC, Fname, Lname, Phone, Email)
            VALUES (@CNIC, @Fname, @Lname, @Phone, @Email);
            SET @Customer_Id = SCOPE_IDENTITY();
        END;

        INSERT INTO INQUIRY (Customer_Id, Branch_Id, Model_Id, Inquiry_Type, Source, Priority, Notes)
        VALUES (@Customer_Id, @Branch_Id, @Model_Id, @Type, @Source, @Priority, @Notes);
        SET @Record_Id = SCOPE_IDENTITY();

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Open inquiry', @Record_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Open inquiry', @Record_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Assign consultant
CREATE OR ALTER PROCEDURE Assign_Consultant
    @Actor_Id INT, @Inquiry_Id INT, @Consultant_Id INT, @Branch_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Specialty VARCHAR(20);

    BEGIN TRY
        BEGIN TRANSACTION;
        IF @Inquiry_Id IS NULL
            SELECT TOP 1 @Inquiry_Id = Inquiry_Id FROM INQUIRY WITH (UPDLOCK, ROWLOCK)
            WHERE Branch_Id = @Branch_Id AND Status = 'New' AND Consultant_Id IS NULL
            ORDER BY CASE Priority WHEN 'Hot' THEN 1 WHEN 'Warm' THEN 2 ELSE 3 END, Inquiry_At, Inquiry_Id;

        SELECT @Branch_Id = q.Branch_Id,
               @Specialty = CASE WHEN q.Inquiry_Type = 'Trade-in' THEN 'Used Cars'
                                 WHEN m.Category = 'Commercial' THEN 'Commercial' ELSE 'New Cars' END
        FROM INQUIRY q WITH (UPDLOCK, ROWLOCK) JOIN VEHICLE_MODEL m ON m.Model_Id = q.Model_Id
        WHERE q.Inquiry_Id = @Inquiry_Id AND q.Consultant_Id IS NULL AND q.Status = 'New';

        IF @@ROWCOUNT = 0 THROW 51101, 'Select an unassigned new lead.', 1;

        IF @Consultant_Id IS NULL
            SELECT TOP 1 @Consultant_Id = Consultant_Id FROM SALES_CONSULTANT WITH (UPDLOCK, ROWLOCK)
            WHERE Branch_Id = @Branch_Id AND Status = 'Available'
            ORDER BY CASE WHEN Specialty = @Specialty THEN 0 ELSE 1 END, Consultant_Id;

        IF NOT EXISTS (SELECT 1 FROM SALES_CONSULTANT WITH (UPDLOCK, ROWLOCK)
                       WHERE Consultant_Id = @Consultant_Id AND Branch_Id = @Branch_Id AND Status = 'Available')
            THROW 51102, 'There is no available consultant for this lead at its branch.', 1;

        UPDATE INQUIRY SET Consultant_Id = @Consultant_Id WHERE Inquiry_Id = @Inquiry_Id;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Assign consultant', @Inquiry_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Inquiry_Id AS Record_Id, @Consultant_Id AS Consultant_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Assign consultant', @Inquiry_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Change inquiry stage
CREATE OR ALTER PROCEDURE Change_Lead
    @Actor_Id INT, @Inquiry_Id INT, @Stage VARCHAR(15)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Branch_Id FROM INQUIRY WITH (UPDLOCK, ROWLOCK) WHERE Inquiry_Id = @Inquiry_Id;

        IF @Stage NOT IN ('Contacted','Lost') THROW 51103, 'Choose Contacted or Lost.', 1;
        IF @Stage = 'Lost' AND EXISTS (SELECT 1 FROM BOOKING WHERE Inquiry_Id = @Inquiry_Id AND Status <> 'Cancelled')
            THROW 51104, 'An active booking must be handled through its booking record.', 1;

        UPDATE INQUIRY SET Status = @Stage,
               Contacted_At = CASE WHEN @Stage = 'Contacted' THEN SYSDATETIME() ELSE Contacted_At END
        WHERE Inquiry_Id = @Inquiry_Id AND (
            (@Stage = 'Lost' AND Status NOT IN ('Delivered','Lost','Booked')) OR
            (@Stage = 'Contacted' AND Status = 'New' AND Consultant_Id IS NOT NULL)
        );
        IF @@ROWCOUNT = 0 THROW 51105, 'Assign the inquiry to a consultant first.', 1;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Change inquiry stage', @Inquiry_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Inquiry_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Change inquiry stage', @Inquiry_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Reset consultant availability
CREATE OR ALTER PROCEDURE Reset_Consultant
    @Actor_Id INT, @Consultant_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Branch_Id FROM SALES_CONSULTANT WITH (UPDLOCK, ROWLOCK) WHERE Consultant_Id = @Consultant_Id;
        UPDATE SALES_CONSULTANT SET Status = 'Available' WHERE Consultant_Id = @Consultant_Id AND Status = 'Completed';
        IF @@ROWCOUNT = 0 THROW 51106, 'Select a completed consultant assignment.', 1;

        INSERT INTO CONSULTANT_ACTIVITY (Consultant_Id, Inquiry_Id, Status)
        SELECT TOP 1 Consultant_Id, Inquiry_Id, 'Available' FROM CONSULTANT_ACTIVITY
        WHERE Consultant_Id = @Consultant_Id ORDER BY Activity_Id DESC;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Reset consultant availability', @Consultant_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Consultant_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Reset consultant availability', @Consultant_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Schedule test drive
CREATE OR ALTER PROCEDURE Schedule_Test_Drive
    @Actor_Id INT, @Inquiry_Id INT, @Vehicle_Id INT, @Scheduled_At DATETIME2(0)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Model_Id INT, @Record_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Branch_Id, @Model_Id = Model_Id FROM INQUIRY WITH (UPDLOCK, ROWLOCK)
        WHERE Inquiry_Id = @Inquiry_Id AND Status IN ('Contacted','Test Drive');

        IF @Branch_Id IS NULL OR NOT EXISTS (
            SELECT 1 FROM VEHICLE WITH (UPDLOCK, ROWLOCK)
            WHERE Vehicle_Id = @Vehicle_Id AND Branch_Id = @Branch_Id AND Model_Id = @Model_Id AND Status = 'Available'
        )
            THROW 51107, 'Choose an available vehicle of the same model at the inquiry branch.', 1;

        IF @Scheduled_At < SYSDATETIME() THROW 51108, 'Choose a future time.', 1;

        IF EXISTS (SELECT 1 FROM TEST_DRIVE WHERE Inquiry_Id = @Inquiry_Id AND Status = 'Scheduled')
            THROW 51109, 'This inquiry already has a scheduled test drive.', 1;

        INSERT INTO TEST_DRIVE (Inquiry_Id, Vehicle_Id, Scheduled_At) VALUES (@Inquiry_Id, @Vehicle_Id, @Scheduled_At);
        SET @Record_Id = SCOPE_IDENTITY();
        UPDATE INQUIRY SET Status = 'Test Drive' WHERE Inquiry_Id = @Inquiry_Id;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Schedule test drive', @Record_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Schedule test drive', @Record_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Update test drive
CREATE OR ALTER PROCEDURE Complete_Test_Drive
    @Actor_Id INT, @Test_Drive_Id INT, @Outcome VARCHAR(12)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Inquiry_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Inquiry_Id = t.Inquiry_Id, @Branch_Id = q.Branch_Id
        FROM TEST_DRIVE t JOIN INQUIRY q ON q.Inquiry_Id = t.Inquiry_Id
        WHERE t.Test_Drive_Id = @Test_Drive_Id;
        IF @Outcome NOT IN ('Completed','Cancelled') THROW 51110, 'Choose a test drive result.', 1;

        UPDATE TEST_DRIVE SET Status = @Outcome, Completed_At = CASE WHEN @Outcome = 'Completed' THEN SYSDATETIME() END
        WHERE Test_Drive_Id = @Test_Drive_Id AND Status = 'Scheduled';
        IF @@ROWCOUNT = 0 THROW 51111, 'Select a scheduled test drive.', 1;

        IF @Outcome = 'Completed'
            UPDATE INQUIRY SET Status = 'Negotiation' WHERE Inquiry_Id = @Inquiry_Id AND Status = 'Test Drive';

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Update test drive', @Test_Drive_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Test_Drive_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Update test drive', @Test_Drive_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Reserve vehicle
CREATE OR ALTER PROCEDURE Reserve_Vehicle
    @Actor_Id INT, @Inquiry_Id INT, @Vehicle_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Price DECIMAL(14,2), @Record_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Branch_Id FROM INQUIRY WITH (UPDLOCK, ROWLOCK)
        WHERE Inquiry_Id = @Inquiry_Id AND Status = 'Negotiation';
        IF @Branch_Id IS NULL THROW 51112, 'This lead must be in Negotiation before booking.', 1;

        SELECT @Price = Sale_Price FROM VEHICLE WITH (UPDLOCK, ROWLOCK)
        WHERE Vehicle_Id = @Vehicle_Id AND Status = 'Available';
        IF @Price IS NULL THROW 51113, 'This chassis is already reserved, sold or unavailable.', 1;

        INSERT INTO BOOKING (Inquiry_Id, Vehicle_Id, Pickup_Branch_Id, Agreed_Price, Reference)
        VALUES (@Inquiry_Id, @Vehicle_Id, @Branch_Id, @Price, 'BK-' + LEFT(CONVERT(VARCHAR(36), NEWID()), 23));
        SET @Record_Id = SCOPE_IDENTITY();

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Reserve vehicle', @Record_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Reserve vehicle', @Vehicle_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Record payment and invoice
CREATE OR ALTER PROCEDURE Record_Payment
    @Actor_Id INT, @Booking_Id INT, @Job_Id INT, @Amount DECIMAL(14,2), @Method VARCHAR(12),
    @Reference VARCHAR(32), @Bank VARCHAR(60), @Lease_Details VARCHAR(80)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Record_Id INT, @Total DECIMAL(14,2), @Paid DECIMAL(14,2), @Refunded DECIMAL(14,2);

    BEGIN TRY
        BEGIN TRANSACTION;
        IF (@Booking_Id IS NULL AND @Job_Id IS NULL) OR (@Booking_Id IS NOT NULL AND @Job_Id IS NOT NULL)
            THROW 51114, 'Choose exactly one booking or service job.', 1;

        IF @Booking_Id IS NOT NULL
            SELECT @Total = Agreed_Price - Discount, @Branch_Id = Pickup_Branch_Id
            FROM BOOKING WITH (UPDLOCK, ROWLOCK) WHERE Booking_Id = @Booking_Id AND Status IN ('Reserved','Sold');
        ELSE
            SELECT @Total = j.Quoted_Amount, @Branch_Id = COALESCE(w.Branch_Id, k.Pickup_Branch_Id)
            FROM SERVICE_JOB j WITH (UPDLOCK, ROWLOCK) JOIN BOOKING k ON k.Booking_Id = j.Booking_Id
            LEFT JOIN SERVICE_BAY b ON b.Bay_Id = j.Bay_Id LEFT JOIN WORKSHOP w ON w.Workshop_Id = b.Workshop_Id
            WHERE j.Job_Id = @Job_Id AND j.Status = 'Completed';

        IF @Total IS NULL THROW 51115, 'Select an open sale or completed service job.', 1;
        IF @Amount <= 0 THROW 51116, 'Payment must be greater than zero.', 1;

        SELECT @Paid = ISNULL(SUM(Amount),0) FROM PAYMENT WHERE Booking_Id = @Booking_Id OR Job_Id = @Job_Id;
        SELECT @Refunded = ISNULL(SUM(r.Amount),0) FROM REFUND r JOIN PAYMENT p ON p.Payment_Id = r.Payment_Id
        WHERE r.Status = 'Refunded' AND (p.Booking_Id = @Booking_Id OR p.Job_Id = @Job_Id);

        IF @Paid - @Refunded + @Amount > @Total
            THROW 51117, 'Payment would exceed the outstanding balance.', 1;

        INSERT INTO PAYMENT (Booking_Id, Job_Id, Received_By, Amount, Payment_Method, Reference, Bank_Name, Lease_Details)
        VALUES (@Booking_Id, @Job_Id, @Actor_Id, @Amount, @Method, @Reference, @Bank, @Lease_Details);
        SET @Record_Id = SCOPE_IDENTITY();

        INSERT INTO INVOICE (Payment_Id, Invoice_No)
        VALUES (@Record_Id, 'INV-AUR-' + CAST(1000 + @Record_Id AS VARCHAR(20)));

        IF @Booking_Id IS NOT NULL AND @Paid - @Refunded + @Amount = @Total
            UPDATE BOOKING SET Status = 'Sold' WHERE Booking_Id = @Booking_Id AND Status = 'Reserved';

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Sale', 'Record payment and invoice', @Record_Id, 'Committed', @Amount;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Sale', 'Record payment and invoice', @Record_Id, 'Rolled Back', @Amount;
        THROW;
    END CATCH
END;
GO

-- Finish booking
CREATE OR ALTER PROCEDURE Finish_Booking
    @Actor_Id INT, @Booking_Id INT, @Outcome VARCHAR(12)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Today DATE = CAST(GETDATE() AS DATE);

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Pickup_Branch_Id FROM BOOKING WITH (UPDLOCK, ROWLOCK) WHERE Booking_Id = @Booking_Id;
        IF @Branch_Id IS NULL OR @Outcome NOT IN ('Delivered','Cancelled') THROW 51118, 'Choose a booking and valid outcome.', 1;

        UPDATE BOOKING SET Status = @Outcome, Delivered_At = CASE WHEN @Outcome = 'Delivered' THEN SYSDATETIME() END
        WHERE Booking_Id = @Booking_Id AND (Status = 'Sold' AND @Outcome = 'Delivered' OR Status = 'Reserved' AND @Outcome = 'Cancelled');
        IF @@ROWCOUNT = 0 THROW 51119, 'Only a sold vehicle can be delivered or a reservation cancelled.', 1;

        IF @Outcome = 'Delivered'
        BEGIN
            INSERT INTO WARRANTY (Booking_Id, Start_Date, End_Date, Coverage)
            VALUES (@Booking_Id, @Today, DATEADD(YEAR,3,@Today), 'Powertrain and electrical');

            INSERT INTO SERVICE_REMINDER (Booking_Id, Due_Date, Reason)
            VALUES (@Booking_Id, DATEADD(DAY,30,@Today), 'First 1,000 km inspection');
        END;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Finish booking', @Booking_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Booking_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Finish booking', @Booking_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Apply small discount
CREATE OR ALTER PROCEDURE Set_Small_Discount
    @Actor_Id INT, @Booking_Id INT, @Amount DECIMAL(14,2)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Price DECIMAL(14,2);

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Pickup_Branch_Id, @Price = Agreed_Price FROM BOOKING WITH (UPDLOCK, ROWLOCK)
        WHERE Booking_Id = @Booking_Id AND Status = 'Reserved';
        IF @Price IS NULL OR @Amount < 0 OR @Amount > @Price * 0.02
            THROW 51120, 'This booking needs an approval request for a discount above 2%.', 1;
        IF EXISTS (SELECT 1 FROM V_BOOKINGS WHERE Booking_Id = @Booking_Id AND Paid > Net_Price + Discount - @Amount)
            THROW 51121, 'The discount would exceed the unpaid balance.', 1;

        UPDATE BOOKING SET Discount = @Amount WHERE Booking_Id = @Booking_Id;
        IF EXISTS (SELECT 1 FROM V_BOOKINGS WHERE Booking_Id = @Booking_Id AND Balance = 0)
            UPDATE BOOKING SET Status = 'Sold' WHERE Booking_Id = @Booking_Id;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Apply small discount', @Booking_Id, 'Committed', @Amount;
        COMMIT TRANSACTION;
        SELECT @Booking_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Apply small discount', @Booking_Id, 'Rolled Back', @Amount;
        THROW;
    END CATCH
END;
GO

-- Record trade-in valuation
CREATE OR ALTER PROCEDURE Record_Trade_In
    @Actor_Id INT, @Inquiry_Id INT, @VIN CHAR(17), @Amount DECIMAL(14,2), @Notes VARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Consultant_Id INT, @Record_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Branch_Id, @Consultant_Id = Consultant_Id FROM INQUIRY WITH (UPDLOCK, ROWLOCK)
        WHERE Inquiry_Id = @Inquiry_Id AND Inquiry_Type = 'Trade-in';

        IF @Consultant_Id IS NULL OR @VIN LIKE '%[^A-HJ-NPR-Z0-9]%' OR @Amount <= 0
            THROW 51122, 'Use an assigned trade-in inquiry, a valid VIN and a positive valuation.', 1;

        INSERT INTO TRADE_IN_VALUATION (Inquiry_Id, Consultant_Id, VIN, Appraised_Value, Condition_Notes)
        VALUES (@Inquiry_Id, @Consultant_Id, @VIN, @Amount, @Notes);
        SET @Record_Id = SCOPE_IDENTITY();

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Record trade-in valuation', @Record_Id, 'Committed', @Amount;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Record trade-in valuation', @Record_Id, 'Rolled Back', @Amount;
        THROW;
    END CATCH
END;
GO

-- Save insurance policy
CREATE OR ALTER PROCEDURE Save_Insurance
    @Actor_Id INT, @Booking_Id INT, @Insurer VARCHAR(60), @Policy VARCHAR(30), @Expires DATE
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Record_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Pickup_Branch_Id FROM BOOKING WITH (UPDLOCK, ROWLOCK)
        WHERE Booking_Id = @Booking_Id AND Status IN ('Sold','Delivered');

        IF @Branch_Id IS NULL OR @Expires <= CAST(GETDATE() AS DATE)
            THROW 51123, 'Select a sold vehicle and a future policy expiration date.', 1;

        INSERT INTO INSURANCE (Booking_Id, Insurer, Policy_No, Expires_Date)
        VALUES (@Booking_Id, @Insurer, @Policy, @Expires);
        SET @Record_Id = SCOPE_IDENTITY();

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Save insurance policy', @Record_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Save insurance policy', @Record_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Request approval
CREATE OR ALTER PROCEDURE Request_Approval
    @Actor_Id INT, @Action VARCHAR(20), @Target_Id INT, @Branch_Id INT, @Destination_Id INT,
    @Item_Id INT, @Qty INT, @Amount DECIMAL(14,2), @Reason VARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Record_Id INT, @Role VARCHAR(30), @Value DECIMAL(14,2);

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Role = r.Role_Name FROM APP_USER u JOIN ROLE r ON r.Role_Id = u.Role_Id WHERE u.User_Id = @Actor_Id;
        IF @Actor_Id IS NULL OR NOT (
            @Role = 'Administrator' OR (@Role = 'Sales Consultant' AND @Action = 'Discount') OR
            (@Role = 'Inventory Manager' AND @Action = 'Transfer') OR (@Role = 'Finance Officer' AND @Action = 'Refund')
        )
            THROW 51124, 'Your role cannot request this action.', 1;

        IF @Action = 'Discount'
        BEGIN
            SET @Branch_Id = NULL;
            SELECT @Branch_Id = Pickup_Branch_Id, @Value = Agreed_Price FROM BOOKING WITH (UPDLOCK, ROWLOCK)
            WHERE Booking_Id = @Target_Id AND Status = 'Reserved';
            IF @Value IS NULL OR @Amount <= @Value * 0.02 OR @Amount >= @Value
                THROW 51125, 'Select a reserved booking and a discount above 2% and below its price.', 1;
        END;

        IF @Action = 'Transfer'
        BEGIN
            IF @Branch_Id IS NULL OR @Destination_Id IS NULL OR @Branch_Id = @Destination_Id OR @Qty < 1 OR
               (@Target_Id IS NULL AND @Item_Id IS NULL) OR (@Target_Id IS NOT NULL AND (@Item_Id IS NOT NULL OR @Qty <> 1))
                THROW 51126, 'Choose two different branches and one vehicle or an item quantity.', 1;

            IF @Target_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM VEHICLE WHERE Vehicle_Id = @Target_Id
                 AND Branch_Id = @Branch_Id AND Status IN ('Available','Reserved','Sold'))
                THROW 51127, 'Select an eligible vehicle from the sending branch.', 1;

            IF @Item_Id IS NOT NULL AND NOT EXISTS (SELECT 1 FROM INVENTORY WHERE Branch_Id = @Branch_Id
                 AND Item_Id = @Item_Id AND Quantity >= @Qty)
                THROW 51128, 'The sending branch cannot supply that quantity.', 1;
        END;

        IF @Action = 'Refund'
        BEGIN
            SET @Branch_Id = NULL;
            SELECT @Branch_Id = Branch_Id, @Value = Amount FROM V_PAYMENTS WHERE Payment_Id = @Target_Id;
            IF @Value IS NULL OR @Amount <= 0 OR @Amount > @Value
                THROW 51129, 'Select a payment and an amount within the original payment.', 1;
        END;

        IF @Action NOT IN ('Discount','Transfer','Refund') THROW 51130, 'Invalid approval type.', 1;

        INSERT INTO APPROVAL_REQUEST (Action_Type, Branch_Id, Requested_By, Reason)
        VALUES (@Action, @Branch_Id, @Actor_Id, @Reason);
        SET @Record_Id = SCOPE_IDENTITY();

        IF @Action = 'Discount'
            INSERT INTO DISCOUNT_REQUEST (Booking_Id, Approval_Id, Amount) VALUES (@Target_Id, @Record_Id, @Amount);
        IF @Action = 'Transfer'
            INSERT INTO INVENTORY_TRANSFER (Approval_Id, From_Branch_Id, To_Branch_Id, Vehicle_Id, Item_Id, Quantity)
            VALUES (@Record_Id, @Branch_Id, @Destination_Id, @Target_Id, @Item_Id, @Qty);
        IF @Action = 'Refund'
            INSERT INTO REFUND (Payment_Id, Approval_Id, Amount) VALUES (@Target_Id, @Record_Id, @Amount);

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Request approval', @Record_Id, 'Committed', @Amount;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Request approval', @Record_Id, 'Rolled Back', @Amount;
        THROW;
    END CATCH
END;
GO

-- Decide approval
CREATE OR ALTER PROCEDURE Decide_Approval
    @Actor_Id INT, @Approval_Id INT, @Outcome VARCHAR(12)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Requester_Id INT, @Action VARCHAR(20), @Role VARCHAR(30);

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Branch_Id, @Requester_Id = Requested_By, @Action = Action_Type
        FROM APPROVAL_REQUEST WITH (UPDLOCK, ROWLOCK) WHERE Approval_Id = @Approval_Id AND Status = 'Pending';

        SELECT @Role = r.Role_Name FROM APP_USER u JOIN ROLE r ON r.Role_Id = u.Role_Id WHERE u.User_Id = @Actor_Id;
        IF @Role <> 'Administrator' AND (@Role <> 'Finance Officer' OR @Action = 'Transfer')
            THROW 51131, 'Your role cannot decide this request.', 1;
        IF @Requester_Id IS NULL OR @Requester_Id = @Actor_Id OR @Outcome NOT IN ('Approved','Rejected')
            THROW 51132, 'Choose another user''s pending request and an approved or rejected decision.', 1;

        UPDATE APPROVAL_REQUEST SET Status = @Outcome, Decision_By = @Actor_Id, Decision_At = SYSDATETIME()
        WHERE Approval_Id = @Approval_Id;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Decide approval', @Approval_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Approval_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Decide approval', @Approval_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Request procurement order
CREATE OR ALTER PROCEDURE Create_Procurement
    @Actor_Id INT, @Branch_Id INT, @Item_Id INT, @Qty INT,
    @Unit_Price DECIMAL(14,2), @Supplier VARCHAR(80)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Approval_Id INT, @Record_Id INT, @Total DECIMAL(14,2);

    BEGIN TRY
        BEGIN TRANSACTION;
        IF @Qty <= 0 OR @Unit_Price <= 0 THROW 51133, 'Quantity and unit price must be positive.', 1;
        SET @Total = @Qty * @Unit_Price;

        IF @Total > 250000
        BEGIN
            INSERT INTO APPROVAL_REQUEST (Action_Type, Branch_Id, Requested_By, Reason)
            VALUES ('Procurement', @Branch_Id, @Actor_Id, 'Procurement exceeds PKR 250,000');
            SET @Approval_Id = SCOPE_IDENTITY();
        END;

        INSERT INTO PROCUREMENT_ORDER (Branch_Id, Item_Id, Ordered_By, Approval_Id, Quantity, Unit_Price, Supplier)
        VALUES (@Branch_Id, @Item_Id, @Actor_Id, @Approval_Id, @Qty, @Unit_Price, @Supplier);
        SET @Record_Id = SCOPE_IDENTITY();

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Procurement', 'Request procurement order', @Record_Id, 'Committed', @Total;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id, @Approval_Id AS Approval_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Procurement', 'Request procurement order', @Record_Id, 'Rolled Back', @Total;
        THROW;
    END CATCH
END;
GO

-- Receive procurement order
CREATE OR ALTER PROCEDURE Receive_Procurement
    @Actor_Id INT, @Order_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Total DECIMAL(14,2);

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Branch_Id, @Total = Quantity * Unit_Price
        FROM PROCUREMENT_ORDER WITH (UPDLOCK, ROWLOCK)
        WHERE Order_Id = @Order_Id AND Status = 'Pending' AND Approval_Id IS NULL;
        IF @Branch_Id IS NULL THROW 51134, 'Select a pending order without approval or use the approvals screen.', 1;
        UPDATE PROCUREMENT_ORDER SET Status = 'Received', Received_At = SYSDATETIME() WHERE Order_Id = @Order_Id;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Procurement', 'Receive procurement order', @Order_Id, 'Committed', @Total;
        COMMIT TRANSACTION;
        SELECT @Order_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Procurement', 'Receive procurement order', @Order_Id, 'Rolled Back', @Total;
        THROW;
    END CATCH
END;
GO

-- Execute approval
CREATE OR ALTER PROCEDURE Execute_Approval
    @Actor_Id INT, @Approval_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Action VARCHAR(20), @Role VARCHAR(30), @Target_Id INT,
            @Amount DECIMAL(14,2), @Lock_Id INT, @Job_Id INT, @Category VARCHAR(20) = 'Operations';

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Action = Action_Type, @Branch_Id = Branch_Id FROM APPROVAL_REQUEST WITH (UPDLOCK, ROWLOCK)
        WHERE Approval_Id = @Approval_Id AND Status = 'Approved';
        IF @Action IS NULL THROW 51135, 'Only approved requests can be executed.', 1;

        SELECT @Role = r.Role_Name FROM APP_USER u JOIN ROLE r ON r.Role_Id = u.Role_Id WHERE u.User_Id = @Actor_Id;
        IF NOT (@Role = 'Administrator' OR
                (@Role = 'Inventory Manager' AND @Action IN ('Transfer','Procurement')) OR
                (@Role = 'Finance Officer' AND @Action IN ('Discount','Refund')))
            THROW 51136, 'Your role cannot execute this request.', 1;

        IF @Action = 'Transfer'
        BEGIN
            UPDATE INVENTORY_TRANSFER SET Status = 'Moved', Moved_At = SYSDATETIME()
            WHERE Approval_Id = @Approval_Id AND Status = 'Pending';
            IF @@ROWCOUNT <> 1 THROW 51137, 'No pending transfer is attached to this approval.', 1;
        END;

        IF @Action = 'Discount'
        BEGIN
            SELECT @Target_Id = Booking_Id, @Amount = Amount FROM DISCOUNT_REQUEST
            WHERE Approval_Id = @Approval_Id AND Applied_At IS NULL;
            SELECT @Lock_Id = Booking_Id FROM BOOKING WITH (UPDLOCK, ROWLOCK)
            WHERE Booking_Id = @Target_Id AND Status = 'Reserved';
            IF @Lock_Id IS NULL OR EXISTS (SELECT 1 FROM V_BOOKINGS WHERE Booking_Id = @Target_Id AND Paid > Agreed_Price - @Amount)
                THROW 51138, 'This discount cannot be applied to the remaining balance.', 1;
            UPDATE BOOKING SET Discount = @Amount WHERE Booking_Id = @Target_Id;
            UPDATE DISCOUNT_REQUEST SET Applied_At = SYSDATETIME() WHERE Approval_Id = @Approval_Id;
            IF EXISTS (SELECT 1 FROM V_BOOKINGS WHERE Booking_Id = @Target_Id AND Balance = 0)
                UPDATE BOOKING SET Status = 'Sold' WHERE Booking_Id = @Target_Id;
        END;

        IF @Action = 'Refund'
        BEGIN
            SET @Category = 'Refund';
            SELECT @Target_Id = p.Booking_Id, @Job_Id = p.Job_Id, @Amount = r.Amount FROM REFUND r
            JOIN PAYMENT p ON p.Payment_Id = r.Payment_Id WHERE r.Approval_Id = @Approval_Id;
            SELECT @Lock_Id = Booking_Id FROM BOOKING WITH (UPDLOCK, ROWLOCK) WHERE Booking_Id = @Target_Id;
            SELECT @Lock_Id = Job_Id FROM SERVICE_JOB WITH (UPDLOCK, ROWLOCK) WHERE Job_Id = @Job_Id;
            UPDATE REFUND SET Status = 'Refunded', Refunded_At = SYSDATETIME() WHERE Approval_Id = @Approval_Id AND Status = 'Pending';
            IF @@ROWCOUNT <> 1 THROW 51139, 'No pending refund is attached to this approval.', 1;
        END;

        IF @Action = 'Procurement'
        BEGIN
            SET @Category = 'Procurement';
            SELECT @Amount = Quantity * Unit_Price FROM PROCUREMENT_ORDER WHERE Approval_Id = @Approval_Id;
            UPDATE PROCUREMENT_ORDER SET Status = 'Received', Received_At = SYSDATETIME()
            WHERE Approval_Id = @Approval_Id AND Status = 'Pending';
            IF @@ROWCOUNT <> 1 THROW 51140, 'No pending order is attached to this approval.', 1;
        END;

        UPDATE APPROVAL_REQUEST SET Status = 'Executed', Executed_At = SYSDATETIME() WHERE Approval_Id = @Approval_Id;

        EXEC Log_Operation @Actor_Id, @Branch_Id, @Category, 'Execute approval', @Approval_Id, 'Committed', @Amount;
        COMMIT TRANSACTION;
        SELECT @Approval_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, @Category, 'Execute approval', @Approval_Id, 'Rolled Back', @Amount;
        THROW;
    END CATCH
END;
GO

-- Open service job
CREATE OR ALTER PROCEDURE Create_Service_Job
    @Actor_Id INT, @Booking_Id INT, @Job_Type VARCHAR(20), @Priority VARCHAR(10),
    @Due_At DATETIME2(0), @Quote DECIMAL(14,2), @Notes VARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Record_Id INT, @Bay_Id INT, @Lock INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Pickup_Branch_Id FROM BOOKING WHERE Booking_Id = @Booking_Id AND Status = 'Delivered';
        IF @Branch_Id IS NULL THROW 51141, 'After-sales jobs require a delivered booking.', 1;
        IF @Due_At <= SYSDATETIME() THROW 51142, 'Choose a future deadline.', 1;

        EXEC @Lock = sys.sp_getapplock @Resource = 'WorkshopBayAllocation', @LockMode = 'Exclusive',
            @LockOwner = 'Transaction', @LockTimeout = 5000;
        IF @Lock < 0 THROW 51143, 'The bay schedule is busy. Try again.', 1;

        SELECT TOP 1 @Bay_Id = b.Bay_Id
        FROM V_WORKSHOP_BAYS b
        JOIN (
            SELECT Workshop_Name, Branch_Id, AVG(CASE WHEN Status = 'Occupied' THEN 1.0 ELSE 0.0 END) AS Load
            FROM V_WORKSHOP_BAYS WHERE Status <> 'Closed' GROUP BY Workshop_Name, Branch_Id
        ) w ON w.Workshop_Name = b.Workshop_Name AND w.Branch_Id = b.Branch_Id
        WHERE b.Status = 'Available'
        ORDER BY w.Load, CASE WHEN b.Branch_Id = @Branch_Id THEN 0 ELSE 1 END, b.Bay_Id;

        INSERT INTO SERVICE_JOB (Booking_Id, Bay_Id, Job_Type, Priority, Status, Due_At, Quoted_Amount, Notes)
        VALUES (@Booking_Id, @Bay_Id, @Job_Type, @Priority, CASE WHEN @Bay_Id IS NULL THEN 'Queued' ELSE 'In Service' END,
                @Due_At, @Quote, @Notes);
        SET @Record_Id = SCOPE_IDENTITY();

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Open service job', @Record_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id, @Bay_Id AS Bay_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Open service job', @Record_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Update service job
CREATE OR ALTER PROCEDURE Manage_Service_Job
    @Actor_Id INT, @Job_Id INT, @Action VARCHAR(12)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Bay_Id INT, @Lock INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Branch_Id FROM V_WORKSHOP_JOBS WHERE Job_Id = @Job_Id AND Status <> 'Completed';
        IF @Branch_Id IS NULL OR @Action NOT IN ('Assign','Escalate','Complete')
            THROW 51144, 'Choose an open service job and a valid action.', 1;

        EXEC @Lock = sys.sp_getapplock @Resource = 'WorkshopBayAllocation', @LockMode = 'Exclusive',
            @LockOwner = 'Transaction', @LockTimeout = 5000;
        IF @Lock < 0 THROW 51143, 'The bay schedule is busy. Try again.', 1;

        IF @Action = 'Assign'
        BEGIN
            SELECT TOP 1 @Bay_Id = b.Bay_Id
            FROM V_WORKSHOP_BAYS b
            JOIN (
                SELECT Workshop_Name, Branch_Id, AVG(CASE WHEN Status = 'Occupied' THEN 1.0 ELSE 0.0 END) AS Load
                FROM V_WORKSHOP_BAYS WHERE Status <> 'Closed' GROUP BY Workshop_Name, Branch_Id
            ) w ON w.Workshop_Name = b.Workshop_Name AND w.Branch_Id = b.Branch_Id
            WHERE b.Status = 'Available'
            ORDER BY w.Load, CASE WHEN b.Branch_Id = @Branch_Id THEN 0 ELSE 1 END, b.Bay_Id;
            IF @Bay_Id IS NULL THROW 51145, 'There are no open bays. The job stays queued.', 1;
            UPDATE SERVICE_JOB SET Bay_Id = @Bay_Id, Status = 'In Service'
            WHERE Job_Id = @Job_Id AND Status = 'Queued';
            IF @@ROWCOUNT = 0 THROW 51146, 'Only queued jobs can be assigned.', 1;
        END;

        IF @Action = 'Escalate'
        BEGIN
            UPDATE SERVICE_JOB SET Priority = 'Urgent' WHERE Job_Id = @Job_Id AND Status <> 'Completed';
            IF @@ROWCOUNT = 0 THROW 51144, 'Choose an open service job and a valid action.', 1;
        END;

        IF @Action = 'Complete'
        BEGIN
            UPDATE SERVICE_JOB SET Status = 'Completed', Finished_At = SYSDATETIME()
            WHERE Job_Id = @Job_Id AND Status = 'In Service';
            IF @@ROWCOUNT = 0 THROW 51147, 'Only active jobs can be completed.', 1;
            UPDATE SERVICE_PART SET Status = 'Consumed', Consumed_At = SYSDATETIME()
            WHERE Job_Id = @Job_Id AND Status = 'Issued';
        END;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Update service job', @Job_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Job_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Update service job', @Job_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Issue service part
CREATE OR ALTER PROCEDURE Issue_Service_Part
    @Actor_Id INT, @Job_Id INT, @Inventory_Id INT, @Qty INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT, @Record_Id INT, @Active_Job INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Active_Job = Job_Id FROM SERVICE_JOB WITH (UPDLOCK, ROWLOCK)
        WHERE Job_Id = @Job_Id AND Status = 'In Service';
        IF @Active_Job IS NULL THROW 51148, 'Parts can be issued only for jobs in service.', 1;
        SELECT @Branch_Id = Branch_Id FROM INVENTORY WHERE Inventory_Id = @Inventory_Id;

        INSERT INTO SERVICE_PART (Job_Id, Inventory_Id, Qty) VALUES (@Job_Id, @Inventory_Id, @Qty);
        SET @Record_Id = SCOPE_IDENTITY();

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Issue service part', @Record_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Issue service part', @Record_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Mark reminder sent
CREATE OR ALTER PROCEDURE Send_Service_Reminder
    @Actor_Id INT, @Reminder_Id INT
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Branch_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Branch_Id = Branch_Id FROM V_SERVICE_REMINDERS WHERE Reminder_Id = @Reminder_Id;
        UPDATE SERVICE_REMINDER SET Status = 'Sent' WHERE Reminder_Id = @Reminder_Id AND Status = 'Pending';
        IF @@ROWCOUNT = 0 THROW 51149, 'Choose a pending reminder.', 1;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Mark reminder sent', @Reminder_Id, 'Committed', NULL;
        COMMIT TRANSACTION;
        SELECT @Reminder_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Mark reminder sent', @Reminder_Id, 'Rolled Back', NULL;
        THROW;
    END CATCH
END;
GO

-- Record expense
CREATE OR ALTER PROCEDURE Record_Expense
    @Actor_Id INT, @Branch_Id INT, @Type VARCHAR(20), @Amount DECIMAL(14,2), @Description VARCHAR(150)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Record_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        IF @Amount <= 0 THROW 51150, 'Expense must be greater than zero.', 1;
        INSERT INTO EXPENSE (Branch_Id, Recorded_By, Expense_Type, Amount, Description)
        VALUES (@Branch_Id, @Actor_Id, @Type, @Amount, @Description);
        SET @Record_Id = SCOPE_IDENTITY();

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Expense', 'Record expense', @Record_Id, 'Committed', @Amount;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Expense', 'Record expense', @Record_Id, 'Rolled Back', @Amount;
        THROW;
    END CATCH
END;
GO

-- Set branch budget
CREATE OR ALTER PROCEDURE Set_Budget
    @Actor_Id INT, @Branch_Id INT, @Year INT, @Month INT, @Amount DECIMAL(14,2)
AS
BEGIN
    SET NOCOUNT ON;
    SET XACT_ABORT ON;
    SET TRANSACTION ISOLATION LEVEL READ COMMITTED;
    EXEC sys.sp_set_session_context @key=N'User_Id', @value=@Actor_Id;
    DECLARE @Record_Id INT;

    BEGIN TRY
        BEGIN TRANSACTION;
        SELECT @Record_Id = Budget_Id FROM BUDGET WITH (UPDLOCK, HOLDLOCK)
        WHERE Branch_Id = @Branch_Id AND Budget_Year = @Year AND Budget_Month = @Month;
        IF @Record_Id IS NULL
        BEGIN
            INSERT INTO BUDGET (Branch_Id, Budget_Year, Budget_Month, Limit_Amount)
            VALUES (@Branch_Id, @Year, @Month, @Amount);
            SET @Record_Id = SCOPE_IDENTITY();
        END
        ELSE
            UPDATE BUDGET SET Limit_Amount = @Amount WHERE Budget_Id = @Record_Id;

        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Set branch budget', @Record_Id, 'Committed', @Amount;
        COMMIT TRANSACTION;
        SELECT @Record_Id AS Record_Id;
    END TRY
    BEGIN CATCH
        IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;
        EXEC Log_Operation @Actor_Id, @Branch_Id, 'Operations', 'Set branch budget', @Record_Id, 'Rolled Back', @Amount;
        THROW;
    END CATCH
END;
GO

-- Submit an inquiry from the public customer form
CREATE OR ALTER PROCEDURE Submit_Customer_Request
    @Branch_Id INT, @Model_Id INT, @Type VARCHAR(20), @Priority VARCHAR(10),
    @CNIC CHAR(13), @Fname VARCHAR(30), @Lname VARCHAR(30),
    @Phone VARCHAR(15), @Email VARCHAR(80), @Notes VARCHAR(200)
AS
BEGIN
    SET NOCOUNT ON;
    EXEC Create_Inquiry NULL, @Branch_Id, @Model_Id, @Type, 'Website',
         @Priority, @CNIC, @Fname, @Lname, @Phone, @Email, @Notes;
END;
GO

-- Write access through procedures
GRANT EXECUTE ON Create_Inquiry TO Showroom_Admin;
GRANT EXECUTE ON Assign_Consultant TO Showroom_Admin;
GRANT EXECUTE ON Change_Lead TO Showroom_Admin;
GRANT EXECUTE ON Reset_Consultant TO Showroom_Admin;
GRANT EXECUTE ON Schedule_Test_Drive TO Showroom_Admin;
GRANT EXECUTE ON Complete_Test_Drive TO Showroom_Admin;
GRANT EXECUTE ON Reserve_Vehicle TO Showroom_Admin;
GRANT EXECUTE ON Finish_Booking TO Showroom_Admin;
GRANT EXECUTE ON Set_Small_Discount TO Showroom_Admin;
GRANT EXECUTE ON Record_Trade_In TO Showroom_Admin;
GRANT EXECUTE ON Request_Approval TO Showroom_Admin;
GRANT EXECUTE ON Create_Service_Job TO Showroom_Admin;
GRANT EXECUTE ON Manage_Service_Job TO Showroom_Admin;
GRANT EXECUTE ON Issue_Service_Part TO Showroom_Admin;
GRANT EXECUTE ON Send_Service_Reminder TO Showroom_Admin;
GRANT EXECUTE ON Create_Procurement TO Showroom_Admin;
GRANT EXECUTE ON Receive_Procurement TO Showroom_Admin;
GRANT EXECUTE ON Execute_Approval TO Showroom_Admin;
GRANT EXECUTE ON Record_Payment TO Showroom_Admin;
GRANT EXECUTE ON Record_Expense TO Showroom_Admin;
GRANT EXECUTE ON Set_Budget TO Showroom_Admin;
GRANT EXECUTE ON Save_Insurance TO Showroom_Admin;
GRANT EXECUTE ON Decide_Approval TO Showroom_Admin;
GRANT EXECUTE ON Create_Inquiry TO Showroom_Sales;
GRANT EXECUTE ON Assign_Consultant TO Showroom_Sales;
GRANT EXECUTE ON Change_Lead TO Showroom_Sales;
GRANT EXECUTE ON Reset_Consultant TO Showroom_Sales;
GRANT EXECUTE ON Schedule_Test_Drive TO Showroom_Sales;
GRANT EXECUTE ON Complete_Test_Drive TO Showroom_Sales;
GRANT EXECUTE ON Reserve_Vehicle TO Showroom_Sales;
GRANT EXECUTE ON Finish_Booking TO Showroom_Sales;
GRANT EXECUTE ON Set_Small_Discount TO Showroom_Sales;
GRANT EXECUTE ON Record_Trade_In TO Showroom_Sales;
GRANT EXECUTE ON Request_Approval TO Showroom_Sales;
GRANT EXECUTE ON Create_Service_Job TO Showroom_Workshop;
GRANT EXECUTE ON Manage_Service_Job TO Showroom_Workshop;
GRANT EXECUTE ON Issue_Service_Part TO Showroom_Workshop;
GRANT EXECUTE ON Send_Service_Reminder TO Showroom_Workshop;
GRANT EXECUTE ON Request_Approval TO Showroom_Inventory;
GRANT EXECUTE ON Create_Procurement TO Showroom_Inventory;
GRANT EXECUTE ON Receive_Procurement TO Showroom_Inventory;
GRANT EXECUTE ON Execute_Approval TO Showroom_Inventory;
GRANT EXECUTE ON Record_Payment TO Showroom_Finance;
GRANT EXECUTE ON Record_Expense TO Showroom_Finance;
GRANT EXECUTE ON Set_Budget TO Showroom_Finance;
GRANT EXECUTE ON Save_Insurance TO Showroom_Finance;
GRANT EXECUTE ON Request_Approval TO Showroom_Finance;
GRANT EXECUTE ON Decide_Approval TO Showroom_Finance;
GRANT EXECUTE ON Execute_Approval TO Showroom_Finance;
GRANT EXECUTE ON Get_Login TO App_Gateway;
GRANT EXECUTE ON Get_Session_User TO App_Gateway;
GRANT EXECUTE ON Login_Event TO App_Gateway;
GRANT EXECUTE ON Submit_Customer_Request TO App_Gateway;
GRANT SELECT ON V_BRANCHES TO App_Gateway;
GRANT SELECT ON V_MODELS TO App_Gateway;
GO
