#!/usr/bin/env python3
"""Generic pptx -> prayer rows importer (v1).
Reads only text, fonts, colors and positions from the pptx XML (via python-pptx). Never runs macros or opens links.
Output: JSON list of rows {role,color,label,cop,mo,ar,en,src,conf}. Labels come ONLY from deck text.
Rules (kept generic, nothing deck-specific is hard-coded except the color->role map, which is editable):
  table slide: first cell of a row = Arabic translation (ar), second = Arabic letters transliteration (mo) when the
               table is rtl; a one-cell/merged row with legacy-font or Latin text = Coptic line (cop).
  free slide : text boxes classified by font/script; two Arabic boxes: the one with more tashkeel (diacritics) is ar,
               else the upper one is ar. Low confidence is flagged in 'conf'.
"""
import sys, re, json, os
from pptx import Presentation

ROLE_BY_COLOR = {"FFFFFF": "priest", "CCECFF": "deacon", "FFFF99": "people"}   # editable; unknown colors -> plain
# Coptic Standard (CS) fonts share one character code; older fonts with the same look use different layouts.
CS_FONTS = ("cs new athanasius", "cs avva shenouda", "cs copt", "cs coptic manuscript", "cs copto manuscript", "cs koptos manuscript", "cs pishoi")
COPTIC_FONT_HINTS = ("cs ", "athanasius", "avva", "abraam", "coptic", "kyrillos", "antinoou")
AR = re.compile(r"[\u0600-\u06FF\u0750-\u077F]")
TASHKEEL = re.compile(r"[\u064B-\u0652\u0670]")
LAT = re.compile(r"[A-Za-z]")
SPEAKER_LABEL = re.compile(r"^\s*(.{2,24}?)\s*[:\uFF1A]\s*$")


def run_info(paras):
    fonts, colors = [], []
    for p in paras:
        for r in p.runs:
            if r.font.name: fonts.append(r.font.name)
            try:
                colors.append(str(r.font.color.rgb).upper())
            except Exception:
                pass
    return fonts, colors


def is_coptic(text, fonts):
    if any(h in (f or "").lower() for f in fonts for h in COPTIC_FONT_HINTS) and not AR.search(text): return True
    # legacy Coptic text is Latin letters with backtick/semicolon style marks and no Arabic
    return bool(LAT.search(text)) and not AR.search(text) and ("`" in text or "]" in text or "[" in text)


def kind(text, fonts):
    t = text.strip()
    if not t: return None
    if AR.search(t): return "arabic"
    if is_coptic(t, fonts): return "cop"
    if LAT.search(t): return "en"
    return None


def clean(t):
    t = t.replace("\x0b", "\n").replace("\r", "\n")
    return re.sub(r"[ \t]+\n", "\n", t).strip()


def role_of(colors):
    for c in colors:
        if c in ROLE_BY_COLOR: return ROLE_BY_COLOR[c], c
    return "plain", (colors[0] if colors else "")


def tash_ratio(t):
    n = len(AR.findall(t)) or 1
    return len(TASHKEEL.findall(t)) / n


def table_rows(shape, label):
    out = []
    tbl = shape.table
    rtl = 'rtl="1"' in shape._element.xml[:4000]
    for r in tbl.rows:
        cells = []
        for c in r.cells:
            if c.is_spanned: continue
            fonts, colors = run_info(c.text_frame.paragraphs)
            cells.append((clean(c.text_frame.text), fonts, colors))
        cells = [c for c in cells if c[0]]
        if not cells: continue
        cell_label = ""
        if len(cells) >= 3:   # deck convention: a short "speaker:" cell beside the text cells is the speaker label (verbatim deck text)
            for ci, c in enumerate(cells):
                if SPEAKER_LABEL.match(c[0]) and kind(c[0], c[1]) == "arabic":
                    cell_label = c[0].strip(); cells.pop(ci); break
        row = {"role": "plain", "color": "", "label": cell_label or label, "cop": "", "mo": "", "ar": "", "en": "", "conf": "ok"}
        arabic = []
        for text, fonts, colors in cells:
            role, color = role_of(colors)
            if row["role"] == "plain" and role != "plain": row["role"], row["color"] = role, color
            elif not row["color"] and color: row["color"] = color
            k = kind(text, fonts)
            if k == "cop": row["cop"] = (row["cop"] + "\n" + text).strip()
            elif k == "en": row["en"] = (row["en"] + "\n" + text).strip()
            elif k == "arabic": arabic.append(text)
        if len(arabic) >= 2:
            # deck convention (user): translation is displayed on the RIGHT, Arabic-letter Coptic on the LEFT.
            # displayed order: an rtl table shows its first cell on the right, an ltr table on the left.
            right, left = (arabic[0], arabic[1]) if rtl else (arabic[1], arabic[0])
            row["ar"], row["mo"] = right, left
            # flag only when the text itself contradicts the position (the left cell has clearly more diacritics)
            row["conf"] = "check" if tash_ratio(left) > tash_ratio(right) + 0.15 else "ok"
            if row["conf"] == "check": row["why"] = "table_tashkeel"
        elif len(arabic) == 1:
            row["ar"] = arabic[0]
            if tash_ratio(arabic[0]) >= 0.1: row["conf"] = "check"; row["why"] = "table_single"
        out.append(row)
    merged = []
    pend = None
    for row in out:
        if pend is not None:
            if row["cop"] == "" and (row["ar"] or row["mo"]):
                row["cop"] = pend["cop"]
                if row["role"] == "plain" and pend["role"] != "plain": row["role"], row["color"] = pend["role"], pend["color"]
            else:
                merged.append(pend)
            pend = None
        if row["cop"] and not row["ar"] and not row["mo"]:
            pend = row; continue
        merged.append(row)
    if pend is not None: merged.append(pend)
    return merged


def free_rows(shapes, W, H):
    items, labels = [], []
    for sh in shapes:
        if not sh.has_text_frame: continue
        text = clean(sh.text_frame.text)
        if not text: continue
        fonts, colors = run_info(sh.text_frame.paragraphs)
        top, left, wid = sh.top / H, sh.left / W, sh.width / W
        is_auto = sh.shape_type is not None and "AUTO_SHAPE" in str(sh.shape_type) and sh.name.startswith("Flowchart")
        k = kind(text, fonts)
        if k is None: continue
        short = len(text) < 60 and "\n" not in text
        if short and k == "arabic" and text.lstrip().startswith("\u064A\u0642\u0648\u0644"):
            labels.append((top, left, text, k)); continue
        if (is_auto or sh.name.lower().startswith("title")) and short and top < 0.12 or (is_auto and short):
            labels.append((top, left, text, k)); continue
        role, color = role_of(colors)
        items.append({"k": k, "top": top, "left": left, "text": text, "fonts": fonts, "color": color, "role": role, "colors": colors})
    # speaker/title labels from the deck: the short text itself
    label = ""; title = ""; spk = []
    ar_labels = sorted([t for t in labels if t[3] == "arabic"], key=lambda t: (t[0], -t[1]))
    for t in ar_labels:
        if t[2].lstrip().startswith("\u064A\u0642\u0648\u0644") or SPEAKER_LABEL.match(t[2]):
            spk.append((t[0], t[2].strip()))
            if not label: label = t[2].strip()   # speaker text taken verbatim from the deck
        elif not title: title = t[2].strip()
    ars = sorted([i for i in items if i["k"] == "arabic"], key=lambda i: i["top"])
    cops = sorted([i for i in items if i["k"] == "cop"], key=lambda i: i["top"])
    ens = sorted([i for i in items if i["k"] == "en"], key=lambda i: i["top"])
    rows = []
    # pair arabic boxes (translation, letters); split into blocks of two
    blocks = [ars[i:i + 2] for i in range(0, len(ars), 2)] or [[]]
    for bi, blk in enumerate(blocks):
        row = {"role": "plain", "color": "", "label": label, "cop": "", "mo": "", "ar": "", "en": "", "conf": "ok"}
        near = False
        if len(spk) > 1 and blk:
            bt = min(b["top"] for b in blk)
            row["label"] = min(spk, key=lambda t: abs(t[0] - bt))[1]; near = True   # nearest label by vertical position
        if len(blk) == 2:
            a, b = blk
            ca, cb = a["color"].upper(), b["color"].upper()
            BLUE = ("0000FF", "0000CC"); RED = "C00000"
            if ca in BLUE and cb == RED: a, b = b, a; coded = True
            elif ca == RED and cb in BLUE: coded = True
            else:
                coded = False
                if tash_ratio(b["text"]) > tash_ratio(a["text"]) + 0.15: a, b = b, a
            row["ar"], row["mo"] = a["text"], b["text"]
            if coded: row["_coded"] = True; row["color"] = a["color"]
        elif len(blk) == 1:
            row["ar"] = blk[0]["text"]
            if tash_ratio(blk[0]["text"]) >= 0.1: row["conf"] = "check"; row["why"] = "free_single"
        for b in blk:
            if row["role"] == "plain" and b["role"] != "plain": row["role"], row["color"] = b["role"], b["color"]
        if row["role"] == "plain" and not row["color"] and blk: row["color"] = blk[0]["color"]
        if bi < len(cops):
            row["cop"] = cops[bi]["text"]
            row["cop_fonts"] = cops[bi]["fonts"][:4]   # kept so a wrong legacy encoding can be spotted later
            if cops[bi]["fonts"] and not any(f.strip().lower() in CS_FONTS for f in cops[bi]["fonts"]):
                row["conf"] = "check"; row["why"] = "cop_font:" + ",".join(cops[bi]["fonts"][:2])
        if bi < len(ens): row["en"] = ens[bi]["text"]
        if len(blocks) > 1 and not row.get("_coded"): row["conf"] = "check"; row["why"] = "free_multi"
        row.pop("_coded", None)
        if near and row["conf"] == "ok": row["conf"] = "check"; row["why"] = "label_nearest"
        rows.append(row)
    if title: rows.insert(0, {"role": "title", "color": "", "label": "", "cop": "", "mo": "", "ar": title, "en": "", "conf": "ok"})
    return rows


def plain_rows(shapes):
    """layout (c): plain text slides (Bible, Agbeya). One row per text box, single language, no column claim."""
    out = []
    for sh in sorted([x for x in shapes if x.has_text_frame], key=lambda x: (x.top or 0)):
        text = clean(sh.text_frame.text)
        if not text: continue
        fonts, colors = run_info(sh.text_frame.paragraphs)
        k = kind(text, fonts)
        role, color = role_of(colors)
        row = {"role": "plain", "color": color, "label": "", "cop": "", "mo": "", "ar": "", "en": "", "conf": "ok"}
        if k == "arabic": row["ar"] = text
        elif k == "cop": row["cop"] = text
        elif k == "en": row["en"] = text
        else: continue
        out.append(row)
    return out


def unplaced_rows(slide, rows):
    """Source text that no row carries goes to an explicit review bucket (role 'review'), never dropped silently."""
    got = set()
    for r in rows:
        for k in ("ar", "mo", "cop", "en", "label"): got |= set(r.get(k, "").split())
    out = []
    def check(text, where):
        text = clean(text)
        if not text: return
        miss = [w for w in text.split() if w not in got]
        if not miss: return
        fonts = []
        k = kind(text, [])
        row = {"role": "review", "color": "", "label": "", "cop": "", "mo": "", "ar": "", "en": "", "conf": "check", "why": "unplaced:" + where}
        row["cop" if k == "cop" else "en" if k == "en" else "ar"] = text
        out.append(row)
    for sh in slide.shapes:
        if sh.has_text_frame: check(sh.text_frame.text, sh.name[:30])
        elif sh.has_table:
            for tr in sh.table.rows:
                for c in tr.cells:
                    if not c.is_spanned: check(c.text_frame.text, "table cell")
    return out


def slide_jumps(slide, order):
    """Clickable slide-jump buttons in the deck (PowerPoint hlinksldjump): list of (shape_text, [target slide numbers]).
    Reads only the shape XML and the slide's own rels; never follows external links."""
    out = []
    for sh in slide.shapes:
        try: xml = sh._element.xml
        except Exception: continue
        if "hlinksldjump" not in xml.lower(): continue
        ids = re.findall(r'r:id="([^"]+)"[^>]*action="ppaction://hlinksldjump"', xml) + re.findall(r'action="ppaction://hlinksldjump"[^>]*r:id="([^"]+)"', xml)
        tg = []
        for rid in ids:
            rel = slide.part.rels.get(rid)
            if rel is None or rel.is_external: continue
            tgt = order.get(str(rel.target_part.partname))
            if tgt is not None and tgt not in tg: tg.append(tgt)
        if tg:
            text = clean(sh.text_frame.text) if sh.has_text_frame else ""
            out.append((text, tg))
    return out


def attach_jumps(rows, jumps):
    """Give each jump button to the row that carries its text; unmatched buttons become review rows with the jump kept.
    Textless nav buttons (bare arrows/home icons on every slide) are skipped: they carry no name to show or match."""
    for text, tg in jumps:
        if not text.strip(): continue
        hit = None
        if text:
            words = set(text.split())
            for r in rows:
                fields = str(r.get("ar", "")) + "\n" + str(r.get("mo", "")) + "\n" + str(r.get("cop", "")) + "\n" + str(r.get("label", ""))
                if text in fields or (words and words <= set(fields.split())):
                    hit = r; break
        if hit is None:
            hit = {"role": "review", "color": "", "label": "", "cop": "", "mo": "", "ar": text, "en": "", "conf": "check", "why": "jump_button"}
            rows.append(hit)
        hit["jumps"] = sorted(set(hit.get("jumps", []) + tg))


def import_pptx(path, only_slides=None):
    prs = Presentation(path); W, H = prs.slide_width, prs.slide_height
    order = {}
    for i, s in enumerate(prs.slides, 1): order[str(s.part.partname)] = i
    res = []
    for i, s in enumerate(prs.slides, 1):
        if only_slides and i not in only_slides: continue
        tables = [sh for sh in s.shapes if sh.has_table]
        title = ""
        for sh in s.shapes:
            if sh.has_text_frame and not sh.has_table and (sh.name.lower().startswith("title")) and sh.text_frame.text.strip():
                title = clean(sh.text_frame.text)
        rows = []
        if tables:
            lab = ""
            m = SPEAKER_LABEL.match(title)
            if m: lab = m.group(1) + ":"
            for t in sorted(tables, key=lambda sh: sh.top):
                rows += table_rows(t, lab)
            if title and not lab:
                rows.insert(0, {"role": "title", "color": "", "label": "", "cop": "", "mo": "", "ar": title, "en": "", "conf": "ok"})
        else:
            rows = free_rows(list(s.shapes), W, H)
            if not rows or all(not (r["ar"] or r["mo"] or r["cop"]) for r in rows):
                rows = plain_rows(list(s.shapes))
        rows += unplaced_rows(s, rows)
        jmps = slide_jumps(s, order)
        if jmps: attach_jumps(rows, jmps)
        for k, r in enumerate(rows):
            r["src"] = {"file": os.path.basename(path), "slide": i}
            r["key"] = "%s|%d|%d" % (os.path.basename(path), i, k)
        res += rows
    return res


if __name__ == "__main__":
    out = import_pptx(sys.argv[1], set(map(int, sys.argv[3].split(","))) if len(sys.argv) > 3 else None)
    json.dump(out, open(sys.argv[2], "w"), ensure_ascii=False, indent=1)
    print(len(out), "rows")
