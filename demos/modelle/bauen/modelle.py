"""Macht aus Modellen von Poly Haven (CC0) die Dinge des Jahrmarkts: modelle/dinge.bin und zwei gemeinsame Bilder.
Aufruf: python3 modelle.py QUELLEN ZIEL   (QUELLEN: je Modell ein Ordner mit m.gltf in 1k)
Braucht numpy, pillow, pymeshlab."""
import sys,os; H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import gl,numpy as np,json,zlib,struct,math,random
from PIL import Image,ImageFilter
import pymeshlab
SRC=sys.argv[1]+'/'; OUT=sys.argv[2]+'/'
# Name, Quelle, Teile (leer: alle), Dreiecke, Kachel; Teile je Material dürfen gemischt sein
L=[l.split() for l in '''
stromer portable_generator - 5000 512
sackkarre hand_truck - 2600 256
koffer vintage_suitcase 0,1,2,3 700 256
koffer2 vintage_suitcase 4,5,6,7 700 256
kiste wooden_crate_02 0,1 1600 512
fass wooden_barrels_01 0 3200 256
fass2 wooden_barrels_01 1 3200 256
soldatenkiste old_military_crate 0,1,2,3,4 1800 512
soldatenkiste_offen old_military_crate 5,6,7,8,9 1800 512
leiter wooden_ladder - 3600 256
kanister metal_jerrycan - 600 256
telefon korean_public_payphone_01 - 2600 512
kasten utility_box_01 - 500 256
strassenlampe street_lamp_01 - 1600 512
tafel standing_chalkboard_01 - 500 256
bank painted_wooden_bench - 630 512
warnschild WetFloorSign_01 - 228 256
betonklotz concrete_road_barrier - 700 512
feuerstelle stone_fire_pit - 1600 512
stuhl plastic_monobloc_chair_01 - 1700 256
ukulele Ukulele_01 - 2200 256
boombox boombox - 1200 512
sofa sofa_02 - 1500 512
sofa2 sofa_03 - 2000 512
ofen barrel_stove - 1500 256
reifen old_tyre - 600 256
picknick wooden_picnic_table - 5200 512
dose can_rusted - 200 256
broetchen hamburger_buns 0 300 256
bananen bananas 0 400 256
torte strawberry_chocolate_cake - 1000 256
karton cardboard_box_01 - 400 256
korb plastic_crate_02 - 800 256
pfanne brass_pan_01 - 400 256
gasflasche propane_tank - 600 256
tonne metal_trash_can 0,2,3 1500 256
tonne2 metal_trash_can 4,5,6 1500 256
deckel metal_trash_can 1 300 256
muellsack trashbag - 700 256
kasse CashRegister_01 - 2400 256
kaffeewagen CoffeeCart_01 - 9000 512
stumpf tree_stump_01 - 1200 512
stumpf2 tree_stump_02 - 1200 512
stamm dead_tree_trunk - 900 512
stein rock_moss_set_01 0 600 512
stein2 rock_moss_set_01 2 500 512
stein3 rock_moss_set_01 3 500 512
felsen boulder_01 - 700 512
aeste dry_branches_medium_01 2 700 256
ast dry_branches_medium_01 1 400 256
wurzel pine_roots 0 900 256
steg modular_wooden_pier 4,5 2600 512
rettungsring lifebuoy - 2600 256
ente rubber_duck_toy - 700 256
eimer wooden_bucket_01 - 2600 256
stiefel rubber_boots 2 500 256
zwerg garden_gnome - 2400 512
katze concrete_cat_statue - 1000 256
auto covered_car - 2600 512
rollstuhl wheelchair_01 - 4500 256
megafon Megaphone_01 - 700 256
truhe treasure_chest - 1800 512
ratte street_rat - 700 256
ball dirty_football - 400 256
hammer sledgehammer_01 - 300 256
fernseher Television_01 - 900 256
gasmaske old_gas_mask - 900 256
kanone cannon_01 - 2500 512
loewe lion_head - 1200 256
friseurstuhl BarberShopChair_01 - 2600 256
blumenkasten planter_box_01 - 600 256
tisch wooden_table_02 - 196 256
axt wooden_axe - 300 256
hut fishermans_hat - 1200 256
hoernchen croissant - 250 256
hydrant fire_hydrant - 1100 256
engel gothic_statue - 1800 512
hocker wooden_stool_01 - 500 256
bueste marble_bust_01 - 1000 256
schlaeger baseball_bat - 250 256'''.strip().split('\n')]
GREEN=[l.split() for l in '''
farn fern_02 0 700 512
farn2 fern_02 2 400 512
strauch shrub_03 0 900 512
strauch2 shrub_03 2 700 512
nessel nettle_plant 5 700 256
kraut weed_plant_02 0 500 256'''.strip().split('\n')]
SIZE=4096
cells={}; free=[]  # Kacheln
class Shelf:
    def __init__(s,size): s.size=size; s.big=[(x,y) for y in range(0,size,512) for x in range(0,size,512)]; s.small=[]
    def get(s,c):
        if c==512: return s.big.pop(0)
        if not s.small:
            x,y=s.big.pop(0); s.small=[(x,y),(x+256,y),(x,y+256),(x+256,y+256)]
        return s.small.pop(0)
def tile(im,c,wrap=True):
    p=c//64; q=c-2*p; im=im.resize((q,q),Image.LANCZOS); o=Image.new(im.mode,(c,c))
    a=np.asarray(im); o=np.pad(a,((p,p),(p,p))+((0,0),)*(a.ndim-2),mode='wrap' if wrap else 'edge')
    return o,p/c,q/c
def tex(g,m,p,key):
    t=(m.get('pbrMetallicRoughness',{}) if key in('baseColorTexture','metallicRoughnessTexture') else m).get(key)
    if t is None: return None
    return Image.open(p+'/'+g['images'][g['textures'][t['index']]['source']]['uri']).convert('RGB')
def decimate(x,want):
    P,N,uv,F=x['P'],x['N'],x['uv'],x['F']
    if len(F)<=want*1.1: return P,uv,F
    ms=pymeshlab.MeshSet(); ms.add_mesh(pymeshlab.Mesh(P,F,v_normals_matrix=N,v_tex_coords_matrix=uv))
    ms.compute_texcoord_transfer_vertex_to_wedge()
    ms.meshing_merge_close_vertices(threshold=pymeshlab.PercentageValue(0.01))
    try: ms.meshing_decimation_quadric_edge_collapse_with_texture(targetfacenum=int(want),extratcoordw=1.0,preserveboundary=True,boundaryweight=1.0,optimalplacement=True,preservenormal=True)
    except Exception as e: print('  ohne Textur',e)
    c=ms.current_mesh()
    if c.face_number()>want*1.6:
        ms.meshing_decimation_quadric_edge_collapse_with_texture(targetfacenum=int(want),extratcoordw=0.3,preserveboundary=False,preservenormal=False)
        c=ms.current_mesh()
    P=c.vertex_matrix(); F=c.face_matrix(); W=c.wedge_tex_coord_matrix()
    # Ecken je Seite aufteilen, gleiche wieder zusammenlegen
    idx=F.ravel(); key=np.concatenate([idx[:,None].astype(float),np.round(W,5)],1)
    u,first,inv=np.unique(key,axis=0,return_index=True,return_inverse=True)
    return P[idx[first]],W[first],inv.reshape(-1,3)
def normals(P,F,split=52):
    """weich, aber mit Kanten: Ecken je Winkelgruppe"""
    fn=np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]); area=np.linalg.norm(fn,axis=1,keepdims=True); un=fn/np.maximum(area,1e-12)
    pos=np.unique(np.round(P,4),axis=0,return_inverse=True)[1].ravel()
    near=[[] for _ in range(pos.max()+1)]
    for f,(a,b,c) in enumerate(F):
        near[pos[a]].append(f); near[pos[b]].append(f); near[pos[c]].append(f)
    out=np.zeros((len(F)*3,3)); co=math.cos(math.radians(split))
    for f in range(len(F)):
        for k in range(3):
            l=near[pos[F[f,k]]]; n=np.zeros(3)
            for h in l:
                if un[h]@un[f]>co: n+=fn[h]
            out[f*3+k]=n/max(np.linalg.norm(n),1e-12)
    return out
def pack(P,N,uv,col):
    v=np.concatenate([P,N,uv,col],1).astype('<f4'); u,inv=np.unique(np.round(v,5),axis=0,return_inverse=True)
    return u.astype('<f4'),inv.ravel().astype('<i4')
lib={}
def run(LIST,shelf,alb,nor,green):
    seen={}
    for name,src,parts,want,c in LIST:
        want=int(want); c=int(c); g,o=gl.load(SRC+src)
        if parts!='-': o=[o[int(i)] for i in parts.split(',')]
        total=sum(len(x['F']) for x in o); allv=[]
        A=np.concatenate([x['P'] for x in o]); mid=(A.min(0)+A.max(0))/2; mid[1]=A.min(0)[1]
        for mi in sorted({x['mat'] for x in o}):
            group=[x for x in o if x['mat']==mi]; m=g['materials'][mi]
            if (src,mi) not in seen:
                share=sum(len(x['F']) for x in group)/total; cc=c if share>0.25 or green else 256
                bx,by=shelf.get(cc); p=SRC+src
                d=tex(g,m,p,'baseColorTexture'); 
                if d is None: d=Image.new('RGB',(64,64),tuple(int(255*v**0.45) for v in m.get('pbrMetallicRoughness',{}).get('baseColorFactor',[.7,.7,.7,1])[:3]))
                n=tex(g,m,p,'normalTexture') or Image.new('RGB',(64,64),(128,128,255)); a=tex(g,m,p,'metallicRoughnessTexture') or Image.new('RGB',(64,64),(255,150,0))
                a=a.resize((512,512)); ar=np.asarray(a)/255.; ao=Image.fromarray((ar[...,0]*255).astype('uint8')).resize(d.size)
                if g['materials'][mi].get('occlusionTexture') is None and ar[...,0].mean()<0.05: ao=Image.new('L',d.size,255)
                da=np.asarray(d)/255.*(0.45+0.55*np.asarray(ao)[...,None]/255.); d=Image.fromarray((da*255).astype('uint8'))
                if green:
                    al=[f for f in os.listdir(p+'/textures') if f.startswith('ALPHA')]; al=Image.open(p+'/textures/'+al[0]).convert('L').resize(d.size) if al else Image.new('L',d.size,255)
                    d=bleed(d,al)
                nn=np.asarray(n.resize((512,512))).copy(); nn[...,2]=np.asarray(a)[...,1]
                t,off,sc=tile(d,cc); alb[by:by+cc,bx:bx+cc]=t; t,_,_=tile(Image.fromarray(nn),cc); nor[by:by+cc,bx:bx+cc]=t
                seen[(src,mi)]=(bx,by,cc,off,sc,float(ar[...,2].mean()))
            bx,by,cc,off,sc,metal=seen[(src,mi)]
            for x in group:
                P,uv,F=decimate(x,max(40,want*len(x['F'])/total)); 
                U=uv[F.ravel()].reshape(-1,3,2); U=U-np.floor(U.mean(1,keepdims=True)+1e-6); U=np.clip(U,-0.01,1.01).reshape(-1,2)
                U=(np.array([bx,by])+cc*(off+sc*U))/shelf.size
                n=normals(P,F) if not green else np.tile([0,1,0],(len(F)*3,1))
                Q=(P-mid)[F.ravel()]
                allv.append(np.concatenate([Q,n,U,np.full((len(Q),1),metal)],1))
        v=np.concatenate(allv); lib[name]=pack(v[:,:3],v[:,3:6],v[:,6:8],v[:,8:]); e=v[:,:3].max(0)-v[:,:3].min(0)
        print(name,len(lib[name][1])//3,'Dreiecke','%.2f %.2f %.2f'%tuple(e),'metall %.2f'%v[0,8],flush=True)
def bleed(d,al):
    """Farbe unter durchsichtigen Rändern ausbreiten"""
    a=np.asarray(al)/255.; c=np.asarray(d)/255.; w=(a>.5).astype(float); acc=c*w[...,None]; ww=w.copy()
    for r in (2,4,8,16,40):
        b=np.stack([np.asarray(Image.fromarray((acc[...,i]*255).clip(0,255).astype('uint8')).filter(ImageFilter.GaussianBlur(r))) for i in range(3)],-1)/255.; bw=np.asarray(Image.fromarray((ww*255).astype('uint8')).filter(ImageFilter.GaussianBlur(r)))/255.
        hole=(ww<.5)&(bw>.02); acc[hole]=(b[hole]/bw[hole][:,None]).clip(0,1); ww[hole]=1
    return Image.fromarray(np.dstack([(acc*255).astype('uint8'),np.asarray(al)]))
if __name__=='__main__':
    os.makedirs(OUT,exist_ok=True)
    alb=np.full((SIZE,SIZE,3),128,'uint8'); nor=np.full((SIZE,SIZE,3),128,'uint8'); s=Shelf(SIZE); run(L,s,alb,nor,False)
    # Rinde für die Tannen
    print('frei',len(s.big),'erste freie',s.big[:1])
    import gruen; gruen.make(sys.modules[__name__],s,alb,nor)
    Image.fromarray(alb).save(OUT+'dinge.webp',quality=82,method=5); Image.fromarray(nor).save(OUT+'dinge_relief.webp',quality=80,method=5)
    head={}; blob=b''
    for k,(v,i) in lib.items():
        head[k]=[len(blob),len(v),len(i)]; blob+=v[:,:3].tobytes()+v[:,3:6].tobytes()+v[:,6:8].tobytes()+v[:,8].tobytes()+i.tobytes()
    z=zlib.compress(blob,9); j=json.dumps(head).encode()
    open(OUT+'dinge.bin','wb').write(struct.pack('<III',len(j),len(blob),len(z))+j+z); print('dinge.bin',len(z)+len(j),'von',len(blob))
