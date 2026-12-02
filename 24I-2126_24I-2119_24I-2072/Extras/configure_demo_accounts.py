from getpass import getpass
import os

from argon2 import PasswordHasher
import pyodbc


def main():
    server = os.getenv("SHOWROOM_SERVER", r".\SQLEXPRESS")
    database = os.getenv("SHOWROOM_DATABASE", "SmartShowroom_24I2126")
    if database not in {"SmartShowroom_24I2126", "SmartShowroom_Test"}:
        raise SystemExit("Choose the project or disposable test database.")
    print(f"Configuring demo accounts on {server}, database {database}")
    if input("Type the database name to continue: ").strip() != database:
        raise SystemExit("Setup cancelled.")
    hasher = PasswordHasher()
    credentials = []
    for username in ("admin", "sales", "workshop", "inventory", "finance"):
        password = getpass(f"New password for {username}: ")
        if not 12 <= len(password) <= 128 or password != getpass("Confirm password: "):
            raise SystemExit("Passwords must match and contain 12–128 characters.")
        credentials.append((hasher.hash(password), username))
    with pyodbc.connect(
        f"DRIVER={{ODBC Driver 18 for SQL Server}};SERVER={server};DATABASE={database};"
        "Trusted_Connection=yes;Encrypt=yes;TrustServerCertificate=yes;",
        timeout=5,
    ) as conn:
        for password_hash, username in credentials:
            cursor = conn.execute(
                "UPDATE dbo.APP_USER SET Password_Hash=?, Is_Active=1 WHERE Username=?",
                password_hash, username,
            )
            if cursor.rowcount != 1:
                raise RuntimeError(f"Missing seeded account: {username}")
    print("Five accounts configured. Share their passwords separately.")


if __name__ == "__main__":
    main()
