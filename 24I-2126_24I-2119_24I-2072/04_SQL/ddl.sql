-- Aurel Motor Group
USE master;
GO

IF DB_ID('SmartShowroom_24I2126') IS NULL
    CREATE DATABASE SmartShowroom_24I2126;
GO

USE SmartShowroom_24I2126;
GO

-- BRANCH
CREATE TABLE BRANCH (
    Branch_Id          INT IDENTITY(1,1)    NOT NULL,
    Branch_Name        VARCHAR(60)          NOT NULL,
    City               VARCHAR(35)          NOT NULL,
    Address            VARCHAR(150)         NOT NULL,
    Warehouse_Code     VARCHAR(15)          NOT NULL,
    CONSTRAINT PK_BRANCH PRIMARY KEY (Branch_Id),
    CONSTRAINT UQ_BRANCH_Branch_Name UNIQUE (Branch_Name),
    CONSTRAINT UQ_BRANCH_Warehouse_Code UNIQUE (Warehouse_Code)
);
GO

-- ROLE
CREATE TABLE ROLE (
    Role_Id            INT IDENTITY(1,1)    NOT NULL,
    Role_Name          VARCHAR(30)          NOT NULL,
    CONSTRAINT PK_ROLE PRIMARY KEY (Role_Id),
    CONSTRAINT UQ_ROLE_Role_Name UNIQUE (Role_Name)
);
GO

-- PERMISSION
CREATE TABLE PERMISSION (
    Permission_Id      INT IDENTITY(1,1)    NOT NULL,
    Permission_Code    VARCHAR(40)          NOT NULL,
    Permission_Name    VARCHAR(80)          NOT NULL,
    CONSTRAINT PK_PERMISSION PRIMARY KEY (Permission_Id),
    CONSTRAINT UQ_PERMISSION_Permission_Code UNIQUE (Permission_Code)
);
GO

-- ROLE_PERMISSION
CREATE TABLE ROLE_PERMISSION (
    Role_Id            INT                  NOT NULL,
    Permission_Id      INT                  NOT NULL,
    CONSTRAINT PK_ROLE_PERMISSION PRIMARY KEY (Role_Id, Permission_Id),
    CONSTRAINT FK_ROLE_PERMISSION_Role_Id FOREIGN KEY (Role_Id)
        REFERENCES ROLE(Role_Id),
    CONSTRAINT FK_ROLE_PERMISSION_Permission_Id FOREIGN KEY (Permission_Id)
        REFERENCES PERMISSION(Permission_Id)
);
GO

-- APP_USER
CREATE TABLE APP_USER (
    User_Id            INT IDENTITY(1,1)    NOT NULL,
    Username           VARCHAR(40)          NOT NULL,
    Full_Name          VARCHAR(80)          NOT NULL,
    Password_Hash      VARCHAR(255)         NOT NULL,
    Role_Id            INT                  NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Is_Active          BIT                  NOT NULL DEFAULT 1,
    CONSTRAINT PK_APP_USER PRIMARY KEY (User_Id),
    CONSTRAINT UQ_APP_USER_Username UNIQUE (Username),
    CONSTRAINT FK_APP_USER_Role_Id FOREIGN KEY (Role_Id)
        REFERENCES ROLE(Role_Id),
    CONSTRAINT FK_APP_USER_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id)
);
GO

-- CUSTOMER
CREATE TABLE CUSTOMER (
    Customer_Id        INT IDENTITY(1,1)    NOT NULL,
    CNIC               CHAR(13)             NOT NULL,
    Fname              VARCHAR(30)          NOT NULL,
    Lname              VARCHAR(30)          NOT NULL,
    Phone              VARCHAR(15)          NOT NULL,
    Email              VARCHAR(80)          NULL,
    Loyalty_Tier       VARCHAR(12)          NOT NULL DEFAULT 'Standard',
    CONSTRAINT PK_CUSTOMER PRIMARY KEY (Customer_Id),
    CONSTRAINT UQ_CUSTOMER_CNIC UNIQUE (CNIC),
    CONSTRAINT CK_CUSTOMER_CNIC CHECK (CNIC NOT LIKE '%[^0-9]%'),
    CONSTRAINT CK_CUSTOMER_Tier CHECK (Loyalty_Tier IN ('Standard','Silver','Gold'))
);
GO

-- VEHICLE_MODEL
CREATE TABLE VEHICLE_MODEL (
    Model_Id           INT IDENTITY(1,1)    NOT NULL,
    Make               VARCHAR(35)          NOT NULL,
    Model_Name         VARCHAR(40)          NOT NULL,
    Variant            VARCHAR(35)          NOT NULL,
    Category           VARCHAR(20)          NOT NULL,
    Low_Stock_Level    INT                  NOT NULL DEFAULT 2,
    CONSTRAINT PK_VEHICLE_MODEL PRIMARY KEY (Model_Id),
    CONSTRAINT UQ_MODEL_Name UNIQUE (Make, Model_Name, Variant),
    CONSTRAINT CK_MODEL_Category CHECK (Category IN ('Passenger','Commercial')),
    CONSTRAINT CK_MODEL_Threshold CHECK (Low_Stock_Level >= 0)
);
GO

-- VEHICLE
CREATE TABLE VEHICLE (
    Vehicle_Id         INT IDENTITY(1,1)    NOT NULL,
    VIN                CHAR(17)             NOT NULL,
    Model_Id           INT                  NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Colour             VARCHAR(30)          NOT NULL,
    Vehicle_Type       VARCHAR(10)          NOT NULL,
    Model_Year         INT                  NOT NULL,
    Purchase_Cost      DECIMAL(14,2)        NOT NULL,
    Sale_Price         DECIMAL(14,2)        NOT NULL,
    Received_Date      DATE                 NOT NULL,
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Available',
    CONSTRAINT PK_VEHICLE PRIMARY KEY (Vehicle_Id),
    CONSTRAINT UQ_VEHICLE_VIN UNIQUE (VIN),
    CONSTRAINT FK_VEHICLE_Model_Id FOREIGN KEY (Model_Id)
        REFERENCES VEHICLE_MODEL(Model_Id),
    CONSTRAINT FK_VEHICLE_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT CK_VEHICLE_VIN CHECK (VIN NOT LIKE '%[^A-HJ-NPR-Z0-9]%'),
    CONSTRAINT CK_VEHICLE_Type CHECK (Vehicle_Type IN ('New','Used','Trade-in')),
    CONSTRAINT CK_VEHICLE_Year CHECK (Model_Year BETWEEN 1980 AND 2100),
    CONSTRAINT CK_VEHICLE_Status CHECK (Status IN ('Available','Reserved','Sold','Delivered')),
    CONSTRAINT CK_VEHICLE_Prices CHECK (Purchase_Cost >= 0 AND Sale_Price > 0)
);
GO

-- SALES_CONSULTANT
CREATE TABLE SALES_CONSULTANT (
    Consultant_Id      INT IDENTITY(1,1)    NOT NULL,
    User_Id            INT                  NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Specialty          VARCHAR(20)          NOT NULL,
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Available',
    CONSTRAINT PK_SALES_CONSULTANT PRIMARY KEY (Consultant_Id),
    CONSTRAINT UQ_SALES_CONSULTANT_User_Id UNIQUE (User_Id),
    CONSTRAINT FK_SALES_CONSULTANT_User_Id FOREIGN KEY (User_Id)
        REFERENCES APP_USER(User_Id),
    CONSTRAINT FK_SALES_CONSULTANT_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT CK_CONSULTANT_Specialty CHECK (Specialty IN ('New Cars','Used Cars','Commercial','Financing')),
    CONSTRAINT CK_CONSULTANT_Status CHECK (Status IN ('Available','Assigned','Busy','Completed'))
);
GO

-- INQUIRY
CREATE TABLE INQUIRY (
    Inquiry_Id         INT IDENTITY(1,1)    NOT NULL,
    Customer_Id        INT                  NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Model_Id           INT                  NOT NULL,
    Consultant_Id      INT                  NULL,
    Inquiry_Type       VARCHAR(20)          NOT NULL,
    Source             VARCHAR(15)          NOT NULL,
    Priority           VARCHAR(10)          NOT NULL,
    Status             VARCHAR(15)          NOT NULL DEFAULT 'New',
    Inquiry_At         DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Contacted_At       DATETIME2(0)         NULL,
    Delivered_At       DATETIME2(0)         NULL,
    Notes              VARCHAR(200)         NULL,
    CONSTRAINT PK_INQUIRY PRIMARY KEY (Inquiry_Id),
    CONSTRAINT FK_INQUIRY_Customer_Id FOREIGN KEY (Customer_Id)
        REFERENCES CUSTOMER(Customer_Id),
    CONSTRAINT FK_INQUIRY_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT FK_INQUIRY_Model_Id FOREIGN KEY (Model_Id)
        REFERENCES VEHICLE_MODEL(Model_Id),
    CONSTRAINT FK_INQUIRY_Consultant_Id FOREIGN KEY (Consultant_Id)
        REFERENCES SALES_CONSULTANT(Consultant_Id),
    CONSTRAINT CK_INQUIRY_Type CHECK (Inquiry_Type IN ('Test Drive','Purchase','Trade-in','Service Appointment')),
    CONSTRAINT CK_INQUIRY_Source CHECK (Source IN ('Website','Mobile','Call Centre','Walk-in')),
    CONSTRAINT CK_INQUIRY_Priority CHECK (Priority IN ('Hot','Warm','Cold')),
    CONSTRAINT CK_INQUIRY_Status CHECK (Status IN ('New','Contacted','Test Drive','Negotiation','Booked','Delivered','Lost')),
    CONSTRAINT CK_INQUIRY_Times CHECK ((Contacted_At IS NULL OR Contacted_At >= Inquiry_At) AND (Delivered_At IS NULL OR Delivered_At >= Inquiry_At))
);
GO

-- CONSULTANT_ACTIVITY
CREATE TABLE CONSULTANT_ACTIVITY (
    Activity_Id        INT IDENTITY(1,1)    NOT NULL,
    Consultant_Id      INT                  NOT NULL,
    Inquiry_Id         INT                  NOT NULL,
    Status             VARCHAR(12)          NOT NULL,
    Activity_At        DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_CONSULTANT_ACTIVITY PRIMARY KEY (Activity_Id),
    CONSTRAINT FK_CONSULTANT_ACTIVITY_Consultant_Id FOREIGN KEY (Consultant_Id)
        REFERENCES SALES_CONSULTANT(Consultant_Id),
    CONSTRAINT FK_CONSULTANT_ACTIVITY_Inquiry_Id FOREIGN KEY (Inquiry_Id)
        REFERENCES INQUIRY(Inquiry_Id),
    CONSTRAINT CK_ACTIVITY_Status CHECK (Status IN ('Available','Assigned','Busy','Completed'))
);
GO

-- TEST_DRIVE
CREATE TABLE TEST_DRIVE (
    Test_Drive_Id      INT IDENTITY(1,1)    NOT NULL,
    Inquiry_Id         INT                  NOT NULL,
    Vehicle_Id         INT                  NOT NULL,
    Scheduled_At       DATETIME2(0)         NOT NULL,
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Scheduled',
    Completed_At       DATETIME2(0)         NULL,
    CONSTRAINT PK_TEST_DRIVE PRIMARY KEY (Test_Drive_Id),
    CONSTRAINT FK_TEST_DRIVE_Inquiry_Id FOREIGN KEY (Inquiry_Id)
        REFERENCES INQUIRY(Inquiry_Id),
    CONSTRAINT FK_TEST_DRIVE_Vehicle_Id FOREIGN KEY (Vehicle_Id)
        REFERENCES VEHICLE(Vehicle_Id),
    CONSTRAINT CK_TEST_DRIVE_Status CHECK (Status IN ('Scheduled','Completed','Cancelled'))
);
GO

-- BOOKING
CREATE TABLE BOOKING (
    Booking_Id         INT IDENTITY(1,1)    NOT NULL,
    Inquiry_Id         INT                  NOT NULL,
    Vehicle_Id         INT                  NOT NULL,
    Pickup_Branch_Id   INT                  NOT NULL,
    Booked_At          DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Agreed_Price       DECIMAL(14,2)        NOT NULL,
    Discount           DECIMAL(14,2)        NOT NULL DEFAULT 0,
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Reserved',
    Delivered_At       DATETIME2(0)         NULL,
    Reference          VARCHAR(32)          NOT NULL,
    CONSTRAINT PK_BOOKING PRIMARY KEY (Booking_Id),
    CONSTRAINT FK_BOOKING_Inquiry_Id FOREIGN KEY (Inquiry_Id)
        REFERENCES INQUIRY(Inquiry_Id),
    CONSTRAINT FK_BOOKING_Vehicle_Id FOREIGN KEY (Vehicle_Id)
        REFERENCES VEHICLE(Vehicle_Id),
    CONSTRAINT FK_BOOKING_Pickup_Branch_Id FOREIGN KEY (Pickup_Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT UQ_BOOKING_Reference UNIQUE (Reference),
    CONSTRAINT UQ_BOOKING_Vehicle UNIQUE (Booking_Id, Vehicle_Id),
    CONSTRAINT CK_BOOKING_Price CHECK (Agreed_Price > 0 AND Discount >= 0 AND Discount < Agreed_Price),
    CONSTRAINT CK_BOOKING_Status CHECK (Status IN ('Reserved','Sold','Delivered','Cancelled'))
);
GO

-- ALLOCATION
CREATE TABLE ALLOCATION (
    Allocation_Id      INT IDENTITY(1,1)    NOT NULL,
    Booking_Id         INT                  NOT NULL,
    Vehicle_Id         INT                  NOT NULL,
    Reserved_At        DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Active',
    Released_At        DATETIME2(0)         NULL,
    CONSTRAINT PK_ALLOCATION PRIMARY KEY (Allocation_Id),
    CONSTRAINT UQ_ALLOCATION_Booking_Id UNIQUE (Booking_Id),
    CONSTRAINT FK_ALLOCATION_Booking_Id FOREIGN KEY (Booking_Id)
        REFERENCES BOOKING(Booking_Id),
    CONSTRAINT FK_ALLOCATION_Vehicle_Id FOREIGN KEY (Vehicle_Id)
        REFERENCES VEHICLE(Vehicle_Id),
    CONSTRAINT FK_ALLOCATION_BOOKING_VEHICLE FOREIGN KEY (Booking_Id, Vehicle_Id) REFERENCES BOOKING(Booking_Id, Vehicle_Id),
    CONSTRAINT CK_ALLOCATION_Status CHECK (Status IN ('Active','Fulfilled','Released'))
);
GO

-- WARRANTY
CREATE TABLE WARRANTY (
    Warranty_Id        INT IDENTITY(1,1)    NOT NULL,
    Booking_Id         INT                  NOT NULL,
    Start_Date         DATE                 NOT NULL,
    End_Date           DATE                 NOT NULL,
    Coverage           VARCHAR(80)          NOT NULL,
    CONSTRAINT PK_WARRANTY PRIMARY KEY (Warranty_Id),
    CONSTRAINT UQ_WARRANTY_Booking_Id UNIQUE (Booking_Id),
    CONSTRAINT FK_WARRANTY_Booking_Id FOREIGN KEY (Booking_Id)
        REFERENCES BOOKING(Booking_Id),
    CONSTRAINT CK_WARRANTY_Dates CHECK (End_Date >= Start_Date)
);
GO

-- INSURANCE
CREATE TABLE INSURANCE (
    Insurance_Id       INT IDENTITY(1,1)    NOT NULL,
    Booking_Id         INT                  NOT NULL,
    Insurer            VARCHAR(60)          NOT NULL,
    Policy_No          VARCHAR(30)          NOT NULL,
    Expires_Date       DATE                 NOT NULL,
    CONSTRAINT PK_INSURANCE PRIMARY KEY (Insurance_Id),
    CONSTRAINT UQ_INSURANCE_Booking_Id UNIQUE (Booking_Id),
    CONSTRAINT FK_INSURANCE_Booking_Id FOREIGN KEY (Booking_Id)
        REFERENCES BOOKING(Booking_Id),
    CONSTRAINT UQ_INSURANCE_Policy_No UNIQUE (Policy_No)
);
GO

-- STOCK_ITEM
CREATE TABLE STOCK_ITEM (
    Item_Id            INT IDENTITY(1,1)    NOT NULL,
    SKU                VARCHAR(24)          NOT NULL,
    Item_Name          VARCHAR(70)          NOT NULL,
    Item_Type          VARCHAR(12)          NOT NULL,
    Unit_Cost          DECIMAL(14,2)        NOT NULL,
    CONSTRAINT PK_STOCK_ITEM PRIMARY KEY (Item_Id),
    CONSTRAINT UQ_STOCK_ITEM_SKU UNIQUE (SKU),
    CONSTRAINT CK_ITEM_Type CHECK (Item_Type IN ('Part','Accessory')),
    CONSTRAINT CK_ITEM_Cost CHECK (Unit_Cost >= 0)
);
GO

-- PART
CREATE TABLE PART (
    Item_Id            INT                  NOT NULL,
    Part_No            VARCHAR(30)          NOT NULL,
    Service_Category   VARCHAR(40)          NOT NULL,
    CONSTRAINT PK_PART PRIMARY KEY (Item_Id),
    CONSTRAINT FK_PART_Item_Id FOREIGN KEY (Item_Id)
        REFERENCES STOCK_ITEM(Item_Id),
    CONSTRAINT UQ_PART_Part_No UNIQUE (Part_No)
);
GO

-- ACCESSORY
CREATE TABLE ACCESSORY (
    Item_Id            INT                  NOT NULL,
    Fitment            VARCHAR(60)          NOT NULL,
    Warranty_Months    INT                  NOT NULL DEFAULT 12,
    CONSTRAINT PK_ACCESSORY PRIMARY KEY (Item_Id),
    CONSTRAINT FK_ACCESSORY_Item_Id FOREIGN KEY (Item_Id)
        REFERENCES STOCK_ITEM(Item_Id),
    CONSTRAINT CK_ACCESSORY_Warranty CHECK (Warranty_Months >= 0)
);
GO

-- INVENTORY
CREATE TABLE INVENTORY (
    Inventory_Id       INT IDENTITY(1,1)    NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Item_Id            INT                  NOT NULL,
    Quantity           INT                  NOT NULL DEFAULT 0,
    Reorder_Level      INT                  NOT NULL DEFAULT 5,
    Received_Date      DATE                 NOT NULL,
    CONSTRAINT PK_INVENTORY PRIMARY KEY (Inventory_Id),
    CONSTRAINT FK_INVENTORY_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT FK_INVENTORY_Item_Id FOREIGN KEY (Item_Id)
        REFERENCES STOCK_ITEM(Item_Id),
    CONSTRAINT UQ_INVENTORY_BranchItem UNIQUE (Branch_Id, Item_Id),
    CONSTRAINT CK_INVENTORY_Qty CHECK (Quantity >= 0 AND Reorder_Level >= 0)
);
GO

-- APPROVAL_REQUEST
CREATE TABLE APPROVAL_REQUEST (
    Approval_Id        INT IDENTITY(1,1)    NOT NULL,
    Action_Type        VARCHAR(20)          NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Requested_By       INT                  NOT NULL,
    Requested_At       DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Reason             VARCHAR(200)         NOT NULL,
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Pending',
    Decision_By        INT                  NULL,
    Decision_At        DATETIME2(0)         NULL,
    Executed_At        DATETIME2(0)         NULL,
    CONSTRAINT PK_APPROVAL_REQUEST PRIMARY KEY (Approval_Id),
    CONSTRAINT FK_APPROVAL_REQUEST_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT FK_APPROVAL_REQUEST_Requested_By FOREIGN KEY (Requested_By)
        REFERENCES APP_USER(User_Id),
    CONSTRAINT FK_APPROVAL_REQUEST_Decision_By FOREIGN KEY (Decision_By)
        REFERENCES APP_USER(User_Id),
    CONSTRAINT CK_APPROVAL_Type CHECK (Action_Type IN ('Discount','Transfer','Refund','Procurement')),
    CONSTRAINT CK_APPROVAL_Status CHECK (Status IN ('Pending','Approved','Rejected','Executed')),
    CONSTRAINT CK_APPROVAL_Decision CHECK ((Status = 'Pending' AND Decision_By IS NULL AND Decision_At IS NULL) OR (Status IN ('Approved','Rejected','Executed') AND Decision_By IS NOT NULL AND Decision_At IS NOT NULL)),
    CONSTRAINT CK_APPROVAL_Execution CHECK ((Status = 'Executed' AND Executed_At IS NOT NULL) OR (Status <> 'Executed' AND Executed_At IS NULL))
);
GO

-- APPROVAL_HISTORY
CREATE TABLE APPROVAL_HISTORY (
    History_Id         INT IDENTITY(1,1)    NOT NULL,
    Approval_Id        INT                  NOT NULL,
    Changed_By         INT                  NOT NULL,
    Status             VARCHAR(12)          NOT NULL,
    Note               VARCHAR(200)         NOT NULL,
    Changed_At         DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_APPROVAL_HISTORY PRIMARY KEY (History_Id),
    CONSTRAINT FK_APPROVAL_HISTORY_Approval_Id FOREIGN KEY (Approval_Id)
        REFERENCES APPROVAL_REQUEST(Approval_Id),
    CONSTRAINT FK_APPROVAL_HISTORY_Changed_By FOREIGN KEY (Changed_By)
        REFERENCES APP_USER(User_Id),
    CONSTRAINT CK_APPROVAL_HISTORY_Status CHECK (Status IN ('Pending','Approved','Rejected','Executed'))
);
GO

-- INVENTORY_TRANSFER
CREATE TABLE INVENTORY_TRANSFER (
    Transfer_Id        INT IDENTITY(1,1)    NOT NULL,
    Approval_Id        INT                  NOT NULL,
    From_Branch_Id     INT                  NOT NULL,
    To_Branch_Id       INT                  NOT NULL,
    Vehicle_Id         INT                  NULL,
    Item_Id            INT                  NULL,
    Quantity           INT                  NOT NULL,
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Pending',
    Moved_At           DATETIME2(0)         NULL,
    CONSTRAINT PK_INVENTORY_TRANSFER PRIMARY KEY (Transfer_Id),
    CONSTRAINT UQ_INVENTORY_TRANSFER_Approval_Id UNIQUE (Approval_Id),
    CONSTRAINT FK_INVENTORY_TRANSFER_Approval_Id FOREIGN KEY (Approval_Id)
        REFERENCES APPROVAL_REQUEST(Approval_Id),
    CONSTRAINT FK_INVENTORY_TRANSFER_From_Branch_Id FOREIGN KEY (From_Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT FK_INVENTORY_TRANSFER_To_Branch_Id FOREIGN KEY (To_Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT FK_INVENTORY_TRANSFER_Vehicle_Id FOREIGN KEY (Vehicle_Id)
        REFERENCES VEHICLE(Vehicle_Id),
    CONSTRAINT FK_INVENTORY_TRANSFER_Item_Id FOREIGN KEY (Item_Id)
        REFERENCES STOCK_ITEM(Item_Id),
    CONSTRAINT CK_TRANSFER_Branch CHECK (From_Branch_Id <> To_Branch_Id),
    CONSTRAINT CK_TRANSFER_Item CHECK ((Vehicle_Id IS NOT NULL AND Item_Id IS NULL AND Quantity = 1) OR (Vehicle_Id IS NULL AND Item_Id IS NOT NULL AND Quantity > 0)),
    CONSTRAINT CK_TRANSFER_Status CHECK (Status IN ('Pending','Moved'))
);
GO

-- DISCOUNT_REQUEST
CREATE TABLE DISCOUNT_REQUEST (
    Discount_Id        INT IDENTITY(1,1)    NOT NULL,
    Booking_Id         INT                  NOT NULL,
    Approval_Id        INT                  NOT NULL,
    Amount             DECIMAL(14,2)        NOT NULL,
    Applied_At         DATETIME2(0)         NULL,
    CONSTRAINT PK_DISCOUNT_REQUEST PRIMARY KEY (Discount_Id),
    CONSTRAINT FK_DISCOUNT_REQUEST_Booking_Id FOREIGN KEY (Booking_Id)
        REFERENCES BOOKING(Booking_Id),
    CONSTRAINT UQ_DISCOUNT_REQUEST_Approval_Id UNIQUE (Approval_Id),
    CONSTRAINT FK_DISCOUNT_REQUEST_Approval_Id FOREIGN KEY (Approval_Id)
        REFERENCES APPROVAL_REQUEST(Approval_Id),
    CONSTRAINT CK_DISCOUNT_Amount CHECK (Amount > 0)
);
GO

-- WORKSHOP
CREATE TABLE WORKSHOP (
    Workshop_Id        INT IDENTITY(1,1)    NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Workshop_Name      VARCHAR(60)          NOT NULL,
    CONSTRAINT PK_WORKSHOP PRIMARY KEY (Workshop_Id),
    CONSTRAINT FK_WORKSHOP_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id)
);
GO

-- SERVICE_BAY
CREATE TABLE SERVICE_BAY (
    Bay_Id             INT IDENTITY(1,1)    NOT NULL,
    Workshop_Id        INT                  NOT NULL,
    Bay_Name           VARCHAR(20)          NOT NULL,
    Is_Open            BIT                  NOT NULL DEFAULT 1,
    CONSTRAINT PK_SERVICE_BAY PRIMARY KEY (Bay_Id),
    CONSTRAINT FK_SERVICE_BAY_Workshop_Id FOREIGN KEY (Workshop_Id)
        REFERENCES WORKSHOP(Workshop_Id),
    CONSTRAINT UQ_BAY_Name UNIQUE (Workshop_Id, Bay_Name)
);
GO

-- SERVICE_JOB
CREATE TABLE SERVICE_JOB (
    Job_Id             INT IDENTITY(1,1)    NOT NULL,
    Booking_Id         INT                  NOT NULL,
    Bay_Id             INT                  NULL,
    Job_Type           VARCHAR(20)          NOT NULL,
    Priority           VARCHAR(10)          NOT NULL,
    Status             VARCHAR(14)          NOT NULL DEFAULT 'Queued',
    Opened_At          DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Due_At             DATETIME2(0)         NOT NULL,
    Finished_At        DATETIME2(0)         NULL,
    Quoted_Amount      DECIMAL(14,2)        NOT NULL DEFAULT 0,
    Notes              VARCHAR(200)         NULL,
    CONSTRAINT PK_SERVICE_JOB PRIMARY KEY (Job_Id),
    CONSTRAINT FK_SERVICE_JOB_Booking_Id FOREIGN KEY (Booking_Id)
        REFERENCES BOOKING(Booking_Id),
    CONSTRAINT FK_SERVICE_JOB_Bay_Id FOREIGN KEY (Bay_Id)
        REFERENCES SERVICE_BAY(Bay_Id),
    CONSTRAINT CK_SERVICE_Type CHECK (Job_Type IN ('Maintenance','Repair','Warranty','Inspection')),
    CONSTRAINT CK_SERVICE_Priority CHECK (Priority IN ('Normal','Urgent')),
    CONSTRAINT CK_SERVICE_Status CHECK (Status IN ('Queued','In Service','Completed')),
    CONSTRAINT CK_SERVICE_Bay CHECK (Status = 'Queued' OR Bay_Id IS NOT NULL),
    CONSTRAINT CK_SERVICE_Quote CHECK (Quoted_Amount >= 0)
);
GO

-- SERVICE_PART
CREATE TABLE SERVICE_PART (
    Service_Part_Id    INT IDENTITY(1,1)    NOT NULL,
    Job_Id             INT                  NOT NULL,
    Inventory_Id       INT                  NOT NULL,
    Qty                INT                  NOT NULL,
    Status             VARCHAR(10)          NOT NULL DEFAULT 'Issued',
    Issued_At          DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Consumed_At        DATETIME2(0)         NULL,
    CONSTRAINT PK_SERVICE_PART PRIMARY KEY (Service_Part_Id),
    CONSTRAINT FK_SERVICE_PART_Job_Id FOREIGN KEY (Job_Id)
        REFERENCES SERVICE_JOB(Job_Id),
    CONSTRAINT FK_SERVICE_PART_Inventory_Id FOREIGN KEY (Inventory_Id)
        REFERENCES INVENTORY(Inventory_Id),
    CONSTRAINT CK_SERVICE_PART_Qty CHECK (Qty > 0),
    CONSTRAINT CK_SERVICE_PART_Status CHECK (Status IN ('Issued','Consumed'))
);
GO

-- SERVICE_REMINDER
CREATE TABLE SERVICE_REMINDER (
    Reminder_Id        INT IDENTITY(1,1)    NOT NULL,
    Booking_Id         INT                  NOT NULL,
    Due_Date           DATE                 NOT NULL,
    Reason             VARCHAR(100)         NOT NULL,
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Pending',
    CONSTRAINT PK_SERVICE_REMINDER PRIMARY KEY (Reminder_Id),
    CONSTRAINT FK_SERVICE_REMINDER_Booking_Id FOREIGN KEY (Booking_Id)
        REFERENCES BOOKING(Booking_Id),
    CONSTRAINT CK_REMINDER_Status CHECK (Status IN ('Pending','Sent'))
);
GO

-- PAYMENT
CREATE TABLE PAYMENT (
    Payment_Id         INT IDENTITY(1,1)    NOT NULL,
    Booking_Id         INT                  NULL,
    Job_Id             INT                  NULL,
    Received_By        INT                  NOT NULL,
    Amount             DECIMAL(14,2)        NOT NULL,
    Payment_Method     VARCHAR(12)          NOT NULL,
    Paid_At            DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Bank_Name          VARCHAR(60)          NULL,
    Lease_Details      VARCHAR(80)          NULL,
    Reference          VARCHAR(32)          NOT NULL,
    CONSTRAINT PK_PAYMENT PRIMARY KEY (Payment_Id),
    CONSTRAINT FK_PAYMENT_Booking_Id FOREIGN KEY (Booking_Id)
        REFERENCES BOOKING(Booking_Id),
    CONSTRAINT FK_PAYMENT_Job_Id FOREIGN KEY (Job_Id)
        REFERENCES SERVICE_JOB(Job_Id),
    CONSTRAINT FK_PAYMENT_Received_By FOREIGN KEY (Received_By)
        REFERENCES APP_USER(User_Id),
    CONSTRAINT UQ_PAYMENT_Reference UNIQUE (Reference),
    CONSTRAINT CK_PAYMENT_Target CHECK ((Booking_Id IS NOT NULL AND Job_Id IS NULL) OR (Booking_Id IS NULL AND Job_Id IS NOT NULL)),
    CONSTRAINT CK_PAYMENT_Amount CHECK (Amount > 0),
    CONSTRAINT CK_PAYMENT_Method CHECK (Payment_Method IN ('Cash','Lease','Installment','Advance')),
    CONSTRAINT CK_PAYMENT_Lease CHECK (Payment_Method <> 'Lease' OR (Bank_Name IS NOT NULL AND Lease_Details IS NOT NULL))
);
GO

-- INVOICE
CREATE TABLE INVOICE (
    Invoice_Id         INT IDENTITY(1,1)    NOT NULL,
    Payment_Id         INT                  NOT NULL,
    Invoice_No         VARCHAR(30)          NOT NULL,
    Issued_At          DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_INVOICE PRIMARY KEY (Invoice_Id),
    CONSTRAINT UQ_INVOICE_Payment_Id UNIQUE (Payment_Id),
    CONSTRAINT FK_INVOICE_Payment_Id FOREIGN KEY (Payment_Id)
        REFERENCES PAYMENT(Payment_Id),
    CONSTRAINT UQ_INVOICE_Invoice_No UNIQUE (Invoice_No)
);
GO

-- REFUND
CREATE TABLE REFUND (
    Refund_Id          INT IDENTITY(1,1)    NOT NULL,
    Payment_Id         INT                  NOT NULL,
    Approval_Id        INT                  NOT NULL,
    Amount             DECIMAL(14,2)        NOT NULL,
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Pending',
    Refunded_At        DATETIME2(0)         NULL,
    CONSTRAINT PK_REFUND PRIMARY KEY (Refund_Id),
    CONSTRAINT FK_REFUND_Payment_Id FOREIGN KEY (Payment_Id)
        REFERENCES PAYMENT(Payment_Id),
    CONSTRAINT UQ_REFUND_Approval_Id UNIQUE (Approval_Id),
    CONSTRAINT FK_REFUND_Approval_Id FOREIGN KEY (Approval_Id)
        REFERENCES APPROVAL_REQUEST(Approval_Id),
    CONSTRAINT CK_REFUND_Amount CHECK (Amount > 0),
    CONSTRAINT CK_REFUND_Status CHECK (Status IN ('Pending','Refunded'))
);
GO

-- EXPENSE
CREATE TABLE EXPENSE (
    Expense_Id         INT IDENTITY(1,1)    NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Recorded_By        INT                  NOT NULL,
    Expense_Type       VARCHAR(20)          NOT NULL,
    Amount             DECIMAL(14,2)        NOT NULL,
    Expense_At         DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Description        VARCHAR(150)         NOT NULL,
    CONSTRAINT PK_EXPENSE PRIMARY KEY (Expense_Id),
    CONSTRAINT FK_EXPENSE_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT FK_EXPENSE_Recorded_By FOREIGN KEY (Recorded_By)
        REFERENCES APP_USER(User_Id),
    CONSTRAINT CK_EXPENSE_Type CHECK (Expense_Type IN ('Procurement','Transport','Commission','Workshop')),
    CONSTRAINT CK_EXPENSE_Amount CHECK (Amount > 0)
);
GO

-- TRADE_IN_VALUATION
CREATE TABLE TRADE_IN_VALUATION (
    Valuation_Id       INT IDENTITY(1,1)    NOT NULL,
    Inquiry_Id         INT                  NOT NULL,
    Consultant_Id      INT                  NOT NULL,
    VIN                CHAR(17)             NOT NULL,
    Appraised_Value    DECIMAL(14,2)        NOT NULL,
    Valued_At          DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Condition_Notes    VARCHAR(200)         NOT NULL,
    CONSTRAINT PK_TRADE_IN_VALUATION PRIMARY KEY (Valuation_Id),
    CONSTRAINT FK_TRADE_IN_VALUATION_Inquiry_Id FOREIGN KEY (Inquiry_Id)
        REFERENCES INQUIRY(Inquiry_Id),
    CONSTRAINT FK_TRADE_IN_VALUATION_Consultant_Id FOREIGN KEY (Consultant_Id)
        REFERENCES SALES_CONSULTANT(Consultant_Id),
    CONSTRAINT CK_VALUATION_Amount CHECK (Appraised_Value > 0)
);
GO

-- PROCUREMENT_ORDER
CREATE TABLE PROCUREMENT_ORDER (
    Order_Id           INT IDENTITY(1,1)    NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Item_Id            INT                  NOT NULL,
    Ordered_By         INT                  NOT NULL,
    Approval_Id        INT                  NULL,
    Quantity           INT                  NOT NULL,
    Unit_Price         DECIMAL(14,2)        NOT NULL,
    Supplier           VARCHAR(80)          NOT NULL,
    Status             VARCHAR(12)          NOT NULL DEFAULT 'Pending',
    Ordered_At         DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Received_At        DATETIME2(0)         NULL,
    CONSTRAINT PK_PROCUREMENT_ORDER PRIMARY KEY (Order_Id),
    CONSTRAINT FK_PROCUREMENT_ORDER_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT FK_PROCUREMENT_ORDER_Item_Id FOREIGN KEY (Item_Id)
        REFERENCES STOCK_ITEM(Item_Id),
    CONSTRAINT FK_PROCUREMENT_ORDER_Ordered_By FOREIGN KEY (Ordered_By)
        REFERENCES APP_USER(User_Id),
    CONSTRAINT FK_PROCUREMENT_ORDER_Approval_Id FOREIGN KEY (Approval_Id)
        REFERENCES APPROVAL_REQUEST(Approval_Id),
    CONSTRAINT CK_ORDER_Qty CHECK (Quantity > 0),
    CONSTRAINT CK_ORDER_Price CHECK (Unit_Price > 0),
    CONSTRAINT CK_ORDER_Status CHECK (Status IN ('Pending','Received'))
);
GO

-- BUDGET
CREATE TABLE BUDGET (
    Budget_Id          INT IDENTITY(1,1)    NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Budget_Year        INT                  NOT NULL,
    Budget_Month       INT                  NOT NULL,
    Limit_Amount       DECIMAL(14,2)        NOT NULL,
    CONSTRAINT PK_BUDGET PRIMARY KEY (Budget_Id),
    CONSTRAINT FK_BUDGET_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT UQ_BUDGET_BranchPeriod UNIQUE (Branch_Id, Budget_Year, Budget_Month),
    CONSTRAINT CK_BUDGET_Period CHECK (Budget_Year BETWEEN 2000 AND 2100 AND Budget_Month BETWEEN 1 AND 12),
    CONSTRAINT CK_BUDGET_Amount CHECK (Limit_Amount > 0)
);
GO

-- STOCK_ALERT
CREATE TABLE STOCK_ALERT (
    Alert_Id           INT IDENTITY(1,1)    NOT NULL,
    Branch_Id          INT                  NOT NULL,
    Item_Id            INT                  NULL,
    Model_Id           INT                  NULL,
    Available_Qty      INT                  NOT NULL,
    Threshold_Qty      INT                  NOT NULL,
    Opened_At          DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    Cleared_At         DATETIME2(0)         NULL,
    CONSTRAINT PK_STOCK_ALERT PRIMARY KEY (Alert_Id),
    CONSTRAINT FK_STOCK_ALERT_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT FK_STOCK_ALERT_Item_Id FOREIGN KEY (Item_Id)
        REFERENCES STOCK_ITEM(Item_Id),
    CONSTRAINT FK_STOCK_ALERT_Model_Id FOREIGN KEY (Model_Id)
        REFERENCES VEHICLE_MODEL(Model_Id),
    CONSTRAINT CK_ALERT_Target CHECK ((Item_Id IS NULL AND Model_Id IS NOT NULL) OR (Item_Id IS NOT NULL AND Model_Id IS NULL)),
    CONSTRAINT CK_ALERT_Qty CHECK (Available_Qty >= 0 AND Threshold_Qty >= 0)
);
GO

-- AUDIT_LOG
CREATE TABLE AUDIT_LOG (
    Audit_Id           BIGINT IDENTITY(1,1) NOT NULL,
    User_Id            INT                  NULL,
    Entity_Name        VARCHAR(32)          NOT NULL,
    Record_Id          INT                  NULL,
    Action_Name        VARCHAR(32)          NOT NULL,
    Details            VARCHAR(200)         NULL,
    Logged_At          DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_AUDIT_LOG PRIMARY KEY (Audit_Id),
    CONSTRAINT FK_AUDIT_LOG_User_Id FOREIGN KEY (User_Id)
        REFERENCES APP_USER(User_Id)
);
GO

-- TRANSACTION_LOG
CREATE TABLE TRANSACTION_LOG (
    Transaction_Id     BIGINT IDENTITY(1,1) NOT NULL,
    User_Id            INT                  NULL,
    Branch_Id          INT                  NULL,
    Category           VARCHAR(20)          NOT NULL,
    Operation          VARCHAR(35)          NOT NULL,
    Record_Id          INT                  NULL,
    Result             VARCHAR(12)          NOT NULL,
    Amount             DECIMAL(14,2)        NULL,
    Logged_At          DATETIME2(0)         NOT NULL DEFAULT SYSDATETIME(),
    CONSTRAINT PK_TRANSACTION_LOG PRIMARY KEY (Transaction_Id),
    CONSTRAINT FK_TRANSACTION_LOG_User_Id FOREIGN KEY (User_Id)
        REFERENCES APP_USER(User_Id),
    CONSTRAINT FK_TRANSACTION_LOG_Branch_Id FOREIGN KEY (Branch_Id)
        REFERENCES BRANCH(Branch_Id),
    CONSTRAINT CK_TRANSACTION_Result CHECK (Result IN ('Committed','Rolled Back')),
    CONSTRAINT CK_TRANSACTION_Category CHECK (Category IN ('Sale','Expense','Procurement','Refund','Operations'))
);
GO

-- Rules that apply to active rows only
CREATE UNIQUE INDEX UQ_ALLOCATION_ActiveVehicle ON ALLOCATION(Vehicle_Id) WHERE Status = 'Active';
CREATE UNIQUE INDEX UQ_BOOKING_ActiveInquiry ON BOOKING(Inquiry_Id) WHERE Status <> 'Cancelled';
CREATE UNIQUE INDEX UQ_BAY_ActiveJob ON SERVICE_JOB(Bay_Id) WHERE Status = 'In Service' AND Bay_Id IS NOT NULL;
CREATE UNIQUE INDEX UQ_DRIVE_VehicleSlot ON TEST_DRIVE(Vehicle_Id, Scheduled_At) WHERE Status = 'Scheduled';
CREATE UNIQUE INDEX UQ_ORDER_Approval ON PROCUREMENT_ORDER(Approval_Id) WHERE Approval_Id IS NOT NULL;
CREATE UNIQUE INDEX UQ_ALERT_Part ON STOCK_ALERT(Branch_Id, Item_Id) WHERE Item_Id IS NOT NULL AND Cleared_At IS NULL;
CREATE UNIQUE INDEX UQ_ALERT_Model ON STOCK_ALERT(Branch_Id, Model_Id) WHERE Model_Id IS NOT NULL AND Cleared_At IS NULL;
GO
