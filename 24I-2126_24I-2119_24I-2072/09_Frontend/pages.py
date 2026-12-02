from datetime import date, datetime
from decimal import Decimal

from actions import form_for
from database import first, read

LEADS = ["New", "Contacted", "Test Drive", "Negotiation", "Booked", "Delivered", "Lost"]
VEHICLES = ["Available", "Reserved", "Sold", "Delivered"]
BOOKINGS = ["Reserved", "Sold", "Delivered", "Cancelled"]
APPROVALS = ["Pending", "Approved", "Rejected", "Executed"]
JOBS = ["Queued", "In Service", "Completed"]

MENU = [
    ("dashboard", "Overview", None),
    ("leads", "Lead pipeline", "lead.read"),
    ("drives", "Test drives", "lead.read"),
    ("bookings", "Bookings", "lead.read"),
    ("inventory", "Live inventory", "stock.read"),
    ("procurement", "Procurement", "stock.write"),
    ("workshop", "Workshop", "workshop.read"),
    ("finance", "Finance", "finance.read"),
    ("approvals", "Approvals", "approval.read"),
    ("reports", "MIS reports", "report.read"),
    ("audit", "Audit trail", "audit.read"),
]

LOOKUPS = {
    "branches": """
        SELECT Branch_Id AS Value, Branch_Name + ' · ' + City AS Label FROM V_BRANCHES ORDER BY Branch_Name
    """,
    "models": """
        SELECT Model_Id AS Value, Make + ' ' + Model_Name + ' · ' + Variant AS Label FROM V_MODELS ORDER BY Make,Model_Name
    """,
    "unassigned": """
        SELECT TOP 35 Inquiry_Id AS Value, CONCAT('#',Inquiry_Id,' · ',Customer,' · ',Model,' · ',Priority) AS Label
        FROM V_SALES_LEADS WHERE Status = 'New' AND Consultant_Id IS NULL ORDER BY Inquiry_At DESC, Inquiry_Id DESC
        OPTION (LOOP JOIN, MAXDOP 1)
    """,
    "consultants": """
        SELECT Consultant_Id AS Value, Consultant + ' · ' + Branch AS Label FROM V_CONSULTANTS
        WHERE Status = 'Available' ORDER BY Branch, Consultant
    """,
    "completed_consultants": """
        SELECT Consultant_Id AS Value, Consultant + ' · ' + Branch AS Label FROM V_CONSULTANTS
        WHERE Status = 'Completed' ORDER BY Consultant
    """,
    "open_leads": """
        SELECT TOP 45 Inquiry_Id AS Value, CONCAT('#',Inquiry_Id,' · ',Customer,' · ',Status) AS Label
        FROM V_SALES_LEADS WHERE Status IN ('New','Contacted','Test Drive','Negotiation') ORDER BY Inquiry_At DESC,Inquiry_Id DESC
        OPTION (LOOP JOIN, MAXDOP 1)
    """,
    "drive_leads": """
        SELECT TOP 40 Inquiry_Id AS Value, CONCAT('#',Inquiry_Id,' · ',Customer,' · ',Model,' · ',Branch) AS Label
        FROM V_SALES_LEADS WHERE Status IN ('Contacted','Test Drive') ORDER BY Inquiry_At DESC,Inquiry_Id DESC
        OPTION (LOOP JOIN, MAXDOP 1)
    """,
    "trade_ins": """
        SELECT TOP 25 Inquiry_Id AS Value, CONCAT('#',Inquiry_Id,' · ',Customer,' · ',Model) AS Label
        FROM V_SALES_LEADS WHERE Inquiry_Type = 'Trade-in' AND Consultant_Id IS NOT NULL ORDER BY Inquiry_At DESC
        OPTION (LOOP JOIN, MAXDOP 1)
    """,
    "negotiating": """
        SELECT TOP 40 Inquiry_Id AS Value, CONCAT('#',Inquiry_Id,' · ',Customer,' · ',Model,' · ',Branch) AS Label
        FROM V_SALES_LEADS WHERE Status='Negotiation' ORDER BY Inquiry_At DESC,Inquiry_Id DESC
        OPTION (LOOP JOIN, MAXDOP 1)
    """,
    "available_vehicles": """
        SELECT Vehicle_Id AS Value, CONCAT(VIN,' · ',Model,' · ',Branch) AS Label
        FROM V_VEHICLE_STOCK WHERE Status='Available' ORDER BY Vehicle_Id
    """,
    "scheduled_drives": """
        SELECT TOP 40 Test_Drive_Id AS Value, CONCAT('#',Test_Drive_Id,' · ',VIN,' · Lead ',Inquiry_Id) AS Label
        FROM V_TEST_DRIVES WHERE Status='Scheduled' ORDER BY Scheduled_At
    """,
    "open_bookings": """
        SELECT TOP 40 Booking_Id AS Value, CONCAT('#',Booking_Id,' · ',Model,' · Balance PKR ',Balance) AS Label
        FROM V_BOOKINGS WHERE Status IN ('Reserved','Sold') ORDER BY Booking_Id DESC
    """,
    "reserved_bookings": """
        SELECT TOP 40 Booking_Id AS Value, CONCAT('#',Booking_Id,' · ',Reference,' · ',Customer) AS Label
        FROM V_BOOKINGS WHERE Status = 'Reserved' ORDER BY Booking_Id DESC
    """,
    "delivered_bookings": """
        SELECT TOP 40 Booking_Id AS Value, CONCAT('#',Booking_Id,' · ',Model,' · ',Customer) AS Label
        FROM V_BOOKINGS WHERE Status = 'Delivered' ORDER BY Booking_Id DESC
    """,
    "items": """
        SELECT Item_Id AS Value, CONCAT(SKU,' · ',Item_Name) AS Label FROM V_PART_STOCK
        GROUP BY Item_Id,SKU,Item_Name ORDER BY Item_Name
    """,
    "standard_orders": """
        SELECT TOP 40 Order_Id AS Value, CONCAT('#',Order_Id,' · ',Item_Name,' · ',Branch) AS Label
        FROM V_PURCHASING WHERE Status = 'Pending' AND Approval_Id IS NULL ORDER BY Order_Id DESC
    """,
    "open_jobs": """
        SELECT TOP 40 Job_Id AS Value, CONCAT('#',Job_Id,' · ',VIN,' · ',Status) AS Label
        FROM V_WORKSHOP_JOBS WHERE Status <> 'Completed' ORDER BY Job_Id DESC
    """,
    "active_jobs": """
        SELECT TOP 40 Job_Id AS Value, CONCAT('#',Job_Id,' · ',VIN,' · ',Branch) AS Label
        FROM V_WORKSHOP_JOBS WHERE Status = 'In Service' ORDER BY Job_Id DESC
    """,
    "billable_jobs": """
        SELECT TOP 40 Job_Id AS Value, CONCAT('#',Job_Id,' · ',VIN,' · PKR ',Quoted_Amount) AS Label
        FROM V_WORKSHOP_JOBS WHERE Status = 'Completed' AND Quoted_Amount > 0 ORDER BY Job_Id DESC
    """,
    "parts": """
        SELECT Inventory_Id AS Value, CONCAT(SKU,' · ',Item_Name,' · ',Branch,' · Qty ',Quantity) AS Label
        FROM V_PART_STOCK WHERE Item_Type='Part' AND Quantity > 0 ORDER BY Branch,Item_Name
    """,
    "reminders": """
        SELECT TOP 35 Reminder_Id AS Value, CONCAT(Reference,' · ',Reason,' · ',CONVERT(VARCHAR(10),Due_Date,23)) AS Label
        FROM V_SERVICE_REMINDERS WHERE Status='Pending' ORDER BY Due_Date
    """,
    "payments": """
        SELECT TOP 40 Payment_Id AS Value, CONCAT('#',Payment_Id,' · ',Reference,' · PKR ',Amount) AS Label
        FROM V_PAYMENTS ORDER BY Payment_Id DESC
    """,
    "pending_approvals": """
        SELECT TOP 40 Approval_Id AS Value, CONCAT('#',Approval_Id,' · ',Action_Type,' · ',Branch) AS Label
        FROM V_APPROVALS WHERE Status='Pending' AND (? = 'Administrator' OR Action_Type <> 'Transfer')
        ORDER BY Approval_Id DESC
    """,
    "approved_requests": """
        SELECT TOP 40 Approval_Id AS Value, CONCAT('#',Approval_Id,' · ',Action_Type,' · ',Branch) AS Label
        FROM V_APPROVALS WHERE Status='Approved' AND (
            ? = 'Administrator' OR (? = 'Inventory Manager' AND Action_Type IN ('Transfer','Procurement'))
            OR (? = 'Finance Officer' AND Action_Type IN ('Discount','Refund')))
        ORDER BY Approval_Id DESC
    """,
}


def navigation(user):
    return [{"id": identifier, "label": label} for identifier, label, permission in MENU
            if permission is None or permission in user["permissions"]]


def display(value):
    if isinstance(value, datetime):
        return value.isoformat(sep=" ", timespec="minutes")
    if isinstance(value, date):
        return value.isoformat()
    if isinstance(value, Decimal):
        return f"{value:,.2f}"
    return value


def table(identifier, title, rows, columns, drill=None):
    return {"id": identifier, "title": title, "rows": [
        {key: display(value) for key, value in row.items()} for row in rows
    ], "columns": [{"key": key, "label": label} for key, label in columns], "drill": drill}


def chart(title, rows, label, value, **extra):
    return {"title": title, "labels": [row[label] for row in rows],
            "values": [float(row[value] or 0) for row in rows], **extra}


def metric(label, value, detail=""):
    return {"label": label, "value": display(value), "detail": detail}


def options_list(choices):
    return [{"value": item, "label": item} for item in choices]


def filter_select(name, label, options, **extra):
    return {"name": name, "label": label, "type": "select", "options": options, **extra}


def filter_id(name, label):
    return {"name": name, "label": label, "type": "number", "min": 1, "step": 1}


def drill(field, param, label, value_field=None, page=None):
    return {"field": field, "param": param, "label": label,
            "valueField": value_field or field, "page": page}


def integer(value):
    if value and value.isascii() and value.isdigit() and len(value) <= 10:
        number = int(value)
        if 1 <= number <= 2_147_483_647:
            return number
    return None


def where(args, branch=False, model=False, statuses=None, time_column=None, ids=(), search=()):
    clauses, params = [], []
    key_fields = [("branch", "Branch_Id")] * branch + [("model", "Model_Id")] * model + list(ids)
    for key, column in key_fields:
        number = integer(args.get(key))
        if number:
            clauses.append(f"{column} = ?")
            params.append(number)
    if statuses and args.get("status") in statuses:
        clauses.append("Status = ?")
        params.append(args["status"])
    search_text = (args.get("q") or "").strip()[:80]
    if search_text and search:
        clauses.append("(" + " OR ".join(f"{col} LIKE ?" for col in search) + ")")
        params.extend(f"%{search_text}%" for _ in search)
    if time_column:
        for key, expression in (("from", f"{time_column} >= ?"), ("to", f"{time_column} < DATEADD(DAY,1,?)")):
            try:
                value = date.fromisoformat(args.get(key, ""))
                if date(2000, 1, 1) <= value <= date(2100, 12, 30):
                    clauses.append(expression)
                    params.append(value)
            except ValueError:
                pass
    return (" WHERE " + " AND ".join(clauses) if clauses else ""), params


def filtered(conn, args, view, order, limit=30, **criteria):
    clause, params = where(args, **criteria)
    return read(conn, f"SELECT TOP ({limit}) * FROM {view}{clause} ORDER BY {order}", *params)


LEAD_COLUMNS = [("Inquiry_Id", "Lead ID"), ("Customer", "Customer"), ("Model", "Model and variant"), ("Branch", "Branch"),
                ("Priority", "Priority"), ("Status", "Stage"), ("Consultant", "Consultant"),
                ("Inquiry_At", "Received"), ("CNIC_Masked", "CNIC"), ("Phone_Masked", "Phone")]

VEHICLE_COLUMNS = [("Vehicle_Id", "Vehicle ID"), ("VIN", "Chassis / VIN"), ("Model", "Model and variant"),
                   ("Branch", "Branch"), ("Vehicle_Type", "Type"), ("Status", "Status"),
                   ("Sale_Price", "Listed PKR"), ("Age_Days", "Age (days)")]

BOOKING_COLUMNS = [("Booking_Id", "Booking ID"), ("Reference", "Reference"), ("Customer", "Customer"), ("Model", "Vehicle"),
                   ("Branch", "Pickup branch"), ("Status", "Status"), ("Net_Price", "Sale PKR"), ("Paid", "Paid PKR"),
                   ("Balance", "Balance PKR")]

JOB_COLUMNS = [("Job_Id", "Job ID"), ("VIN", "Vehicle VIN"), ("Job_Type", "Type"), ("Branch", "Branch"), ("Bay_Name", "Bay"),
               ("Priority", "Priority"), ("Attention", "Attention"), ("Status", "Status"), ("Due_At", "Due")]

APPROVAL_COLUMNS = [("Approval_Id", "Request ID"), ("Action_Type", "Type"), ("Branch", "Branch"), ("Status", "Status"),
                    ("Request_Detail", "Request"), ("Requested_By", "Requester"), ("Requested_At", "Requested"),
                    ("Decision_By", "Decided by")]


def overview(conn, user):
    role = user["role"]
    if role == "Sales Consultant":
        counts = first(conn, """
            SELECT COUNT(*) AS Inquiries, SUM(CASE WHEN Priority='Hot' THEN 1 ELSE 0 END) AS Hot,
                   SUM(CASE WHEN Status='Negotiation' THEN 1 ELSE 0 END) AS Negotiating
            FROM V_LEAD_REPORT
            WHERE Inquiry_At >= DATEADD(DAY,-30,GETDATE()) AND Status IN ('New','Contacted','Test Drive','Negotiation')
        """)
        by_stage = read(conn, """
            SELECT Status AS Stage,COUNT(*) AS Total FROM V_LEAD_REPORT
            WHERE Inquiry_At >= DATEADD(DAY,-30,GETDATE()) GROUP BY Status ORDER BY Total DESC
        """)
        rows = read(conn, """
            SELECT TOP 7 * FROM V_SALES_LEADS WHERE Status IN ('New','Contacted','Test Drive','Negotiation')
            ORDER BY Inquiry_At DESC, Inquiry_Id DESC
            OPTION (LOOP JOIN, MAXDOP 1)
        """)
        return {"title": "Sales desk", "description": "Prioritize incoming leads and guide customers from test drive to handover.",
                "metrics": [metric("Active leads", counts["Inquiries"], "Received in the last 30 days"),
                            metric("Hot leads", counts["Hot"] or 0), metric("In negotiation", counts["Negotiating"] or 0)],
                "charts": [chart("Pipeline by stage", by_stage, "Stage", "Total")],
                "tables": [table("sales-fresh", "Latest active leads", rows, LEAD_COLUMNS[:8],
                                 drill("Inquiry_Id", "inquiry", "Open lead", page="leads"))]}
    if role == "Workshop Manager":
        counts = first(conn, """
            SELECT SUM(CASE WHEN Status='In Service' THEN 1 ELSE 0 END) AS Active,
                   SUM(CASE WHEN Status='Queued' THEN 1 ELSE 0 END) AS Queued,
                   SUM(CASE WHEN Attention='Overdue' THEN 1 ELSE 0 END) AS Overdue FROM V_WORKSHOP_JOBS
        """)
        bays = read(conn, "SELECT Status,COUNT(*) AS Total FROM V_WORKSHOP_BAYS GROUP BY Status ORDER BY Total DESC")
        jobs = read(conn, "SELECT TOP 8 * FROM V_WORKSHOP_JOBS WHERE Status<>'Completed' ORDER BY Due_At")
        return {"title": "Service lane", "description": "Track bay capacity, urgent jobs and upcoming service deadlines.",
                "metrics": [metric("In service", counts["Active"] or 0), metric("Queued jobs", counts["Queued"] or 0),
                            metric("Overdue jobs", counts["Overdue"] or 0)],
                "charts": [chart("Service bay capacity", bays, "Status", "Total")],
                "tables": [table("service-queue", "Open workshop jobs", jobs, JOB_COLUMNS,
                                 drill("Job_Id", "job", "Open service job", page="workshop"))]}
    if role == "Inventory Manager":
        counts = first(conn, """
            SELECT SUM(Available) AS Available, SUM(Reserved) AS Reserved FROM V_STOCK_REPORT
        """)
        alerts = read(conn, "SELECT TOP 8 * FROM V_STOCK_ALERTS ORDER BY Available_Qty,Alert_Id DESC")
        stock = read(conn, "SELECT Branch,SUM(Available) AS Total FROM V_STOCK_REPORT GROUP BY Branch ORDER BY Total DESC")
        return {"title": "Inventory control", "description": "Monitor stock across branches and manage transfers and replenishment.",
                "metrics": [metric("Available vehicles", counts["Available"] or 0), metric("Reserved vehicles", counts["Reserved"] or 0),
                            metric("Low-stock alerts", first(conn, "SELECT COUNT(*) AS Total FROM V_STOCK_ALERTS")["Total"])],
                "charts": [chart("Available vehicles by branch", stock, "Branch", "Total")],
                "tables": [table("stock-alerts", "Open stock alerts", alerts, [
                    ("Branch", "Branch"), ("Alert_For", "Stock item"), ("Available_Qty", "Available"), ("Threshold_Qty", "Reorder level")
                ])]}
    if role == "Finance Officer":
        totals = first(conn, """
            SELECT SUM(CASE WHEN Amount > 0 THEN Amount ELSE 0 END) AS Receipts,
                   SUM(CASE WHEN Amount < 0 THEN -Amount ELSE 0 END) AS Outflows,
                   SUM(Amount) AS Net FROM V_FINANCE_EVENTS WHERE Event_At >= DATEADD(DAY,-30,GETDATE())
        """)
        rows = read(conn, "SELECT TOP 8 * FROM V_PAYMENTS ORDER BY Payment_Id DESC")
        amounts = read(conn, """
            SELECT Category, SUM(Amount) AS Amount FROM V_FINANCE_EVENTS
            WHERE Event_At >= DATEADD(DAY,-30,GETDATE()) GROUP BY Category ORDER BY Amount DESC
        """)
        return {"title": "Finance ledger", "description": "Record payments, track branch budgets and review approval requests.",
                "metrics": [metric("Receipts (PKR)", totals["Receipts"] or 0, "Last 30 days"),
                            metric("Outflows (PKR)", totals["Outflows"] or 0), metric("Net funds (PKR)", totals["Net"] or 0)],
                "charts": [chart("Net movement by category", amounts, "Category", "Amount", currency="PKR")],
                "tables": [table("payments-recent", "Recent payments", rows, [
                    ("Payment_Id", "Payment ID"), ("Reference", "Payment reference"), ("Invoice_No", "Invoice"),
                    ("Amount", "Amount (PKR)"), ("Payment_Method", "Method"), ("Paid_At", "Recorded")
                ])]}
    approvals = first(conn, "SELECT COUNT(*) AS Total FROM V_APPROVALS WHERE Status='Pending'")["Total"]
    sales = first(conn, "SELECT COUNT(*) AS Total,SUM(Net_Price) AS Sales FROM V_SALES_REPORT")
    stock = first(conn, """
        SELECT SUM(Total_Vehicles) AS Total, SUM(Available) AS Available,
               SUM(Reserved) AS Reserved, SUM(Sold) AS Sold
        FROM V_STOCK_REPORT
    """)
    operations = first(conn, """
        SELECT (SELECT COUNT(*) FROM V_BRANCHES) AS Branches,
               (SELECT COUNT(*) FROM V_LEAD_REPORT) AS Inquiries,
               (SELECT COUNT(*) FROM V_BOOKINGS) AS Bookings,
               (SELECT COUNT(*) FROM V_WORKSHOP_JOBS WHERE Status <> 'Completed') AS Jobs,
               (SELECT COUNT(*) FROM V_STOCK_ALERTS) AS Alerts
    """)
    branches = read(conn, "SELECT Branch,COUNT(*) AS Total FROM V_SALES_REPORT GROUP BY Branch ORDER BY Total DESC,Branch")
    queue = read(conn, "SELECT TOP 7 * FROM V_APPROVALS ORDER BY CASE Status WHEN 'Pending' THEN 0 ELSE 1 END,Approval_Id DESC")
    return {"title": "Showroom overview", "description": "Review dealership performance across sales, inventory and approvals.",
            "metrics": [metric("Confirmed sales", sales["Total"]), metric("Net sale value (PKR)", sales["Sales"] or 0),
                        metric("Pending approvals", approvals), metric("Branches", operations["Branches"]),
                        metric("Vehicles", stock["Total"] or 0), metric("Available vehicles", stock["Available"] or 0),
                        metric("Reserved vehicles", stock["Reserved"] or 0), metric("Sold or delivered vehicles", stock["Sold"] or 0),
                        metric("Inquiries", operations["Inquiries"]), metric("Bookings", operations["Bookings"]),
                        metric("Open workshop jobs", operations["Jobs"]), metric("Low-stock alerts", operations["Alerts"])],
            "charts": [chart("Sales by branch", branches, "Branch", "Total")],
            "tables": [table("approvals-recent", "Approval queue", queue, APPROVAL_COLUMNS,
                             drill("Approval_Id", "approval", "Review request", page="approvals"))]}


def lead_page(conn, args, filters):
    clause, params = where(args, branch=True, model=True, statuses=LEADS,
                           ids=[("inquiry", "Inquiry_Id")], search=["Customer", "Model", "Source", "Priority"])
    # Join to the small lookup tables without large hash buffers.
    active = read(conn, f"""
        SELECT TOP (30) * FROM V_SALES_LEADS{clause}
        ORDER BY CASE Priority WHEN 'Hot' THEN 1 WHEN 'Warm' THEN 2 ELSE 3 END, Inquiry_At DESC, Inquiry_Id DESC
        OPTION (LOOP JOIN, MAXDOP 1)
    """, *params)
    consultants = filtered(conn, args, "V_CONSULTANTS", "Branch,Consultant", branch=True)
    return {"title": "Lead pipeline", "description": "Follow customer inquiries, prioritize hot leads and assign a consultant.",
            "filters": [filters("branch"), filters("model"), filter_select("status", "Stage", options_list(LEADS)),
                        filter_id("inquiry", "Lead ID"), {"name": "q", "label": "Customer, model or priority"}],
            "tables": [table("leads", "Customer inquiries", active, LEAD_COLUMNS, drill("Inquiry_Id", "inquiry", "Show this inquiry")),
                       table("consultants", "Consultant availability", consultants, [
                           ("Consultant_Id", "ID"), ("Consultant", "Consultant"), ("Branch", "Branch"), ("Specialty", "Specialty"),
                           ("Status", "Status"), ("Completed_Leads", "Completed leads")
                       ])],
            "actions": ["open-inquiry", "assign-consultant", "change-lead", "reset-consultant", "trade-in"]}


def drives_page(conn, args, filters):
    states = ["Scheduled", "Completed", "Cancelled"]
    rows = filtered(conn, args, "V_TEST_DRIVES", "Scheduled_At DESC", statuses=states,
                    branch=True, ids=[("inquiry", "Inquiry_Id")])
    return {"title": "Test drives", "description": "Schedule vehicles and record test-drive outcomes.",
            "filters": [filters("branch"), filter_select("status", "Status", options_list(states)), filter_id("inquiry", "Lead ID")],
            "tables": [table("drives", "Test drive appointments", rows, [
                ("Test_Drive_Id", "Appointment ID"), ("Inquiry_Id", "Lead ID"), ("VIN", "Chassis / VIN"),
                ("Scheduled_At", "Scheduled"), ("Status", "Status"), ("Completed_At", "Completed")
            ], drill("Inquiry_Id", "inquiry", "Open inquiry", page="leads"))],
            "actions": ["schedule-drive", "finish-drive"]}


def bookings_page(conn, args, filters):
    rows = filtered(conn, args, "V_BOOKINGS", "Booking_Id DESC", branch=True, model=True, statuses=BOOKINGS,
                    ids=[("booking", "Booking_Id")], search=["Customer", "Model", "Reference", "VIN"])
    return {"title": "Bookings", "description": "Reserve stock, review balances and complete vehicle handovers.",
            "filters": [filters("branch"), filters("model"), filter_select("status", "Status", options_list(BOOKINGS)),
                        filter_id("booking", "Booking ID"), {"name": "q", "label": "Reference or vehicle"}],
            "tables": [table("bookings", "Vehicle bookings", rows, BOOKING_COLUMNS,
                             drill("Booking_Id", "booking", "Show this booking"))],
            "actions": ["book-vehicle", "finish-booking", "small-discount", "discount-request"]}


def inventory_page(conn, args, filters):
    vehicles = filtered(conn, args, "V_VEHICLE_STOCK", "Vehicle_Id", branch=True, model=True,
                        statuses=VEHICLES, ids=[("vehicle", "Vehicle_Id")], search=["VIN", "Model", "Colour"])
    parts = filtered(conn, args, "V_PART_STOCK", "Branch,Item_Name", branch=True, search=["Item_Name", "SKU"])
    alerts = filtered(conn, args, "V_STOCK_ALERTS", "Available_Qty,Opened_At DESC", branch=True)
    return {"title": "Live inventory", "description": "Find a chassis, check branch stock and review low-stock alerts.",
            "filters": [filters("branch"), filters("model"), filter_select("status", "Vehicle status", options_list(VEHICLES)),
                        filter_id("vehicle", "Vehicle ID"), {"name": "q", "label": "VIN, model or stock item"}],
            "tables": [
                table("vehicles", "Vehicle stock", vehicles, VEHICLE_COLUMNS, drill("Vehicle_Id", "vehicle", "Show this chassis")),
                table("parts", "Parts and accessories", parts, [
                    ("Inventory_Id", "Stock ID"), ("SKU", "SKU"), ("Item_Name", "Item"), ("Item_Type", "Type"), ("Branch", "Branch"),
                    ("Quantity", "On hand"), ("Reorder_Level", "Reorder at"), ("Status", "Status")
                ]),
                table("alerts", "Open stock alerts", alerts, [
                    ("Branch", "Branch"), ("Alert_For", "Alert for"), ("Available_Qty", "Available"),
                    ("Threshold_Qty", "Reorder at"), ("Opened_At", "Opened")
                ]),
            ], "actions": ["request-transfer"]}


def procurement_page(conn, args, filters):
    orders = filtered(conn, args, "V_PURCHASING", "Order_Id DESC", branch=True, search=["Supplier", "SKU", "Item_Name"])
    transfers = filtered(conn, args, "V_TRANSFERS", "Transfer_Id DESC", branch=True, search=["VIN", "SKU"])
    return {"title": "Procurement and transfers", "description": "Order replenishment and follow approved movements across branches.",
            "filters": [filters("branch"), {"name": "q", "label": "Supplier, stock item or VIN"}],
            "tables": [
                table("orders", "Purchase orders", orders, [
                    ("Order_Id", "Order ID"), ("Supplier", "Supplier"), ("Item_Name", "Item"), ("Branch", "Receiving branch"),
                    ("Quantity", "Qty"), ("Total", "Total (PKR)"), ("Status", "Status"), ("Approval_Status", "Approval")
                ], drill("Approval_Status", "approval", "Review procurement approval", "Approval_Id", "approvals")),
                table("transfers", "Transfers", transfers, [
                    ("Transfer_Id", "Transfer ID"), ("Origin", "Sending branch"), ("Destination", "Receiving branch"),
                    ("VIN", "Vehicle VIN"), ("SKU", "Item SKU"), ("Quantity", "Qty"), ("Status", "Status"),
                    ("Approval_Status", "Approval")
                ], drill("Approval_Status", "approval", "Review transfer approval", "Approval_Id", "approvals")),
            ], "actions": ["create-order", "receive-order", "request-transfer"]}


def workshop_page(conn, args, filters):
    jobs = filtered(conn, args, "V_WORKSHOP_JOBS",
                    "CASE Attention WHEN 'Overdue' THEN 0 WHEN 'Urgent' THEN 1 ELSE 2 END,Due_At,Job_Id",
                    branch=True, statuses=JOBS, ids=[("job", "Job_Id")], search=["VIN", "Job_Type", "Attention"])
    bays = filtered(conn, args, "V_WORKSHOP_BAYS", "Branch,Bay_Name", branch=True)
    parts = filtered(conn, args, "V_SERVICE_PARTS", "Service_Part_Id DESC", branch=True, ids=[("job", "Job_Id")])
    reminders = filtered(conn, args, "V_SERVICE_REMINDERS", "Due_Date,Reminder_Id", branch=True)
    return {"title": "Workshop", "description": "Route jobs to available bays, escalate overdue work and track parts usage.",
            "filters": [filters("branch"), filter_select("status", "Job status", options_list(JOBS)),
                        filter_id("job", "Job ID"), {"name": "q", "label": "VIN, service type or attention"}],
            "tables": [
                table("jobs", "Jobs and escalations", jobs, JOB_COLUMNS, drill("Job_Id", "job", "Show job and issued parts")),
                table("bays", "Workshop bay occupancy", bays, [
                    ("Workshop_Name", "Workshop"), ("Branch", "Branch"), ("Bay_Name", "Bay"), ("Status", "Status"), ("Job_Id", "Job ID")
                ], drill("Job_Id", "job", "Show active job")),
                table("issued", "Parts issued to jobs", parts, [
                    ("Job_Id", "Job ID"), ("SKU", "SKU"), ("Item_Name", "Part"), ("Qty", "Qty"), ("Status", "Status"),
                    ("Issued_At", "Issued"), ("Consumed_At", "Consumed")
                ]),
                table("reminders", "Service reminders", reminders, [
                    ("Reference", "Booking"), ("Reason", "Reminder"), ("Due_Date", "Due"), ("Status", "Status")
                ]),
            ], "actions": ["new-job", "set-job", "issue-part", "send-reminder"]}


def finance_page(conn, args, filters):
    payments = filtered(conn, args, "V_PAYMENTS", "Payment_Id DESC", branch=True, time_column="Paid_At",
                        ids=[("payment", "Payment_Id")], search=["Reference", "Invoice_No", "Payment_Method"])
    bookings = filtered(conn, {"status": "Reserved", "branch": args.get("branch")}, "V_BOOKINGS", "Booking_Id DESC",
                        branch=True, statuses=BOOKINGS)
    budgets = filtered(conn, args, "V_BUDGETS", "Budget_Year DESC,Budget_Month DESC,Branch", branch=True)
    events = filtered(conn, args, "V_FINANCE_EVENTS", "Event_At DESC", branch=True, time_column="Event_At")
    return {"title": "Finance", "description": "Record receipts and expenses, generate invoices and manage branch budgets.",
            "filters": [filters("branch"), filters("from"), filters("to"), filter_id("payment", "Payment ID"),
                        {"name": "q", "label": "Receipt, method or invoice"}],
            "tables": [
                table("payments", "Payments and invoices", payments, [
                    ("Payment_Id", "Payment ID"), ("Reference", "Receipt"), ("Invoice_No", "Invoice No."),
                    ("Amount", "Amount (PKR)"), ("Payment_Method", "Method"), ("Bank_Name", "Bank"),
                    ("Bank_Lease_Masked", "Masked lease ref."), ("Paid_At", "Paid")
                ], drill("Payment_Id", "payment", "Show payment")),
                table("balances", "Active reservations and balances", bookings, BOOKING_COLUMNS),
                table("budgets", "Branch budgets", budgets, [
                    ("Branch", "Branch"), ("Budget_Year", "Year"), ("Budget_Month", "Month"),
                    ("Limit_Amount", "Limit (PKR)"), ("Spent", "Spent (PKR)"), ("Available", "Available (PKR)")
                ]),
                table("finance-events", "Financial activity", events, [
                    ("Category", "Category"), ("Entry", "Entry"), ("Amount", "Net amount (PKR)"), ("Event_At", "Recorded")
                ]),
            ], "actions": ["record-payment", "expense", "budget", "insurance", "request-refund"]}


def approvals_page(conn, args, filters):
    rows = filtered(conn, args, "V_APPROVALS", "Approval_Id DESC", branch=True, statuses=APPROVALS,
                    ids=[("approval", "Approval_Id")])
    history = filtered(conn, args, "V_APPROVAL_HISTORY", "History_Id DESC", branch=True, ids=[("approval", "Approval_Id")])
    return {"title": "Approvals", "description": "Review pending decisions, execute authorized work and trace the full history.",
            "filters": [filters("branch"), filter_select("status", "Approval status", options_list(APPROVALS)),
                        filter_id("approval", "Request ID")],
            "tables": [
                table("approval-queue", "Approval requests", rows, APPROVAL_COLUMNS,
                      drill("Approval_Id", "approval", "Show only this request and its history")),
                table("approval-history", "Decision history", history, [
                    ("Approval_Id", "Request ID"), ("Status", "Status"), ("Changed_By", "Changed by"),
                    ("Note", "Note"), ("Changed_At", "Updated")
                ]),
            ], "actions": ["decide-approval", "execute-approval"]}


def audit_page(conn, args, _):
    events = filtered(conn, args, "V_AUDIT", "Audit_Id DESC", time_column="Logged_At", search=["Actor", "Entity_Name", "Action_Name"])
    clause, params = where(args, time_column="Logged_At", search=["Actor", "Operation", "Result"])
    tx = read(conn, f"""
        SELECT TOP (30) * FROM V_TRANSACTIONS{clause}
        ORDER BY Logged_At DESC, Transaction_Id DESC
        OPTION (LOOP JOIN, MAXDOP 1)
    """, *params)
    return {"title": "Audit trail", "description": "Trace actions and transaction outcomes with timestamped records.",
            "filters": [{"name": "q", "label": "Actor, action or outcome"}, {"name": "from", "label": "From date", "type": "date"},
                        {"name": "to", "label": "Through date", "type": "date"}],
            "tables": [
                table("audit", "User and data audit", events, [
                    ("Audit_Id", "Audit ID"), ("Actor", "Actor"), ("Entity_Name", "Entity"), ("Action_Name", "Action"),
                    ("Record_Id", "Record ID"), ("Details", "Details"), ("Logged_At", "Logged")
                ]),
                table("transactions", "Transaction outcomes", tx, [
                    ("Transaction_Id", "Transaction ID"), ("Actor", "Actor"), ("Category", "Category"),
                    ("Operation", "Operation"), ("Record_Id", "Record ID"), ("Result", "Result"), ("Logged_At", "Logged")
                ]),
            ]}


def reports_page(conn, user, args, filters):
    areas = {"sales": "Sales", "stock": "Stock", "leads": "Leads", "approvals": "Approvals"}
    if "finance.read" in user["permissions"]:
        areas["finance"] = "Finance"
    area = args.get("area", "sales").lower()
    if area not in areas:
        area = "sales"
    definitions = [
        filter_select("area", "Report area", [{"value": key, "label": label} for key, label in areas.items()],
                      placeholder="Sales"),
        filters("branch"),
    ]
    if area in ("sales", "stock", "leads"):
        definitions.append(filters("model"))
    if area != "stock":
        definitions.extend([filters("from"), filters("to")])
    payload = {"title": "MIS reports", "description": "Compare branches and models, then select a record to drill down.",
               "filters": definitions}
    if area == "sales":
        clause, params = where(args, branch=True, model=True, time_column="Booked_At", ids=[("booking", "Booking_Id")])
        grouped = read(conn, f"""
            SELECT Branch_Id, Branch, Model_Id, Model, COUNT(*) AS Sales, SUM(Net_Price) AS Revenue,
                   AVG(CAST(Delivery_Days AS DECIMAL(10,2))) AS Avg_Delivery
            FROM V_SALES_REPORT{clause} GROUP BY Branch_Id,Branch,Model_Id,Model ORDER BY Sales DESC,Revenue DESC
        """, *params)
        branch_rows = read(conn, f"""
            SELECT Branch_Id, Branch, COUNT(*) AS Sales, SUM(Net_Price) AS Revenue
            FROM V_SALES_REPORT{clause} GROUP BY Branch_Id,Branch ORDER BY Sales DESC,Revenue DESC
        """, *params)
        details = filtered(conn, args, "V_SALES_REPORT", "Booking_Id DESC", limit=20, branch=True, model=True,
                           time_column="Booked_At", ids=[("booking", "Booking_Id")])
        payload.update(metrics=[metric("Confirmed sales", sum(row["Sales"] for row in grouped)),
                                metric("Net sales (PKR)", sum(row["Revenue"] for row in grouped))],
                       charts=[chart("Confirmed sales by branch", branch_rows, "Branch", "Sales")],
                       tables=[
                           table("sales-models", "Sales by branch and model", grouped, [
                               ("Branch", "Branch"), ("Model", "Vehicle model"), ("Sales", "Sales"),
                               ("Revenue", "Net sales (PKR)"), ("Avg_Delivery", "Average days to delivery")
                           ], drill("Model", "model", "Filter by this model", "Model_Id")),
                           table("sales-detail", "Matching booking records", details, [
                               ("Booking_Id", "Booking ID"), ("Branch", "Branch"), ("Model", "Vehicle model"), ("Status", "Status"),
                               ("Net_Price", "Net sale (PKR)"), ("Booked_At", "Booked"), ("Delivery_Days", "Delivery days")
                           ], drill("Booking_Id", "booking", "Show this booking record")),
                       ])
        definitions.append(filter_id("booking", "Booking ID"))
    elif area == "stock":
        stock = filtered(conn, args, "V_STOCK_REPORT", "Branch,Available DESC,Model", limit=100, branch=True, model=True)
        on_hand = sum(row["Available"] for row in stock)
        reserved = sum(row["Reserved"] for row in stock)
        sold = sum(row["Sold"] for row in stock)
        branch_totals = {}
        for row in stock:
            branch_totals[row["Branch"]] = branch_totals.get(row["Branch"], 0) + row["Available"]
            row["Utilization"] = round(100 * (row["Sold"] + row["Reserved"]) / row["Total_Vehicles"], 2)
        payload.update(metrics=[metric("Available", on_hand), metric("Reserved", reserved), metric("Sold or delivered", sold)],
                       charts=[chart("Available stock by branch", [{"Branch": name, "Count": n} for name, n in branch_totals.items()],
                                     "Branch", "Count")],
                       tables=[table("stock-summary", "Utilization and ageing by model", stock, [
                           ("Branch", "Branch"), ("Model", "Vehicle model"), ("Available", "Available"), ("Reserved", "Reserved"),
                           ("Sold", "Sold or delivered"), ("Utilization", "Committed (%)"), ("Avg_Available_Age", "Mean stock age (days)")
                       ], drill("Model", "model", "Filter by this model", "Model_Id"))])
        if "stock.read" in user["permissions"]:
            aged = filtered(conn, args, "V_VEHICLE_STOCK", "Age_Days DESC,Vehicle_Id", limit=12, branch=True, model=True)
            payload["tables"].append(table("oldest-stock", "Oldest matching chassis", aged, VEHICLE_COLUMNS,
                                           drill("Vehicle_Id", "vehicle", "Open chassis", page="inventory")))
    elif area == "leads":
        definitions.extend([filter_select("status", "Lead stage", options_list(LEADS)), filter_id("inquiry", "Lead ID")])
        clause, params = where(args, branch=True, model=True, statuses=LEADS, time_column="Inquiry_At", ids=[("inquiry", "Inquiry_Id")])
        performance = read(conn, f"""
            SELECT Branch_Id, Branch, COUNT(*) AS Inquiries, COUNT(Response_Minutes) AS Replied,
                   AVG(CAST(Response_Minutes AS DECIMAL(12,2))) AS Avg_Response,
                   AVG(CAST(Lead_Delivery_Days AS DECIMAL(12,2))) AS Avg_Delivery
            FROM V_LEAD_REPORT{clause} GROUP BY Branch_Id,Branch ORDER BY Inquiries DESC
            OPTION (LOOP JOIN, MAXDOP 1)
        """, *params)
        details = filtered(conn, args, "V_LEAD_REPORT", "Inquiry_At DESC,Inquiry_Id DESC", limit=20,
                           branch=True, model=True, statuses=LEADS, time_column="Inquiry_At", ids=[("inquiry", "Inquiry_Id")])
        payload.update(metrics=[metric("Matching inquiries", sum(row["Inquiries"] for row in performance)),
                                metric("Contacted", sum(row["Replied"] for row in performance))],
                       charts=[chart("Average response by branch", performance, "Branch", "Avg_Response", unit="min")],
                       tables=[
                           table("lead-summary", "Response and delivery by branch", performance, [
                               ("Branch", "Branch"), ("Inquiries", "Total inquiries"), ("Replied", "Contacted"),
                               ("Avg_Response", "Mean response (min)"), ("Avg_Delivery", "Mean delivery (days)")
                           ], drill("Branch", "branch", "Filter to this branch", "Branch_Id")),
                           table("lead-detail", "Latest matching inquiries", details, [
                               ("Inquiry_Id", "Lead ID"), ("Branch", "Branch"), ("Status", "Stage"), ("Inquiry_At", "Received"),
                               ("Response_Minutes", "Response (min)"), ("Lead_Delivery_Days", "Delivery (days)")
                           ], drill("Inquiry_Id", "inquiry", "Show this lead record")),
                       ])
    elif area == "finance":
        clause, params = where(args, branch=True, time_column="Event_At")
        categories = ["Sale", "Service", "Expense", "Procurement", "Refund"]
        definitions.append(filter_select("category", "Category", options_list(categories)))
        if args.get("category") in categories:
            clause += " AND " if clause else " WHERE "
            clause += "Category = ?"
            params.append(args["category"])
        grouped = read(conn, f"""
            SELECT Category, COUNT(*) AS Entries, SUM(Amount) AS Amount FROM V_FINANCE_EVENTS{clause}
            GROUP BY Category ORDER BY Amount DESC
        """, *params)
        entries = read(conn, f"""
            SELECT TOP 20 * FROM V_FINANCE_EVENTS{clause} ORDER BY Event_At DESC,Entry
        """, *params)
        payload.update(metrics=[metric("Entries", sum(row["Entries"] for row in grouped)),
                                metric("Net movement (PKR)", sum(row["Amount"] for row in grouped))],
                       charts=[chart("Net movement by category", grouped, "Category", "Amount", currency="PKR")],
                       tables=[
                           table("finance-summary", "Financial totals", grouped, [
                               ("Category", "Category"), ("Entries", "Entries"), ("Amount", "Net amount (PKR)")
                           ], drill("Category", "category", "Filter category")),
                           table("finance-detail", "Matching ledger entries", entries, [
                               ("Category", "Category"), ("Entry", "Reference or purpose"),
                               ("Amount", "Amount (PKR)"), ("Event_At", "Recorded")
                           ]),
                       ])
    else:
        definitions.extend([filter_select("status", "Approval status", options_list(APPROVALS)), filter_id("approval", "Request ID")])
        clause, params = where(args, branch=True, statuses=APPROVALS, time_column="Requested_At", ids=[("approval", "Approval_Id")])
        summary = read(conn, f"""
            SELECT Status,COUNT(*) AS Requests,
                   AVG(CAST(DATEDIFF(MINUTE,Requested_At,Decision_At) AS DECIMAL(13,2))) AS Avg_Decision
            FROM V_REPORT_APPROVALS{clause} GROUP BY Status ORDER BY Requests DESC,Status
        """, *params)
        details = filtered(conn, args, "V_REPORT_APPROVALS", "Approval_Id DESC", branch=True, statuses=APPROVALS,
                           time_column="Requested_At", ids=[("approval", "Approval_Id")])
        payload.update(metrics=[metric("Requests", sum(row["Requests"] for row in summary)),
                                metric("Pending", sum(row["Requests"] for row in summary if row["Status"] == "Pending"))],
                       charts=[chart("Approval workflow by status", summary, "Status", "Requests")],
                       tables=[
                           table("approval-summary", "Approval workflow timing", summary, [
                               ("Status", "Status"), ("Requests", "Requests"), ("Avg_Decision", "Mean decision (min)")
                           ], drill("Status", "status", "Filter this status")),
                           table("approval-detail", "Matching approval records", details, [
                               ("Approval_Id", "Request ID"), ("Action_Type", "Action type"), ("Branch_Id", "Branch ID"),
                               ("Status", "Status"), ("Requested_At", "Requested"), ("Decision_At", "Decided")
                           ], drill("Approval_Id", "approval", "Show this request")),
                       ])
    return payload


PAGES = {
    "leads": lead_page,
    "drives": drives_page,
    "bookings": bookings_page,
    "inventory": inventory_page,
    "procurement": procurement_page,
    "workshop": workshop_page,
    "finance": finance_page,
    "approvals": approvals_page,
    "audit": audit_page,
}


def build_page(conn, user, slug, args):
    cached = {}

    def lookup(name):
        if name not in cached:
            params = ()
            if name == "pending_approvals":
                params = (user["role"],)
            if name == "approved_requests":
                params = (user["role"],) * 3
            cached[name] = [{"value": row["Value"], "label": row["Label"]}
                            for row in read(conn, LOOKUPS[name], *params)]
        return cached[name]

    def filters(name):
        if name in ("from", "to"):
            return {"name": name, "label": "From date" if name == "from" else "Through date", "type": "date"}
        return filter_select(name, "Branch" if name == "branch" else "Model",
                             lookup("branches" if name == "branch" else "models"))

    if slug == "dashboard":
        page = overview(conn, user)
    elif slug == "reports":
        page = reports_page(conn, user, args, filters)
    else:
        page = PAGES[slug](conn, args, filters)

    from actions import ACTIONS
    allowed = [action for action in page.pop("actions", []) if ACTIONS[action].permission in user["permissions"]]
    if user["role"] not in ("Administrator", "Finance Officer", "Inventory Manager"):
        allowed = [action for action in allowed if action != "execute-approval"]
    page["forms"] = [form_for(action_id, lookup) for action_id in allowed]
    return page
