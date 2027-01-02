from anatomy import *
from pathlib import Path
import sys,time

def bench_press(t,other=False):
    bench(v(0,-88,46),v(0,15,46))
    center=v(0,0,57)
    shoulders=torso(center,-Y,Z,'chest')
    for s in (-1,1):
        a=shoulders[s]
        u=rot(Z,unit(X*s*.81+Y*.586),10+93*t)
        e=a+u*31.6
        wrist=e+rot(Z,-X*s,4-2*t)*32
        handle=unit(X+Y*s*.18)
        arm(a,e,wrist,s,Z,'chest',handle)
        dumbbell(wrist,handle,11.65)
        ankle=v(s*25,45,8)
        leg(v(s*9,0,56),v(s*23,41,51),ankle,s,Z,'chest',unit(Y+X*s*.2))
        shade(ankle+Y*6-Z*7,17,31)
    return v(1.03,-.86,.89)

from exercises import pull,press,row,legs,bug
poses=dict(bench=bench_press,pull=pull,press=press,row=row,legs=legs,bug=bug)

from floorwork import moves
poses.update(moves)

views=dict(bench=v(.4,1.6,1.25),pull=v(1.48,-.52,.25),row=v(1.65,-.48,.9),press=v(.06,1.7,.21),legs=v(1.7,.48,.71),bug=v(1.33,.95,1.52))
views.update(isoPulldown=v(1.48,1.08,.46),benchCrunch=v(1.6,.50,.29))
def setup(name,alt=False):
    action=poses[name]
    bounds=[]
    for other in ([False,True] if name in ('bug','birdDog','mountain') else [False]):
        for t in [0,.25,.5,.75,1]:
            clear()
            base=action(t,other)
            cam=camera(views[name] if alt else base)
            bounds.append(limits(cam))
    low=np.min(bounds,axis=0)[0];high=np.max(bounds,axis=0)[1]
    center=(low+high)/2
    span=max((high-low)*[1,8/7])*1.065
    return cam,center,span

def atlas(name,quick=False,alt=False):
    output=Path('assets/anatomy')
    tmp=Path('build/studio');tmp.mkdir(exist_ok=True,parents=True)
    start=time.time();action=poses[name]
    view=setup(name,alt)
    nx,ny=(8,9) if name in ('bug','birdDog','mountain') else (6,6)
    width=448 if name not in ('bench','pull','row','press','legs') else 576
    height=width*7//8
    renderer=Studio(width*2,height*2)
    sheet=Image.new('RGBA',(nx*width,ny*height))
    thumb=256 if name in ('bench','pull','row','press','legs','bug') else 224
    th=thumb*7//8
    small=Image.new('RGBA',(nx*thumb,ny*th))
    for i in ([0,18,35] if quick else range(nx*ny)):
        clear();action((i%36)/35,i>=36)
        frame=renderer.render(*view).resize((width,height),Image.Resampling.LANCZOS)
        if not alt and i in (0,18,35,71):frame.save(tmp/f'{name}{i}.png')
        sheet.paste(frame,(i%nx*width,i//nx*height))
        small.paste(frame.resize((thumb,th),Image.Resampling.LANCZOS),(i%nx*thumb,i//nx*th))
    if alt and not quick:
        sheet.save(output/f'{name}_alt.webp',quality=85,method=4)
    elif not quick:
        sheet.save(output/f'{name}.webp',quality=85,method=4)
        small.save(output/f'{name}_sm.webp',quality=87,method=4)
    print(name,'%.2fs'%(time.time()-start),flush=True)

if __name__=='__main__':
    for name in sys.argv[1:]:
        if name in ('--quick','--alt'):continue
        if '--alt' in sys.argv and name not in views:raise ValueError(name)
        atlas(name,'--quick' in sys.argv,'--alt' in sys.argv)







