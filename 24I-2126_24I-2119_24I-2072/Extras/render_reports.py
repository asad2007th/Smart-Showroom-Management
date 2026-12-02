from pathlib import Path
import argparse
from html import escape
import re
import textwrap

from reportlab.lib import colors
from reportlab.lib.enums import TA_LEFT
from reportlab.lib.pagesizes import A4
from reportlab.lib.styles import ParagraphStyle
from reportlab.pdfbase import pdfmetrics
from reportlab.pdfbase.ttfonts import TTFont
from reportlab.platypus import Image, PageBreak, Paragraph, Preformatted, SimpleDocTemplate, Spacer, Table, TableStyle

ROOT = Path(__file__).resolve().parents[1]
SOURCES = ROOT / "Extras" / "report_sources"
WIDTH = A4[0] - 96
FENCE = chr(96) * 3
FILES = {
    "Normalization": "03_Normalization/Normalization.pdf",
    "Transactions_Report": "05_Transactions/Transactions_Report.pdf",
    "Triggers_Report": "06_Triggers/Triggers_Report.pdf",
    "View_Latency_Report": "07_Views/View_Latency_Report.pdf",
    "Indexing_Report": "08_Indexing/Indexing_Report.pdf",
    "Design_Rationale": "10_Design_Rationale/Design_Rationale.pdf",
}

for font, filename in [("Report", "arial.ttf"), ("ReportBold", "arialbd.ttf"), ("ReportMono", "consola.ttf")]:
    pdfmetrics.registerFont(TTFont(font, str(Path("C:/Windows/Fonts") / filename)))
pdfmetrics.registerFontFamily("Report", normal="Report", bold="ReportBold")

BODY = ParagraphStyle("Body", fontName="Report", fontSize=10.3, leading=14.3, spaceAfter=8, alignment=TA_LEFT)
TITLE = ParagraphStyle("Title", parent=BODY, fontName="ReportBold", fontSize=23, leading=27, spaceBefore=0, spaceAfter=14,
                       keepWithNext=True)
HEAD = ParagraphStyle("Heading", parent=BODY, fontName="ReportBold", fontSize=14, leading=17, spaceBefore=13, spaceAfter=5,
                      keepWithNext=True)
SUBHEAD = ParagraphStyle("Subheading", parent=HEAD, fontSize=11.1, leading=14, spaceBefore=9)
CELL = ParagraphStyle("Cell", parent=BODY, fontSize=9.0, leading=12.2, spaceAfter=0)
CELL_HEAD = ParagraphStyle("Table heading", parent=CELL, fontName="ReportBold")
CODE = ParagraphStyle("Code", fontName="ReportMono", fontSize=8.2, leading=11.1, leftIndent=8, spaceBefore=4, spaceAfter=11)
BULLET = ParagraphStyle("Bullet", parent=BODY, leftIndent=14, firstLineIndent=-10, spaceAfter=5)


def inline(line):
    line = escape(line.replace("–", "-").replace("—", "-"), quote=False)
    line = re.sub(r"\*\*(.+?)\*\*", r"<b>\1</b>", line)
    return re.sub(r"\x60([^\x60]+)\x60", r'<font name="ReportMono">\1</font>', line)


def regular(text, style=BODY):
    return Paragraph(inline(text), style)


def cells(line):
    return [value.strip() for value in line.strip().strip("|").split("|")]


def grid(lines):
    rows = [cells(line) for line in lines if not re.fullmatch(r"[\s|:-]+", line)]
    if rows[0][0] == "Table":
        widths = [25, 29, 46]
    elif rows[0][0] == "Area":
        widths = [25, 75]
    else:
        widths = [min(34, max(10, max(len(row[i]) for row in rows))) for i in range(len(rows[0]))]
    widths = [WIDTH * value / sum(widths) for value in widths]
    body = [[regular(item, CELL_HEAD if index == 0 else CELL) for item in row] for index, row in enumerate(rows)]
    table = Table(body, colWidths=widths, repeatRows=1, hAlign="LEFT")
    table.setStyle(TableStyle([
        ("GRID", (0, 0), (-1, -1), 0.35, colors.black),
        ("VALIGN", (0, 0), (-1, -1), "TOP"),
        ("TOPPADDING", (0, 0), (-1, -1), 4),
        ("BOTTOMPADDING", (0, 0), (-1, -1), 4),
    ]))
    return table


def story_from_markdown(source):
    story, lines = [], source.splitlines()
    index = 0
    while index < len(lines):
        line = lines[index].strip()
        if line:
            if line == "<!-- page break -->":
                story.append(PageBreak())
            elif line.startswith(FENCE):
                code = []
                index += 1
                while index < len(lines) and not lines[index].startswith(FENCE):
                    code.extend(textwrap.wrap(lines[index], 102, subsequent_indent="  ", replace_whitespace=False) or [""])
                    index += 1
                story.append(Preformatted("\n".join(code), CODE))
            elif line.startswith("|"):
                group = []
                while index < len(lines) and lines[index].strip().startswith("|"):
                    group.append(lines[index])
                    index += 1
                story.extend([grid(group), Spacer(1, 9)])
                continue
            elif line.startswith("!["):
                image_path = line.split("](", 1)[1].removesuffix(")")
                photo = Image(str(SOURCES / image_path))
                scale = min(WIDTH / photo.imageWidth, 245 / photo.imageHeight)
                photo.drawWidth = photo.imageWidth * scale
                photo.drawHeight = photo.imageHeight * scale
                photo.hAlign = "LEFT"
                story.extend([photo, Spacer(1, 7)])
            elif line.startswith("#"):
                prefix, label = line.split(" ", 1)
                story.append(regular(label, {"#": TITLE, "##": HEAD}.get(prefix, SUBHEAD)))
            elif line.startswith("- "):
                story.append(regular("• " + line[2:], BULLET))
            else:
                paragraph = [line]
                index += 1
                while index < len(lines) and lines[index].strip() and not lines[index].startswith(("#", "|", "-", "![", "<!--", FENCE)):
                    paragraph.append(lines[index].strip())
                    index += 1
                story.append(regular(" ".join(paragraph)))
                continue
        index += 1
    return story


def footer(canvas, document):
    page_width, _ = A4
    canvas.setStrokeColor(colors.black)
    canvas.setLineWidth(0.3)
    canvas.line(48, 39, page_width - 48, 39)
    canvas.setFont("Report", 8)
    canvas.drawString(48, 27, "Aurel Motor Group  |  Database Systems Project")
    canvas.drawRightString(page_width - 48, 27, str(document.page))


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("reports", nargs="*")
    requested = parser.parse_args().reports or FILES
    for name in requested:
        target = ROOT / FILES[name]
        target.parent.mkdir(exist_ok=True)
        text = (SOURCES / (name + ".md")).read_text(encoding="utf-8")
        title = text.splitlines()[0].removeprefix("# ")
        document = SimpleDocTemplate(str(target), pagesize=A4, topMargin=47, bottomMargin=54, leftMargin=48,
                                     rightMargin=48, title=title, author="Aurel Motor Group Project Team")
        document.build(story_from_markdown(text), onFirstPage=footer, onLaterPages=footer)
        print(target.relative_to(ROOT))


if __name__ == "__main__":
    main()
