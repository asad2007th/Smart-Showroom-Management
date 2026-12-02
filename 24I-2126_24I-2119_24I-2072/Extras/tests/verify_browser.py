from pathlib import Path
from threading import Thread
import json
import os
import re
import secrets
import sys

from argon2 import PasswordHasher
from playwright.sync_api import expect, sync_playwright
from werkzeug.serving import make_server

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from verify_app import ACCOUNTS, OUT, app
from verify_database import connection, value


def main():
    if os.getenv("SHOWROOM_DATABASE") != "SmartShowroom_Test":
        raise SystemExit("Set SHOWROOM_DATABASE=SmartShowroom_Test first.")
    passwords = {username: secrets.token_urlsafe(24) for username in ACCOUNTS}
    hasher = PasswordHasher()
    with connection() as conn:
        assert value(conn, "SELECT DB_NAME()") == "SmartShowroom_Test"
        for username, password in passwords.items():
            conn.execute("UPDATE APP_USER SET Password_Hash=?, Is_Active=1 WHERE Username=?",
                         hasher.hash(password), username)

    server = make_server("127.0.0.1", 0, app, threaded=True)
    worker = Thread(target=server.serve_forever, daemon=True)
    worker.start()
    base = f"http://127.0.0.1:{server.server_port}"
    results = {}
    try:
        with sync_playwright() as playwright:
            browser = playwright.chromium.launch(channel="msedge", headless=True)
            public = browser.new_page(viewport={"width": 390, "height": 844})
            public.goto(base)
            public.get_by_role("link", name="Send a customer request").click()
            form = public.locator(".customer-form")
            form.locator("[name=branch]").select_option("1")
            form.locator("[name=model]").select_option("1")
            form.locator("[name=inquiry_type]").select_option("Booking request")
            for field, content in {
                "cnic": f"988{secrets.randbelow(10**10):010d}",
                "first_name": "Browser",
                "last_name": "Check",
                "phone": "03000000001",
            }.items():
                form.locator(f"[name={field}]").fill(content)
            form.get_by_role("button", name="Send request").click()
            receipt = public.locator('[role="status"] strong')
            expect(receipt).to_have_text(re.compile(r"^#\d+$"))
            inquiry_id = int(receipt.inner_text()[1:])
            with connection() as conn:
                assert value(conn, "SELECT Status FROM INQUIRY WHERE Inquiry_Id=?", inquiry_id) == "New"
            public.close()
            for username, role in ACCOUNTS.items():
                context = browser.new_context()
                page = context.new_page()
                errors = []
                page.on("pageerror", lambda error: errors.append(str(error)))
                page.on("console", lambda event: errors.append(event.text) if event.type == "error" else None)
                page.on("requestfailed", lambda request: errors.append(request.url) if request.failure != "net::ERR_ABORTED" else None)
                page.goto(base)
                page.locator("[name=username]").fill(username)
                page.locator("[name=password]").fill(passwords[username])
                page.locator("#login-form button[type=submit]").click()
                expect(page.locator("#account-role")).to_have_text(role, timeout=15000)
                expect(page.locator("#page h1")).to_be_visible(timeout=20000)
                paths = page.locator("#navigation a").evaluate_all("(links) => links.map(link => link.dataset.page)")
                assert paths
                results[role] = {}
                for slug in paths:
                    with page.expect_response(lambda response: f"/api/page/{slug}" in response.url, timeout=20000) as api:
                        page.locator(f"#navigation a[data-page='{slug}']").click()
                    assert api.value.ok, (role, slug, api.value.status)
                    title = api.value.json()["title"]
                    expect(page.locator("#page h1")).to_have_text(title)
                    page.reload()
                    expect(page.locator("#page h1")).to_have_text(title, timeout=20000)
                    results[role][slug] = title
                page.locator("#logout").click()
                expect(page.locator("#login-form")).to_be_visible()
                assert not errors, (role, errors)
                context.close()
            browser.close()
    finally:
        server.shutdown()
        server.server_close()
        worker.join(timeout=5)
    evidence = {"public_inquiry": inquiry_id, "role_pages": results}
    (OUT / "browser-verification.json").write_text(json.dumps(evidence, indent=2), encoding="utf-8")
    print(f"Browser verification passed for {sum(map(len, results.values()))} role/page combinations.")


if __name__ == "__main__":
    main()
