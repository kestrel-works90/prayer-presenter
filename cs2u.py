#!/usr/bin/env python3
"""Convert legacy CS-encoded Coptic text (Latin letters drawn with a CS font) to Unicode Coptic.

Usage: python cs2u.py LIBRARY_DIR   (adds "cop_u" and, when something could not be mapped, "cop_u_why" to each pack row)

The CS fonts (CS Avva Shenouda, CS New Athanasius, ...) share one character layout. The mapping below
was built by matching every CS glyph used in the decks against the Unicode Coptic letters, with
Coptic phonetics as a guide. Nothing is dropped: characters that cannot be mapped are kept as they
are and the row is marked in "cop_u_why" so it shows up in the review list.
"""
import json, glob, os, re, sys
LOW = {'a':'ⲁ','b':'ⲃ','g':'ⲅ','d':'ⲇ','e':'ⲉ','z':'ⲍ','y':'ⲏ',';':'ⲑ','i':'ⲓ','k':'ⲕ','l':'ⲗ','m':'ⲙ','n':'ⲛ','x':'ⲝ','o':'ⲟ','p':'ⲡ','r':'ⲣ','c':'ⲥ','t':'ⲧ','u':'ⲩ','v':'ⲫ',',':'ⲭ',"'":'ⲯ','w':'ⲱ','s':'ϣ','f':'ϥ','h':'ϩ','j':'ϫ','q':'ϧ','[':'ϭ',']':'ϯ'}
UP = {'A':'Ⲁ','B':'Ⲃ','G':'Ⲅ','D':'Ⲇ','E':'Ⲉ','Z':'Ⲍ','Y':'Ⲏ',':':'Ⲑ','I':'Ⲓ','K':'Ⲕ','L':'Ⲗ','M':'Ⲙ','N':'Ⲛ','X':'Ⲝ','O':'Ⲟ','P':'Ⲡ','R':'Ⲣ','C':'Ⲥ','T':'Ⲧ','U':'Ⲩ','V':'Ⲫ','<':'Ⲭ','"':'Ⲯ','W':'Ⲱ','S':'Ϣ','F':'Ϥ','H':'Ϩ','J':'Ϫ','Q':'Ϧ','{':'Ϭ','}':'Ϯ'}
M = {**LOW, **UP}
EXTRA = {'@':':','>':',','.':'.',' ':' ','\xa0':' ','+':'+','^':'ⲋ','(':'(',')':')','-':'-','/':'/'}
def conv(s):
    out = []; unk = set(); i = 0
    while i < len(s):
        ch = s[i]
        if ch == '`' and i + 1 < len(s) and s[i+1] in M:
            out.append(M[s[i+1]] + '\u0300'); i += 2; continue
        if ch == '=': out.append('\u0305')
        elif ch in M: out.append(M[ch])
        elif ch in EXTRA: out.append(EXTRA[ch])
        elif ch.isdigit() or ch in "\n\t,;!?'\"" or ord(ch) >= 0x2C80: out.append(ch)
        else: out.append(ch); unk.add(ch)
        i += 1
    return ''.join(out), unk
def is_cs(fonts): return bool(fonts) and all(str(f).startswith('CS ') for f in fonts)
def main(d):
    n = u = 0
    for f in glob.glob(os.path.join(d, '*.json')):
        if os.path.basename(f) == 'index.json': continue
        data = json.load(open(f, encoding='utf-8')); rows = data if isinstance(data, list) else data.get('rows', [])
        ch = False
        for r in rows:
            if isinstance(r, dict) and r.get('cop') and is_cs(r.get('cop_fonts')):
                o, unk = conv(r['cop']); r['cop_u'] = o; n += 1; ch = True
                if unk: r['cop_u_why'] = 'cs2u unmapped: ' + ' '.join(sorted(unk)); u += 1
        if ch: json.dump(data, open(f, 'w', encoding='utf-8'), ensure_ascii=False)
    print('converted rows', n, 'rows with unmapped characters', u)
if __name__ == '__main__': main(sys.argv[1])
