"""P2 pose library. Rigid lengths and anchors, same cm scale as the first six."""
from exercises import *
from functools import partial

SIDES=(-1,1)
FRONT=v(.85,1.32,.52)
SIDE=v(1.46,.65,.48)
BACK=v(1.25,-.92,.62)
BAND=(.18,.42,.52,3)

def tower(o,height=167,low=False):
    for s in SIDES:
        x=o+s*X*10
        beam(x,x+Z*height,4,5,steel)
        rod(x-X*s*4,x-X*s*4+Z*(height-5),1,chrome)
        beam(x-Y*14+Z*2,x+Y*15+Z*2,5,4,frame)
    for j in range(9):
        c=o+Z*(6+3.7*j)
        beam(c-X*8,c+X*8,9,3,pad,Y)
    beam(o-X*12+Z*height,o+X*12+Z*height,7,5,frame,Y)
    c=o+Z*(9 if low else height-6)
    rod(c-X*3,c+X*3,4.3,frame)
    rod(c-X*4,c+X*4,1.6,chrome)
    shade(o,29,31)
    return c

def cable(anchor,w,axis=X):
    rod(anchor,w,.6,black)
    rod(w-axis*8,w+axis*8,1.68,rubber)
    ball(w+unit(anchor-w)*6,2,steel)

def bar(center,size=16):
    rod(center-X*91,center+X*91,1.62,chrome)
    for s in SIDES:
        d=s*X
        rod(center+d*60,center+d*92,2.65,steel)
        for i in range(2):
            c=center+d*(64+5*i)
            rod(c,c+d*4.85,size,rubber)
            rod(c+d*4.8,c+d*5,size*.86,rim)
        rod(center+d*74,center+d*77,4,chrome)

def kettle(c):
    for s in SIDES:
        rod(c+X*s*10,c+X*s*8-Z*13,1.83,rubber)
    rod(c-X*10,c+X*10,1.86,rubber)
    ball(c-Z*19,10.4,frame)
    rod(c-Z*28,c-Z*29,6.4,rubber)
    rod(c-Z*19+Y*10,c-Z*19+Y*10.3,3,steel)

def stance(p=v(0,0,92),spread=17,target='none',lift=0):
    for s in SIDES:
        a=p+s*X*9;h=v(spread*s,0,8)+Z*lift
        k=hinge(a,h,Y+X*s*.2,43,43)
        leg(a,k,h,s,Y,target,unit(Y+X*s*.15))
        shade(v(spread*s,4,1),19,34)

def neutral(sh,s,target='none'):
    a=sh[s];d=unit(-Z+X*s*.15)
    arm(a,a+31.6*d,a+62*d+Y*8.5,s,Y,target,Y)

def fly(t,other,kind):
    rear=kind in ('reverseFly','bandPull')
    seated=kind in ('pecDeck','machineChest','reverseFly')
    target='shoulder' if rear else 'chest'
    p=v(0,0,55 if seated else 92)
    if seated:
        seat(kind!='reverseFly');seated_legs()
        if rear:
            beam(v(0,16,44),v(0,16,100),21,6,pad)
        mast=v(0,43 if rear else -43,3)
        beam(mast,mast+Z*121,8,9,frame)
        beam(mast-Y*25,mast+Y*25,37,5,steel)
    else:stance()
    sh=torso(p,Z,Y,target)
    for s in SIDES:
        a=sh[s]
        if kind=='machineChest':
            w=v(s*(33-10*t),20+41*t,98+4*t)
            e=hinge(a,w,X*s-Y-Z*.65)
            pivot=v(37*s,-21,122)
            beam(v(0,-43,119),pivot,5,5,steel)
            rod(pivot,w-X*s*9,2.5,frame)
            rod(w-X*s*11,w+X*s*9,2,rubber)
            arm(a,e,w,s,Y,target,X)
        else:
            amount=1-t if rear else t
            z=unit(Y-Z*(.08 if seated else .14))
            direction=rot(X*s,z,8+84*amount)
            e=a+direction*31.6
            w=e+rot(X*s,z,29+87*amount)*32
            arm(a,e,w,s,Y,target,Z)
            if kind=='bandPull':
                if s==1:rod(w,w-X*2*w[0],1.3,BAND)
            elif kind=='cableFly':
                anchor=tower(v(95*s,-37,0),153)
                cable(anchor,w,Z)
            else:
                pivot=v(s*13,0,127)
                beam(mast+Z*119,pivot,5,4,steel)
                rod(pivot,w+Z*22,2.5,steel)
                rod(w+Z*22,w-Z*10,2,frame)
                rod(w+Z*9,w-Z*9,2.5,rubber)
    return BACK if rear else v(.58,1.5,.62)

def horizontal(t,other,kind):
    incline=kind=='incline'
    angle=32 if incline else 0
    up=rot(-Y,Z,angle);f=rot(Z,Y,angle)
    p=v(0,0,56)
    if incline:
        bench(v(0,-12,45),v(0,22,45))
        beam(p-f*15,p+up*88-f*15,31,8,pad)
        beam(p+up*66-f*19,v(0,-62,3),7,7,frame)
        beam(v(-30,-62,3),v(30,-62,3),5,6,steel,Y)
    else:bench(v(0,-88,45),v(0,15,45))
    sh=torso(p,up,f,'chest')
    seated_legs()
    for s in SIDES:
        a=sh[s];w=a+Z*(61-38*t)+X*s*(15 if not incline else 4+17*t)+Y*(2+7*t)
        e=hinge(a,w,X*s+Y*.68)
        arm(a,e,w,s,f,'chest',X)
        if incline:dumbbell(w,X,11)
    if not incline:bar(w-X*w[0],13)
    return v(1.16,-.86,.74) if not incline else v(1.18,.98,.85)

def curls(t,other,kind):
    down=kind in ('pushdown','singleDown')
    target='triceps' if down or kind=='overhead' else ('forearm' if kind=='reverseCurl' else 'biceps')
    if kind=='hammer':
        p=v(0,0,55);seat();seated_legs()
    else:
        p=v(0,0,92);stance()
    if kind in ('cableCurl','pushdown','singleDown','overhead'):
        anchor=tower(v(0,-67 if kind=='overhead' else 72,0),175,kind in ('cableCurl','overhead'))
    sh=torso(p,Z,Y,target)
    for s in SIDES:
        a=sh[s]
        if kind=='singleDown' and s<0:
            neutral(sh,s);continue
        if kind=='overhead':
            e=a+unit(Z+.15*Y)*31.6
            w=e+rot(-Y,Z,-36+113*t)*32
        else:
            e=a+unit(-Z+X*s*.17+Y*.08)*31.6
            w=e+rot(Y,-Z,-12+91*t if down else 76-133*t)*32
        axis=unit(rot(Y,Z,14+133*t) if kind=='hammer' else X)
        arm(a,e,w,s,Y,target,axis)
        if kind in ('hammer','curl','reverseCurl'):
            dumbbell(w,axis,9.1)
        elif kind=='singleDown':cable(anchor,w)
    if kind in ('cableCurl','pushdown','overhead'):
        c=w-X*w[0]
        rod(c-X*31,c+X*31,1.8,frame)
        rod(anchor,c,.78,black)
        ball(c,2.7,steel)
    return v(1.42,-.83,.41) if kind=='overhead' else v(1.45,.99,.41) if down else SIDE

def wrist(t,other):
    seat(False);seated_legs()
    sh=torso(v(0,0,55),unit(Z+Y*.40),Y,'none')
    for s in SIDES:
        a=sh[s];e=a-31.6*Z
        j=e+Y*25-Z*4
        w=j+rot(Y,Z,-44+92*t)*8
        arm(a,e,j,s,Y,'forearm',X)
        rod(j,w,3.55,skin);ball(w,4.1,fiber)
        dumbbell(w,X,6.5)
    return v(1.48,.87,.82)

def lateral(t,other,kind):
    stance()
    sh=torso(v(0,0,92),Z,Y,'shoulder')
    if kind=='cableLateral':
        anchor=tower(v(-63,10,0),98,True)
    for s in SIDES:
        a=sh[s]
        if kind=='cableLateral' and s==-1:
            neutral(sh,s);continue
        axis=unit(X*s+Y*.24)
        e=a+rot(-Z,axis,9+78*t)*31.6
        w=e+rot(-Z,axis,2+76*t)*32
        arm(a,e,w,s,Y,'shoulder',Y,normal=unit(.24*X*s-Y))
        if kind=='cableLateral':cable(anchor,w,Y)
        else:dumbbell(w,Y,8.8)
    return v(.54,1.56,.53)

def upright_row(t,other):
    stance(spread=16)
    sh=torso(v(0,0,92),Z,Y,'shoulder')
    for s in SIDES:
        a=sh[s]
        # Track the weights just in front of the thighs and rib cage. Solve
        # outward for the elbows, keeping both segments at their rest lengths.
        w=v(s*(20+5*t),22+5*t,82+42*t)
        e=hinge(a,w,s*X+Y*(-.24+.37*t))
        handle=unit(X+s*t*(.43*Y-.24*Z))
        arm(a,e,w,s,Y,'shoulder',handle,normal=-Y)
        dumbbell(w,handle,7.8)
    return v(.47,1.65,.32)

def iso_pulldown(t,other):
    seat(False)
    seated_legs()
    sh=torso(v(0,0,55),unit(Z-.10*Y),Y,'back')
    beam(v(-57,-49,4),v(57,-49,4),7,7,frame,Y)
    beam(v(0,-49,4),v(0,22,4),7,7,frame)
    beam(v(0,25,36),v(0,25,66),5,6,steel)
    rod(v(-27,25,66),v(27,25,66),2,chrome)
    for s in SIDES:
        out=X*s
        rod(v(s*3,25,66),v(s*26,25,66),5.8,pad)
        base=v(56*s,-49,4)
        pivot=v(56*s,-49,134)
        beam(base-Y*28,base+Y*85,7,7,frame)
        beam(base,pivot,6,7,steel)
        beam(base+Y*38,base+Z*54,5,6,frame)
        shade(base+Y*20,17,75)
        # Each handle and counter-side plate rotate on their own fixed axle.
        axis=rot(Y,Z,24-46*t)
        end=pivot+axis*68
        load=pivot-axis*33
        beam(load,end,5.5,6,frame)
        rod(pivot-out*4,pivot+out*4,5,black)
        rod(pivot+out*4,pivot+out*5,2.6,chrome)
        rod(load,load+out*23,2.4,chrome)
        rod(load+out*4,load+out*9,17,rubber)
        rod(load+out*9,load+out*10,14,rim)
        rod(load+out*10,load+out*11,5,steel)
        w=end-out*26
        rod(end,w-out*9,1.65,chrome)
        rod(w-out*8,w+out*8,1.93,rubber)
        a=sh[s]
        e=hinge(a,w,out*.54-Z-.44*Y)
        arm(a,e,w,s,Y,'back',X)
    return v(.12,-1.7,.37)

def standing_press(t,other):
    stance()
    sh=torso(v(0,0,92),unit(Z-.09*Y),Y,'shoulder')
    c=v(0,17-16*t,145+57*t)
    bar(c,11)
    for s in SIDES:
        a=sh[s];w=c+s*X*28
        arm(a,hinge(a,w,X*s*.83+Y*.25-Z),w,s,Y,'shoulder',X)
    return FRONT

def face(t,other,kind):
    stance()
    sh=torso(v(0,0,92),Z,Y,'shoulder' if kind=='facePull' else 'back')
    anchor=tower(v(0,99,0),168)
    for s in SIDES:
        a=sh[s]
        if kind=='facePull':
            w=v(s*(11+17*t),60-47*t,148+5*t)
            e=hinge(a,w,X*s-Z*.23)
            arm(a,e,w,s,Y,'shoulder',Z)
            cable(anchor,w,Z)
        else:
            e=a+rot(Y,-Z,-15+83*t)*31.6
            w=e+rot(Y,-Z,-25+85*t)*32
            arm(a,e,w,s,Y,'back',X)
    if kind!='facePull':
        c=w-X*w[0]
        rod(c-X*28,c+X*28,1.84,frame)
        rod(anchor,c,.7,black)
    return v(1.38,-.84,.56)

def rows(t,other,kind):
    if kind=='barRow':
        p=v(0,-17,82)
        stance(p)
        up=unit(Y+.68*Z);front=unit(Y*.68-Z)
        sh=torso(p,up,front,'back')
    else:
        support=kind=='supportedRow'
        seat(False);seated_legs()
        up=unit(Z+.18*Y) if support else Z;front=unit(Y-.18*Z) if support else Y
        sh=torso(v(0,0,55),up,front,'back')
        if support:
            beam(v(0,20,62),v(0,26,104),22,7,pad)
            beam(v(0,26,63),v(0,34,3),6,6,steel)
            beam(v(-27,34,3),v(27,34,3),6,5,frame,Y)
        elif kind=='cableRow':
            anchor=tower(v(0,100,0),84)
        else:
            beam(v(0,99,4),v(0,99,96),5,5,frame)
            beam(v(-25,99,3),v(25,99,3),8,6,steel,Y)
            anchor=v(0,99,82)
    for s in SIDES:
        a=sh[s]
        if kind=='barRow':
            w=a+v(s*6,-2-20*t,-62+39*t)
            e=hinge(a,w,X*s*.27-Y+Z*.68)
            arm(a,e,w,s,front,'back',X)
        else:
            w=a+v(s*2,58-44*t,-20)
            e=hinge(a,w,X*s*.35-Y*.3-Z)
            arm(a,e,w,s,front,'back',Z)
            if support:
                pivot=v(s*26,52,5)
                rod(pivot,w-Z*6,2.65,steel)
                rod(w-Z*10,w+Z*10,2.25,rubber)
                beam(v(s*26,25,3),pivot,5,6,frame)
            elif kind=='bandRow':rod(anchor,w,1.1,BAND)
            else:cable(anchor,w,Z)
    if kind=='barRow':bar(w-X*w[0],15)
    return v(1.5,-.68,.61)

def hang(t,other,kind):
    assisted=kind=='assisted'
    c=v(0,0,225)
    for s in SIDES:
        x=X*s*56
        beam(x,x+Z*224,6,7,steel)
        beam(x-Y*43+Z*3,x+Y*43+Z*3,6,6,frame)
        shade(x,18,68)
    rod(c-X*60,c+X*60,2.4,frame)
    p=v(0,-8,116+46*t if assisted else 116)
    sh=torso(p,unit(Z-Y*.025),Y,'back' if assisted else 'core')
    for s in SIDES:
        a=sh[s];w=c+X*s*36
        arm(a,hinge(a,w,X*s*.8-Y*.42-Z),w,s,Y,'back',X)
        hip=p+X*s*9
        if assisted:
            k=hip-Z*43;h=k-Y*43
            leg(hip,k,h,s,Y,'none',Z,-Y)
        else:
            k=hip+rot(-Z,Y,4+t*84)*43
            h=k+rot(-Z,Y,t*84)*43
            leg(hip,k,h,s,Y,'none',rot(Y,Z,t*84),rot(Z,-Y,t*84))
    if assisted:
        beam(p-Z*52-Y*24,p-Z*52+Y*12,42,8,pad)
        beam(v(0,-13,0),p-Z*54,10,10,steel)
    return v(.9,-1.36,.37) if assisted else v(.94,1.33,.28)

moves={}
def variants(fn,names):
    for name in names.split():moves[name]=partial(fn,kind=name)
variants(fly,'machineChest cableFly pecDeck reverseFly bandPull')
variants(horizontal,'incline barBench')
variants(curls,'curl hammer cableCurl pushdown singleDown overhead reverseCurl')
variants(lateral,'lateral cableLateral')
variants(face,'facePull straightDown')
variants(rows,'supportedRow cableRow barRow bandRow')
variants(hang,'assisted hangRaise')
moves.update(wristCurl=wrist,standingPress=standing_press,uprightRow=upright_row,
             isoPulldown=iso_pulldown)

