from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta
from decimal import Decimal
from pathlib import Path
import json
import os
import re
import statistics
import sys
import threading
from time import perf_counter, sleep
from uuid import uuid4
import xml.etree.ElementTree as ET

import pyodbc

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "Extras" / "test_reports"
DATABASE = "SmartShowroom_Test"
PREFIX = uuid4().hex[:9].upper()
pyodbc.pooling = False


def connection():
    server = os.getenv("SHOWROOM_SERVER", r".\SQLEXPRESS")
    return pyodbc.connect(
        f"DRIVER={{ODBC Driver 18 for SQL Server}};SERVER={server};DATABASE={DATABASE};"
        "Trusted_Connection=yes;Encrypt=yes;TrustServerCertificate=yes;",
        autocommit=True,
        timeout=8,
    )


def result(conn, statement, *params):
    cursor = conn.cursor().execute(statement, params)
    while cursor.description is None:
        if not cursor.nextset():
            return []
    columns = [column[0] for column in cursor.description]
    return [dict(zip(columns, row)) for row in cursor.fetchall()]


def one(conn, statement, *params):
    rows = result(conn, statement, *params)
    return rows[0] if rows else {}


def value(conn, statement, *params):
    return next(iter(one(conn, statement, *params).values()), None)


def record(conn, name, *params):
    markers = ",".join("?" for _ in params)
    return one(conn, f"EXEC dbo.{name} {markers}", *params)


def rejection(operation, code):
    try:
        operation()
    except pyodbc.Error as error:
        message = str(error.args[-1])
        assert f"({code})" in message, message
        match = re.search(r"\[SQL Server\](.+?) \(\d+\)", message)
        return {"sql_error": code, "message": match.group(1) if match else message}
    raise AssertionError(f"Expected SQL Server error {code}")


def inquiry(conn, status="Negotiation"):
    return value(conn, """
        INSERT INTO INQUIRY (Customer_Id,Branch_Id,Model_Id,Inquiry_Type,Source,Priority,Status,Notes)
        VALUES (1,1,1,'Purchase','Website','Hot',?,?);
        SELECT CAST(SCOPE_IDENTITY() AS INT);
        """, status, "Verification run " + PREFIX)


def vehicle(conn, model_id=1):
    vin = "AU" + uuid4().hex[:15].upper()
    return value(conn, """
        INSERT INTO VEHICLE (VIN,Model_Id,Branch_Id,Colour,Vehicle_Type,Model_Year,Purchase_Cost,Sale_Price,Received_Date)
        VALUES (?, ?, 1,'Slate','New',2026,5000000,6000000,CAST(GETDATE() AS DATE));
        SELECT CAST(SCOPE_IDENTITY() AS INT);
        """, vin, model_id)


def booking_state(conn, booking, vehicle_id):
    return one(conn, """
        SELECT v.VIN,v.Status AS Vehicle_Status,b.Booking_Id,b.Status AS Booking_Status,
               a.Status AS Allocation_Status,q.Status AS Inquiry_Status
        FROM VEHICLE v LEFT JOIN BOOKING b ON b.Vehicle_Id = v.Vehicle_Id AND b.Booking_Id = ?
        LEFT JOIN ALLOCATION a ON a.Booking_Id = b.Booking_Id
        LEFT JOIN INQUIRY q ON q.Inquiry_Id = b.Inquiry_Id WHERE v.Vehicle_Id = ?
        """, booking, vehicle_id)


def double_booking(conn):
    first_lead, second_lead, car = inquiry(conn), inquiry(conn), vehicle(conn)
    before = booking_state(conn, None, car)
    start = threading.Event()
    second_session = {}

    def second():
        with connection() as sql:
            second_session["id"] = value(sql, "SELECT @@SPID")
            start.set()
            began = perf_counter()
            error = rejection(lambda: record(sql, "Reserve_Vehicle", 1, second_lead, car), 51113)
            return {**error, "elapsed_ms": round((perf_counter() - began) * 1000, 1)}

    with connection() as first:
        first_id = value(first, "SELECT @@SPID")
        first.execute("BEGIN TRANSACTION;")
        winner = record(first, "Reserve_Vehicle", 1, first_lead, car)["Record_Id"]
        with ThreadPoolExecutor(max_workers=1) as workers:
            loser = workers.submit(second)
            assert start.wait(5), "The second database session did not start."
            wait_type = None
            try:
                for _ in range(25):
                    wait_type = value(conn, "SELECT wait_type FROM sys.dm_exec_requests WHERE session_id = ? AND blocking_session_id = ?",
                                      second_session["id"], first_id)
                    if wait_type:
                        break
                    sleep(0.04)
            finally:
                first.execute("COMMIT TRANSACTION;")
            assert wait_type and wait_type.startswith("LCK"), wait_type
            failed = loser.result(timeout=8)
    after = booking_state(conn, winner, car)
    assert after["Booking_Status"] == after["Vehicle_Status"] == "Reserved"
    count = value(conn, "SELECT COUNT(*) FROM BOOKING WHERE Vehicle_Id = ?", car)
    assert count == 1
    return winner, car, {"before": before, "after": after, "winner_spid": first_id,
                         "loser_spid": second_session["id"], "observed_sql_wait": wait_type,
                         "attempts": [first_lead, second_lead], "second_result": failed, "bookings_for_same_vin": count}


def consultant_run(conn):
    lead = inquiry(conn, "New")
    status_sql = """
        SELECT q.Inquiry_Id,q.Consultant_Id,s.Status AS Consultant_Status,q.Status AS Inquiry_Status
        FROM INQUIRY q LEFT JOIN SALES_CONSULTANT s ON s.Consultant_Id = q.Consultant_Id
        WHERE q.Inquiry_Id = ?
        """
    before = one(conn, status_sql, lead)
    assigned = record(conn, "Assign_Consultant", 1, lead, None, 1)
    after = one(conn, status_sql, lead)
    assert after["Consultant_Status"] == "Assigned"
    record(conn, "Change_Lead", 1, lead, "Contacted")
    busy = one(conn, status_sql, lead)
    record(conn, "Change_Lead", 1, lead, "Lost")
    completed = one(conn, status_sql, lead)
    record(conn, "Reset_Consultant", 1, assigned["Consultant_Id"])
    reset = one(conn, status_sql, lead)
    assert [row["Consultant_Status"] for row in (busy, completed, reset)] == ["Busy", "Completed", "Available"]
    activity = result(conn, "SELECT Status, Activity_At FROM CONSULTANT_ACTIVITY WHERE Inquiry_Id = ? ORDER BY Activity_Id", lead)
    return {"before": before, "after_assignment": after, "after_contact": busy, "after_close": completed,
            "after_reset": reset, "activity": activity}


def run_transactions(conn):
    winner, car, concurrency = double_booking(conn)
    assign = consultant_run(conn)
    payment_ref = "VERIFY-" + PREFIX
    pay = lambda ref, amount: record(conn, "Record_Payment", 5, winner, None, amount, "Cash", ref, None, None)
    price = value(conn, "SELECT Agreed_Price FROM BOOKING WHERE Booking_Id = ?", winner)
    no_sale = rejection(lambda: conn.execute("UPDATE BOOKING SET Status = 'Sold' WHERE Booking_Id = ?", winner), 51005)
    approval = {}
    discount = Decimal("190000")
    approval["discount_blocked"] = rejection(
        lambda: conn.execute("UPDATE BOOKING SET Discount = ? WHERE Booking_Id = ?", discount, winner), 51004)
    discount_id = record(conn, "Request_Approval", 2, "Discount", winner, None, None, None, None,
                         discount, "Measured discount gate")["Record_Id"]
    approval["discount_pending"] = one(conn, "SELECT Status,Action_Type FROM APPROVAL_REQUEST WHERE Approval_Id = ?", discount_id)
    record(conn, "Decide_Approval", 5, discount_id, "Approved")
    record(conn, "Execute_Approval", 5, discount_id)
    approval["discount_executed"] = one(conn, """
        SELECT a.Status, b.Discount FROM APPROVAL_REQUEST a JOIN DISCOUNT_REQUEST d ON d.Approval_Id = a.Approval_Id
        JOIN BOOKING b ON b.Booking_Id = d.Booking_Id WHERE a.Approval_Id = ?
        """, discount_id)
    assert approval["discount_executed"]["Discount"] == discount

    next_invoice = int(value(conn, "SELECT IDENT_CURRENT('PAYMENT')")) + 1001
    original = one(conn, "SELECT TOP 1 Invoice_Id,Invoice_No FROM INVOICE ORDER BY Invoice_Id")
    before = booking_state(conn, winner, car)
    try:
        conn.execute("UPDATE INVOICE SET Invoice_No = ? WHERE Invoice_Id = ?", "INV-AUR-" + str(next_invoice), original["Invoice_Id"])
        forced = rejection(lambda: pay(payment_ref, price - discount), 2627)
    finally:
        conn.execute("UPDATE INVOICE SET Invoice_No = ? WHERE Invoice_Id = ?", original["Invoice_No"], original["Invoice_Id"])

    after_failure = {"payments_with_reference": value(conn, "SELECT COUNT(*) FROM PAYMENT WHERE Reference = ?", payment_ref),
                     "state": booking_state(conn, winner, car),
                     "rolled_back": one(conn, """SELECT TOP 1 Operation,Result,Record_Id,Logged_At FROM TRANSACTION_LOG
                         WHERE Operation = 'Record payment and invoice' AND Result = 'Rolled Back' ORDER BY Transaction_Id DESC""")}
    assert after_failure["payments_with_reference"] == 0 and after_failure["state"]["Vehicle_Status"] == "Reserved"
    payment = pay(payment_ref, price - discount)["Record_Id"]
    success = one(conn, """
        SELECT p.Payment_Id, p.Amount, i.Invoice_No, k.Status AS Booking_Status, v.Status AS Vehicle_Status
        FROM PAYMENT p JOIN INVOICE i ON i.Payment_Id = p.Payment_Id JOIN BOOKING k ON k.Booking_Id = p.Booking_Id
        JOIN VEHICLE v ON v.Vehicle_Id = k.Vehicle_Id WHERE p.Payment_Id = ?
        """, payment)
    assert success["Booking_Status"] == success["Vehicle_Status"] == "Sold"
    repeat_lead = inquiry(conn)
    sold_error = rejection(lambda: record(conn, "Reserve_Vehicle", 1, repeat_lead, car), 51113)
    payment_audit = result(conn, "SELECT Action_Name,Record_Id,Details,Logged_At FROM AUDIT_LOG WHERE Entity_Name = 'PAYMENT' AND Record_Id = ?", payment)
    assert len(payment_audit) == 1
    record(conn, "Finish_Booking", 1, winner, "Delivered")
    delivered = booking_state(conn, winner, car)
    assert delivered["Vehicle_Status"] == delivered["Booking_Status"] == "Delivered"
    return {"concurrency": concurrency, "consultant": assign, "payment_before": before, "payment_error": forced,
            "payment_after_rollback": after_failure, "payment_committed": success, "payment_audit": payment_audit,
            "unpaid_sale_blocked": no_sale, "sold_chassis_blocked": sold_error, "after_delivery": delivered,
            "discount": approval}


def verify_triggers(conn, transaction):
    transfer_car = vehicle(conn)
    move = record(conn, "Request_Approval", 4, "Transfer", transfer_car, 1, 2, None, 1, None,
                  "Measured vehicle move")["Record_Id"]
    car_before = one(conn, "SELECT VIN,Branch_Id,Status FROM VEHICLE WHERE Vehicle_Id = ?", transfer_car)
    gated_move = rejection(lambda: conn.execute("UPDATE INVENTORY_TRANSFER SET Status = 'Moved' WHERE Approval_Id = ?", move), 51010)
    record(conn, "Decide_Approval", 1, move, "Approved")
    record(conn, "Execute_Approval", 4, move)
    car_after = one(conn, "SELECT VIN,Branch_Id,Status FROM VEHICLE WHERE Vehicle_Id = ?", transfer_car)
    assert car_before["Branch_Id"] == 1 and car_after["Branch_Id"] == 2

    part = 1
    part_move = record(conn, "Request_Approval", 4, "Transfer", None, 1, 2, part, 1, None,
                       "Measured parts move")["Record_Id"]
    stock_sql = "SELECT Branch_Id,Quantity FROM INVENTORY WHERE Item_Id = ? AND Branch_Id IN (1,2) ORDER BY Branch_Id"
    stock_before = result(conn, stock_sql, part)
    record(conn, "Decide_Approval", 1, part_move, "Approved")
    record(conn, "Execute_Approval", 4, part_move)
    stock_after = result(conn, stock_sql, part)
    assert stock_after[0]["Quantity"] == stock_before[0]["Quantity"] - 1
    assert stock_after[1]["Quantity"] == stock_before[1]["Quantity"] + 1

    job = record(conn, "Create_Service_Job", 3, transaction["after_delivery"]["Booking_Id"], "Maintenance", "Urgent",
                 datetime.now() + timedelta(days=1), Decimal("8500"), "Measured parts issue")["Record_Id"]
    branch = value(conn, "SELECT Branch_Id FROM V_WORKSHOP_JOBS WHERE Job_Id = ?", job)
    inventory = one(conn, "SELECT Inventory_Id,Quantity,Reorder_Level FROM INVENTORY WHERE Item_Id = 3 AND Branch_Id = ?", branch)
    needed = inventory["Quantity"] - inventory["Reorder_Level"] + 1
    assert needed > 0
    refusal = rejection(lambda: record(conn, "Issue_Service_Part", 3, job, inventory["Inventory_Id"], inventory["Quantity"] + 1), 51009)
    line = record(conn, "Issue_Service_Part", 3, job, inventory["Inventory_Id"], needed)["Record_Id"]
    reduced = one(conn, "SELECT Inventory_Id,Quantity,Reorder_Level FROM INVENTORY WHERE Inventory_Id = ?", inventory["Inventory_Id"])
    alert = one(conn, "SELECT Available_Qty,Threshold_Qty,Cleared_At FROM STOCK_ALERT WHERE Branch_Id = ? AND Item_Id = 3 AND Cleared_At IS NULL", branch)
    assert reduced["Quantity"] == inventory["Reorder_Level"] - 1 and alert["Available_Qty"] == reduced["Quantity"]
    record(conn, "Manage_Service_Job", 3, job, "Complete")
    consumed = one(conn, "SELECT Qty,Status,Consumed_At FROM SERVICE_PART WHERE Service_Part_Id = ?", line)
    assert consumed["Status"] == "Consumed"
    assert value(conn, "SELECT Quantity FROM INVENTORY WHERE Inventory_Id = ?", inventory["Inventory_Id"]) == reduced["Quantity"]

    model = value(conn, """
        INSERT INTO VEHICLE_MODEL (Make,Model_Name,Variant,Category,Low_Stock_Level)
        VALUES ('Aurel',?,'Verification','Passenger',2);
        SELECT CAST(SCOPE_IDENTITY() AS INT)
        """, "Trial stock " + PREFIX)
    vehicle(conn, model)
    model_alert = one(conn, "SELECT Available_Qty,Threshold_Qty,Cleared_At FROM STOCK_ALERT WHERE Model_Id = ?", model)
    vehicle(conn, model)
    model_clear = one(conn, "SELECT Available_Qty,Threshold_Qty,Cleared_At FROM STOCK_ALERT WHERE Model_Id = ?", model)
    assert model_alert["Available_Qty"] == 1 and model_clear["Available_Qty"] == 2 and model_clear["Cleared_At"]

    refund_id = record(conn, "Request_Approval", 5, "Refund", 1, None, None, None, None, Decimal("5000"),
                       "Measured partial refund")["Record_Id"]
    refund_block = rejection(lambda: conn.execute(
        "UPDATE REFUND SET Status = 'Refunded', Refunded_At = SYSDATETIME() WHERE Approval_Id = ?", refund_id), 51015)
    record(conn, "Decide_Approval", 1, refund_id, "Approved")
    record(conn, "Execute_Approval", 5, refund_id)
    refund_after = one(conn, "SELECT Amount,Status,Refunded_At FROM REFUND WHERE Approval_Id = ?", refund_id)
    assert refund_after["Status"] == "Refunded"

    procurement = record(conn, "Create_Procurement", 4, branch, 3, 45, Decimal("7000"), "Aurel Parts Verification")
    order, order_approval = procurement["Record_Id"], procurement["Approval_Id"]
    order_block = rejection(lambda: conn.execute(
        "UPDATE PROCUREMENT_ORDER SET Status = 'Received', Received_At = SYSDATETIME() WHERE Order_Id = ?", order), 51018)
    record(conn, "Decide_Approval", 5, order_approval, "Approved")
    record(conn, "Execute_Approval", 4, order_approval)
    receipt = one(conn, """
        SELECT p.Status,n.Quantity,a.Status AS Approval_Status
        FROM PROCUREMENT_ORDER p JOIN INVENTORY n ON n.Branch_Id = p.Branch_Id AND n.Item_Id = p.Item_Id
        JOIN APPROVAL_REQUEST a ON a.Approval_Id = p.Approval_Id WHERE p.Order_Id = ?
        """, order)
    assert receipt["Quantity"] == reduced["Quantity"] + 45 and receipt["Approval_Status"] == "Executed"

    expense = record(conn, "Record_Expense", 5, 1, "Transport", Decimal("720"), "Verification transport charge")["Record_Id"]
    exp_audit = one(conn, "SELECT Action_Name,DetailS,Logged_At FROM AUDIT_LOG WHERE Entity_Name = 'EXPENSE' AND Record_Id = ?", expense)
    history = result(conn, "SELECT Status,Changed_By,Changed_At FROM APPROVAL_HISTORY WHERE Approval_Id = ? ORDER BY History_Id", move)
    assert [entry["Status"] for entry in history] == ["Pending", "Approved", "Executed"]
    assert [entry["Changed_By"] for entry in history] == [4, 1, 4]
    return {"vehicle_transfer": {"before": car_before, "blocked": gated_move, "after": car_after},
            "item_transfer": {"before": stock_before, "after": stock_after},
            "parts_issue": {"before": inventory, "negative_stock_blocked": refusal, "after": reduced,
                            "alert": alert, "after_job_completion": consumed},
            "model_stock_alert": {"open": model_alert, "cleared": model_clear},
            "refund": {"blocked": refund_block, "after": refund_after},
            "procurement": {"blocked": order_block, "before_qty": reduced["Quantity"], "after": receipt},
            "expense_audit": {"before_entries": 0, "after": exp_audit},
            "approval_history": history,
            "approval_audit": result(conn, """
                SELECT Action_Name,Logged_At FROM AUDIT_LOG WHERE Entity_Name = 'APPROVAL_REQUEST' AND Record_Id = ?
                ORDER BY Audit_Id
                """, move)}


def check_roles(conn):
    outcomes = {}
    for name, view in [("Sales", "V_SALES_LEADS"), ("Workshop", "V_WORKSHOP_JOBS"), ("Inventory", "V_PART_STOCK"),
                       ("Finance", "V_PAYMENTS"), ("Admin", "V_AUDIT")]:
        conn.execute(f"EXECUTE AS USER = 'App_{name}'")
        try:
            sample = one(conn, f"SELECT TOP 1 * FROM {view}")
            outcomes[name] = {"can_read": view, "columns": list(sample)}
            if name == "Sales":
                outcomes[name]["masked_example"] = {key: sample[key] for key in ("CNIC_Masked", "Phone_Masked")}
                outcomes[name]["base_table_denied"] = rejection(lambda: conn.execute("SELECT Purchase_Cost FROM VEHICLE"), 229)
                outcomes[name]["margin_view_denied"] = rejection(lambda: conn.execute("SELECT Gross_Margin FROM V_ADMIN_VEHICLES"), 229)
                outcomes[name]["financial_proc_denied"] = rejection(
                    lambda: conn.execute("EXEC Record_Payment 2,1,NULL,1,'Cash','NEVER',NULL,NULL"), 229)
            if name == "Finance":
                outcomes[name]["masked_lease_example"] = value(conn, "SELECT TOP 1 Bank_Lease_Masked FROM V_PAYMENTS WHERE Bank_Lease_Masked IS NOT NULL")
        finally:
            conn.execute("REVERT;")
    return outcomes


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    with connection() as sql:
        counts = one(sql, """
            SELECT (SELECT COUNT(*) FROM VEHICLE) AS Vehicles, (SELECT COUNT(*) FROM INQUIRY) AS Inquiries,
                   (SELECT COUNT(*) FROM TRANSACTION_LOG) AS Transaction_Rows,
                   CONVERT(VARCHAR(40), SERVERPROPERTY('ProductVersion')) AS SQL_Version
            """)
        tx = run_transactions(sql)
        trigger = verify_triggers(sql, tx)
        roles = check_roles(sql)
    evidence = {"seed_counts": counts, "transactions": tx, "triggers": trigger, "database_roles": roles}
    (OUT / "database-verification.json").write_text(json.dumps(evidence, default=str, indent=2), encoding="utf-8")
    print("Database verification passed:", counts)
    print("Two-session wait:", tx["concurrency"]["observed_sql_wait"], tx["concurrency"]["second_result"])
    print("Payment rollback and trigger gates passed; five database roles verified.")


if __name__ == "__main__":
    main()
