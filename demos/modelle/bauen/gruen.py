"""Grünzeug: Tannenzweig aus Einzelzweigen, Gras, Farne; Tannen aus Zweigkarten."""
import numpy as np,random,math
from PIL import Image
def make(K,s,alb,nor):
    G=K.SRC+'../gr/'; N=2048; a=np.zeros((N,N,4),'uint8'); n=np.full((N,N,3),128,'uint8'); sh=K.Shelf(N)
    rnd=random.Random(5)
    # Rinde
    bx,by=s.get(512); d=Image.open(G+'fir_tree_01_bark_diff.jpg').convert('RGB'); t,off,sc=K.tile(d,512); alb[by:by+512,bx:bx+512]=t
    r=np.asarray(Image.open(G+'fir_tree_01_bark_nor_gl.jpg').convert('RGB')).copy(); r[...,2]=225; t,_,_=K.tile(Image.fromarray(r),512); nor[by:by+512,bx:bx+512]=t
    bark=((bx+512*off)/4096,(by+512*off)/4096,512*sc/4096)
    # Einzelzweige ausschneiden
    d=Image.open(G+'fir_tree_01_twig_diff.jpg').convert('RGB'); al=Image.open(G+'fir_tree_01_twig_alpha.png').convert('L'); full=d.copy(); full.putalpha(al); k=d.size[0]/320.
    cut=[full.crop(tuple(int(v*k) for v in b)) for b in ((62,10,132,102),(205,8,300,120),(98,122,206,250),(202,140,304,266))]
    B=Image.new('RGBA',(1024,1024),(60,75,40,0))
    def put(im,size,ang,x,y):
        w=int(size); im=im.resize((int(im.size[0]*w/im.size[1]),w),Image.LANCZOS); pad=Image.new('RGBA',(w*2+4,w*2+4),(0,0,0,0)); pad.paste(im,(w+2-im.size[0]//2,2)); pad=pad.rotate(ang,Image.BICUBIC); B.alpha_composite(pad,(max(0,int(x-w-2)),max(0,int(y-w-2)))) if x-w-2>=0 and y-w-2>=0 else B.paste(pad,(int(x-w-2),int(y-w-2)),pad)
    # Stiel unten Mitte nach oben, Seitenzweige nach hinten kürzer
    from PIL import ImageDraw
    ImageDraw.Draw(B).line([(512,1020),(512,150)],fill=(70,52,36,255),width=9)
    for layer in range(1):
        for i in range(15):
            q=i/14.; y=985-q*800; wide=(1-q)**0.8*330+100
            for side in (-1,1):
                put(rnd.choice(cut),wide*rnd.uniform(.85,1.15),-side*(rnd.uniform(48,72)-q*22),512+rnd.uniform(-6,6),min(1000,y+rnd.uniform(-20,20)+wide*.08))
    put(cut[2],300,0,512,330)
    al=B.split()[3]; bx,by=sh.get(512); im=K.bleed(B.convert('RGB'),al.point(lambda v:255 if v>90 else int(v*1.2))); t,off,sc=K.tile(im.resize((1024,1024)),512); t[:8]=t[-8:]=0; t[:,:8]=t[:,-8:]=0; a[by:by+512,bx:bx+512]=t; n[by:by+512,bx:bx+512]=(128,128,200)
    fir=((bx+512*off)/N,(by+512*off)/N,512*sc/N)
    # Gras: fünf gemalte Büschel
    bx,by=sh.get(512); cell=Image.new('RGBA',(1024,1024),(40,60,25,0)); D=ImageDraw.Draw(cell); tuft=[]
    for i in range(5):
        x0=(i%2)*512+6; y1=(i//2)*340+334; w=500
        for b in range(75 if i<4 else 40):
            q=rnd.random(); x=x0+w*(.5+rnd.gauss(0,.13)); h=rnd.uniform(.35,1)*300*(1-abs(x-x0-w/2)/w*.9); lean=(x-x0-w/2)*rnd.uniform(.2,1.)+rnd.uniform(-40,40); c=rnd.choice([(74,98,40),(58,84,34),(92,108,48),(122,116,62),(48,70,30)]); br=rnd.uniform(5,9); shade=.55+.45*b/75
            pts=[(x+lean*t*t,y1-h*t) for t in [k/7. for k in range(8)]]
            left=[(px-br*(1-k/7.)**.7,py) for k,(px,py) in enumerate(pts)]; right=[(px+br*(1-k/7.)**.7,py) for k,(px,py) in enumerate(pts)]
            D.polygon([(min(max(px,x0+2),x0+w-2),py) for px,py in left+right[::-1]],fill=tuple(int(v*shade) for v in c)+(255,))
        tuft.append((bx+x0/2,by+(y1-330)/2,w/2,165))
    cell=cell.resize((512,512),Image.LANCZOS); t=np.asarray(K.bleed(cell.convert('RGB'),cell.split()[3])); a[by:by+512,bx:bx+512]=t; n[by:by+512,bx:bx+512]=(128,128,210)
    K.run(K.GREEN,sh,a,n,True)
    def quad(P,U,out):
        for i in (0,1,2,0,2,3): out.append((*P[i],*U[i]))
    # Grasbüschel: zwei gekreuzte Karten
    for i,(x,y,w,h) in enumerate(tuft):
        o=[]; H=.42*h/w*1.3; W=.32
        for q in range(3):
            c,s_=math.cos(q*math.pi/3+.3)*W,math.sin(q*math.pi/3+.3)*W; u0,u1,v0,v1=x/N,(x+w)/N,(y+1)/N,(y+h)/N
            quad([(-c,-.02,-s_),(c,-.02,s_),(c,H,s_),(-c,H,-s_)],[(u0,v1),(u1,v1),(u1,v0),(u0,v0)],o)
        o=np.array(o); K.lib['gras%d'%i]=K.pack(o[:,:3],np.tile([0,1,0],(len(o),1)),o[:,3:],(o[:,1:2]/H).clip(0,1))
    # Tannen: Stamm in dinge-Bild, Zweige im grünen Bild
    for v,(high,wide,tiers) in enumerate(((9.,2.6,15),(12.5,3.0,19),(6.,2.0,11))):
        o=[]; u,vv,q=fir
        for i in range(tiers):
            share=i/(tiers-1.); y=.8+(high-1.1)*share**.93; ln=wide*(1-share)**.85+.35; cnt=9 if share<.5 else (7 if share<.85 else 5); turn=rnd.uniform(0,6.28)
            for j in range(cnt):
                an=turn+j*2*math.pi/cnt+rnd.uniform(-.2,.2); l=ln*rnd.uniform(.82,1.12); w=l*.5+.14; yy=y+rnd.uniform(-.55,.55)*high/tiers; dr=l*(.62-.75*share)+rnd.uniform(-.12,.12); out=np.array([math.cos(an),0,math.sin(an)]); si=np.array([-math.sin(an),0,math.cos(an)]); up=np.array([0,1.,0])
                p0=up*yy; p1=out*l*.5+up*(yy-dr*.38+.12*l*.3); p2=out*l+up*(yy-dr)
                rows=[(p0,0.55,1.),(p1,1.0,.5),(p2,.75,0.)]
                for m in range(2):
                    (a0,wa,ta),(b0,wb,tb)=rows[m],rows[m+1]; sag=up*-.13*l
                    for sd in (-1,1):  # in der Mitte geknickt
                        A,B_=a0,b0; C=b0+si*sd*w*wb+sag*wb; D=a0+si*sd*w*wa+sag*wa
                        U=[(u+q*.5,vv+q*ta),(u+q*.5,vv+q*tb),(u+q*(.5+sd*.5*wb),vv+q*tb),(u+q*(.5+sd*.5*wa),vv+q*ta)]
                        quad([A,B_,C,D] if sd>0 else [A,D,C,B_],U if sd>0 else [U[0],U[3],U[2],U[1]],o)
        o=np.array(o); P=o[:,:3]; nr=P*[1,0,1]; nr=nr/np.maximum(np.linalg.norm(nr,axis=1,keepdims=True),.001)*.8+[0,.6,0]; nr/=np.linalg.norm(nr,axis=1,keepdims=True)
        far=(np.linalg.norm(P*[1,0,1],axis=1)/wide).clip(0,1)[:,None]; K.lib['tanne%d'%v]=K.pack(P,nr,o[:,3:],far)
        o=[]; nn=[]; b=bark; R=high*.018+.05
        for i in range(5):
            y0,y1=high*.95*i/5-(.15 if i==0 else 0),high*.95*(i+1)/5; r0,r1=R*(1-i/5.2)+(.06 if i==0 else 0),R*(1-(i+1)/5.2)
            for j in range(8):
                a0,a1=j*math.pi/4,(j+1)*math.pi/4; f=lambda an,r,y:(math.cos(an)*r,y,math.sin(an)*r)
                U=[(b[0]+b[2]*j/8,b[1]+b[2]),(b[0]+b[2]*j/8,b[1]),(b[0]+b[2]*(j+1)/8,b[1]),(b[0]+b[2]*(j+1)/8,b[1]+b[2])]
                quad([f(a0,r0,y0),f(a0,r1,y1),f(a1,r1,y1),f(a1,r0,y0)],U,o)
        o=np.array(o); P=o[:,:3]; nr=P*[1,0,1]; nr/=np.maximum(np.linalg.norm(nr,axis=1,keepdims=True),1e-6); K.lib['stamm%d'%v]=K.pack(P,nr,o[:,3:],np.zeros((len(o),1)))
        print('tanne',v,len(K.lib['tanne%d'%v][1])//3)
    Image.fromarray(a).save(K.OUT+'gruen.webp',quality=84,method=5)
    Image.fromarray(a[...,:3]).save(K.OUT+'../gruen_ansicht.png')
