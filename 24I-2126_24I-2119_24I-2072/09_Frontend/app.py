
from argparse import ArgumentParser
from datetime import timedelta
import hmac
import os
import re
import secrets

from argon2 import PasswordHasher
from argon2.exceptions import InvalidHashError, VerificationError
from flask import Flask, abort, g, jsonify, render_template, request, session
import pyodbc

from actions import ACTIONS, prepare_action
from database import ROLE_USERS, connect, read, run_procedure
from launcher import APP_ID, HOST, open_showroom
from pages import build_page, navigation


app = Flask(__name__)
app.config.update(
    SECRET_KEY=os.getenv("SHOWROOM_SECRET") or secrets.token_hex(32),
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SAMESITE="Lax",
    SESSION_COOKIE_SECURE=os.getenv("SHOWROOM_HTTPS") == "1",
    PERMANENT_SESSION_LIFETIME=timedelta(hours=8),
    MAX_CONTENT_LENGTH=16_384,
)

hasher = PasswordHasher()
dummy_hash = hasher.hash(secrets.token_hex(24))


def fetch_user(actor_id):
    if not actor_id:
        return None

    with connect() as conn:
        rows = read(conn, "EXEC dbo.Get_Session_User ?", actor_id)

    if not rows:
        return None

    row = rows[0]

    return {
        "id": row["User_Id"],
        "name": row["Full_Name"],
        "role": row["Role_Name"],
        "branch": row["Branch_Name"],
        "branch_id": row["Branch_Id"],
        "permissions": {
            item["Permission_Code"] for item in rows
        },
    }


def current_user():
    if "user" not in g:
        g.user = fetch_user(session.get("actor"))

    return g.user


def session_payload(user):
    if "csrf" not in session:
        session["csrf"] = secrets.token_urlsafe(32)

    details = {
        key: user[key]
        for key in ("name", "role", "branch", "branch_id")
    } if user else None

    return {
        "user": details,
        "csrf": session["csrf"],
        "pages": navigation(user) if user else [],
    }


def require_csrf():
    expected = session.get("csrf", "")
    supplied = request.headers.get("X-CSRF-Token", "")

    if not expected or not supplied or not hmac.compare_digest(
        expected.encode("utf-8"), supplied.encode("utf-8")
    ):
        abort(403, description="Refresh the page before trying again.")


def require_user():
    user = current_user()

    if not user:
        abort(401, description="Please sign in to continue.")

    return user


def json_form():
    data = request.get_json(silent=True)

    if not isinstance(data, dict):
        abort(400, description="Submit a valid form.")

    return data


@app.after_request
def response_headers(response):
    response.headers["X-Content-Type-Options"] = "nosniff"
    response.headers["X-Frame-Options"] = "DENY"
    response.headers["Referrer-Policy"] = "same-origin"

    if request.path.startswith("/api/"):
        response.headers["Cache-Control"] = "no-store"

    return response


@app.errorhandler(400)
@app.errorhandler(401)
@app.errorhandler(403)
@app.errorhandler(404)
@app.errorhandler(413)
def friendly_client_error(error):
    return jsonify(error=error.description), error.code


@app.errorhandler(pyodbc.Error)
def friendly_database_error(error):
    message = str(error.args[-1]) if error.args else str(error)

    # Log the actual SQL Server error for diagnosis.
    app.logger.error(
        "DATABASE ERROR | ODBC=%s | DETAILS=%s",
        error.args[0] if error.args else "Unknown",
        message,
        exc_info=True,
    )

    own_error = re.search(
        r"\[SQL Server\](.*?) \((51\d{3})\)",
        message,
    )

    if own_error:
        return jsonify(error=own_error.group(1)), 409

    if "(1205)" in message:
        return jsonify(
            error="Database deadlock detected. Please retry."
        ), 409

    if "(1222)" in message:
        return jsonify(
            error="Database lock timeout. Please retry."
        ), 409

    if error.args and error.args[0] == "HYT00":
        return jsonify(
            error="Database query timeout. Please retry."
        ), 503

    if "(2601)" in message or "(2627)" in message:
        return jsonify(
            error="A record with that reference or appointment already exists."
        ), 409

    if "(547)" in message:
        return jsonify(
            error="One of the selected records or values is invalid. Refresh and try again."
        ), 400

    return jsonify(
        error="The database could not complete this request. Please try again."
    ), 503


@app.get("/")
def home():
    return render_template("index.html")


@app.get("/api/health")
def health():
    return {"application": APP_ID}


@app.route("/customer-request", methods=["GET", "POST"])
def customer_request():
    token = session_payload(None)["csrf"]
    receipt, error = None, None

    with connect() as conn:
        branches = read(
            conn,
            "SELECT Branch_Id, Branch_Name, City FROM V_BRANCHES ORDER BY Branch_Name",
        )

        models = read(
            conn,
            "SELECT Model_Id, Make, Model_Name, Variant FROM V_MODELS ORDER BY Make, Model_Name",
        )

        if request.method == "POST":
            if not hmac.compare_digest(
                token.encode("utf-8"), request.form.get("csrf", "").encode("utf-8")
            ):
                abort(
                    403,
                    description="Refresh the page before submitting your request.",
                )

            submitted = request.form.to_dict()
            is_booking = submitted.get("inquiry_type") == "Booking request"

            if is_booking:
                submitted["inquiry_type"] = "Purchase"
                submitted["notes"] = (
                    "Booking request. " + submitted.get("notes", "")
                )

            submitted.update(
                source="Website",
                priority="Hot" if is_booking else "Warm",
            )

            try:
                values = prepare_action(
                    ACTIONS["open-inquiry"],
                    submitted,
                )

                data = run_procedure(
                    conn,
                    "Submit_Customer_Request",
                    (*values[:3], *values[4:]),
                )

                receipt = data["Record_Id"]

            except ValueError as exc:
                error = str(exc)

    return render_template(
        "customer_request.html",
        csrf=token,
        branches=branches,
        models=models,
        receipt=receipt,
        error=error,
        values=request.form,
    ), 400 if error else 200


@app.get("/api/session")
def get_session():
    return session_payload(current_user())


@app.post("/api/login")
def login():
    require_csrf()
    data = json_form()

    username = data.get("username")
    password = data.get("password")
    if not isinstance(username, str) or not isinstance(password, str):
        abort(400, description="Enter a valid username and password.")
    username = username.strip().lower()

    if (
        not username
        or len(username) > 40
        or not password
        or len(password) > 128
    ):
        abort(400, description="Enter a valid username and password.")

    with connect() as conn:
        account = run_procedure(conn, "Get_Login", (username,))

        try:
            verified = hasher.verify(
                account.get("Password_Hash", dummy_hash),
                password,
            )
        except (VerificationError, InvalidHashError):
            verified = False

        actor = account.get("User_Id") if verified else None

        conn.execute(
            "EXEC dbo.Login_Event ?, ?",
            actor,
            "Signed in" if actor else "Failed sign in",
        )

    if not actor:
        abort(401, description="The username or password is incorrect.")

    session.clear()
    session.permanent = True
    session["actor"] = actor

    return session_payload(fetch_user(actor))


@app.post("/api/logout")
def logout():
    require_csrf()
    actor = session.get("actor")
    session.clear()

    if actor:
        with connect() as conn:
            conn.execute(
                "EXEC dbo.Login_Event ?, 'Signed out'",
                actor,
            )

    return session_payload(None)


@app.get("/api/page/<slug>")
def page(slug):
    user = require_user()

    if slug not in {entry["id"] for entry in navigation(user)}:
        abort(
            403,
            description="Your role does not have access to that screen.",
        )

    with connect(ROLE_USERS[user["role"]], user["id"]) as conn:
        return build_page(conn, user, slug, request.args)


@app.post("/api/action/<action_id>")
def action(action_id):
    user = require_user()
    require_csrf()

    spec = ACTIONS.get(action_id)

    if spec is None:
        abort(404, description="This action is unavailable.")

    if spec.permission not in user["permissions"] or (
        action_id == "execute-approval"
        and user["role"] not in {
            "Administrator",
            "Inventory Manager",
            "Finance Officer",
        }
    ):
        abort(
            403,
            description="Your role does not have permission to perform this action.",
        )

    try:
        arguments = prepare_action(spec, json_form())
    except ValueError as exc:
        abort(400, description=str(exc))

    with connect(ROLE_USERS[user["role"]], user["id"]) as conn:
        result = run_procedure(
            conn,
            spec.procedure,
            (user["id"], *arguments),
        )

    record_id = result.get("Record_Id")
    message = f"{spec.submit} completed."

    if result.get("Approval_Id"):
        message += f" Approval #{result['Approval_Id']} is pending."

    return {
        "message": message,
        "record_id": record_id,
        "result": result,
    }


if __name__ == "__main__":
    parser = ArgumentParser(
        description="Run the local Aurel showroom app."
    )

    parser.add_argument(
        "--open",
        action="store_true",
        help="Open the app in your browser.",
    )

    parser.add_argument(
        "--port",
        type=int,
        default=os.getenv("SHOWROOM_PORT", "5000"),
    )

    options = parser.parse_args()

    if not 1 <= options.port <= 65535:
        parser.error("The port must be between 1 and 65535.")

    if options.open:
        open_showroom(app, options.port)
    else:
        app.run(
            host=HOST,
            port=options.port,
            threaded=True,
        )
