#!/bin/bash
# usage: arxiv-search.sh "query" [max]
q="$1"; n="${2:-8}"
enc=$(python3 -c "import urllib.parse,sys;print(urllib.parse.quote(sys.argv[1]))" "$q")
curl -fsSL "http://export.arxiv.org/api/query?search_query=$enc&start=0&max_results=$n&sortBy=submittedDate&sortOrder=descending" | python3 -c "
import re,sys,html
t=sys.stdin.read()
entries=re.findall(r'<entry>(.*?)</entry>', t, re.S)
if not entries: print('  (none)')
for e in entries:
    tid=re.search(r'<id>http://arxiv.org/abs/([^<]+)</id>', e)
    ti=re.search(r'<title>([^<]+)</title>', e)
    pub=re.search(r'<published>([^<]+)</published>', e)
    au=re.findall(r'<name>([^<]+)</name>', e)
    if tid and ti:
        print(' ', (pub.group(1)[:10] if pub else '?'), '|', ' '.join(ti.group(1).split())[:95])
        print('      id:', tid.group(1), '| authors:', ', '.join(au[:3]) + (' et al.' if len(au)>3 else ''))
"
