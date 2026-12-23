"""Karte des Bodens der Waldlichtung: rot Weg, grün Wiese, blau Matsch. 1 Pixel sind 12,5 cm."""
import sys,numpy as np
from PIL import Image,ImageDraw,ImageFilter
OUT=sys.argv[1]+'/'; X0,Z0,W,Hh=-56,-38,136,76; K=8
rng=np.random.default_rng(3)
def layer(draw,blur):
    im=Image.new('L',(W*K,Hh*K),0); draw(ImageDraw.Draw(im)); return np.asarray(im.filter(ImageFilter.GaussianBlur(blur)))/255.
P=lambda x,z:((x-X0)*K,(z-Z0)*K)
def line(d,pts,w,v=255):
    q=[P(*p) for p in pts]; d.line(q,fill=v,width=int(w*K),joint='curve')
    for a in q: r=w*K/2; d.ellipse([a[0]-r,a[1]-r,a[0]+r,a[1]+r],fill=v)
def oval(d,x,z,a,b,v=255): p,q=P(x-a,z-b),P(x+a,z+b); d.ellipse([*p,*q],fill=v)
def paths(d):
    line(d,[(0,34),(0,18),(0,7),(5,3),(14,-1),(22,-4),(24,-12),(24,-21)],3.4); line(d,[(0,8),(-8,6.5),(-16,5),(-24,5)],2.4); line(d,[(-1,10),(-4,11)],2.4)
    line(d,[(-44,-22.6),(52,-22.6)],2.8); line(d,[(-26,-12),(-8,-9),(8,-10),(24,-10),(40,-10)],2.2,200); line(d,[(-26,5),(-26,-12)],1.8,190)
    line(d,[(38,5),(48,5)],2.4); line(d,[(47,-21),(43,-8),(40,-1)],2.2); oval(d,27.5,6,14,9); oval(d,-30,6,7.5,7); line(d,[(46,-20),(56,-20)],5)
    line(d,[(-56,34),(80,34)],8)
def mud(d):
    oval(d,54,6,9.6,9.6); oval(d,33,3,3.5,2.2,150); oval(d,-20,12.5,1,1)
    for x,z in ((8,8),(-14,-3),(12,-16),(-33,-9),(44,-13)): oval(d,x,z,1.6,1.0,220)
def noise(s):
    n=np.asarray(Image.fromarray((rng.random((Hh*K//s+2,W*K//s+2))*255).astype('uint8')).resize((W*K,Hh*K),Image.BICUBIC))/255.; return n
n=.5*noise(40)+.3*noise(14)+.2*noise(5)
r=np.clip((layer(paths,5)+(n-.5)*.9-.32)*3,0,1); b=np.clip((layer(mud,9)+(n-.5)*.6-.35)*3,0,1); g=np.clip((noise(70)*.6+n*.6-.42)*3.2,0,1)
Image.fromarray((np.dstack([r,g,b])*255).astype('uint8')).save(OUT+'boden.webp',quality=88)
for a,n in (('park_dirt','weg'),('leafy_grass','wiese')):
    for k,o,q in (('Diffuse','farbe',78),('nor_gl','normal',78)): Image.open(sys.argv[2]+f'/{a}_{k}.jpg').convert('RGB').save(OUT+f'../textures/{n}_{o}.webp',quality=q)
