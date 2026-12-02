from contextlib import contextmanager
import os
import re

import pyodbc

ROLE_USERS = {
    "Administrator": "App_Admin",
    "Sales Consultant": "App_Sales",
    "Workshop Manager": "App_Workshop",
    "Inventory Manager": "App_Inventory",
    "Finance Officer": "App_Finance",
}
DATABASE_USERS = {*ROLE_USERS.values(), "App_Gateway"}
pyodbc.pooling = False


@contextmanager
def connect(persona="App_Gateway", actor_id=None):
    if persona not in DATABASE_USERS:
        raise ValueError("Unknown database user.")
    server = os.getenv("SHOWROOM_SERVER", r".\SQLEXPRESS")
    database = os.getenv("SHOWROOM_DATABASE", "SmartShowroom_24I2126")
    if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]{0,127}", database):
        raise ValueError("Invalid showroom database name.")
    conn = pyodbc.connect(
        "DRIVER={ODBC Driver 18 for SQL Server};"
        f"SERVER={server};DATABASE={database};"
        "Trusted_Connection=yes;Encrypt=yes;TrustServerCertificate=yes;",
        autocommit=True,
        timeout=5,
    )
    try:
        conn.timeout = 12
        if actor_id is not None:
            conn.execute("EXEC sys.sp_set_session_context @key=N'User_Id', @value=?", actor_id)
        conn.execute(f"EXECUTE AS USER = '{persona}'")
        yield conn
    finally:
        conn.close()


def read(conn, statement, *parameters):
    cursor = conn.cursor().execute(statement, parameters)
    while cursor.description is None:
        if not cursor.nextset():
            return []
    columns = [col[0] for col in cursor.description]
    return [dict(zip(columns, row)) for row in cursor.fetchall()]


def first(conn, statement, *parameters):
    rows = read(conn, statement, *parameters)
    return rows[0] if rows else {}


def run_procedure(conn, procedure, parameters):
    placeholders = ", ".join("?" for _ in parameters)
    return first(conn, f"EXEC dbo.{procedure} {placeholders}", *parameters)
