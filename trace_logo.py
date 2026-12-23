"""Logotipni PNG'dan vektorga o'tkazadi: python3 trace_logo.py logo.png -> logo.json"""
import sys,json,numpy as np,potrace
from PIL import Image
K=8;im=Image.open(sys.argv[1]).convert('RGB').crop((62,174,388,270));W,H=im.size
a=np.asarray(im.resize((W*K,H*K),Image.LANCZOS)).astype(float)
nav=np.array([31,31,156.]);org=np.array([236,144,29.]);wh=np.array([255,255,255.])
d=np.stack([((a-c)**2).sum(2) for c in(wh,nav,org)]);lab=d.argmin(0)
cols=np.where((lab>0).any(0))[0];rows=np.where((lab>0).any(1))[0]
gaps=np.where(np.diff(cols)>6*K)[0];split=cols[gaps[0]]+3*K
def path(m,ox,oy):
    f=lambda p:f'{(p.x-ox)/K:.2f} {(p.y-oy)/K:.2f}';o=[]
    for c in potrace.Bitmap(~m).trace(turdsize=60,alphamax=1.0,opttolerance=.4):
        o.append('M'+f(c.start_point))
        for s in c.segments:o.append('L'+f(s.c)+'L'+f(s.end_point) if s.is_corner else 'C'+f(s.c1)+' '+f(s.c2)+' '+f(s.end_point))
        o.append('Z')
    return ''.join(o)
r={}
y0,y1=rows[0],rows[-1]+1
for n,x0,x1 in(('icon',cols[0],split),('text',split,cols[-1]+1)):
    part=lab.copy();part[:,:x0]=0;part[:,x1:]=0
    c=np.where((part>0).any(0))[0];x0,x1=c[0],c[-1]+1
    r[n]={'w':round((x1-x0)/K,2),'h':round((y1-y0)/K,2),'x':round((x0-cols[0])/K,2),'navy':path(part==1,x0,y0),'orange':path(part==2,x0,y0)}
json.dump(r,open('logo.json','w'))
