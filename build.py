import json,sys,re
# python3 build.py [URL KEY]  (bo'sh bo'lsa, server/server.js bilan bir manzilda)
api=json.dumps({'url':sys.argv[1] if len(sys.argv)>1 else '','key':sys.argv[2] if len(sys.argv)>2 else ''})
out=sys.argv[3] if len(sys.argv)>3 else 'polyglot.html'
back='<img class="sp-face sp-back" src="public/logo.png" alt="" onerror="this.remove()">'
t=open('template.html').read()
D={}
for l in open('lang.txt').read().strip().split('\n'):
    a,e,r=l.split('|');assert a not in D,a;D[a]=[e,r]
x=open('server/supabase/functions/polyglot-telegram/xlsx.js').read();assert t.count('@@XLSX@@')==1 and '</script' not in x;t=t.replace('@@XLSX@@',x)
assert t.count('@@LANG@@')==1;t=t.replace('@@LANG@@',open('lang.js').read().replace('@@DICT@@',json.dumps(D,ensure_ascii=False)))
for k,v in(('@@LOGO_BACK@@',back),('@@API@@',api)):
    assert t.count(k)==1,k;t=t.replace(k,v)
open(out,'w').write(t)
