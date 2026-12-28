from anatomy import *

def hinge(a,w,hint,l1=31.6,l2=32):
    d=w-a; length=np.linalg.norm(d)
    assert abs(l1-l2)<length<l1+l2,(a,w,length)
    x=d/length
    dx=(l1*l1-l2*l2+length*length)/(2*length)
    return a+dx*x+unit(hint-x*(hint@x))*math.sqrt(l1*l1-dx*dx)

def seated_legs():
    for s in [-1,1]:
        ankle=v(23*s,46,8)
        leg(v(9*s,0,55),v(20*s,42,51),ankle,s,Z,'none',unit(Y+X*s*.21))
        shade(ankle+Y*6-Z*7,16,27)

def seat(back=True):
    bench(v(0,-15,44),v(0,31,44))
    if back:
        beam(v(0,-16,34),v(0,-22,109),7,5,steel)
        beam(v(0,-14.8,47),v(0,-20.1,111),30,8,pad)
        beam(v(0,-10.8,47),v(0,-16,111),29,1.3,rubber)
        rod(v(-18,-13,39),v(18,-13,39),2.1,chrome)
        rod(v(0,-18,94),v(0,-36,2),5,frame)
        beam(v(-28,-36,3),v(28,-36,3),6,6,frame,Y)
        shade(v(0,-27,1),46,26)

def press(t,other=False):
    seat()
    up=unit(Z-.087*Y)
    sh=torso(v(0,0,55),up,Y,'shoulder')
    seated_legs()
    for s in [-1,1]:
        lateral=unit(X*s+.36*Y)
        a=sh[s]
        e=a+31.6*rot(lateral,Z,-9+86*t)
        w=e+32*rot(Z,-s*X,3+8*t)
        handle=unit(X-Y*s*.18)
        arm(a,e,w,s,Y,'shoulder',handle,normal=unit(X*s*.36-Y))
        dumbbell(w,handle,10.2)
    return v(.67,1.32,.45)

def pull(t,other=False):
    seat(False);seated_legs()
    # Twin guide rods and cable stack in front, wide overhead boom.
    for s in (-1,1):
        beam(v(17*s,55,3),v(17*s,55,181),5.4,6,steel)
        beam(v(17*s,-15,3),v(17*s,69,3),5.8,6,frame)
        beam(v(17*s,58,3.4),v(17*s,67,3.4),7,7,rubber)
        rod(v(7*s,55,6),v(7*s,55,171),1.3,chrome)
        beam(v(0,25,34),v(0,25,66),5,5,frame)
        rod(v(s*3,25,66),v(s*25,25,66),5.7,pad)
        shade(v(s*17,42,2),16,52)
    beam(v(-20,55,178),v(20,55,178),6,7,frame,Y)
    beam(v(0,57,179),v(0,7,179),7,5.5,steel)
    beam(v(0,11,180),v(0,6,180),7.5,6,rubber)
    for i in range(16):
        z=9+3.6*i+(29*t if i>=10 else 0)
        beam(v(-13,55,z),v(13,55,z),10,3.24,pad,Y)
    for y in (14,55):
        rod(v(-4,y,175),v(4,y,175),4.1,frame)
        rod(v(-4.7,y,175),v(4.7,y,175),1.5,chrome)
    rod(v(0,55,64+29*t),v(0,55,175),.58,black)
    rod(v(0,55,175),v(0,14,175),.58,black)
    up=unit(Z-.125*Y)
    sh=torso(v(0,0,55),up,Y,'back')
    center=v(0,14,162.7-56.7*t)
    rod(v(0,14,175),center,.55,black)
    rod(center,center+Z*4,1.72,chrome)
    ball(center+Z*5,2.2,rubber)
    rod(center-X*32,center+X*32,1.6,chrome)
    for s in (-1,1):
        axis=unit(X*s-.32*Z)
        base=center+s*32*X
        rod(base-axis,base+axis*20,1.86,rubber)
        rod(base+axis*19,base+axis*21,2.05,steel)
        w=base+axis*10
        a=sh[s]
        e=hinge(a,w,X*s*.70-Z-.56*Y)
        arm(a,e,w,s,Y,'back',axis)
    return v(.78,-1.5,.44)

def row(t,other=False):
    bench(v(-17,-42,46),v(-17,86,46))
    sh=torso(v(0,0,94),unit(Y+.105*Z),-Z,'back')
    leg(v(-9,0,94),v(-15,1,51),v(-16,-40,53),-1,Y,'back',Z,-Y)
    leg(v(9,0,94),v(23,-4,53),v(34,-19,8),1,Y,'back',unit(Y+.16*X))
    shade(v(34,-13,1),18,31)
    a=sh[-1];w=v(-20,81,48.5)
    arm(a,hinge(a,w,-X*.42-Y,30,31),w,-1,-Z,'back',flat=True)
    a=sh[1]
    # Sweep elbow back alongside the rib cage, wrist under the elbow.
    e=a+31.6*rot(-Z,unit(-Y+X*.19),6+106*t)
    w=e+32*rot(-Z,Y,2+5*t)
    axis=unit(Y+X*.05)
    arm(a,e,w,1,-Z,'back',axis);dumbbell(w,axis,12)
    return v(1.28,.89,.68)

def bug(t,other=False):
    up=-Y
    sh=torso(v(0,0,11.8),up,Z,'core')
    shade(v(0,-31,.25),51,96)
    for s in (-1,1):
        a=sh[s]
        amt=t if ((s==1) != other) else 0
        legamt=t-amt
        # Opposite arm/leg travel in sagittal planes. The resting pair stays still.
        e=a+31.6*rot(Z,-Y,amt*78+1)
        w=e+31*rot(Z,-Y,amt*77-3)
        arm(a,e,w,s,Z,'core',X)
        start=v(9*s,0,11.8)
        k=start+43*rot(Z,Y,legamt*78)
        h=k+43*rot(Y,-Z,legamt*7)
        leg(start,k,h,s,Z,'core',rot(Z,Y,7),rot(Y,-Z,7))
    return v(1.5,-.51,.68)

def legs(t,other=False):
    # 45 degree sled: seat and rails share a fixed basis. Solve knees from
    # the two ankle attachments on the travelling plate.
    u=unit(Z-Y);drive=unit(Y+Z)
    hip=v(0,0,52)
    sh=torso(hip,u,drive,'legs')
    base=hip-drive*15
    beam(base-u*10,base+u*86,37,8,pad)
    beam(base-u*10-drive*6,base+u*83-drive*6,28,4,frame)
    beam(base-u*5,base+drive*44-u*5,40,8,pad)
    foot=hip+drive*(84-23*t)
    plate=foot+drive*10+u*6
    beam(plate-u*23,plate+u*23,63,5,frame)
    for i in range(-5,6):
        a=plate+u*(i*3.9)-drive*2.74
        rod(a-X*30,a+X*30,.55,steel)
    for s in [-1,1]:
        x=s*X
        bar=hip+36*x-26*u
        end=bar+drive*120
        bot=bar-u*0-drive*16
        rod(bot,end,2.4,chrome)
        beam(bot-u*6,end-u*6,5.5,6,steel)
        beam(end-drive*4,end+drive,7,8,rubber)
        front=end-drive*13-u*6
        beam(front,front*[1,1,0]+Z*3,5,6,frame)
        rear=v(s*36,-54,3.6)
        beam(rear,front*[1,1,0]+Z*3.6,6,7,frame)
        shade(v(36*s,19,.7),17,145)
        beam(rear,base+u*57+x*14-drive*6,5,6,steel)
        beam(v(36*s,8,4),hip+x*20-u*11,5,5,steel)
        rod(bot,bot+drive*10,3.1,frame)
        mount=foot+36*x-26*u
        rod(mount-drive*13,mount+drive*12,4.25,frame)
        beam(mount,plate+x*28,5,6,steel)
        hub=mount+u*7
        rod(hub,hub+x*30,2.75,chrome)
        for i in range(2):
            off=hub+x*(5+5*i)
            rod(off,off+x*4.65,17,rubber)
            rod(off+x*4.62,off+x*4.86,14.8,rim)
            rod(off+x*4.8,off+x*5,12,rubber)
        rod(hub+14.8*x,hub+16*x,4.5,chrome)
        a=hip+x*9;h=foot+x*13
        k=hinge(a,h,u+.1*x,43,43)
        leg(a,k,h,s,drive,'legs',u,-drive)
        wrist=hip+x*24-u*6+drive*5
        rod(wrist-Z*14,wrist+Z*9,1.8,rubber)
        rod(wrist-Z*14,wrist-Z*14-x*7,1.8,frame)
        arm(sh[s],hinge(sh[s],wrist,-drive+.5*x),wrist,s,drive,'legs',Z)
    beam(v(-39,-54,3.5),v(39,-54,3.5),7,7,frame,Y)
    return v(1.68,-.85,.46)

