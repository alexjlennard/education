#!/usr/bin/env python3
"""How each letter is written, as lists of points. Writes Meadow/Resources/strokes.json.

Letters live in a box 100 wide: tall letters start at y = 0, small ones at 40,
the writing line is at 100, and tails reach 140.
"""
import json, math

def A(cx,cy,rx,ry,a,b):
    n=max(6,int(abs(b-a)/6)); return [(cx+rx*math.cos(math.radians(a+(b-a)*i/n)),cy+ry*math.sin(math.radians(a+(b-a)*i/n))) for i in range(n+1)]
def L(*p): return list(p)
bowl=A(50,70,28,30,-45,-360)
arch=lambda x,rx,end=360: A(x+rx,66,rx,25,180,end)
LETTERS={
 "a":[bowl+L((78,42),(78,100))],
 "b":[L((24,2),(24,100),(24,70))+A(50,70,26,29,180,525)],
 "c":[A(52,70,28,30,-45,-315)],
 "d":[bowl+L((78,2),(78,100))],
 "e":[L((24,70),(77,70))+A(50,70,27,30,0,-318)],
 "f":[A(64,22,18,20,-40,-180)+L((46,100)),L((26,44),(68,44))],
 "g":[bowl+L((78,42),(78,114))+A(52,114,26,25,0,145)],
 "h":[L((24,2),(24,100),(24,66))+arch(24,26)+L((76,100))],
 "i":[L((50,42),(50,100)),L((50,18),(50,21))],
 "j":[L((58,42),(58,120))+A(40,120,18,19,0,130),L((58,18),(58,21))],
 "k":[L((26,2),(26,100)),L((72,42),(28,74),(76,100))],
 "l":[L((50,2),(50,100))],
 "m":[L((12,42),(12,100),(12,62))+A(31,62,19,21,180,360)+L((50,100),(50,62))+A(69,62,19,21,180,360)+L((88,100))],
 "n":[L((24,42),(24,100),(24,66))+arch(24,26)+L((76,100))],
 "o":[A(50,70,28,30,-60,-420)],
 "p":[L((24,42),(24,140),(24,70))+A(50,70,26,29,180,525)],
 "q":[bowl+L((78,42),(78,138),(90,128))],
 "r":[L((32,42),(32,100),(32,68))+A(56,68,24,26,180,310)],
 "s":[A(50,55,21,15,-25,-270)+A(50,85,23,15,-90,155)],
 "t":[L((46,12),(46,86))+A(60,86,14,14,180,60),L((26,42),(70,42))],
 "u":[L((24,42),(24,74))+A(50,74,26,26,180,0)+L((76,42),(76,100))],
 "v":[L((22,42),(50,100),(78,42))],
 "w":[L((10,42),(30,100),(50,48),(70,100),(90,42))],
 "x":[L((24,42),(76,100)),L((76,42),(24,100))],
 "y":[L((22,42),(50,98)),L((80,42),(38,140))],
 "z":[L((24,42),(76,42),(24,100),(78,100))],
}
def resample(p,step=3):
    out=[p[0]]; carry=0
    for (x0,y0),(x1,y1) in zip(p,p[1:]):
        d=math.hypot(x1-x0,y1-y0); t=step-carry
        while t<=d: out.append((x0+(x1-x0)*t/d,y0+(y1-y0)*t/d)); t+=step
        carry=d-(t-step)
    if math.dist(out[-1],p[-1])>.5: out.append(p[-1])
    return [[round(x,1),round(y,1)] for x,y in out]
if __name__=="__main__":
    json.dump({k:[resample(s) for s in v] for k,v in LETTERS.items()},open("Meadow/Resources/strokes.json","w"),separators=(",",":"))
    print(len(LETTERS),"letters")
