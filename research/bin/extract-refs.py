import re,html,sys,glob
def refs(path):
    t=open(path,encoding='utf-8',errors='replace').read()
    i=t.find('ltx_biblist')
    if i<0: return []
    seg=t[i:]
    end=seg.find('</ul>')
    if end>0: seg=seg[:end]
    items=re.split(r'<li[^>]*ltx_bibitem[^>]*>', seg)[1:]
    out=[]
    for it in items:
        txt=re.sub(r'<[^>]+>',' ',it)
        txt=html.unescape(txt)
        txt=re.sub(r'\s+',' ',txt).strip()
        txt=re.sub(r'^\[\d+\]\s*','',txt)
        if txt: out.append(txt)
    return out
for path in sorted(glob.glob(",downloads/,h-*.html")):
    id=path.split(",h-")[1].split("v")[0]
    r=refs(path)
    print(f"@@@ {id}: {len(r)} refs")
    for x in r:
        print(x)
    print()
