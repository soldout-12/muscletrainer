from strength import *

def squat_lift(t,other,kind):
    isSquat=kind in ('squat','goblet')
    isLight=kind=='rdl'
    isKB=kind in ('goblet','kettlebellDead')
    depth=39 if isSquat else (17 if isLight else 31)
    angle=32 if isSquat else (61 if isLight else 52)
    p=v(0,-(26 if isSquat else 24)*t,92-depth*t)
    up=rot(Z,Y,angle*t)
    forward=rot(Y,-Z,angle*t)
    target='legs' if isSquat else ('ham' if isLight else 'glutes')
    stance(p,21 if isKB else 17,target)
    sh=torso(p,up,forward,target)
    for s in SIDES:
        x=X*s;a=sh[s]
        if kind=='squat':
            center=p+up*54-forward*10
            w=center+x*39
            arm(a,hinge(a,w,-Y-Z*1.75),w,s,forward,target,X)
        elif kind=='goblet':
            center=p+up*43+forward*23
            w=center+x*8
            arm(a,hinge(a,w,-Z+x*.44),w,s,forward,target,X)
        else:
            w=a-Z*59+Y*(13-13*t)+x*(-13 if isKB else 3)
            center=w-X*w[0]
            arm(a,hinge(a,w,Y+x*.16),w,s,forward,target,X)
            if isLight:dumbbell(w,unit(X+Y*s*.49),9.4)
    if isKB:kettle(center)
    elif not isLight:bar(center,16)
    return v(1.18,.91,.52) if isSquat else (v(1.26,.96,.46) if isKB else v(1.58,-.53,.57))

def split(t,other):
    bench(v(0,-101,32),v(0,-55,32),59)
    p=v(0,-12*t,90-33*t)
    sh=torso(p,unit(Z+.16*Y),Y,'legs')
    for s in SIDES:
        a=p+X*s*9
        h=v(13,22,8) if s==1 else v(-12,-61,39)
        k=hinge(a,h,Y+X*.08*s,43,43)
        leg(a,k,h,s,Y,'legs',Y if s==1 else -Y,Z)
        neutral(sh,s)
    shade(v(13,27,1),16,27)
    return v(1.43,.69,.47)

def calf(t,other):
    ang=26*t
    f=rot(Y,-Z,ang);z=rot(Z,Y,ang)
    delta=Y*14+Z*8-(f*14+Z*8)
    root=v(0,0,92)+delta
    sh=torso(root,Z,Y,'calf')
    for s in SIDES:
        a=root+X*9*s;h=v(s*16,0,8)+delta
        leg(a,hinge(a,h,Y,43,43),h,s,Y,'calf',f,z)
        neutral(sh,s);shade(v(s*16,7,0),19,28)
    return v(1,-1,.26)

def floor_raise(t,other):
    p=v(0,0,12);sh=torso(p,-Y,Z,'core')
    for s in SIDES:
        a=p+s*10*X;theta=9+t*72
        k=a+rot(Y,Z,theta)*43;h=k+rot(Y,Z,theta-6)*43
        leg(a,k,h,s,Z,'core',rot(Z,-Y,theta-8),rot(Y,Z,theta-8))
        a=sh[s];e=a+Y*31-Z*6;w=e+Y*32-Z*2
        arm(a,e,w,s,Z,'none',flat=True)
    shade(v(0,-16,.3),51,100)
    return v(1.51,-.63,.65)

def bridge(t,other,kind):
    floor=kind=='bandGlute'
    z=12 if floor else 56
    a=v(0,-46,z)
    up=rot(-Y,Z,(-32 if floor else 32)*(1-t))
    f=rot(Z,Y,(-32 if floor else 32)*(1-t))
    if floor:
        a=v(0,-46,12)
        up=rot(-Y,-Z,t*32);f=rot(Z,-Y,t*32)
    else:bench(v(0,-89,45),v(0,-40,45),49)
    p=a-up*47
    if floor:
        # Pivot about the upper back, keeping the head above the floor.
        p+=Z*10*t
    sh=torso(p,up,f,'glutes')
    for s in SIDES:
        base=p+X*s*9;foot=v(s*19,40,8)
        k=hinge(base,foot,Z+X*s*.1,43,43)
        leg(base,k,foot,s,Y,'glutes')
        shade(foot+Y*6-Z*7,16,31)
        a=sh[s]
        if not floor:
            c=p+f*16
            w=c+X*s*6
            arm(a,hinge(a,w,X*s-Z*.35),w,s,f,'none',X)
        else:
            w=v(31*s,2,3)
            arm(a,hinge(a,w,X*s),w,s,f,'none',flat=True)
            b=mix(base,k,.72)
    if not floor:dumbbell(c,X,12)
    else:
        for i in [-1,1]:
            beam(b+Z*7*i-X*3,b+Z*7*i-X*2*b[0]+X*3,6,1.7,BAND,Y)
            beam(b+X*6*i-X*b[0]+X*b[0]*i-Z*7,b+X*6*i-X*b[0]+X*b[0]*i+Z*7,6,1.7,BAND,Y)
        shade(v(0,-27,1),54,94)
    return v(1.45,-.67,.66)

def machine_leg(t,other,kind):
    if kind=='legCurl':
        bench(v(0,-33,45),v(0,86,45),49)
        p=v(0,0,57);sh=torso(p,Y,-Z,'ham')
        for s in SIDES:
            a=p+X*s*9;k=a-Y*43
            h=k+rot(-Y,Z,2+86*t)*43
            leg(a,k,h,s,-Z,'ham',rot(-Z,-Y,86*t),rot(-Y,Z,86*t))
            a=sh[s];w=v(28*s,83,42)
            arm(a,hinge(a,w,-Z+X*s),w,s,-Z,'none',X)
            rod(w-X*8,w+X*8,1.7,rubber)
        mid=h-X*h[0]+rot(Z,Y,2+86*t)*9
        rod(mid-X*23,mid+X*23,6,pad)
        pivot=v(26,-43,57)
        beam(pivot,mid+X*26,5,4,steel)
        beam(pivot,v(26,-24,3),6,6,frame)
        rod(pivot-X*3,pivot+X*6,4,chrome)
        return v(1.51,-.9,.79)
    ext=kind=='extension'
    target='legs' if ext else 'ham'
    seat()
    sh=torso(v(0,0,55),unit(Z-.087*Y),Y,target)
    pivot=v(0,42,53)
    for s in SIDES:
        a=v(9*s,0,55);k=pivot+s*X*12
        direction=rot(-Z,Y,7+(78*(t if ext else 1-t)))
        h=k+direction*43
        leg(a,k,h,s,Y,target,rot(Y,Z,7+78*(t if ext else 1-t)),-direction)
        a=sh[s];w=v(24*s,14,51)
        arm(a,hinge(a,w,X*s-Y),w,s,Y,target,Y)
        rod(w-Y*12,w+Y*12,2,rubber)
        beam(w-Y*9,v(s*14,-3,37),4.6,4.6,steel)
    c=pivot+direction*35+rot(Y,Z,7+78*(t if ext else 1-t))*(9 if ext else -9)
    rod(c-X*23,c+X*23,6,pad)
    beam(pivot+X*26,c+X*26,4,4,steel)
    beam(pivot+X*26,v(26,14,4),6,5,frame)
    beam(v(26,14,4),v(-23,14,4),6,6,frame,Y)
    rod(pivot+X*24,pivot+X*30,5,frame)
    rod(pivot+X*30,pivot+X*41,2,chrome)
    if not ext:rod(v(-22,29,66),v(22,29,66),5,pad)
    return v(1.6,.9,.72) if ext else v(1.6,-.46,.28)

def back_support(t,other):
    # Hands on the front edge of the bench, feet fixed on the floor.
    bench(v(0,-48,44),v(0,0,44),69)
    p=v(0,13,57-19*t)
    sh=torso(p,unit(Z-.12*Y),Y,'triceps')
    for s in SIDES:
        a=sh[s];w=v(24*s,-3,47)
        arm(a,hinge(a,w,-Y+X*s*.17),w,s,Y,'triceps',flat=True)
        h=v(14*s,76,8);a=p+X*s*9
        leg(a,hinge(a,h,Z,43,43),h,s,Y,'none')
        shade(h+Y*7-Z*7,15,25)
    return v(1.4,-.86,.48)

def ground(t,other,kind):
    plank=kind=='plank';moving=kind=='mountain'
    base=v(0,-84,13)
    angle=(9.9+.13*t if plank else 22-19*t if not moving else 22)
    up=rot(Y,Z,angle);f=rot(-Z,Y,angle)
    p=base+up*85
    sh=torso(p,up,f,'chest' if kind=='pushup' else 'core')
    for s in SIDES:
        a=p+X*9*s
        h=base+X*s*11
        if moving and ((s==1)!=other):
            h=h+Y*70*t+Z*18*t
            k=hinge(a,h,-Z+X*s*.32*t,43,43)
        else:
            k=hinge(a,h,-Z,43,43)
        leg(a,k,h,s,-Z,'none',-Z,-Y)
        a=sh[s]
        if plank:
            e=v(21*s,47,5);w=e+Y*32
            arm(a,e,w,s,-Z,'none',X)
        else:
            w=v(s*27,41,3)
            arm(a,hinge(a,w,-Y+.61*X*s),w,s,-Z,'chest' if not moving else 'none',flat=True)
    shade(v(0,-6,1),69,129)
    return v(1.6,.67,.33) if kind!='pushup' else v(.95,1.46,.22)

def bird(t,other):
    p=v(0,0,53)
    sh=torso(p,unit(Y+.14*Z),-Z,'core')
    for s in SIDES:
        # Both halves pass through the very same four-point support pose.
        reach=t if (s==1)!=other else 0
        extend=t-reach
        a=sh[s]
        e=a+rot(-Z,Y,6+89*reach)*30
        w=e+rot(-Z,Y,2+91*reach)*26
        arm(a,e,w,s,-Z,'none',flat=True)
        a=p+X*s*9;k=a+rot(-Z,-Y,87*extend)*43
        h=k+rot(-Y,Z,2*extend)*43
        leg(a,k,h,s,Y,'none',-Y,Z)
    shade(v(0,9,1),54,100)
    return v(1.6,.66,.45)

def side_hold(t,other):
    u=rot(Y,Z,18.5+.13*t)
    f=X
    right=unit(cross(f,u))
    p=v(0,-80,13)+85*u
    sh=torso(p,u,f,'core')
    for s in SIDES:
        a=p+s*right*9
        k=a-42*u;h=k-43*u
        leg(a,k,h,s,X,'none',X,Y)
        a=sh[s]
        if s<0:
            e=v(0,46,4)
            arm(a,e,e+X*31,s,X,'none',Y)
        else:
            e=a+Z*31.6
            arm(a,e,e+Z*31,s,X,'core',Y)
    shade(v(0,-11,.3),48,111)
    return v(1.6,.33,.54)

def pallof(t,other):
    stance()
    sh=torso(v(0,0,92),Z,Y,'core')
    anchor=tower(v(-97,26,0),142)
    c=v(0,20+39*t,131)
    cable(anchor,c,X)
    for s in SIDES:
        a=sh[s];w=c+s*X*4
        arm(a,hinge(a,w,X*s-Z),w,s,Y,'none',X)
    return v(1,1.48,.69)

def bench_crunch(t,other):
    # Decline bench with separate knee and ankle bolsters.
    p=v(0,0,54)
    u=rot(-Y,-Z,11)
    f=rot(Z,-Y,11)
    bench(p+u*86-f*12,p-u*22-f*12,34)
    beam(v(0,5,4),v(0,54,4),7,7,frame)
    beam(v(-27,54,4),v(27,54,4),7,7,frame,Y)
    beam(v(0,54,4),v(0,54,66),6,6,frame)
    beam(v(0,58,66),v(0,29,66),6,6,frame)
    for y,z in [(29,66),(57,66)]:
        rod(v(-26,y,z),v(26,y,z),2,chrome)
        for s in SIDES:
            rod(v(s*3,y,z),v(s*25,y,z),6.6,pad)
            rod(v(s*25,y,z),v(s*25.7,y,z),5.8,rubber)
            rod(v(s*25.7,y,z),v(s*26.3,y,z),1.4,steel)
    for s in SIDES:
        hip=p+X*s*9
        knee=hip+v(3*s,28,33)
        ankle=knee+v(s,25,-35)
        leg(hip,knee,ankle,s,Z,'none',unit(Y*.8+Z*.6),unit(Z*.8-Y*.6))
    # Distribute spinal flexion over the trunk. Pelvis stays supported,
    # chest, shoulders and head move as a single unit above the bend.
    first=len(parts)
    shoulders=torso(p,u,f,'core')
    angle=math.radians(43*t)
    def curl(points,normals=None):
        if angle==0:return points
        z=(points-p)@u
        depth=(points-p)@f
        arc=np.clip(z-10,0,27)
        theta=angle*arc/27
        co,si=np.cos(theta),np.sin(theta)
        tail=z-10-arc
        dz=10+27/angle*si+tail*co-depth*si-z
        df=27/angle*(1-co)+tail*si+depth*(co-1)
        if normals is not None:
            nz,nf=normals@u,normals@f
            normals+=np.outer(nz*(co-1)-nf*si,u)+np.outer(nz*si+nf*(co-1),f)
        return points+np.outer(dz,u)+np.outer(df,f)
    for vertices,_ in parts[first:]:
        vertices[:,:3]=curl(vertices[:,:3],vertices[:,3:6])
    chest=rot(u,f,43*t)
    front=rot(f,-u,43*t)
    for s in SIDES:
        a=curl(shoulders[s][None,:])[0]
        w=a-X*s*31+front*(20+2*s)-chest*(4-3*s)
        e=hinge(a,w,front+X*s*.5-chest*.48)
        arm(a,e,w,s,front,'core')
    return v(1.75,-.50,.85)

def crunch(t,other):
    anchor=tower(v(0,68,0),163)
    p=v(0,-7,51)
    u=rot(Z,Y,16+44*t);front=rot(Y,-Z,16+44*t)
    sh=torso(p,u,front,'core')
    for s in SIDES:
        leg(p+X*s*9,v(11*s,0,9),v(11*s,-43,9),s,Y,'none',-Y,Z)
        a=sh[s];w=p+u*69+front*9+X*s*12
        arm(a,hinge(a,w,front+X*s*.32),w,s,front,'none',Y)
        rod(w,anchor,.9,black)
        ball(w,3.4,frame)
    shade(v(0,-12,.1),46,56)
    return SIDE

variants(squat_lift,'squat goblet rdl deadlift kettlebellDead')
variants(bridge,'thrust bandGlute')
variants(machine_leg,'legCurl extension')
variants(ground,'pushup plank mountain')
moves.update(split=split,calf=calf,raiseLeg=floor_raise,dip=back_support,birdDog=bird,sidePlank=side_hold,pallof=pallof,crunch=crunch)
moves['raise']=moves.pop('raiseLeg')
moves['benchCrunch']=bench_crunch
