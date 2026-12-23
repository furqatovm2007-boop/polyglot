import json,sys,re
# python3 build.py [URL KEY]  (bo'sh bo'lsa, server/server.js bilan bir manzilda)
api=json.dumps({'url':sys.argv[1] if len(sys.argv)>1 else '','key':sys.argv[2] if len(sys.argv)>2 else ''})
out=sys.argv[3] if len(sys.argv)>3 else 'polyglot.html'
r=json.load(open('logo.json'));i,x=r['icon'],r['text']
p=lambda v:f'<path style="fill:var(--logo)" fill="#1f1f9c" fill-rule="evenodd" d="{v["navy"]}"/><path fill="#ec901d" fill-rule="evenodd" d="{v["orange"]}"/>'
svg=lambda v,c:f'<svg class="{c}" viewBox="0 0 {v["w"]} {v["h"]}" aria-hidden="true">{p(v)}</svg>'
back='<svg class="sp-face sp-back" viewBox="0 0 64.38 76.75" aria-hidden="true"><path fill="#1f1f9c" d="M0 4Q0 0 4 0H60Q64.4 0 64.4 4V44Q63 58 44 70L32 76.7Q3 62 0 46Z"/><path fill="none" stroke="#ec901d" stroke-width="3.5" stroke-linejoin="round" d="M8 9H56.4V43Q55 53 41 62L32 67.5Q10 56 8 45Z"/></svg>'
full=f'<svg class="logo" viewBox="0 0 {x["x"]+x["w"]:.2f} {i["h"]}" role="img" aria-label="Polyglot language school">{p(i)}<g transform="translate({x["x"]} 0)">{p(x)}</g></svg>'
t=open('template.html').read()
D={}
for l in open('lang.txt').read().strip().split('\n'):
    a,e,r=l.split('|');assert a not in D,a;D[a]=[e,r]
assert t.count('@@LANG@@')==1;t=t.replace('@@LANG@@',open('lang.js').read().replace('@@DICT@@',json.dumps(D,ensure_ascii=False)))
for k,v in(('@@LOGO_BACK@@',back),('@@API@@',api),('@@LOGO_FULL@@',full),('@@LOGO_ICON@@',svg(i,'sp-face').replace('<path','<path style="fill:var(--card)" d="M0 4Q0 0 4 0H60Q64.4 0 64.4 4V44Q63 58 44 70L32 76.7Q3 62 0 46Z"/><path',1)),('@@LOGO_TEXT@@',svg(x,'sp-text'))):
    assert t.count(k)==1,k;t=t.replace(k,v)
open(out,'w').write(t)
