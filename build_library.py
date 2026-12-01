#!/usr/bin/env python3
"""Convert a folder tree of .pptx decks to JSON packs + index.json (resumable). Folders keep their names; a leading number is the folder id.
usage: python build_library.py DECK_ROOT OUT_DIR [seconds_budget]"""
import os, sys, json, time, re, hashlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importer
root, out = sys.argv[1], sys.argv[2]; budget = float(sys.argv[3]) if len(sys.argv) > 3 else 1e9
os.makedirs(out, exist_ok=True); t0 = time.time()
idx_path = os.path.join(out, "index.json")
idx = json.load(open(idx_path)) if os.path.exists(idx_path) else {"folders": {}, "errors": []}
done = {f["file"] for fo in idx["folders"].values() for f in fo["files"]}
errs = {e["file"] for e in idx["errors"]}
todo = []
for dp, dn, fn in os.walk(root):
    dn.sort()
    for f in sorted(fn):
        if f.lower().endswith(".pptx") and not f.startswith("~$"):
            rel = os.path.relpath(os.path.join(dp, f), root)
            if rel not in done and rel not in errs: todo.append(rel)
n = 0
for rel in todo:
    if time.time() - t0 > budget: break
    top = rel.split(os.sep)[0]
    pid = hashlib.md5(rel.encode()).hexdigest()[:12]
    try:
        rows = importer.import_pptx(os.path.join(root, rel))
    except Exception as e:
        idx["errors"].append({"file": rel, "error": type(e).__name__}); continue
    fo = idx["folders"].setdefault(top, {"id": (re.match(r"\s*(\d+)", top) or [None, ""])[1] if re.match(r"\s*(\d+)", top) else "", "name": top, "files": []})
    json.dump(rows, open(os.path.join(out, pid + ".json"), "w"), ensure_ascii=False, separators=(",", ":"))
    fo["files"].append({"file": rel, "pack": pid + ".json", "rows": len(rows), "review": sum(1 for r in rows if r["role"] == "review"), "check": sum(1 for r in rows if r["conf"] == "check" and r["role"] != "review")})
    n += 1
json.dump(idx, open(idx_path, "w"), ensure_ascii=False)
print("converted", n, "remaining", len(todo) - n, "errors", len(idx["errors"]))
