import json,numpy as np,os
def load(p):
    g=json.load(open(p+'/m.gltf')); bufs=[open(p+'/'+b['uri'],'rb').read() for b in g['buffers']]
    CT={5120:np.int8,5121:np.uint8,5122:np.int16,5123:np.uint16,5125:np.uint32,5126:np.float32}; N={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}
    def acc(i):
        a=g['accessors'][i]; v=g['bufferViews'][a['bufferView']]; dt=np.dtype(CT[a['componentType']]); n=N[a['type']]
        o=v.get('byteOffset',0)+a.get('byteOffset',0); st=v.get('byteStride',0) or dt.itemsize*n
        if st==dt.itemsize*n: r=np.frombuffer(bufs[v['buffer']],dt,a['count']*n,o).reshape(-1,n)
        else:
            r=np.stack([np.frombuffer(bufs[v['buffer']],dt,n,o+k*st) for k in range(a['count'])])
        if a.get('normalized'): r=r/np.iinfo(dt).max
        return r
    out=[]
    def mat(n):
        if 'matrix' in n: return np.array(n['matrix']).reshape(4,4).T
        m=np.eye(4)
        x,y,z,w=n.get('rotation',[0,0,0,1]); s=n.get('scale',[1,1,1])
        R=np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
        m[:3,:3]=R*np.array(s); m[:3,3]=n.get('translation',[0,0,0]); return m
    def walk(i,M):
        n=g['nodes'][i]; M=M@mat(n)
        if 'mesh' in n:
            for pr in g['meshes'][n['mesh']]['primitives']:
                A=pr['attributes']; P=acc(A['POSITION']).astype(float); idx=acc(pr['indices']).ravel().astype(np.int64)
                P=P@M[:3,:3].T+M[:3,3]; Nn=acc(A['NORMAL']).astype(float)@np.linalg.inv(M[:3,:3]); Nn/=np.maximum(np.linalg.norm(Nn,axis=1,keepdims=True),1e-9)
                uv=acc(A['TEXCOORD_0']).astype(float) if 'TEXCOORD_0' in A else np.zeros((len(P),2))
                F=idx.reshape(-1,3)
                if np.linalg.det(M[:3,:3])<0: F=F[:,::-1]
                out.append(dict(node=n.get('name',''),mat=pr.get('material',0),P=P,N=Nn,uv=uv,F=F))
        for c in n.get('children',[]): walk(c,M)
    for r in g['scenes'][g.get('scene',0)]['nodes']: walk(r,np.eye(4))
    return g,out
