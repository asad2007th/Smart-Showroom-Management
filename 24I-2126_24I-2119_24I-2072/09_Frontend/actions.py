from dataclasses import dataclass
from datetime import date, datetime
from decimal import Decimal, InvalidOperation
import re


def text(name, label, length=80, required=True, **extra):
    return {"name": name, "label": label, "type": "text", "kind": "text",
            "maxlength": length, "required": required, **extra}


def number(name, label, required=True, **extra):
    return {"name": name, "label": label, "type": "number", "kind": "int",
            "min": 1, "step": 1, "required": required, **extra}


def money(name, label, min_value=0.01):
    return {"name": name, "label": label, "type": "number", "kind": "money",
            "min": min_value, "step": "0.01", "required": True}


def select(name, label, options, required=True, **extra):
    kind = "int" if isinstance(options, str) else "choice"
    return {"name": name, "label": label, "type": "select", "kind": kind,
            "lookup": options if kind == "int" else None,
            "choices": [] if kind == "int" else options, "required": required, **extra}


def date_field(name, label, include_time=False):
    kind = "datetime-local" if include_time else "date"
    return {"name": name, "label": label, "type": kind, "kind": kind, "required": True}


def notes(name="notes", label="Notes", length=200, required=False):
    return text(name, label, length, required, type="textarea")


@dataclass
class Action:
    permission: str
    procedure: str
    title: str
    fields: list
    submit: str
    bind: object = None


ACTIONS = {
    "open-inquiry": Action("lead.write", "Create_Inquiry", "New inquiry", [
        select("branch", "Preferred branch", "branches"),
        select("model", "Model and variant", "models"),
        select("inquiry_type", "Inquiry type", ["Test Drive", "Purchase", "Trade-in", "Service Appointment"]),
        select("source", "Inquiry source", ["Website", "Mobile", "Call Centre", "Walk-in"]),
        select("priority", "Lead priority", ["Hot", "Warm", "Cold"]),
        text("cnic", "CNIC (13 digits)", 13, pattern=r"[0-9]{13}"),
        text("first_name", "First name", 30), text("last_name", "Last name", 30),
        text("phone", "Phone", 15, pattern=r"[+0-9 -]{7,15}"),
        text("email", "Email", 80, False, pattern=r"[^@\s]+@[^@\s]+\.[^@\s]+"),
        notes(),
    ], "Save inquiry"),
    "assign-consultant": Action("lead.write", "Assign_Consultant", "Assign consultant", [
        select("inquiry", "New inquiry (blank picks the next hot lead)", "unassigned", False),
        select("consultant", "Consultant (blank picks automatically)", "consultants", False),
        select("branch", "Branch for automatic lead selection", "branches"),
    ], "Assign lead"),
    "change-lead": Action("lead.write", "Change_Lead", "Update inquiry stage", [
        select("inquiry", "Inquiry", "open_leads"),
        select("stage", "New stage", ["Contacted", "Lost"]),
    ], "Update stage"),
    "reset-consultant": Action("lead.write", "Reset_Consultant", "Return consultant to availability", [
        select("consultant", "Completed consultant", "completed_consultants"),
    ], "Mark available"),
    "trade-in": Action("lead.write", "Record_Trade_In", "Record a trade-in valuation", [
        select("inquiry", "Assigned trade-in inquiry", "trade_ins"),
        text("vin", "Trade-in VIN", 17, pattern=r"[A-HJ-NPR-Z0-9]{17}"),
        money("amount", "Appraisal (PKR)"), notes(required=True),
    ], "Save valuation"),
    "schedule-drive": Action("lead.write", "Schedule_Test_Drive", "Schedule test drive", [
        select("inquiry", "Contacted inquiry", "drive_leads"),
        number("vehicle", "Vehicle ID at the same branch", help="Find the vehicle ID in Live inventory."),
        date_field("scheduled_at", "Appointment time (local time)", True),
    ], "Schedule drive"),
    "finish-drive": Action("lead.write", "Complete_Test_Drive", "Update a test drive", [
        select("test_drive", "Scheduled test drive", "scheduled_drives"),
        select("outcome", "Outcome", ["Completed", "Cancelled"]),
    ], "Save outcome"),
    "book-vehicle": Action("lead.write", "Reserve_Vehicle", "Reserve a vehicle", [
        select("inquiry", "Inquiry in negotiation", "negotiating"),
        number("vehicle", "Available vehicle ID", help="Find the vehicle ID in Live inventory."),
    ], "Confirm reservation"),
    "finish-booking": Action("lead.write", "Finish_Booking", "Complete or cancel a booking", [
        select("booking", "Booking", "open_bookings"),
        select("outcome", "Outcome", ["Delivered", "Cancelled"]),
    ], "Confirm outcome"),
    "small-discount": Action("lead.write", "Set_Small_Discount", "Apply a discount up to 2%", [
        select("booking", "Reserved booking", "reserved_bookings"),
        money("amount", "Discount amount (PKR)", 0),
    ], "Apply discount"),
    "discount-request": Action("lead.write", "Request_Approval", "Request a discount above 2%", [
        select("booking", "Reserved booking", "reserved_bookings"),
        money("amount", "Requested discount (PKR)"), notes("reason", "Reason", required=True),
    ], "Request approval", lambda v: ("Discount", v["booking"], None, None, None, None, v["amount"], v["reason"])),
    "request-transfer": Action("stock.write", "Request_Approval", "Request a vehicle or item transfer", [
        select("origin", "Sending branch", "branches"), select("destination", "Receiving branch", "branches"),
        number("vehicle", "Vehicle ID (for a vehicle transfer)", False),
        select("item", "Stock item (for an item transfer)", "items", False),
        number("quantity", "Quantity", max=10000, default=1), notes("reason", "Reason", required=True),
    ], "Request transfer", lambda v: ("Transfer", v["vehicle"], v["origin"], v["destination"], v["item"], v["quantity"], None, v["reason"])),
    "create-order": Action("stock.write", "Create_Procurement", "Order parts or accessories", [
        select("branch", "Receiving branch", "branches"), select("item", "Stock item", "items"),
        number("quantity", "Quantity", max=10000), money("unit_price", "Unit price (PKR)"), text("supplier", "Supplier"),
    ], "Create order"),
    "receive-order": Action("stock.write", "Receive_Procurement", "Receive a standard order", [
        select("order", "Pending order with no approval required", "standard_orders"),
    ], "Receive stock"),
    "new-job": Action("workshop.write", "Create_Service_Job", "Open after-sales service job", [
        select("booking", "Delivered booking", "delivered_bookings"),
        select("job_type", "Service type", ["Maintenance", "Repair", "Warranty", "Inspection"]),
        select("priority", "Priority", ["Normal", "Urgent"]),
        date_field("due_at", "Due time (local time)", True),
        money("quote", "Quoted amount (PKR)", 0), notes(),
    ], "Open job"),
    "set-job": Action("workshop.write", "Manage_Service_Job", "Assign, escalate or complete a job", [
        select("job", "Open job", "open_jobs"),
        select("action", "Action", ["Assign", "Escalate", "Complete"]),
    ], "Update job"),
    "issue-part": Action("workshop.write", "Issue_Service_Part", "Issue part to service job", [
        select("job", "Active job", "active_jobs"),
        select("inventory", "Branch part stock", "parts"),
        number("quantity", "Quantity", max=10000),
    ], "Issue part"),
    "send-reminder": Action("workshop.write", "Send_Service_Reminder", "Log a service reminder", [
        select("reminder", "Pending reminder", "reminders"),
    ], "Mark as sent"),
    "record-payment": Action("finance.write", "Record_Payment", "Record payment and invoice", [
        select("booking", "Booking (leave blank for service)", "open_bookings", False),
        select("job", "Service job (leave blank for a booking)", "billable_jobs", False),
        money("amount", "Payment amount (PKR)"),
        select("method", "Payment method", ["Cash", "Lease", "Installment", "Advance"]),
        text("reference", "Unique receipt or bank reference", 32),
        text("bank", "Bank name (for lease)", 60, False), text("lease_ref", "Lease reference (for lease)", 80, False),
    ], "Record payment"),
    "expense": Action("finance.write", "Record_Expense", "Record business expense", [
        select("branch", "Branch", "branches"),
        select("expense_type", "Expense type", ["Procurement", "Transport", "Commission", "Workshop"]),
        money("amount", "Expense (PKR)"), notes("description", "Description", 150, True),
    ], "Record expense"),
    "budget": Action("finance.write", "Set_Budget", "Set monthly branch budget", [
        select("branch", "Branch", "branches"), number("year", "Year", min=2000, max=2100),
        number("month", "Month", max=12), money("amount", "Month limit (PKR)"),
    ], "Save budget"),
    "insurance": Action("finance.write", "Save_Insurance", "Register a motor insurance policy", [
        number("booking", "Sold or delivered booking ID"), text("insurer", "Insurer", 60),
        text("policy", "Policy reference", 30), date_field("expires", "Expiration date"),
    ], "Save policy"),
    "request-refund": Action("finance.write", "Request_Approval", "Request a refund", [
        select("payment", "Original payment", "payments"), money("amount", "Refund amount (PKR)"),
        notes("reason", "Reason", required=True),
    ], "Request refund", lambda v: ("Refund", v["payment"], None, None, None, None, v["amount"], v["reason"])),
    "decide-approval": Action("approval.decide", "Decide_Approval", "Review pending approval", [
        select("approval", "Pending request from another user", "pending_approvals"),
        select("decision", "Decision", ["Approved", "Rejected"]),
    ], "Save decision"),
    "execute-approval": Action("approval.read", "Execute_Approval", "Execute an approved request", [
        select("approval", "Approved request", "approved_requests"),
    ], "Execute request"),
}


def form_for(action_id, options):
    action = ACTIONS[action_id]
    public_fields = []
    for field in action.fields:
        public = {key: value for key, value in field.items() if key not in ("kind", "lookup", "choices", "pattern")}
        if field["type"] == "select":
            public["options"] = options(field["lookup"]) if field["lookup"] else [
                {"value": item, "label": item} for item in field["choices"]
            ]
        public_fields.append(public)
    return {"id": action_id, "title": action.title, "submit": action.submit, "fields": public_fields}


def clean_value(field, raw):
    label = field["label"]
    if raw is not None and type(raw) not in (str, int, float):
        raise ValueError(f"Enter a valid value for {label.lower()}.")
    raw = "" if raw is None else str(raw).strip()
    if not raw:
        if field["required"]:
            raise ValueError(f"{label} is required.")
        return None
    try:
        kind = field["kind"]
        if len(raw) > field.get("maxlength", 200):
            raise ValueError
        if kind == "int":
            value = int(raw)
            if not field.get("min", 1) <= value <= field.get("max", 2_147_483_647):
                raise ValueError
            return value
        if kind == "money":
            value = Decimal(raw)
            if not value.is_finite() or not Decimal(str(field["min"])) <= value <= Decimal("999999999999.99"):
                raise ValueError
            if value != value.quantize(Decimal("0.01")):
                raise ValueError
            return value.quantize(Decimal("0.01"))
        if kind == "choice" and raw not in field["choices"]:
            raise ValueError
        if kind == "datetime-local":
            if "T" not in raw:
                raise ValueError
            value = datetime.fromisoformat(raw)
            if value.tzinfo is not None:
                raise ValueError
            return value
        if kind == "date":
            return date.fromisoformat(raw)
        if "pattern" in field and not re.fullmatch(field["pattern"], raw):
            raise ValueError
        return raw
    except (ValueError, InvalidOperation) as exc:
        raise ValueError(f"Enter a valid value for {label.lower()}.") from exc


def prepare_action(action, submitted):
    values = {field["name"]: clean_value(field, submitted.get(field["name"])) for field in action.fields}
    if action.procedure == "Record_Payment":
        if (values["booking"] is None) == (values["job"] is None):
            raise ValueError("Select one booking or one service job.")
        if values["method"] == "Lease" and (not values["bank"] or not values["lease_ref"]):
            raise ValueError("A lease payment requires the bank name and lease reference.")
    return action.bind(values) if action.bind else tuple(values.values())
