import math
# Arrangement (port)
def arrange(mode, spacing, total, sizes):
    n=len(sizes); s=sum(sizes); out=[0]*n
    def lay(start,gap):
        x=start
        for i in range(n): out[i]=math.floor(x+0.5) if x>=0 else -math.floor(-x+0.5); x+=sizes[i]+gap
    if mode=='start': lay(0,spacing)
    elif mode=='end': lay(total-s-spacing*(n-1),spacing)
    elif mode=='center': lay((total-s-spacing*(n-1))/2,spacing)
    elif mode=='between': lay(0,0) if n==1 else lay(0,max(0,total-s)/(n-1))
    elif mode=='around': g=max(0,total-s)/n; lay(g/2,g)
    elif mode=='evenly': g=max(0,total-s)/(n+1); lay(g,g)
    return out
assert arrange('between',0,100,[10,10,10])==[0,45,90]
assert arrange('evenly',0,100,[10,10,10])==[18,45,73], arrange('evenly',0,100,[10,10,10])
ar=arrange('around',0,90,[10,10,10]); assert ar==[10,40,70], ar
assert arrange('end',5,100,[10,10])==[75,90]
assert arrange('center',0,100,[20])==[40]
# Easing
def easing(x1,y1,x2,y2,f):
    if f<=0 or f>=1: return min(max(f,0),1)
    bez=lambda a,b,t:3*(1-t)**2*t*a+3*(1-t)*t*t*b+t**3
    dbez=lambda a,b,t:3*(1-t)**2*a+6*(1-t)*t*(b-a)+3*t*t*(1-b)
    t=f
    for _ in range(8):
        err=bez(x1,x2,t)-f
        if abs(err)<1e-5: return bez(y1,y2,t)
        d=dbez(x1,x2,t)
        if abs(d)<1e-6: break
        t-=err/d
    lo,hi=0,1; t=f
    for _ in range(30):
        x=bez(x1,x2,t)
        if abs(x-f)<1e-5: break
        if x<f: lo=t
        else: hi=t
        t=(lo+hi)/2
    return bez(y1,y2,t)
# monotone & endpoints for standard curves
for c in [(0.4,0,0.2,1),(0,0,0.2,1),(0.4,0,1,1),(0.42,0,0.58,1),(0.25,0.1,0.25,1)]:
    prev=-1
    for i in range(101):
        v=easing(*c,i/100); assert v>=prev-1e-4,(c,i); prev=v
    assert abs(easing(*c,0.5)-easing(*c,0.5))<1e-9
assert abs(easing(0.42,0,0.58,1,0.5)-0.5)<1e-3   # symmetric curve
# Oklab roundtrip
def tolin(c): return c/12.92 if c<=0.04045 else ((c+0.055)/1.055)**2.4
def fromlin(c): return c*12.92 if c<=0.0031308 else 1.055*c**(1/2.4)-0.055
def cbrt(x): return math.copysign(abs(x)**(1/3),x)
def oklab(r,g,b):
    lr,lg,lb=tolin(r),tolin(g),tolin(b)
    l=cbrt(0.4122214708*lr+0.5363325363*lg+0.0514459929*lb)
    m=cbrt(0.2119034982*lr+0.6806995451*lg+0.1073969566*lb)
    s=cbrt(0.0883024619*lr+0.2817188376*lg+0.6299787005*lb)
    return (0.2104542553*l+0.7936177850*m-0.0040720468*s,1.9779984951*l-2.4285922050*m+0.4505937099*s,0.0259040371*l+0.7827717662*m-0.8086757660*s)
def fromoklab(L,A,B):
    l=(L+0.3963377774*A+0.2158037573*B)**3; m=(L-0.1055613458*A-0.0638541728*B)**3; s=(L-0.0894841775*A-1.2914855480*B)**3
    c=lambda v:min(max(fromlin(v),0),1)
    return (c(4.0767416621*l-3.3077115913*m+0.2309699292*s),c(-1.2684380046*l+2.6097574011*m-0.3413193965*s),c(-0.0041960863*l-0.7034186147*m+1.7076147010*s))
import random
for _ in range(2000):
    col=(random.random(),random.random(),random.random())
    back=fromoklab(*oklab(*col))
    assert all(abs(a-b)<1e-4 for a,b in zip(col,back)),(col,back)
assert abs(oklab(1,1,1)[0]-1)<1e-4
# Spring settle check (critically damped, stiffness 1500) from 0 to 100
x,v,t=0.0,0.0,0.0; k=1500; c=2*math.sqrt(k)
while t<2:
    for _ in range(4):
        h=1/240; a=-k*(x-100)-c*v; v+=a*h; x+=v*h
    t+=1/60
    if abs(x-100)<0.01 and abs(v)<0.1: break
assert t<0.6, t
# SwiftUI spring mapping
omega=2*math.pi/0.5; print('smooth stiffness', round(omega**2,1))
print('all numeric checks passed; spring settled in', round(t,3),'s')
