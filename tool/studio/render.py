"""Small orthographic studio for the exercise atlas. Coordinates in cm."""
import math
from functools import lru_cache
import numpy as np
import moderngl as gl
from PIL import Image

def v(x,y,z):return np.array([x,y,z],float)
X,Y,Z=np.eye(3)
def unit(a):return a/max(1.e-9,np.linalg.norm(a))
def mix(a,b,t):return a+(b-a)*t
def cross(a,b):return v(a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def axes(z,hint):
    z=unit(z)
    if abs(z@hint)>.998:hint=Y if abs(z@Y)<.9 else X
    y=unit(cross(z,hint))
    return cross(y,z),y,z
def rot(a,b,angle):
    t=math.radians(angle)
    return a*math.cos(t)+b*math.sin(t)

# RGB plus material class: matte, striated muscle, steel, rubber, soft shadow.
skin=(.78,.785,.78,0)
fiber=(.91,.909,.89,1)
white=(.94,.94,.93,0)
tendon=(.76,.768,.77,1)
red=(1.,.21,.17,1)
deep=(.82,.085,.06,1)
steel=(.62,.65,.69,2)
chrome=(.85,.87,.9,2)
frame=(.37,.4,.44,2)
rubber=(.105,.12,.14,3)
pad=(.18,.19,.205,3)
rim=(.27,.29,.32,3)
fabric=(.11,.13,.155,0)
black=(.055,.065,.078,3)
shadow=(.12,.14,.18,4)
parts=[]
shadows=[]

@lru_cache(None)
def grid(n,m):
    a=np.arange((n-1)*m,dtype=np.int32).reshape(-1,m)
    b=np.roll(a,-1,axis=1)
    return np.stack([a,b,a+m,b,b+m,a+m],axis=-1).reshape(-1)
@lru_cache(None)
def circle(m):
    t=np.arange(m)*(2*np.pi/m)
    return np.cos(t),np.sin(t)
def mesh(points,color,uv=None):
    n,m=points.shape[:2]
    data=np.empty((n,m,12),np.float32)
    data[:,:,:3]=points
    tang=np.roll(points,-1,axis=1)-np.roll(points,1,axis=1)
    along=np.empty_like(points)
    along[1:-1]=points[2:]-points[:-2]
    along[0]=points[1]-points[0];along[-1]=points[-1]-points[-2]
    normal=np.cross(tang,along)
    data[:,:,3:6]=normal/np.maximum(1e-9,np.linalg.norm(normal,axis=-1,keepdims=True))
    data[:,:,6:10]=color
    data[:,:,10:12]=uv if uv is not None else 0
    (shadows if color==shadow else parts).append((data.reshape(-1,12),grid(n,m)))

def loft(a,b,profile,color=skin,hint=X,m=24,bow=None):
    x,y,z=axes(b-a,hint)
    co,si=circle(m)
    pr=np.array(profile,float)
    t=pr[:,0:1]
    centers=a+t*(b-a)
    if bow is not None:centers+=4*t*(1-t)*bow
    if pr.shape[1]==5:centers+=pr[:,3:4]*x+pr[:,4:5]*y
    sx=pr[:,1:2]*co
    sy=pr[:,2:3]*si
    points=centers[:,None,:]+sx[:,:,None]*x+sy[:,:,None]*y
    uv=np.empty((*sx.shape,2))
    uv[:,:,0]=sx;uv[:,:,1]=sy
    mesh(points,color,uv)

@lru_cache(None)
def oval(n):
    a=np.linspace(-1.568,1.568,n)
    return np.stack([.5+.5*np.sin(a),np.cos(a),np.cos(a)],axis=1)
def muscle(a,b,r,d=None,col=fiber,hint=X,bow=None,n=13):
    loft(a,b,oval(n)*[1,r,d or r],col,hint,20,bow)
def ball(c,r,col=skin):
    muscle(c-Z*r,c+Z*r,r,r,col)
def rod(a,b,r,col=steel):
    loft(a,b,[(0,.001,.001),(0,r*.92,r*.92),(.035,r,r),(.965,r,r),(1,r*.92,r*.92),(1,.001,.001)],col)
def beam(a,b,w,h,col=steel,hint=X):
    x,y,z=axes(b-a,hint)
    # Rounded rectangular section and a shallow bevel at each cap.
    corners=[]
    bevel=min(w,h)*.16
    for i in range(4):
        for t in np.linspace(i*np.pi/2,(i+1)*np.pi/2,5):
            corners.append(((1 if i in (0,3) else -1)*(w*.5-bevel)+math.cos(t)*bevel,
                           (1 if i<2 else -1)*(h*.5-bevel)+math.sin(t)*bevel))
    loc=np.array([x*s+y*t for s,t in corners])
    k=min(.12,bevel/np.linalg.norm(b-a))
    mesh(np.stack([mix(a,b,z)+loc*f for z,f in [(0,.001),(0,.92),(.25*k,.99),(k,1),(1-k,1),(1-.25*k,.99),(1,.92),(1,.001)]]),col)
def shade(c,rx,ry):
    a,b=circle(48)
    points=np.stack([c+np.outer(a*rx*t,X)+np.outer(b*ry*t,Y) for t in [.001,1]])
    uv=np.zeros((2,48,2));uv[1,:,0]=a;uv[1,:,1]=b
    mesh(points,shadow,uv)

vert="""
#version 330
in vec3 pos,normal;
in vec4 material;
in vec2 tex;
out vec3 N;
out vec4 M;
out vec2 uv;
uniform mat3 cam;
uniform vec2 center,span;
void main(){
 vec3 p=cam*pos;
 gl_Position=vec4(2.*(p.xy-center)/span,-p.z/450.,1.);
 N=cam*normal;M=material;uv=tex;
}
"""
frag="""
#version 330
in vec3 N;
in vec4 M;
in vec2 uv;
out vec4 final;
void main(){
 if(M.w>3.5){final=vec4(M.rgb,.28*pow(max(0.,1.-dot(uv,uv)),2.));return;}
 vec3 n=normalize(N);
 if(n.z<0.)n=-n;
 vec3 L=normalize(vec3(-.43,.78,.53));
 vec3 H=normalize(L+vec3(0.,0.,1.));
 float d=dot(L,n);
 float rim=pow(1.-max(.0,n.z),2.);
 float spec=max(dot(n,H),0.);
 float a=.64+.37*d+.08*max(0.,n.x);
 vec3 col=M.rgb*(a+.085*n.z);
 if(M.w==1.){
    float f=uv.x*7.6+uv.y*4.4;
    float s=sin(f)+.52*sin(f*2.31)+.25*sin(f*3.1);
    col*=1.+.061*s;
    col+=.13*pow(spec,12.);
    col*=1.-.28*rim;
 }else if(M.w==2.){
    float band=.5+.5*sin(9.*n.y+2.5*n.x);
    col=M.rgb*(.62+.33*d+.28*band)+.46*pow(spec,23.)+.09*rim;
 }else if(M.w==3.){
    col+=.12*pow(spec,13.)+.07*rim;
 }else{
    col+=.085*pow(spec,18.);
 }
 final=vec4(col,1.);
}
"""
post="""
#version 330
uniform sampler2D colorTex,depthTex;
uniform float world;
out vec4 frag;
void main(){
 vec2 sz=vec2(textureSize(colorTex,0)),uv=gl_FragCoord.xy/sz;
 vec4 c=texture(colorTex,uv);
 float z=texture(depthTex,uv).r;
 if(z>.999){float border=min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));frag=vec4(c.rgb,c.a*smoothstep(.0,.06,border)*.75);return;}
 float edge=0.,ao=0.;
 for(int i=0;i<32;i++){
   float a=float(i)*2.39996;
   vec2 dir=vec2(sin(a),cos(a));
   float r=.33+float(i)/5.;
   float dz=900.*(z-texture(depthTex,uv+dir*r/(world*sz)).r);
   ao+=smoothstep(.12,2.,dz-r*.48)*(1.-smoothstep(5.,16.,dz));
   if(i<8)edge+=smoothstep(2.,7.,abs(900.*(z-texture(depthTex,uv+dir*1.5/sz).r)));
 }
 frag=vec4(c.rgb*(1.-.78*ao/32.)*(1.-.6*edge/8.),c.a);
}
"""
class Studio:
    def __init__(self,w,h):
        self.w=w;self.h=h
        self.ctx=ctx=gl.create_standalone_context()
        self.prog=ctx.program(vertex_shader=vert,fragment_shader=frag)
        self.post=ctx.program(vertex_shader='''#version 330
        void main(){vec2 p=vec2((gl_VertexID<<1)&2,gl_VertexID&2);gl_Position=vec4(2.*p-1.,0.,1.);}''',fragment_shader=post)
        self.tex=ctx.texture((w,h),4)
        self.depth=ctx.depth_texture((w,h));self.depth.compare_func=''
        self.depth.filter=(gl.NEAREST,gl.NEAREST)
        for t in (self.tex,self.depth):t.repeat_x=False;t.repeat_y=False
        self.fbo=ctx.framebuffer([self.tex],self.depth)
        self.out=ctx.simple_framebuffer((w,h),components=4)
        self.tri=ctx.vertex_array(self.post,[])
    def render(self,cam,center,span):
        ctx=self.ctx
        self.prog['cam'].write(cam.T.astype('f4').tobytes())
        self.prog['center'].value=tuple(center)
        self.prog['span'].value=(span,span*self.h/self.w)
        self.fbo.use();self.fbo.clear(0,0,0,0)
        for group in (shadows,parts):
            if not group:continue
            if group is shadows:
                ctx.enable_only(gl.BLEND)
                ctx.blend_func=gl.SRC_ALPHA,gl.ONE_MINUS_SRC_ALPHA,gl.ONE,gl.ONE_MINUS_SRC_ALPHA
            else:ctx.enable_only(gl.DEPTH_TEST)
            idx=[];offset=0
            for verts,ind in group:
                idx.append(ind+offset);offset+=len(verts)
            vb=ctx.buffer(np.concatenate([p[0] for p in group]).tobytes())
            ib=ctx.buffer(np.concatenate(idx).tobytes())
            va=ctx.vertex_array(self.prog,[(vb,'3f 3f 4f 2f','pos','normal','material','tex')],ib)
            va.render();va.release();vb.release();ib.release()
        ctx.enable_only(0);self.out.use()
        self.tex.use(0);self.depth.use(1)
        self.post['colorTex'].value=0;self.post['depthTex'].value=1
        self.post['world'].value=span/self.w
        self.tri.render(vertices=3)
        return Image.frombytes('RGBA',(self.w,self.h),self.out.read(components=4)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)

def camera(direction):
    front=unit(direction)
    right=unit(cross(Z,front))
    return np.stack([right,cross(front,right),front])
def limits(cam):
    pts=np.concatenate([a[:,:3] for a,b in parts])
    p=pts@cam[:2].T
    return np.stack([p.min(axis=0),p.max(axis=0)])
def clear():parts.clear();shadows.clear()

