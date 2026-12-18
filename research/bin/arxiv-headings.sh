#!/bin/bash
# usage: arxiv-headings.sh <id>  -> prints section headings from arXiv HTML
id="$1"
curl -fsSL -A "Mozilla/5.0" "https://arxiv.org/html/${id}" -o ",downloads/,h-${id}.html" 2>/dev/null || { echo "NO HTML for $id"; exit 0; }
python3 - "$id" <<'PY'
import re,sys,html
id=sys.argv[1]
t=open(f",downloads/,h-{id}.html").read()
# section headings
heads=re.findall(r'<h([2-4])[^>]*>(.*?)</h\1>', t, re.S)
print(f"### {id}: {len(heads)} headings")
for lvl,h in heads[:45]:
    txt=html.unescape(re.sub(r'<[^>]+>','',h))
    txt=re.sub(r'\s+',' ',txt).strip()
    # strip leading section numbers
    txt=re.sub(r'^[0-9A-Z]+[.:]\s*','',txt)
    if txt and len(txt)<110:
        print('  '*(int(lvl)-2)+ '- '+txt)
PY
