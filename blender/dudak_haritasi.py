"""Portredeki dudağın sınırını ve kabarıklığını çıkarır: R dudak, G kabarıklık (ağız çizgisinde ve kenarda 0)."""
# Kullanım (depo kökünden): python blender/dudak_haritasi.py
from PIL import Image, ImageFilter
import numpy as np
im=Image.open('game/assets/textures/yuz_acik.png').convert('RGB'); N=im.width; F=3.5
L,T,W,H=-0.36,-0.14,0.72,0.36
k=N/F; box=((L/F+.5)*N,(.5-T/F)*N,((L+W)/F+.5)*N,(.5-(T-H)/F)*N)
OW,OH=512,256
c=np.asarray(im.transform((OW,OH),Image.EXTENT,box,Image.BICUBIC)).astype(float)
red=(c[...,0]-c[...,1])/(c[...,0]+1); lum=c.mean(2)
y,x=np.mgrid[0:OH,0:OW]; X=L+(x+.5)/OW*W; Y=T-(y+.5)/OH*H
# Her sütunda kırmızılığın en dik yükseldiği ve düştüğü yer dudağın kenarıdır
r=np.asarray(Image.fromarray((red*255).clip(0,255).astype('uint8')).filter(ImageFilter.GaussianBlur(1.6))).astype(float)/255
m=(r>0.36)&((((X)/0.30)**2+((Y+0.305)/0.125)**2)<1)
cols=[b for b in range(OW) if m[:,b].sum()>6]
cols=np.array([b for b in cols if abs(b-OW/2)<=max(abs(cols[0]-OW/2),0)])
top=np.zeros(OW);bot=np.zeros(OW);mid=np.zeros(OW)
for b in cols:
    q=np.where(m[:,b])[0]; top[b],bot[b]=q[0],q[-1]
def sm(v,n):
    u=v.copy(); z=np.convolve(np.pad(v[cols],n//2,'edge'),np.ones(n)/n,'valid'); u[cols]=z; return u
top,bot=sm(top,7),sm(bot,7)
for b in cols:
    lo,hi=int(top[b]+(bot[b]-top[b])*.22),int(top[b]+(bot[b]-top[b])*.72)
    s=lum[lo:hi+1,b]; mid[b]=lo+(int(np.argmin(s)) if len(s) else 0)
mid=sm(mid,31)
mask=np.zeros((OH,OW)); g=np.zeros((OH,OW))
for b in cols:
    for a in range(OH):
        if top[b]<=a<=bot[b]:
            mask[a,b]=1
            u=(a-top[b])/max(mid[b]-top[b],1) if a<mid[b] else (bot[b]-a)/max(bot[b]-mid[b],1)
            g[a,b]=np.sin(np.pi*np.clip(u,0,1))**.7
o=Image.fromarray(np.stack([mask*255,g*255,0*g],2).astype('uint8')).filter(ImageFilter.GaussianBlur(2.0)); o.save('game/assets/textures/dudak.png')
print('x',X[0,cols[0]],X[0,cols[-1]],'y',Y[int(top[256]),0],Y[int(mid[256]),0],Y[int(bot[256]),0],'alan',mask.mean())
