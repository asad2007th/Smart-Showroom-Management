from datetime import datetime, timedelta
from pathlib import Path
from uuid import uuid4
import json
import os
import re
import secrets
import sys

from argon2 import PasswordHasher
from verify_database import connection, one, value

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "09_Frontend"))
from app import ACTIONS, app
from pages import MENU

OUT = Path(__file__).resolve().parent / "test_reports"
ACCOUNTS = {
    "admin": "Administrator",
    "sales": "Sales Consultant",
    "inventory": "Inventory Manager",
    "finance": "Finance Officer",
    "workshop": "Workshop Manager",
}


class AppSession:
    def __init__(self):
        self.client = app.test_client()
        self.csrf = None

    def request(self, path, body=None, expected=200, csrf=True):
        headers = {"X-CSRF-Token": self.csrf} if self.csrf and csrf else {}
        response = (self.client.get(path, headers=headers) if body is None
                    else self.client.post(path, json=body, headers=headers))
        payload = response.json
        assert response.status_code == expected, (path, response.status_code, expected, payload)
        if "csrf" in payload:
            self.csrf = payload["csrf"]
        return payload

    def login(self, username, password):
        return self.request("/api/login", {"username": username, "password": password})

    def action(self, name, **data):
        output = self.request("/api/action/" + name, data)
        assert output["record_id"], (name, output)
        return output["record_id"]

    def page(self, name):
        return self.request("/api/page/" + name)


def run():
    if os.getenv("SHOWROOM_DATABASE") != "SmartShowroom_Test":
        raise SystemExit("Set SHOWROOM_DATABASE=SmartShowroom_Test first.")
    with connection() as conn:
        assert value(conn, "SELECT DB_NAME()") == "SmartShowroom_Test"
        hasher = PasswordHasher()
        passwords = {username: secrets.token_urlsafe(24) for username in ACCOUNTS}
        for username, password in passwords.items():
            conn.execute("UPDATE APP_USER SET Password_Hash=?, Is_Active=1 WHERE Username=?",
                         hasher.hash(password), username)
    sessions, menus = {}, {}
    guest = AppSession()
    guest.request("/api/page/dashboard", expected=401)
    guest.request("/api/session")
    guest.request("/api/login", {"username": "sales", "password": "wrong"}, expected=401)
    html = guest.client.get("/customer-request").get_data(as_text=True)
    public_token = re.search(r'name="csrf" value="([^"]+)"', html).group(1)
    data = {"csrf": public_token, "branch": "1", "model": "1", "inquiry_type": "Booking request",
            "cnic": "9990000221234", "first_name": "Zoya", "last_name": "Karim",
            "phone": "03000000001", "notes": "Public booking request check"}
    assert guest.client.post("/customer-request", data=dict(data, csrf="incorrect")).status_code == 403
    response = guest.client.post("/customer-request", data=data)
    assert response.status_code == 200, response.get_data(as_text=True)
    public_id = int(re.search(r"<strong>#([0-9]+)</strong>", response.get_data(as_text=True)).group(1))
    for username, role in ACCOUNTS.items():
        password = passwords[username]
        session = AppSession()
        session.request("/api/session")
        payload = session.login(username, password)
        assert payload["user"]["role"] == role
        sessions[username] = session
        menus[role] = [page["id"] for page in payload["pages"]]
        for identifier in menus[role]:
            page = session.page(identifier)
            assert page["title"]
        permissions = {permission for _, _, permission in MENU if permission}
        role_permissions = {
            "Administrator": permissions | {"lead.write", "workshop.write", "finance.write", "approval.decide"},
            "Sales Consultant": {"lead.read", "lead.write", "stock.read", "approval.read", "report.read"},
            "Workshop Manager": {"workshop.read", "workshop.write", "stock.read", "report.read"},
            "Inventory Manager": {"stock.read", "stock.write", "approval.read", "report.read"},
            "Finance Officer": {"finance.read", "finance.write", "approval.read", "approval.decide", "report.read"},
        }
        for key, spec in ACTIONS.items():
            if spec.permission not in role_permissions[role] or (
                key == "execute-approval" and role == "Sales Consultant"
            ):
                session.request("/api/action/" + key, {}, expected=403)
        for identifier, _, _ in MENU:
            if identifier not in menus[role]:
                session.request("/api/page/" + identifier, expected=403)
    sales, workshop, finance, admin = (sessions[name] for name in ["sales", "workshop", "finance", "admin"])
    public_lead = sales.page(f"leads?inquiry={public_id}")["tables"][0]["rows"][0]
    assert public_lead["Status"] == "New" and "Booking request" in public_lead["Notes"]
    sales.request("/api/page/finance", expected=403)
    sales.request("/api/action/record-payment", {}, expected=403)
    sales.request("/api/action/open-inquiry", {}, expected=403, csrf=False)
    sales.request("/api/action/open-inquiry", {}, expected=400)

    token = uuid4().hex[:7]
    cnic = "991" + str(int(token, 16)).zfill(10)
    lead = sales.action("open-inquiry", branch=1, model=1, inquiry_type="Purchase", source="Website", priority="Hot",
                        cnic=cnic, first_name="Samia", last_name="Haque", phone="03000000000",
                        email="samia@example.test", notes="Live web workflow " + token)
    sales.action("assign-consultant", inquiry=lead, branch=1)
    sales.action("change-lead", inquiry=lead, stage="Contacted")
    chassises = sales.page("inventory?branch=1&model=1&status=Available")["tables"][0]["rows"]
    assert chassises
    car = chassises[0]
    assert "Purchase_Cost" not in car and "Gross_Margin" not in car
    lead_view = sales.page(f"leads?inquiry={lead}")["tables"][0]["rows"][0]
    assert lead_view["CNIC_Masked"].startswith("*********") and lead_view["CNIC_Masked"].endswith(cnic[-4:])
    appointment = sales.action("schedule-drive", inquiry=lead, vehicle=car["Vehicle_Id"],
                               scheduled_at=(datetime.now() + timedelta(days=1)).isoformat(timespec="minutes"))
    sales.action("finish-drive", test_drive=appointment, outcome="Completed")
    booking = sales.action("book-vehicle", inquiry=lead, vehicle=car["Vehicle_Id"])
    reserved = sales.page(f"bookings?booking={booking}")["tables"][0]["rows"][0]
    assert reserved["Status"] == "Reserved"
    price = reserved["Balance"].replace(",", "")
    payment = finance.action("record-payment", booking=booking, amount=price, method="Cash", reference="WEB-" + token)
    receipt = finance.page(f"finance?payment={payment}")["tables"][0]["rows"][0]
    assert receipt["Invoice_No"].startswith("INV-AUR-")
    sales.action("finish-booking", booking=booking, outcome="Delivered")
    delivered = sales.page(f"bookings?booking={booking}")["tables"][0]["rows"][0]
    assert delivered["Status"] == "Delivered"
    job = workshop.action("new-job", booking=booking, job_type="Maintenance", priority="Urgent", quote="0.00",
                          due_at=(datetime.now() + timedelta(days=2)).isoformat(timespec="minutes"),
                          notes="First inspection after web delivery")
    workshop.action("set-job", job=job, action="Complete")
    completed = workshop.page(f"workshop?job={job}")["tables"][0]["rows"][0]
    assert completed["Status"] == "Completed"
    reports = {}
    for area in ("sales", "stock", "leads", "finance", "approvals"):
        report = admin.page("reports?area=" + area)
        assert report["charts"] and report["tables"]
        reports[area] = report["tables"][0]["title"]
    drill = admin.page("reports?area=sales&booking=" + str(booking))["tables"][1]["rows"]
    assert [row["Booking_Id"] for row in drill] == [booking]
    audit = admin.page("audit?q=Deliver")["tables"][0]["rows"]
    assert admin.page("audit")["tables"][0]["rows"]

    with connection() as conn:
        assert value(conn, "SELECT Status FROM dbo.INQUIRY WHERE Inquiry_Id=?", lead) == "Delivered"
        assert value(conn, "SELECT Status FROM dbo.BOOKING WHERE Booking_Id=?", booking) == "Delivered"
        assert value(conn, "SELECT Status FROM dbo.VEHICLE WHERE Vehicle_Id=?", car["Vehicle_Id"]) == "Delivered"
        assert value(conn, "SELECT COUNT(*) FROM dbo.INVOICE WHERE Payment_Id=?", payment) == 1
        assert value(conn, "SELECT Status FROM dbo.SERVICE_JOB WHERE Job_Id=?", job) == "Completed"
    for session in sessions.values():
        session.request("/api/logout", {})
        session.request("/api/page/dashboard", expected=401)

    result = {"account_menus": menus, "protected_pages_checked_per_role": len(MENU), "permission_and_session_checks": ["guest access denied", "invalid password rejected",
              "cross-role view and action denied", "missing CSRF rejected", "invalid form rejected", "sensitive fields masked"],
              "workflow": {"inquiry": lead, "test_drive": appointment, "vin": car["VIN"], "booking": booking,
                           "payment": payment, "invoice": receipt["Invoice_No"], "final_booking_status": delivered["Status"],
              "service_job": job, "service_status": completed["Status"]}, "reports": reports, "public_request_id": public_id,
              "sales_drill_records": len(drill)}
    OUT.mkdir(exist_ok=True)
    (OUT / "app-verification.json").write_text(json.dumps(result, indent=2), encoding="utf-8")
    print("Live app verification passed:", result["workflow"])
    print(len(menus), "roles tested and", len(reports), "MIS reports verified.")


if __name__ == "__main__":
    run()
