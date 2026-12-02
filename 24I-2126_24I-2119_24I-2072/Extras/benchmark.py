from time import perf_counter
from datetime import timedelta
from pathlib import Path
import json
import re
import statistics
import xml.etree.ElementTree as ET

from verify_database import ROOT, OUT, connection, one, result, value

RUNS = 9
OUT.mkdir(parents=True, exist_ok=True)
PLAN_DIR = OUT / "execution_plans"
PLAN_DIR.mkdir(exist_ok=True)
NS = {"sql": "http://schemas.microsoft.com/sqlserver/2004/07/showplan"}

BENCHMARKS = [
    ("vehicle-model-branch-status", """
        SELECT VIN, Sale_Price, Received_Date FROM VEHICLE
        WHERE Model_Id = ? AND Branch_Id = ? AND Status = ?
    """, (2, 2, "Reserved")),
    ("branch-hot-leads", """
        SELECT TOP 50 Inquiry_Id, Priority, Inquiry_At FROM INQUIRY
        WHERE Branch_Id = ? AND Status = ? AND Inquiry_At >= ?
        ORDER BY Inquiry_At DESC
    """, None),
    ("transaction-time-window", """
        SELECT Transaction_Id, Operation, Logged_At FROM TRANSACTION_LOG
        WHERE Logged_At >= ? AND Logged_At < ? ORDER BY Logged_At
    """, None),
    ("common-status-stock-value", """
        SELECT SUM(Purchase_Cost) AS Stock_Value FROM VEHICLE WHERE Status = 'Available'
    """, ()),
    ("make-and-model", """
        SELECT Model_Id, Variant FROM VEHICLE_MODEL WHERE Make = 'Honda' AND Model_Name = 'Civic'
    """, ()),
]

VIEW_PAIRS = [
    ("Available vehicles by branch and model",
     """SELECT Vehicle_Id,VIN,Branch,Model,Sale_Price FROM V_VEHICLE_STOCK
        WHERE Branch_Id = ? AND Model_Id = ? AND Status = ? ORDER BY Vehicle_Id""",
     """SELECT v.Vehicle_Id,v.VIN,b.Branch_Name,m.Make + ' ' + m.Model_Name + ' ' + m.Variant,v.Sale_Price
        FROM VEHICLE v JOIN VEHICLE_MODEL m ON m.Model_Id=v.Model_Id
        JOIN BRANCH b ON b.Branch_Id=v.Branch_Id
        WHERE v.Branch_Id = ? AND v.Model_Id = ? AND v.Status = ? ORDER BY v.Vehicle_Id""",
     (1, 1, "Available")),
    ("Lead response by branch",
     """SELECT Branch_Id, AVG(CAST(Response_Minutes AS DECIMAL(13,2)))
        FROM V_LEAD_REPORT WHERE Branch_Id = ? GROUP BY Branch_Id""",
     """SELECT q.Branch_Id, AVG(CAST(DATEDIFF(MINUTE,q.Inquiry_At,q.Contacted_At) AS DECIMAL(13,2)))
        FROM INQUIRY q JOIN BRANCH b ON b.Branch_Id=q.Branch_Id
        WHERE q.Branch_Id = ? GROUP BY q.Branch_Id""",
     (1,)),
]


def summary(samples):
    return {"runs": len(samples), "mean_ms": round(statistics.mean(samples), 3),
            "min_ms": round(min(samples), 3), "max_ms": round(max(samples), 3),
            "samples_ms": [round(n, 3) for n in samples]}


def fetch(sql, query, params):
    cursor = sql.cursor()
    try:
        return [tuple(row) for row in cursor.execute(query, params).fetchall()]
    finally:
        cursor.close()


def timed(sql, query, params):
    rows = fetch(sql, query, params)
    samples = []
    for _ in range(RUNS):
        start = perf_counter()
        fetch(sql, query, params)
        samples.append((perf_counter() - start) * 1000)
    return rows, summary(samples)


def execution_plan(sql, query, params, filename):
    cursor = sql.cursor()
    cursor.execute("SET STATISTICS XML ON;")
    raw = None
    try:
        cursor.execute(query, params)
        while cursor.description is not None:
            rows = cursor.fetchall()
            for row in rows:
                if len(row) == 1 and isinstance(row[0], str) and "<ShowPlanXML" in row[0]:
                    raw = row[0]
            if not cursor.nextset():
                break
    finally:
        cursor.execute("SET STATISTICS XML OFF;")
        cursor.close()
    assert raw, filename
    (PLAN_DIR / filename).write_text(raw, encoding="utf-8")
    root = ET.fromstring(raw)
    operators = []
    reads = 0
    for op in root.findall(".//sql:RelOp", NS):
        obj = op.find("./*/sql:Object", NS)
        label = op.attrib["PhysicalOp"]
        if obj is not None:
            label += " " + obj.attrib.get("Table", "") + " " + obj.attrib.get("Index", "")
        if label not in operators:
            operators.append(label.strip())
        reads += sum(int(node.attrib.get("ActualLogicalReads", 0)) for node in op.findall("./sql:RunTimeInformation/sql:RunTimeCountersPerThread", NS))
    return {"operators": operators, "logical_reads": reads, "plan_file": filename}


def write_samples(sql):
    insert_samples, update_samples = [], []
    insert = """INSERT INTO INQUIRY
        (Customer_Id,Branch_Id,Model_Id,Inquiry_Type,Source,Priority,Notes)
        SELECT TOP 1500 Customer_Id,Branch_Id,Model_Id,'Purchase','Website','Warm','Benchmark write'
        FROM INQUIRY WHERE Inquiry_Id <= 100012 ORDER BY Inquiry_Id"""
    update = """UPDATE INQUIRY SET Branch_Id = CASE WHEN Branch_Id = 4 THEN 1 ELSE Branch_Id + 1 END
        WHERE Inquiry_Id > ? AND Notes = 'Benchmark write'"""
    cursor = sql.cursor()
    for i in range(RUNS + 1):
        before = int(value(sql, "SELECT IDENT_CURRENT('INQUIRY')"))
        cursor.execute("BEGIN TRANSACTION;")
        try:
            start = perf_counter()
            cursor.execute(insert)
            inserted = cursor.rowcount
            next_time = perf_counter()
            cursor.execute(update, before)
            end_time = perf_counter()
            assert inserted == 1500 and cursor.rowcount == 1500, (inserted, cursor.rowcount)
            if i:
                insert_samples.append((next_time - start) * 1000)
                update_samples.append((end_time - next_time) * 1000)
        finally:
            cursor.execute("IF XACT_STATE() <> 0 ROLLBACK TRANSACTION;")
    cursor.close()
    return {"rows": 1500, "insert": summary(insert_samples), "update": summary(update_samples)}


def ensure_indexes(sql, definitions):
    for index, table, create in definitions:
        present = value(sql, "SELECT COUNT(*) FROM sys.indexes WHERE object_id = OBJECT_ID(?) AND name = ?", table, index)
        if not present:
            sql.execute(create)


def main():
    content = (ROOT / "08_Indexing" / "indexes.sql").read_text(encoding="utf-8")
    definitions = [(m[1], m[2], m[0]) for m in re.finditer(r"CREATE INDEX (\w+) ON (\w+)\([^;]+\);", content)]
    with connection() as sql:
        seed_min = value(sql, "SELECT MIN(Logged_At) FROM TRANSACTION_LOG")
        dates = {"branch-hot-leads": (1, "New", seed_min + timedelta(days=24)),
                 "transaction-time-window": (seed_min + timedelta(hours=3), seed_min + timedelta(hours=4))}
        variants = {}
        reads = {}
        write_data = {}
        try:
            for phase in ("without", "with"):
                if phase == "without":
                    for index, table, _ in definitions:
                        sql.execute(f"DROP INDEX IF EXISTS {index} ON {table};")
                else:
                    ensure_indexes(sql, definitions)
                stats = {}
                for name, query, params in BENCHMARKS:
                    params = dates[name] if params is None else params
                    rows, latency = timed(sql, query, params)
                    if phase == "without":
                        reads[name] = sorted(rows)
                    else:
                        assert sorted(rows) == reads[name], name
                    plan = execution_plan(sql, query, params, f"{name}-{phase}.sqlplan")
                    stats[name] = {"rows": len(rows), "parameters": params, "latency": latency, **plan}
                variants[phase] = stats
                write_data[phase] = write_samples(sql)
        finally:
            ensure_indexes(sql, definitions)

        views = {}
        for name, view, base, params in VIEW_PAIRS:
            view_rows = fetch(sql, view, params)
            base_rows = fetch(sql, base, params)
            assert view_rows == base_rows
            view_samples, base_samples = [], []
            for i in range(RUNS):
                options = [(view, view_samples), (base, base_samples)]
                for query, samples in options if i % 2 == 0 else reversed(options):
                    start = perf_counter()
                    fetch(sql, query, params)
                    samples.append((perf_counter() - start) * 1000)
            views[name] = {"rows": len(view_rows), "view": summary(view_samples), "base": summary(base_samples)}
        counts = one(sql, """
            SELECT (SELECT COUNT(*) FROM VEHICLE) AS Vehicles, (SELECT COUNT(*) FROM INQUIRY) AS Inquiries,
                   (SELECT COUNT(*) FROM TRANSACTION_LOG) AS Transactions
        """)
    evidence = {"row_counts": counts, "reads": variants, "writes": write_data, "views": views}
    (OUT / "performance.json").write_text(json.dumps(evidence, default=str, indent=2), encoding="utf-8")
    print("View and index benchmarks passed:", counts)
    print("Actual execution plans:", len(list(PLAN_DIR.glob("*.sqlplan"))))
    for name, detail in variants["with"].items():
        print(name, variants["without"][name]["latency"]["mean_ms"], "->", detail["latency"]["mean_ms"], "ms")


if __name__ == "__main__":
    main()
