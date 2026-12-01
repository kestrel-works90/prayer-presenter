import os,json,hashlib,re,sys
root,out=sys.argv[1],sys.argv[2]
idx={"folders":{},"errors":[]}
idx.update(json.load(open(os.path.join(out,"index.json"))))
idx["folders"]={}
copflag=0; rows=0; rev=0; chk=0
for dp,dn,fn in os.walk(root):
    dn.sort()
    for f in sorted(fn):
        if not f.lower().endswith(".pptx") or f.startswith("~$"): continue
        rel=os.path.relpath(os.path.join(dp,f),root); pid=hashlib.md5(rel.encode()).hexdigest()[:12]
        p=os.path.join(out,pid+".json")
        if not os.path.exists(p): continue
        d=json.load(open(p))
        stem=os.path.splitext(os.path.join(dp,f))[0]
        src="ppt" if any(os.path.exists(stem+e) for e in (".ppt",".PPT",".Ppt")) else ("ppsx" if "(ppsx)" in f else "pptx")
        if src=="ppt" and not all(r.get("src")=="ppt" for r in d):
            for r in d:   # converted from legacy .ppt: every row is marked unverified in the pack itself
                r["src"]="ppt"
                if r.get("conf")!="check": r["conf"]="check"; r["why"]=(r.get("why") or "")+"ppt_converted" if not r.get("why") else r["why"]
            json.dump(d,open(p,"w"),ensure_ascii=False,separators=(",",":"))
        parts=rel.split(os.sep); top=parts[0]
        if len(parts)>1 and not re.match(r"\s*\d+",top): top=parts[1]
        m=re.match(r"\s*(\d+)",top)
        fo=idx["folders"].setdefault(top,{"id":m.group(1) if m else "","name":top,"files":[]})
        rv=sum(1 for r in d if r.get("role")=="review"); ck=sum(1 for r in d if r.get("conf")=="check" and r.get("role")!="review")
        cf=sum(1 for r in d if str(r.get("why","")).startswith("cop_font:"))
        copflag+=cf; rows+=len(d); rev+=rv; chk+=ck
        fo["files"].append({"file":rel,"pack":pid+".json","rows":len(d),"review":rv,"check":ck,"copflag":cf,"src":src})
json.dump(idx,open(os.path.join(out,"index.json"),"w"),ensure_ascii=False)
print("folders",len(idx["folders"]),"files",sum(len(f["files"]) for f in idx["folders"].values()),"rows",rows,"review",rev,"check",chk,"cop_font_flagged",copflag)
