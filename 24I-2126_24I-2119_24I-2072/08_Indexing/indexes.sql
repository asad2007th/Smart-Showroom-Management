USE SmartShowroom_24I2126;
GO

-- Single-column indexes
CREATE INDEX IX_INQUIRY_Branch ON INQUIRY(Branch_Id);
CREATE INDEX IX_VEHICLE_Status ON VEHICLE(Status);
CREATE INDEX IX_ITEM_Type ON STOCK_ITEM(Item_Type);
CREATE INDEX IX_TRANSACTION_Time ON TRANSACTION_LOG(Logged_At);
GO

-- Composite indexes
CREATE INDEX IX_MODEL_MakeModel ON VEHICLE_MODEL(Make, Model_Name);
CREATE INDEX IX_VEHICLE_ModelBranchStatus ON VEHICLE(Model_Id, Branch_Id, Status);
CREATE INDEX IX_INQUIRY_BranchStatusTime ON INQUIRY(Branch_Id, Status, Inquiry_At);
GO
