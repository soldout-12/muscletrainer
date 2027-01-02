"""Validate the joint paths used by the production atlas generator."""

import numpy as np
import build
import exercises, strength, floorwork, anatomy
from render import clear

def validate(name,motion):
    # Intercept the joint chains entering the actual geometry builder.
    modules=[build,exercises,strength,floorwork,anatomy]
    saved={(m,key):getattr(m,key) for m in modules for key in ('arm','leg','dumbbell','loft','rod','ball','beam','shade','muscle') if hasattr(m,key)}
    alternating=name in ('bug','birdDog','mountain')
    poses={}
    def arm(a,e,w,s,*args,**kwargs):poses['arm',s]=np.array([a,e,w])
    def leg(a,k,h,s,*args,**kwargs):poses['leg',s]=np.array([a,k,h])
    def weight(center,*args,**kwargs):poses['weights'].append(center)
    def skip(*args,**kwargs):pass
    for m,key in saved:
        setattr(m,key,dict(arm=arm,leg=leg,dumbbell=weight).get(key,skip))
    reference=None
    try:
        for index in range(72 if alternating else 36):
            poses={'weights':[]}
            clear()
            view=motion(index%36/35,index>=36)
            if reference is None:reference=poses
            for key in [('leg',1),('leg',-1),('arm',1),('arm',-1)]:
                def lengths(chain):return np.linalg.norm(np.diff(chain,axis=0),axis=1)
                assert np.isfinite(poses[key]).all()
                tolerance=.4 if name in ('plank','sidePlank') else 1.e-6
                np.testing.assert_allclose(lengths(poses[key]),lengths(reference[key]),atol=tolerance,err_msg=f'{name} {key} {index}')
                if key[0]=='leg' and not alternating and name not in ('legs','calf','raise','legCurl','extension','assisted','hangRaise','sidePlank','dip'):
                    np.testing.assert_allclose(poses[key][-1],reference[key][-1])
                if alternating and index in (0,36):
                    np.testing.assert_allclose(poses[key],reference[key])
            for center in poses['weights']:
                offset=min(np.linalg.norm(center-poses['arm',s][-1]) for s in [-1,1])
                assert offset <= dict(thrust=6.01,wristCurl=8.01).get(name,1e-5),(name,index,offset)
            if name=='isoPulldown':
                for s in (-1,1):
                    a,e,w=poses['arm',s]
                    np.testing.assert_allclose(np.linalg.norm(w-[30*s,-49,134]),68)
                    if index==35:
                        assert e[2]<a[2] and reference['arm',s][-1,2]-w[2]>50
            if name=='benchCrunch':
                for s in (-1,1):
                    np.testing.assert_allclose(poses['leg',s],reference['leg',s])
                    if index==35:
                        assert poses['arm',s][0,2]-reference['arm',s][0,2]>15
            if name=='uprightRow':
                assert len(poses['weights'])==2
                for s in (-1,1):
                    a,e,w=poses['arm',s]
                    assert w[2]<e[2]<a[2] and s*e[0]>s*w[0]
                    if index==35:
                        assert e[2]>a[2]-10 and w[2]-reference['arm',s][-1,2]>40
            if name=='pull':
                delta=poses['arm',1][-1]-poses['arm',-1][-1]
                np.testing.assert_allclose(delta,reference['arm',1][-1]-reference['arm',-1][-1])
            if name=='legs':
                p,k,f=poses['leg',1]
                if index==35:
                    angle=np.degrees(np.arccos((p-k)@(f-k)/(43*43)))
                    assert abs(angle-90)<3
                assert np.linalg.norm(f-p)<86
        print(name,'OK')
    finally:
        for (module,key),fn in saved.items():setattr(module,key,fn)

if __name__=='__main__':
    for name,motion in build.poses.items():validate(name,motion)

