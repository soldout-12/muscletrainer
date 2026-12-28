"""Original layered anatomical geometry, driven by fixed-length joint chains."""
from render import *

def torso(root,up,front,target):
    u=unit(up);r=unit(cross(front,u));f=cross(u,r)
    def P(x,y,z):return root+r*x+f*y+u*z
    # Rib cage and lumbar taper.
    loft(P(0,0,-6),P(0,0,58),[
        (0,3,4),(.05,13,9),(.21,14,10),(.34,12.3,9.5),(.47,13,10),
        (.60,16.5,11.3),(.76,18.8,11.3),(.87,19,10.4),(.94,16,8.1),(1,6,5.5)],skin,r,36)
    ab=red if target=='core' else fiber
    for s in [-1,1]:
        # Rectus, obliques and serratus anterior.
        for i,(height,depth) in enumerate([(12,9.05),(19,9.3),(26,9.6),(33,10.32)]):
            muscle(P(3.5*s,depth,height-4),P(3.6*s,depth+.72,height+4),3.38,1.97,ab,r)
        for i in range(4):
            muscle(P((5.8+i)*s,8.7,7+i*4),P((13+i*.65)*s,4.1,21+i*4),2.38,2.25,ab if i<3 else fiber,f)
        for i in range(3):
            muscle(P(8*s,9.6,25+3.85*i),P(16*s,5,32+3.55*i),1.7,1.85,tendon,f)
        # Fan-shaped pectoral, with fascicles sharing a humeral attachment.
        pec=red if target=='chest' else fiber
        muscle(P(.3*s,10,43),P(20*s,6,47),7.15,4.25,pec,u,bow=f*1.42)
        for i in range(7):
            z=36.3+i*2.1
            muscle(P(.48*s,11.1,z),P(19.6*s,6.8,45.7+i*.52),1.56,1.55,pec,u,bow=f*(2.5+1.9*math.sin(i*.54))-u*1.25)
        muscle(P(.4*s,9.9,50.5),P(18*s,5.8,52.4),1.22,1.9,white,u)
        # Back, scapular area and lower trapezius.
        lat=red if target=='back' else fiber
        muscle(P(4*s,-8.5,11),P(17.7*s,-6.5,45),6.25,4.55,lat,r,bow=r*s*1.75-f*1.4)
        for j in range(5):
            muscle(P((2+j*1.05)*s,-9,13+j),P((12+j*1.8)*s,-8.5+j*.5,43-j*.6),2.55,2.38,lat,r,bow=-f*3+r*s*2)
        muscle(P(2*s,-9,7),P(3*s,-10.5,39),2.75,2.2,tendon,r)
        muscle(P(2*s,-10,32),P(14*s,-7,53),6,3.6,fiber,r,bow=-f*2.6)
        muscle(P(3*s,-3.2,62),P(20*s,-3,50),3.9,4.5,fiber,f)
        muscle(P(1*s,-10,46),P(18*s,-5,51),3.3,3.2,fiber,u)
        muscle(P(4*s,4,62),P(1*s,8,51),1.55,1.54,tendon,r)
    muscle(P(0,0,49),P(0,0,70),6.4,6.6,skin,r)
    # Neutral anatomical head with a cranium, jaw, ears and orbital ridges.
    H=P(0,.65,71)
    loft(H-u*10.8,H+u*11.9,[
      (0,.5,1,0,5),(.045,3.8,4.45,0,4.05),(.17,5.9,6.5,0,2),(.32,7.1,8.4,0,.45),
      (.51,7.65,9.3,0,-.5),(.66,7.9,9.65,0,-.67),(.8,7.15,8.8,0,-.65),
      (.91,5.5,6.65,0,-.84),(.98,2.9,3.8,0,-.75),(1,.01,.01,0,-.5)],skin,r,40)
    for s in [-1,1]:
        muscle(H+s*r*7.55-u*4,H+s*r*7.8+u*1.7,1.37,1.05,skin,f)
        muscle(H+r*6*s+f*4.5-u*2,H+r*4.4*s+f*6.85-u*7.6,1.95,1.5,tendon,r)
        muscle(H+r*1.05*s+f*8.25+u*1.15,H+r*5.7*s+f*6.78+u*.15,.91,1.14,fiber,u)
        muscle(H+r*1.1*s+f*8.16-u*.9,H+r*5.6*s+f*6.19-u*1.05,.62,.89,(.33,.34,.35,0),u)
        muscle(H+r*2.5*s+f*8.05-u*3.4,H+r*6.32*s+f*5.5-u*1.65,1.1,1.38,fiber,r)
    muscle(H+f*8.25+u*1.7,H+f*10.3-u*4.1,1.34,1.18,skin,r)
    muscle(H+f*8.44-u*6.32-r*2.5,H+f*8.44-u*6.32+r*2.5,.28,.53,(.42,.42,.42,0),u)
    # Training shorts cover pelvis and glutes throughout all ranges of motion.
    loft(P(0,0,-10),P(0,0,9),[(0,.2,.2),(.09,11,8),(.26,15.4,11.5),(.56,16.3,12.5),(.94,14.1,11.5),(1,13.6,11.3),(1,.2,.2)],fabric,r)
    loft(P(0,0,6),P(0,0,10),[(0,14.7,12.1),(1,14.1,11.7),(1,5,6)],rim,r)
    if target=='glutes':
        for s in [-1,1]:muscle(P(10*s,-6,8),P(12*s,-6,-6),6.5,5.9,deep,r)
    return {s:P(20.2*s,0,49) for s in (-1,1)}

def arm(a,e,w,s,front,target,handle=None,flat=False,normal=None):
    # Deltoid wraps the shoulder cap, the two arm layers taper into the elbow.
    q=unit(e-a)
    # Keep a stable axis normal to the plane of each arm swing.
    out,bend,_=axes(q,X*s if normal is None else normal)
    if normal is not None:
        bend,out=out,bend
        if s>0:out=-out
    elif s<0:
        bend=-bend
    if target in ('biceps','triceps','forearm') and bend@front<0:
        bend=-bend
    shoulder=red if target=='shoulder' else fiber
    loft(a-q*4,e+q*2,[(0,.1,.1),(.1,5.8,5.6),(.27,6,6.7),(.51,5.54,5.55),(.77,4.25,4.6),(.93,3.7,4),(1,1,1)],skin,out)
    muscle(a-q*7,a+q*12,7.35,7.9,shoulder,out,bow=out*1.35)
    for i in [-1,0,1]:
        muscle(a-q*4+bend*i*4.55+out*2,a+q*13+out*4.2+bend*i*1.32,3.42,3.95,shoulder,out,bow=out*2.35+bend*i*.98)
    muscle(a+q*5+bend*3.7,e-q*2+bend*3,4.35,3.25,red if target=="biceps" else fiber,out,bow=bend*.7)
    muscle(a+q*4-bend*4.4,e-q*2-bend*2.7,4.55,3.1,red if target=="triceps" else fiber,out,bow=-bend*.8)
    muscle(a+q*8+out*3.5,e+out*2.2,2.62,2.74,deep if target in ("biceps","triceps") else tendon,bend,bow=out*.55)
    ball(e,4.16,skin)
    q=unit(w-e);ox,oy,_=axes(q,X*s)
    loft(e-q*2,w,[(0,2,2),(.14,4.63,4.6),(.3,4.55,4.85),(.57,3.25,3.75),(.81,2.8,2.44),(1,2.6,2.3)],skin,ox)
    for i in range(7):
        off=rot(ox,oy,360*i/7)
        muscle(e+off*3,w-q*3+off*1.72,2.36,1.6,red if target=="forearm" else (fiber if i%2 else tendon),off,bow=off*.92)
    if flat:
        muscle(w-Y*4,w+Y*9,4.7,2.4,skin,X)
        for i in range(4):
            x=(i-1.5)*1.95
            rod(w+X*x+Y*5,w+X*x+Y*(12-abs(x)*.64),.95,fiber)
    elif target in ('core','reach'):
        muscle(w-q*4,w+q*6,3.89,2.32,skin,ox)
        for i in range(4):
            pos=w+ox*(i-1.5)*1.76
            rod(pos+q*3,pos+q*(11-abs(i-1.5)),.9,fiber)
    else:
        axis=unit(handle if handle is not None else X)
        d=unit(cross(axis,q))
        if np.linalg.norm(d)<.05:d=Z
        palm=w-q*1.1
        muscle(palm-axis*5.6,palm+axis*5.6,4.65,3.8,skin,q)
        for i in range(4):
            c=w+axis*((i-1.5)*2.1)
            muscle(c+d*3-q*2.8,c+d*2.5+q*2.4,1.26,1.47,fiber,axis)
            muscle(c+d*2.72+q*2.4,c-d*1.46+q*2.7,1.25,1.1,skin,axis)
        muscle(palm-axis*3*s-d*3,palm+axis*1*s+q*3.5,1.7,1.55,fiber)

def leg(a,k,h,s,forward,target,foot=Y,sole=Z):
    u=unit(k-a)
    x,b,_=axes(u,X*s)
    if b@forward<0:b=-b
    quad=red if target=='legs' else fiber
    loft(a-u*4,k+u*2,[(0,3,3),(.11,8.7,9.65),(.34,8.45,9.5),(.55,7.35,8),(.82,5,5.55),(.94,5,5.1),(1,1,1)],skin,x)
    muscle(a+b*6.7,k+b*3.7-u*4,4.75,3.18,quad,x,bow=b*1.05)
    muscle(a+b*2+x*6.35,k+b*1+x*3.5,3.65,5.45,quad,x,bow=x*1.18)
    muscle(a+b*4.2-x*3,k+b*3.42-x*3,3.7,3.5,quad,x,bow=-x*1.45)
    muscle(a-b*5,k-b*2,6.3,4.55,red if target=="ham" else tendon,x,bow=-b*1.28)
    # Charcoal training shorts, hem and side seam.
    loft(a-u*7,a+u*16,[(0,5,6),(.13,9.3,10.5),(.4,10.7,12),(.94,10.4,11.55),(1,10.25,11.44),(1,.1,.1)],fabric,x)
    rod(a+x*10.35,a+x*10.35+u*15,.47,rim)
    ball(k,5.28,skin);muscle(k+b*4.2-u*4,k+b*4.2+u*4,3.55,1.85,white,x)
    if target=="glutes":
        muscle(a+x*7-b*4-u*5,a+x*8-b*5+u*12,4.2,5.3,red,x,bow=x*1.1)
    if target=='ham':
        muscle(a+x*7-b*4+u*12,k+x*3-b*3-u*3,3.1,3.1,red,x,bow=x*.65)
    q=unit(h-k);x,y,_=axes(q,X*s)
    if y@forward<0:y=-y
    loft(k,h,[(0,4.05,4.1),(.24,5.22,5.4),(.45,4.9,5.5),(.72,3.35,3.5),(.98,3.39,3.44),(1,2.85,3.1)],skin,x)
    for i in (-1,1):
        muscle(k+i*x*2-y*3,h-q*10+i*x-y*2,3.36,3.7,red if target=="calf" else fiber,x,bow=-y*2.18)
    muscle(k+x*3+y*2,h+x*1.8+y*1.7,2.62,2.2,fiber,x,bow=y*.95)
    muscle(k+y*4.35,h+y*2.7,.96,1.1,white,x)
    ball(h,3.96,skin)
    f=unit(foot);z=unit(sole);side=unit(cross(f,z))
    base=h-z*6.5
    loft(base-f*6,base+f*18,[(0,.1,.1,0,1),(.06,3.95,4,0,2),(.27,4.1,5.2,0,3),(.56,4.5,3.85,0,1.9),(.81,5.25,2.6,0,1.15),(.945,4.4,2,0,1.45),(1,.1,.1,0,1.15)],skin,-side)
    for i in range(5):
        o=side*s*(i-2)*1.95
        muscle(base+o+f*12+z,base+o+f*(20-i*.9)+z*.4,1.22,1.6,white,side)

def dumbbell(c,d,r=11):
    axis=unit(d)
    rod(c-15*axis,c+15*axis,1.7,chrome)
    for i in [-1,1]:
        a=i*axis
        rod(c+6*a,c+8.5*a,3.85,frame)
        for j in [8,11.55]:
            rod(c+j*a,c+(j+3.5)*a,r,rubber)
            rod(c+(j+3.08)*a,c+(j+3.42)*a,r*.979,rim)
        rod(c+15*a,c+15.45*a,r*.85,black)
        rod(c+15.45*a,c+15.82*a,r*.6,rubber)
        rod(c+15.82*a,c+16.4*a,r*.21,steel)

def bench(a,b,w=31):
    beam(a-Z*3,b-Z*3,w,8,pad)
    beam(a-Z*7,b-Z*7,w-.2,2,rubber)
    beam(a-Z*12,b-Z*12,7,7,steel)
    for c in [mix(a,b,.13),mix(a,b,.85)]:
        bot=c* [1,1,0]+Z*3.2
        beam(bot,c-Z*10,6,6,steel)
        beam(bot-X*25,bot+X*25,6,5,frame,Y)
        shade(bot,44,22)
        for s in [-1,1]:
            beam(bot+X*s*21,bot+X*s*26,7,6,rubber,Y)
            rod(c-Z*16+X*s*2.5,c-Z*16+X*s*3.7,1,chrome)
    shade((a+b)*.5*[1,1,0],59,92)

