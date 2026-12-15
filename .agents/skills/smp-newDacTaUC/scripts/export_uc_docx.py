#!/usr/bin/env python3
"""Xuất đặc tả Use Case từ file JSON UTF-8 sang tài liệu Word (.docx) khổ A4."""

import argparse
import json
import re
import sys
from pathlib import Path

try:
    from docx import Document
    from docx.enum.table import WD_TABLE_ALIGNMENT, WD_ALIGN_VERTICAL
    from docx.enum.text import WD_ALIGN_PARAGRAPH
    from docx.oxml import OxmlElement, parse_xml
    from docx.oxml.ns import nsdecls, qn
    from docx.shared import Cm, Pt, RGBColor
except ImportError as exc:
    print(f"ERROR: Thiếu thư viện python-docx ({exc}). Cài đặt bằng: pip install python-docx", file=sys.stderr)
    sys.exit(2)


REQUIRED_FIELDS = [
    "use_case_id",
    "ten_chuc_nang",
    "mo_ta",
    "tac_nhan",
    "trigger",
    "dieu_kien_truoc",
    "dieu_kien_tien_quyet",
    "luong_chinh",
]

HEADER_FILL_HEX = "45B0E1"
COL_LEFT_CM = 3.6
COL_RIGHT_CM = 12.4
FONT_NAME = "Times New Roman"
FONT_SIZE_PT = 13


def set_run_font(run, size_pt=FONT_SIZE_PT, bold=False, italic=False, color_rgb=None):
    run.font.name = FONT_NAME
    run.font.size = Pt(size_pt)
    run.bold = bold
    run.italic = italic
    if color_rgb is not None:
        run.font.color.rgb = color_rgb
    rpr = run._r.get_or_add_rPr()
    rfonts = rpr.find(qn("w:rFonts"))
    if rfonts is None:
        rfonts = OxmlElement("w:rFonts")
        rpr.insert(0, rfonts)
    for attr in ("w:ascii", "w:hAnsi", "w:cs", "w:eastAsia"):
        rfonts.set(qn(attr), FONT_NAME)


def set_cell_shading(cell, fill_hex):
    tc_pr = cell._tc.get_or_add_tcPr()
    for existing in tc_pr.findall(qn("w:shd")):
        tc_pr.remove(existing)
    shd = parse_xml(f'<w:shd {nsdecls("w")} w:val="clear" w:color="auto" w:fill="{fill_hex}"/>')
    tc_pr.append(shd)


def set_cell_margins(cell, top=80, bottom=80, left=120, right=120):
    tc_pr = cell._tc.get_or_add_tcPr()
    for existing in tc_pr.findall(qn("w:tcMar")):
        tc_pr.remove(existing)
    tc_mar = parse_xml(
        f'<w:tcMar {nsdecls("w")}>'
        f'  <w:top w:w="{top}" w:type="dxa"/>'
        f'  <w:bottom w:w="{bottom}" w:type="dxa"/>'
        f'  <w:left w:w="{left}" w:type="dxa"/>'
        f'  <w:right w:w="{right}" w:type="dxa"/>'
        f"</w:tcMar>"
    )
    tc_pr.append(tc_mar)


def set_cell_width(cell, width_cm):
    cell.width = Cm(width_cm)
    tc_pr = cell._tc.get_or_add_tcPr()
    for existing in tc_pr.findall(qn("w:tcW")):
        tc_pr.remove(existing)
    dxa = int(round(width_cm * 566.929))
    tc_w = parse_xml(f'<w:tcW {nsdecls("w")} w:w="{dxa}" w:type="dxa"/>')
    tc_pr.append(tc_w)


def configure_table_layout(table, col_widths_cm):
    table.alignment = WD_TABLE_ALIGNMENT.CENTER
    table.autofit = False
    tbl_pr = table._tbl.tblPr
    total_dxa = sum(int(round(w * 566.929)) for w in col_widths_cm)

    for tag in ("w:tblW", "w:tblLayout", "w:tblBorders"):
        for existing in tbl_pr.findall(qn(tag)):
            tbl_pr.remove(existing)

    tbl_pr.append(parse_xml(f'<w:tblW {nsdecls("w")} w:w="{total_dxa}" w:type="dxa"/>'))
    tbl_pr.append(parse_xml(f'<w:tblLayout {nsdecls("w")} w:type="fixed"/>'))
    tbl_pr.append(
        parse_xml(
            f'<w:tblBorders {nsdecls("w")}>'
            f'  <w:top w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
            f'  <w:left w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
            f'  <w:bottom w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
            f'  <w:right w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
            f'  <w:insideH w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
            f'  <w:insideV w:val="single" w:sz="4" w:space="0" w:color="000000"/>'
            f"</w:tblBorders>"
        )
    )

    tbl_grid = table._tbl.tblGrid
    if tbl_grid is not None:
        for grid_col in list(tbl_grid):
            tbl_grid.remove(grid_col)
        for width_cm in col_widths_cm:
            dxa = int(round(width_cm * 566.929))
            tbl_grid.append(parse_xml(f'<w:gridCol {nsdecls("w")} w:w="{dxa}"/>'))


def set_row_flags(row, is_header=False, cant_split=False):
    tr_pr = row._tr.get_or_add_trPr()
    if is_header and tr_pr.find(qn("w:tblHeader")) is None:
        tr_pr.append(OxmlElement("w:tblHeader"))
    if cant_split and tr_pr.find(qn("w:cantSplit")) is None:
        tr_pr.append(OxmlElement("w:cantSplit"))


def add_cell_paragraph(cell, text, bold=False, first=False, left_indent_cm=0.0, space_after_pt=3):
    p = cell.paragraphs[0] if first else cell.add_paragraph()
    p.paragraph_format.space_before = Pt(0)
    p.paragraph_format.space_after = Pt(space_after_pt)
    p.paragraph_format.line_spacing = 1.15
    if left_indent_cm > 0:
        p.paragraph_format.left_indent = Cm(left_indent_cm)
    run = p.add_run(text)
    set_run_font(run, size_pt=FONT_SIZE_PT, bold=bold)
    return p


def write_plain_cell(cell, text, bold=False):
    lines = [line.strip() for line in str(text).splitlines() if line.strip()]
    if not lines:
        lines = [""]
    for idx, line in enumerate(lines):
        add_cell_paragraph(cell, line, bold=bold, first=(idx == 0), space_after_pt=2)


def strip_leading_numbering(text):
    return re.sub(r"^\d+(?:\.\d+)*\.?\s+", "", text.strip())


def write_main_flow_cell(cell, groups):
    if not isinstance(groups, list) or not groups:
        add_cell_paragraph(cell, "Không có", first=True)
        return

    first = True
    for g_idx, group in enumerate(groups, start=1):
        if isinstance(group, str):
            add_cell_paragraph(cell, f"{g_idx}. {strip_leading_numbering(group)}", bold=True, first=first)
            first = False
            continue

        title = strip_leading_numbering(str(group.get("title", "")))
        if title:
            title_text = f"{g_idx}. {title}"
            if not title_text.endswith(":"):
                title_text += ":"
            add_cell_paragraph(cell, title_text, bold=True, first=first, space_after_pt=2)
            first = False

        steps = group.get("steps", [])
        for s_idx, step in enumerate(steps, start=1):
            step_clean = strip_leading_numbering(str(step))
            add_cell_paragraph(
                cell,
                f"{g_idx}.{s_idx} {step_clean}",
                bold=False,
                first=first,
                left_indent_cm=0.35,
                space_after_pt=2,
            )
            first = False


def write_branch_flow_cell(cell, items):
    if not items:
        add_cell_paragraph(cell, "Không có", first=True, space_after_pt=0)
        return
    if isinstance(items, str):
        items = [line.strip() for line in items.splitlines() if line.strip()]

    for idx, raw in enumerate(items):
        text = str(raw).strip()
        if not text.startswith("+") and text.lower() != "không có":
            text = f"+ {text}"
        add_cell_paragraph(cell, text, bold=False, first=(idx == 0), space_after_pt=3)


def validate_payload(data):
    missing = [k for k in REQUIRED_FIELDS if k not in data or data[k] in (None, "", [])]
    if missing:
        raise ValueError(f"Thiếu trường bắt buộc trong JSON đầu vào: {', '.join(missing)}")


def build_docx(data, output_path):
    validate_payload(data)

    doc = Document()
    section = doc.sections[0]
    section.page_width = Cm(21.0)
    section.page_height = Cm(29.7)
    section.left_margin = Cm(3.0)
    section.right_margin = Cm(2.0)
    section.top_margin = Cm(2.0)
    section.bottom_margin = Cm(2.0)

    normal_style = doc.styles["Normal"]
    normal_style.font.name = FONT_NAME
    normal_style.font.size = Pt(FONT_SIZE_PT)
    rpr = normal_style._element.get_or_add_rPr()
    rfonts = rpr.find(qn("w:rFonts"))
    if rfonts is None:
        rfonts = OxmlElement("w:rFonts")
        rpr.insert(0, rfonts)
    for attr in ("w:ascii", "w:hAnsi", "w:cs", "w:eastAsia"):
        rfonts.set(qn(attr), FONT_NAME)

    ten_chuc_nang = str(data["ten_chuc_nang"]).strip()
    heading_p = doc.add_paragraph()
    heading_p.paragraph_format.space_before = Pt(0)
    heading_p.paragraph_format.space_after = Pt(4)
    set_run_font(
        heading_p.add_run(f"Chức năng {ten_chuc_nang}"),
        size_pt=13,
        bold=True,
        color_rgb=RGBColor(0x00, 0x00, 0x00),
    )

    caption_text = str(data.get("table_caption") or f"Bảng: Đặc tả chức năng {ten_chuc_nang}").strip()
    caption_p = doc.add_paragraph()
    caption_p.alignment = WD_ALIGN_PARAGRAPH.CENTER
    caption_p.paragraph_format.space_before = Pt(2)
    caption_p.paragraph_format.space_after = Pt(6)
    set_run_font(caption_p.add_run(caption_text), size_pt=12, bold=True, italic=True)

    rows_spec = [
        ("Use Case ID", "plain", data["use_case_id"], True),
        ("Tên chức năng", "plain", ten_chuc_nang, False),
        ("Mô tả", "plain", data["mo_ta"], False),
        ("Tác nhân", "plain", data["tac_nhan"], False),
        ("Trigger", "plain", data["trigger"], False),
        ("Điều kiện trước", "plain", data["dieu_kien_truoc"], False),
        ("Điều kiện tiên quyết", "plain", data["dieu_kien_tien_quyet"], False),
        ("Luồng chính", "main", data["luong_chinh"], False),
        ("Luồng thay thế", "branch", data.get("luong_thay_the", []), False),
        ("Luồng ngoại lệ", "branch", data.get("luong_ngoai_le", []), False),
    ]

    table = doc.add_table(rows=len(rows_spec), cols=2)
    configure_table_layout(table, [COL_LEFT_CM, COL_RIGHT_CM])

    for r_idx, (label, kind, value, is_header) in enumerate(rows_spec):
        row = table.rows[r_idx]
        set_row_flags(row, is_header=is_header, cant_split=(kind != "main"))

        left_cell, right_cell = row.cells[0], row.cells[1]
        set_cell_width(left_cell, COL_LEFT_CM)
        set_cell_width(right_cell, COL_RIGHT_CM)
        set_cell_margins(left_cell)
        set_cell_margins(right_cell)
        left_cell.vertical_alignment = WD_ALIGN_VERTICAL.TOP
        right_cell.vertical_alignment = WD_ALIGN_VERTICAL.TOP

        if is_header:
            set_cell_shading(left_cell, HEADER_FILL_HEX)
            set_cell_shading(right_cell, HEADER_FILL_HEX)

        write_plain_cell(left_cell, label, bold=True)
        if kind == "plain":
            write_plain_cell(right_cell, value, bold=is_header)
        elif kind == "main":
            write_main_flow_cell(right_cell, value)
        elif kind == "branch":
            write_branch_flow_cell(right_cell, value)

    out = Path(output_path)
    out.parent.mkdir(parents=True, exist_ok=True)
    doc.save(str(out))
    return out


def main():
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    if hasattr(sys.stderr, "reconfigure"):
        sys.stderr.reconfigure(encoding="utf-8", errors="replace")

    parser = argparse.ArgumentParser(description="Xuất bảng đặc tả Use Case sang DOCX khổ A4.")
    parser.add_argument("--input", required=True, help="Đường dẫn file JSON đặc tả Use Case (UTF-8).")
    parser.add_argument("--output", required=True, help="Đường dẫn file .docx đầu ra.")
    args = parser.parse_args()

    in_path = Path(args.input)
    if not in_path.is_file():
        print(f"ERROR: Không tìm thấy file đầu vào: {in_path}", file=sys.stderr)
        sys.exit(1)

    with in_path.open("r", encoding="utf-8-sig") as f:
        data = json.load(f)

    out_path = build_docx(data, args.output)
    print(f"OK: Đã xuất đặc tả Use Case tại {out_path}")


if __name__ == "__main__":
    main()
