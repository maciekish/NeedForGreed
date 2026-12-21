"""Build the small cast-gold die directly as a WoW BGRA texture."""
from math import hypot
from pathlib import Path
from struct import pack


def mix(a,b,t):
    t = min(1,max(0,t))
    return tuple(x+(y-x)*t for x,y in zip(a,b))


def color(x,y):
    # Rotate the whole jewel, then project into local face coordinates.
    x,y = .978*x-.208*y,.208*x+.978*y+12
    u,v = x/94+(y-8)/55, -x/94+(y-8)/55
    if u>=0 and v>=0:
        hi,lo,pips = (255,255,221),(255,178,42),[(.5,.5)]
    else:
        right = x>0
        u,v = abs(x)/47,(8-y+abs(x)*.585)/43
        if right:
            hi,lo = (248,151,28),(121,39,14)
            pips = [(.24,.25),(.76,.25),(.24,.75),(.76,.75)]
        else:
            hi,lo = (255,235,132),(218,102,10)
            pips = [(.24,.24),(.76,.24),(.24,.76),(.76,.76),(.5,.5)]
    edge = min(u,v,1-u,1-v)
    rim = min(49-abs(x),66-y-.585*abs(x),38+y-.585*abs(x))
    ink = (48,16,34)
    gold = (255,211,90)
    if edge>=0:
        face = mix(hi,lo,.22*u+.8*v)
        if edge<.04:
            return (255,247,180) if min(u,v)<.04 else (157,66,8)
        for a,b in pips:
            r = hypot(u-a,v-b)
            if r < (.20 if len(pips)==1 else .109):
                return (102,26,43) if r<.063 else ink
            if hypot(u-a,v-b-.025)<(.22 if len(pips)==1 else .12):
                return (255,246,181)
        return face
    if rim>-1:
        return ink
    # Two glints remain distinct even on a 31-unit drawer icon.
    for cx,cy,r in [(-39,51,16),(43,-16,13)]:
        a,b=abs(x-cx),abs(y-cy)
        if a+b<r and (a+2)*(b+2)<r*2.3:
            return (255,255,221) if a+b<r*.6 else gold
    return None


data = bytearray(pack('<BBB5x4xHHBB',0,0,2,128,128,32,8))
for y in range(128):
    for x in range(128):
        samples = [color(x-64+(i+.5)/4,64-y-(j+.5)/4) for i in range(4) for j in range(4)]
        rgb = [p for p in samples if p]
        if rgb:
            data.extend(round(sum(ch)/len(rgb)) for ch in reversed(list(zip(*rgb))))
            data.append(round(255*len(rgb)/16))
        else:
            data.extend(bytes(4))
(Path(__file__).resolve().parents[1]/'NeedForGreed'/'Dice.tga').write_bytes(data)
