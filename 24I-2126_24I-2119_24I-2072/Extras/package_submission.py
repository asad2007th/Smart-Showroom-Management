from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / "24I-2126_24I-2119_24I-2072.zip"
REQUIRED = {
    "01_ERD": ["ERD.pdf", "ERD.png"],
    "02_Schema": ["Relational_Schema.pdf", "Relational_Schema.png"],
    "03_Normalization": ["Normalization.pdf"],
    "04_SQL": ["ddl.sql", "dml.sql", "queries.sql"],
    "05_Transactions": ["transactions.sql", "Transactions_Report.pdf"],
    "06_Triggers": ["triggers.sql", "Triggers_Report.pdf"],
    "07_Views": ["views.sql", "View_Latency_Report.pdf"],
    "08_Indexing": ["indexes.sql", "Indexing_Report.pdf"],
    "09_Frontend": ["README.md", "app.py", "actions.py", "database.py", "launcher.py", "pages.py",
                    "requirements.txt", "Start Showroom.cmd", "templates/index.html",
                    "templates/customer_request.html", "static/app.js", "static/app.css",
                    "static/showroom.webp", "static/favicon.ico"],
    "10_Design_Rationale": ["Design_Rationale.pdf"],
    "11_MIS_Reports": ["01-sales-by-branch-and-model.png"],
    "12_Demo": ["Demo.md"],
    "Extras": ["VIVA_PREP.md", "configure_demo_accounts.py", "verify_app.py", "verify_database.py",
               "tests/test_app.py", "test_reports/test_summary.md"],
}
BANNED = {"__pycache__", ".git", ".venv", "venv", "vendor", "node_modules"}


def verify_expected(files):
    assert "README.md" in files
    for directory, names in REQUIRED.items():
        for name in names:
            assert f"{directory}/{name}" in files, f"Missing {directory}/{name}"
    assert sorted(item for item in files if item.startswith("12_Demo/")) == ["12_Demo/Demo.md"]
    assert len([item for item in files if item.startswith("09_Frontend/screenshots/") and item.endswith(".png")]) >= 6
    assert len([item for item in files if item.startswith("11_MIS_Reports/") and item.endswith(".png")]) >= 5


def paths_for_project():
    checklist = ROOT / "00_Requirements_Checklist.md"
    if not checklist.exists():
        checklist = ROOT / "Extras" / "00_Requirements_Checklist.md"
    files = {"README.md": ROOT / "README.md",
             "Extras/00_Requirements_Checklist.md": checklist}
    for directory in REQUIRED:
        for path in sorted((ROOT / directory).rglob("*")):
            relative = path.relative_to(ROOT)
            if path.is_file() and not any(part.startswith(".") for part in relative.parts) and not BANNED.intersection(relative.parts) and path.suffix.lower() not in {".tmp", ".pyc", ".bak", ".mdf", ".ldf", ".zip"}:
                files[relative.as_posix()] = path
    return files


def main():
    files = paths_for_project()
    verify_expected(files)

    temporary = DEST.with_suffix(".zip.tmp")
    with ZipFile(temporary, "w", ZIP_DEFLATED, compresslevel=6) as archive:
        for name, path in files.items():
            archive.write(path, f"{DEST.stem}/{name}")
    with ZipFile(temporary) as archive:
        assert archive.testzip() is None
        assert set(archive.namelist()) == {f"{DEST.stem}/{name}" for name in files}
    temporary.replace(DEST)

    print(f"{DEST.name}: {len(files)} files, ZIP integrity check passed.")


if __name__ == "__main__":
    main()
