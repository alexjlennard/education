#!/usr/bin/env python3
"""Writes all of Meadow's artwork: sprites, story backgrounds and the meadow itself.

Run from the repository root: python3 tools/make_art.py
"""
import inspect, json, math, pathlib, random, shutil, sys
sys.path.insert(0,str(pathlib.Path(__file__).parent))
import sprites as S
from sprites import *

OUT=pathlib.Path("Meadow/Assets.xcassets/Art")
WALKERS=("pig","cat","dog","hen","sheep","fox","yak","hedgehog","chick","rabbit")
SKIP={"limb","e","p","r","g","eye","smile","beast","bird","person","small","dots","wheel","whiskers"}

def sprites():
    out={}
    for name,f in inspect.getmembers(S,inspect.isfunction):
        if name in SKIP: continue
        out[name.rstrip("_")]=f()
        if "c" in inspect.signature(f).parameters and name not in("mat","carp"): out[name.rstrip("_")+"-asleep"]=f(True)
    for name in WALKERS:
        for frame,S.STEP in((1,1),(2,-1)): out[f"{name}-walk{frame}"]=getattr(S,name)()
    S.STEP=0
    out["bed-red"]=bed(DPINK)
    out["nap"]=g(cat(True),"translate(0 0)")+g(zzz(),"translate(6 -8) scale(.36)")
    return out

def svg(body,w=200,h=200): return f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">{body}</svg>\n'

# ---------- story backgrounds, 300 x 200, floor from y = 140 ----------
def hills(sky,far,mid,near,extra=""):
    return r(0,0,300,200,sky)+extra+p("M0 112 Q70 74 150 106 T300 96 L300 200 L0 200Z",far)+p("M0 134 Q90 108 170 130 T300 124 L300 200 L0 200Z",mid)+p("M0 156 Q120 140 300 152 L300 200 L0 200Z",near)
def cloud(x,y,s=1,c=WHITE): return g(e(0,0,24,10,c)+e(-10,-7,12,f=c)+e(8,-9,14,f=c),f"translate({x} {y}) scale({s})")
def tufts(seed,y0,y1,n,c,w=300):
    q=random.Random(seed); s=""
    for _ in range(n):
        x,y=q.uniform(4,w-4),q.uniform(y0,y1); s+=p(f"M{x:.0f} {y:.0f} q-1 -6 -4 -8 M{x:.0f} {y:.0f} q0 -7 1 -11 M{x:.0f} {y:.0f} q1 -6 5 -8",s=c,w=1.6)
    return s
def backgrounds():
    day=hills("#dfe9e6","#c9d6c3","#bccdb0","#adc29d",cloud(60,40)+cloud(220,56,.8))
    room=r(0,0,300,200,"#eee1cc")+"".join(r(x,0,9,146,"#e9dac2") for x in range(14,300,36))+r(0,144,300,56,"#cfb391")+r(0,140,300,7,CREAM)+r(204,22,62,66,CREAM,4)+r(210,28,50,54,"#d3e2e2",2)+r(233,28,4,54,CREAM)+r(210,53,50,4,CREAM)
    return {
     "bg-field":day+tufts(1,160,196,16,GREEN),
     "bg-room":room,
     "bg-pond":day+e(170,176,138,20,"#9dbcc4")+e(150,172,80,7,LBLUE)+tufts(2,150,160,8,DGREEN)+p("M22 184 L22 134 M34 186 L36 142 M286 176 L284 132",s=DGREEN,w=3)+e(22,130,4,11,BROWN)+e(36,138,4,11,BROWN)+e(284,128,4,11,BROWN),
     "bg-fog":hills("#d9dfdb","#cfd8cd","#c5d0c0","#b7c5ae")+e(170,176,138,20,"#adc3c7")+"".join(p(f"M{a} {y} L{b} {y}",s="#eef0ea",w=13) for a,b,y in((20,120,66),(90,230,90),(170,290,60),(10,90,112),(200,280,118))),
     "bg-hill":r(0,0,300,200,"#dfe9e6")+cloud(60,44)+p("M0 200 Q60 150 150 96 Q220 60 300 120 L300 200Z","#adc29d")+p("M0 200 Q80 170 130 200Z","#c3d2b3")+tufts(3,150,194,12,GREEN),
     "bg-rain":hills("#c9d3d3","#b9c6b9","#adbda6","#9fb394")+"".join(p(f"M{x} {y} l-3 11",s="#f0f5f3",w=2) for x,y in[(random.Random(i).uniform(5,295),random.Random(i+99).uniform(5,140)) for i in range(34)]),
     "bg-sunset":hills("#eccfb4","#d5b9a0","#b9b192","#9fa988",e(150,96,34,f="#e0a071")),
     "bg-night":hills("#5d6f7e","#566b6c","#4d6560","#445b54",e(238,42,20,f=CREAM)+"".join(e(x,y,1.8,f=CREAM) for x,y in((30,30),(74,58),(120,24),(168,50),(196,22),(278,70),(50,84)))),
     "bg-nightroom":r(0,0,300,200,"#8b93a0")+"".join(r(x,0,9,146,"#858d9a") for x in range(14,300,36))+r(0,144,300,56,"#7a7672")+r(0,140,300,7,"#a4a9b0")+r(204,22,62,66,"#a4a9b0",4)+r(210,28,50,54,"#4d5d70",2)+e(242,48,10,f=CREAM)+r(233,28,4,54,"#a4a9b0"),
     "bg-beach":r(0,0,300,200,"#dfe9e6")+cloud(80,36)+r(0,92,300,50,"#9dbcc4")+p("M0 110 q15 -7 30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0 t30 0",s=LBLUE,w=3)+p("M0 138 Q80 126 160 138 T300 134 L300 200 L0 200Z","#ead9ae"),
     "bg-road":day+r(0,166,300,34,"#b9b2a4")+p("M10 184 L50 184 M80 184 L120 184 M150 184 L190 184 M220 184 L260 184",s=CREAM,w=4),
     "bg-tent":r(0,0,300,200,"#e6cf93")+p("M150 -20 L-30 200 L0 200 L150 10 L300 200 L330 200Z",DYELLOW)+p("M0 160 Q150 146 300 160 L300 200 L0 200Z","#c9ad72"),
    }

# ---------- the meadow, 2600 x 1000, in two layers ----------
def meadow_far():
    s=p("M0 420 Q200 300 420 390 T820 360 T1240 390 T1640 340 T2060 390 T2600 350 L2600 1000 L0 1000Z","#cdd9cc")
    q=random.Random(5)
    for i in range(26):
        x=40+i*100+q.uniform(-30,30); y=398+q.uniform(-14,18); h=q.uniform(26,52)
        s+=r(round(x-2),round(y),5,16,"#a99c88")+e(round(x),round(y-h*.4),round(h*.44),round(h*.62),q.choice(["#b3c5b0","#a9bda9","#bccbb3"]))
    return s
def meadow_near():
    q=random.Random(11)
    s=p("M0 520 Q300 420 640 500 T1300 480 T1960 500 T2600 460 L2600 1000 L0 1000Z","#c0d0b2")
    s+=p("M0 640 Q260 560 700 630 T1500 600 T2600 620 L2600 1000 L0 1000Z","#b2c6a2")
    s+=p("M0 830 Q400 770 900 830 T1800 810 T2600 830 L2600 1000 L0 1000Z","#a5bc94")
    # path
    s+=p("M-20 760 C240 640 420 860 660 760 S1040 640 1240 700 S1560 860 1840 760 S2280 640 2620 740 L2620 800 C2280 710 2100 760 1860 830 S1500 900 1230 768 S900 760 680 830 S260 730 -20 830Z","#dccbaa")
    # pond
    s+=e(1290,590,190,46,"#d6c8a4")+e(1290,586,178,40,"#9dbcc4")+e(1250,578,90,12,LBLUE)+e(1370,596,40,7,LBLUE)
    for x,y in((1130,586),(1146,604),(1452,592),(1436,570)): s+=p(f"M{x} {y} l0 -66",s=DGREEN,w=5)+e(x,y-70,7,17,BROWN)
    for x,y in((1330,600),(1210,602)): s+=p(f"M{x-22} {y} a22 9 0 1 0 44 0 l-18 -2Z",GREEN)
    # trees and fence
    for x,y,k in((90,560,1.25),(560,516,.95),(1010,520,1.05),(1660,528,1.2),(2130,522,1.0),(2520,520,1.3)): s+=g(tree(),f"translate({x-100*k} {y-190*k}) scale({k})")
    for x in range(1760,2080,46): s+=r(x,520,10,56,CREAM,4)
    s+=r(1748,532,338,8,CREAM,4)+r(1748,553,338,8,CREAM,4)
    # house
    s+=r(300,430,130,96,CREAM)+p("M284 434 L365 366 L446 434Z",DPINK)+r(350,470,32,56,BROWN,4)+r(314,454,26,26,LBLUE,3)+r(394,454,26,26,LBLUE,3)+r(404,372,16,34,DPINK)
    for _ in range(150):
        x=q.uniform(0,2600); y=q.choice([q.uniform(560,690),q.uniform(850,985)])
        if abs(x-1290)<210 and y<650: continue
        k=1+(y-560)/300; s+=p(f"M{x:.0f} {y:.0f} q{-2*k:.0f} {-8*k:.0f} {-7*k:.0f} {-12*k:.0f} M{x:.0f} {y:.0f} l{k:.0f} {-16*k:.0f} M{x:.0f} {y:.0f} q{2*k:.0f} {-8*k:.0f} {8*k:.0f} {-11*k:.0f}",s=q.choice([GREEN,"#91ab86"]),w=round(2.2*k,1))
    for _ in range(46):
        x=q.uniform(0,2600); y=q.uniform(860,985); s+=e(round(x),round(y),4,f=q.choice([CREAM,"#ead9ae","#dcb9ae"]))
    for x,y,k in((520,880,1),(980,900,1.3),(1700,900,1.1),(2340,880,1.2)): s+=e(x,y,26*k,14*k,"#b7b8ae")+e(x+26*k,y+5,15*k,9*k,"#a5a79d")
    return s

# ---------- plants: parts with a time to grow, drawn by PlantView.swift ----------
class Plant:
    """Units: 200 wide, 240 tall, soil line at y = 225. t is (start, end) of growth."""
    def __init__(s,name,colors): s.name=name; s.colors=colors; s.parts=[]
    def stem(s,x0,y0,x1,y1,bend=0,w=6,c="stem",t=(0,.5)):
        mx,my=(x0+x1)/2+bend,(y0+y1)/2; s.parts.append(dict(k="stem",x=x0,y=y0,l=0,w=w,a=0,c=c,t=t,q=[mx,my,x1,y1])); return s
    def add(s,k,x,y,a,l,w,c,t): s.parts.append(dict(k=k,x=round(x,1),y=round(y,1),a=round(a,1),l=round(l,1),w=round(w,1),c=c,t=[round(t[0],3),round(t[1],3)])); return s
    def leaf(s,x,y,a,l=40,w=16,c="leaf",t=(.25,.6)): return s.add("leaf",x,y,a,l,w,c,t)
    def disc(s,x,y,d,c,t=(.7,1)): return s.add("disc",x,y,0,d,d,c,t)
    def ring(s,x,y,n,l,w,c="bloom",t=(.66,.95),k="petal",a0=0,spread=360):
        for i in range(n): s.add(k,x,y,a0+spread*i/n,l,w,c,(t[0]+.05*i/n,t[1]))
        return s
R3=[["#d9a59a","#c58a80"],["#e6cb82","#cfac5c"],["#b0a4c8","#8f82ad"]]
W3=[["#fbf6ea","#e6dcc6"],["#ecc3ba","#d9a59a"],["#b9cdd6","#94b0bd"]]
B3=[["#8fa9c9","#6f8cb0"],["#b0a4c8","#8f82ad"],["#dba9b6","#c48b9b"]]
F3=[["#c96f60","#ab5548"],["#e0a05f","#c78343"],["#e3c56f","#c9a64c"]]
def plants():
    L=[]
    def P(n,c): q=Plant(n,c); L.append(q); return q
    q=P("daisy",W3).stem(100,225,102,92,-8).leaf(98,205,-62,46).leaf(99,196,58,44).leaf(98,160,-50,30,12,t=(.35,.7)); q.leaf(100,222,-80,44,17).leaf(100,222,78,42,17,"leafDark").ring(102,92,13,35,14,"bloomDark",a0=14).ring(102,92,13,36,15)
    q.disc(102,92,26,"#e3c56f"); q.stem(100,225,140,140,6,5,t=(.2,.6)).ring(140,140,11,23,10,t=(.75,1)).disc(140,140,16,"#e3c56f",(.8,1))
    q.stem(100,225,62,150,-8,4,t=(.25,.65)).ring(62,150,10,18,9,t=(.78,1)).disc(62,150,13,"#e3c56f",(.82,1))
    q=P("tulip",R3).stem(100,225,100,96,4,7).leaf(98,222,-24,98,25).leaf(102,222,22,88,24,"leafDark").leaf(101,224,-52,54,17,"leafDark",t=(.3,.65)).leaf(101,224,48,60,18,t=(.3,.65))
    for a,c in((-9,"bloomDark"),(10,"bloomDark"),(-22,"bloomDark"),(22,"bloomDark"),(0,"bloom")): q.add("petal",100,104,a,56 if abs(a)>5 else 53,32,c,(.6,1))
    q=P("poppy",F3).stem(100,225,92,86,10,5).stem(100,225,142,126,0,4,t=(.2,.6)).leaf(99,214,-70,44,15).leaf(101,206,64,46,15).leaf(98,186,-46,38,12)
    q.ring(92,86,5,42,44,"bloomDark",a0=36).ring(92,86,5,36,36).disc(92,86,20,INK); q.ring(142,126,5,26,27,t=(.75,1)).disc(142,126,12,INK,(.85,1))
    q=P("mushroom",F3).stem(100,225,100,130,3,24,"#f3e9d5",(0,.55)).stem(146,225,144,178,2,14,"#f3e9d5",(.3,.7)).stem(58,225,60,190,-2,11,"#f3e9d5",(.4,.75))
    q.add("cap",100,140,0,62,118,"bloom",(.3,.9)).add("cap",144,184,0,34,62,"bloomDark",(.55,1)).add("cap",60,196,0,26,46,"bloomDark",(.6,1))
    for x,y,d in((76,116,14),(104,98,18),(130,120,12),(146,168,9),(58,184,8)): q.disc(x,y,d,CREAM,(.8,1))
    q=P("sunflower",[["#e6c464","#d0a645"],["#e0a05f","#c78343"],["#efe0a8","#dcc67e"]]).stem(100,225,100,66,-6,8)
    for x,y,a,l in((98,200,-66,56),(99,186,62,56),(97,150,-54,46),(98,136,54,44)): q.leaf(x,y,a,l,28,t=(.2+(200-y)/300,.6+(200-y)/300))
    q.ring(100,66,14,50,18,"bloomDark").ring(100,66,14,43,16,a0=12).disc(100,66,48,DBROWN,(.6,1)).disc(100,66,28,BROWN,(.75,1))
    q=P("bluebell",B3).leaf(98,222,-34,90,12).leaf(102,222,36,84,12,"leafDark")
    q.stem(100,225,128,84,-26,6)
    for i,(x,y) in enumerate(((101,146),(104,126),(110,108),(119,94),(130,86))): q.add("bell",x,y,176+(-1)**i*28,27,22,"bloom" if i%2 else "bloomDark",(.55+i*.06,.75+i*.06))
    q=P("lavender",[B3[1],B3[0],B3[2]])
    for j,(x,y,b) in enumerate(((62,100,-8),(100,72,2),(138,98,8),(82,120,-3),(120,118,4))):
        q.stem(100,225,x,y,b,4,t=(.05*j,.5+.05*j))
        for i in range(7):
            for s_ in(-1,1): q.add("petal",x+(100-x)*.012*i*2,y+i*8,s_*42,13,9,"bloom" if (i+j)%2 else "bloomDark",(.55+.03*(6-i)+.02*j,.75+.03*(6-i)+.02*j))
    for a in(-62,-38,40,64): q.leaf(100,223,a,50,9)
    q=P("strawberry",F3)
    for x,y,b in((56,150,-14),(144,146,14),(100,120,2)):
        q.stem(100,225,x,y,b,5,t=(0,.45))
        for a in(-62,0,62): q.leaf(x,y,a,42,30,"leaf" if a else "leafDark",(.3,.65))
    for x,y in((66,186),(132,190),(100,172)): q.stem(100,215,x,y-12,(x-100)*.3,3,t=(.45,.6)).add("berry",x,y-14,180,34,30,"bloom",(.65,.95)).ring(x,y-13,5,11,6,"leafDark",(.7,.95),"leaf",-60,150)
    q=P("allium",[B3[1],R3[0],W3[0]]).leaf(98,222,-40,70,14).leaf(102,222,40,66,14,"leafDark").stem(100,225,100,88,3,6)
    q.disc(100,74,60,"bloomDark",(.55,.9))
    for i in range(34):
        z=i*2.4; d=5.6*math.sqrt(i); q.ring(100+d*math.cos(z)*1.1,74+d*math.sin(z)*1.1,1,13,9,"bloom",(.62+i*.006,.8+i*.006),a0=math.degrees(z)+90)
    q=P("fern",[["#8fb086","#6f9470"],["#a9b97c","#8a9a5e"],["#8db3a2","#6b9382"]])
    for j,(a,l) in enumerate(((-58,120),(58,116),(-30,146),(32,142),(0,160))):
        q0=math.radians(a); ex=100+l*math.sin(q0); ey=225-l*math.cos(q0)
        q.stem(100,225,ex,ey,-a*.18,4,"bloomDark",(.06*j,.6+.06*j))
        for i in range(2,13):
            u=i/13; mx,my=(100+ex)/2-a*.18,(225+ey)/2; x=(1-u)**2*100+2*u*(1-u)*mx+u*u*ex; y=(1-u)**2*225+2*u*(1-u)*my+u*u*ey
            for s_ in(-1,1): q.leaf(x,y,a+s_*62,30*(1-u)+9,9,"bloom",(.15+.06*j+u*.45,.4+.06*j+u*.36))
    q=P("snowdrop",[W3[0],W3[2],W3[1]])
    for j,(x,y,b) in enumerate(((66,118,-22),(100,94,-12),(142,112,14))):
        q.stem(100,225,x,y,b,5,t=(.05*j,.5+.05*j))
        for a in(152,208,180): q.add("petal",x,y,a,36,17,"bloom" if a!=180 else "bloomDark",(.6+.05*j,.9+.05*j))
        q.disc(x,y,12,"leafDark",(.55,.8))
    for a in(-30,-14,20,34): q.leaf(100,223,a,86,11,"leaf")
    q=P("tomato",F3).stem(100,225,100,64,5,6)
    for x,y,a in((100,190,-68),(101,176,66),(102,146,-60),(102,128,62),(101,98,-52),(100,84,50)): q.leaf(x,y,a,54,26,"leaf" if a<0 else "leafDark",(.15+(190-y)/260,.45+(190-y)/260))
    for x,y,d in((68,180,34),(136,170,36),(72,130,30),(130,116,28),(98,152,30)): q.disc(x,y,d,"bloom",(.7,1)).ring(x,y-d*.42,4,10,5,"leafDark",(.75,1),"leaf",-80,215)
    q=P("cornflower",[B3[0],B3[2],B3[1]])
    for j,(x,y,b) in enumerate(((100,78,-6),(58,122,-10),(144,116,10))):
        q.stem(100,225,x,y,b,5,t=(.06*j,.5+.06*j)).ring(x,y,12,34-j*4,15,"bloomDark",(.6,.95)).ring(x,y,9,22-j*2,11,"bloom",(.7,1),a0=14).disc(x,y,13,"#6f6592",(.75,1))
    for a in(-66,-44,46,68): q.leaf(100,216,a,58,8)
    q=P("foxglove",[R3[0],W3[0],R3[2]]).stem(100,225,100,40,3,7)
    for a in(-72,-46,46,72): q.leaf(100,222,a,60,24)
    for i in range(9):
        y=172-i*15; q.add("bell",100,y,132 if i%2 else -132,36-i*2.4,26-i*1.8,"bloom" if i%2 else "bloomDark",(.4+i*.05,.6+i*.05))
    q=P("rose",[R3[0],R3[1],W3[0]])
    for x,y,b in((100,70,6),(56,112,-8),(146,108,8),(76,150,-4),(126,154,4)): q.stem(100,225,x,y,b,6,DGREEN)
    q.disc(100,130,96,"leafDark",(.3,.75)).disc(62,146,64,"leaf",(.3,.75)).disc(140,144,66,"leaf",(.35,.8)).disc(100,96,62,"leaf",(.4,.8))
    for x,y,d in((100,82,40),(60,116,36),(142,112,36),(84,150,32),(128,158,34)): q.disc(x,y,d,"bloomDark",(.65,.95)).ring(x,y,5,d*.46,d*.44,"bloom",(.7,1)).disc(x,y,d*.32,"bloomDark",(.8,1))
    q=P("pumpkin",[F3[1],F3[2],W3[0]]).stem(100,222,30,196,-10,5,t=(0,.4)).stem(100,222,172,190,10,5,t=(.05,.45))
    for x,y,a,l in((38,196,-30,46),(62,204,8,44),(164,194,28,48),(140,204,-10,42),(178,196,70,34)): q.leaf(x,y,a,l,42,"leaf" if a>0 else "leafDark",(.25,.65))
    for dx,w,c in((-34,50,"bloomDark"),(34,50,"bloomDark"),(-18,52,"bloom"),(18,52,"bloom"),(0,44,"bloomDark")): q.add("oval",100+dx,224,0,86,w,c,(.45,1))
    q.stem(100,142,108,122,-2,10,DGREEN,(.45,1))
    q=P("dandelion",[["#fbf6ea","#e6dcc6"],["#ecc873","#d3a94c"],W3[2]]).stem(100,225,104,88,-10,5).stem(100,225,56,140,-6,4,t=(.15,.6))
    for a in(-76,-52,54,76): q.leaf(100,223,a,58,15)
    for x,y,n,l,t0 in((104,88,26,40,.6),(56,140,18,24,.72)):
        for i in range(n):
            a=i*360/n; q.stem(x,y,x+l*math.sin(math.radians(a)),y-l*math.cos(math.radians(a)),0,1.6,"bloomDark",(t0,t0+.2)).disc(x+l*math.sin(math.radians(a)),y-l*math.cos(math.radians(a)),9,"bloom",(t0+.12,t0+.28))
            if i%2: q.disc(x+l*.62*math.sin(math.radians(a)),y-l*.62*math.cos(math.radians(a)),7,"bloom",(t0+.1,t0+.26))
        q.disc(x,y,11,TAN,(t0,t0+.2))
    q=P("lily",[W3[1],F3[1],W3[0]]).stem(100,225,96,80,-6,6).stem(98,150,144,112,2,4,t=(.4,.65))
    for y,a in((204,-68),(196,66),(176,-58),(164,56),(140,-52)): q.leaf(99,y,a,56,14,t=(.2+(204-y)/300,.55+(204-y)/300))
    for x,y,l in((96,80,54),(144,112,34)): q.ring(x,y,6,l,l*.4,"bloomDark",(.6,.95),"leaf",30).ring(x,y,6,l*.9,l*.3,"bloom",(.65,1),"leaf",30).ring(x,y,6,l*.36,3,"#b07a4a",(.8,1),"leaf",0).disc(x,y,l*.16,"#e3c56f",(.85,1))
    q=P("blueberry",[["#7f94b8","#64799e"],F3[0],B3[1]])
    for x,y,b in((58,104,-6),(100,76,4),(144,100,8)): q.stem(100,225,x,y,b,7,BROWN)
    q.disc(66,122,74,"leafDark",(.25,.7)).disc(136,120,76,"leafDark",(.25,.7)).disc(100,96,80,"leaf",(.3,.75)).disc(100,146,70,"leaf",(.3,.75))
    for i in range(20):
        z=i*2.4; d=13.2*math.sqrt(i); q.disc(100+d*math.cos(z),118+d*math.sin(z)*.8,14,"bloom" if i%3 else "bloomDark",(.6+i*.01,.8+i*.01))
    q=P("apple tree",[F3[0],F3[2],["#a9bd78","#8a9f5c"]]).stem(100,225,100,110,3,22,BROWN,(0,.5)).stem(100,150,58,104,-4,10,BROWN,(.25,.55)).stem(100,140,146,98,4,10,BROWN,(.25,.55))
    q.disc(56,96,76,"leafDark",(.35,.75)).disc(146,94,78,"leafDark",(.35,.75)).disc(100,64,92,"leaf",(.4,.8)).disc(100,108,74,"leaf",(.4,.8)).disc(76,56,40,"#a9c09a",(.5,.85))
    for x,y in((50,92),(84,70),(122,50),(150,88),(104,106),(66,120),(134,120),(98,34)): q.disc(x,y,20,"bloom",(.72,.95)).leaf(x,y-8,30,11,6,"leafDark",(.78,1))
    return L

def on_stem(q,u):
    mx,my,x1,y1=q["q"]; return (1-u)**2*q["x"]+2*u*(1-u)*mx+u*u*x1,(1-u)**2*q["y"]+2*u*(1-u)*my+u*u*y1
def is_stem(q): return q["k"]=="stem" and q["w"]>=2.5
def join(plant):
    """Says what each part grows on, so leaves and flowers ride up as the stem gets longer.
    on is a stem and how far along it (0 to 1), or -1 for the soil. head marks a flower's
    petals, and its first petal carries the bud: how long and when it opens."""
    parts=plant.parts; puff=plant.name in("dandelion","allium")
    for i,q in enumerate(parts):
        q["on"]=[-1,0]
        if is_stem(q) and q["y"]>=214: continue
        best=26
        for j,s_ in enumerate(parts):
            if not is_stem(s_) or j==i or (is_stem(q) and j>i): continue
            for n in range(41):
                x,y=on_stem(s_,n/40); d=math.hypot(q["x"]-x,q["y"]-y)
                # Florets of a round head belong to the tip, not to the stem behind them.
                if puff and q["k"]!="leaf": d=d*.4 if n==40 else 99
                if d<best-.01: best=d; q["on"]=[j,n/40]
        if best==26 and plant.name!="pumpkin":
            # The leafy top of a bush sits on a stem's tip. Fruit hangs beside the nearest part of a stem.
            best=99; leafy=q["k"]=="disc" and q["w"]>=38
            for j,s_ in enumerate(parts):
                for n in range(41) if is_stem(s_) and not leafy else [40] if is_stem(s_) else []:
                    x,y=on_stem(s_,n/40); d=math.hypot(q["x"]-x,q["y"]-y)
                    if d<best: best=d; q["on"]=[j,n/40]
    heads={}
    for q in parts:
        if q["k"]=="petal" or (q["k"]=="leaf" and q["c"].startswith("bloom") and plant.name!="fern"): heads.setdefault((q["x"],q["y"]),[]).append(q)
    for (x,y),ring in heads.items():
        if len(ring)<6 and not (len(ring)==5 and plant.name in("rose","poppy")): continue
        ring[0]["bud"]=[max(q["l"] for q in ring),min(q["t"][0] for q in ring)]
        for q in parts:
            if (q["x"],q["y"])==(x,y) and not is_stem(q) and not (plant.name=="rose" and q["w"]>40): q["head"]=True
    return parts

# Where each lesson's plant and visitor live, in meadow units.
VISITORS=[("snail",.42),("bee",.38),("ant",.4),("butterfly",.42),("pig",.62),("cat",.52),("dog",.6),("duck",.42),("hen",.52),("frog",.36),
 ("sheep",.68),("rabbit",.52),("fox",.6),("yak",.8),("hedgehog",.46),("crab",.46),("chick",.42),("moth",.36),("swan",.5),("owl",.5)]
POND={"duck":(1236,592),"frog":(1334,606),"swan":(1392,588)}
def path_middle(x):
    pts=[(-20,795),(240,675),(420,895),(660,795),(900,695),(1040,675),(1235,734),(1430,793),(1560,895),(1850,795),(2140,695),(2280,675),(2620,770)]
    best=None
    for i in range(0,12,3):
        for j in range(101):
            u=j/100; c=[(1-u)**3,3*u*(1-u)**2,3*u*u*(1-u),u**3]
            px=sum(a*q[0] for a,q in zip(c,pts[i:i+4])); py=sum(a*q[1] for a,q in zip(c,pts[i:i+4]))
            if best is None or abs(px-x)<best[0]: best=(abs(px-x),py)
    return best[1]
def spots():
    out=[]
    for i,(name,size) in enumerate(VISITORS):
        x=120+i*124; mid=path_middle(x)
        if i%2: y,k=max(mid-58,664),.8
        else: y,k=min(max(mid+150,890),955),1.12
        air=name in("bee","butterfly","moth"); vx,vy=POND.get(name,(x+(66 if i%4<2 else -62)*k,y+14 if air else y-8))
        out.append(dict(x=x,y=round(y),scale=k,visitor=dict(art=name,x=round(vx),y=round(vy-(150*k if air else 0)),size=round(200*size*(.85 if name in POND else k)))))
    return out

NAMED={"leaf":"#8fab84","leafDark":"#6c8d6e","stem":"#6c8d6e"}
def part_svg(q,growth,colors):
    col=lambda c:{"bloom":colors[0],"bloomDark":colors[1],**NAMED}.get(c,c)
    out=""
    for a in q.parts:
        t=max(0,min(1,(growth-a["t"][0])/(a["t"][1]-a["t"][0])));
        if t<=0: continue
        t=1-(1-t)**3; c=col(a["c"])
        if a["k"]=="stem":
            x0,y0=a["x"],a["y"]; mx,my,x1,y1=a["q"]; ax,ay=x0+(mx-x0)*t,y0+(my-y0)*t; bx,by=mx+(x1-mx)*t,my+(y1-my)*t
            out+=p(f"M{x0} {y0} Q{ax:.1f} {ay:.1f} {ax+(bx-ax)*t:.1f} {ay+(by-ay)*t:.1f}",s=c,w=a["w"]*(.5+.5*t)); continue
        l,w=a["l"]*t,a["w"]*t/2
        d={"leaf":f"M0 0 C{-w*1.3:.1f} {-l*.35:.1f} {-w*.9:.1f} {-l*.75:.1f} 0 {-l:.1f} C{w*.9:.1f} {-l*.75:.1f} {w*1.3:.1f} {-l*.35:.1f} 0 0Z",
           "petal":f"M0 0 C{-w*.7:.1f} {-l*.2:.1f} {-w*1.5:.1f} {-l:.1f} 0 {-l:.1f} C{w*1.5:.1f} {-l:.1f} {w*.7:.1f} {-l*.2:.1f} 0 0Z",
           "bell":f"M0 0 C{-w*1.2:.1f} {-l*.1:.1f} {-w*.7:.1f} {-l*.7:.1f} {-w*1.1:.1f} {-l:.1f} Q{-w*.5:.1f} {-l*.88:.1f} 0 {-l:.1f} Q{w*.5:.1f} {-l*.88:.1f} {w*1.1:.1f} {-l:.1f} C{w*.7:.1f} {-l*.7:.1f} {w*1.2:.1f} {-l*.1:.1f} 0 0Z",
           "berry":f"M0 0 C{-w*1.5:.1f} {-l*.05:.1f} {-w*.9:.1f} {-l*.8:.1f} 0 {-l:.1f} C{w*.9:.1f} {-l*.8:.1f} {w*1.5:.1f} {-l*.05:.1f} 0 0Z",
           "cap":f"M{-w:.1f} 0 C{-w:.1f} {-l*1.3:.1f} {w:.1f} {-l*1.3:.1f} {w:.1f} 0 Q0 {l*.2:.1f} {-w:.1f} 0Z"}.get(a["k"])
        if a["k"]=="disc": b=e(0,0,round(w,1),f=c)
        elif a["k"]=="oval": b=e(0,round(-l/2,1),round(w,1),round(l/2,1),c)
        else: b=p(d,c)
        out+=g(b,f'translate({a["x"]} {a["y"]}) rotate({a["a"]})')
    return out

def write():
    if OUT.exists(): shutil.rmtree(OUT)
    OUT.mkdir(parents=True); (OUT/"Contents.json").write_text('{"info":{"author":"xcode","version":1},"properties":{"provides-namespace":true}}\n')
    def asset(name,data):
        d=OUT/f"{name}.imageset"; d.mkdir(); (d/f"{name}.svg").write_text(data)
        (d/"Contents.json").write_text(json.dumps({"images":[{"filename":f"{name}.svg","idiom":"universal"}],"info":{"author":"xcode","version":1},"properties":{"preserves-vector-representation":True}},indent=1)+"\n")
    sp=sprites()
    for n,b in sp.items(): asset(n,svg(b))
    for n,b in backgrounds().items(): asset(n,svg(b,300,200))
    asset("meadow-far",svg(meadow_far(),2600,1000)); asset("meadow-near",svg(meadow_near(),2600,1000))
    pl=[dict(name=q.name,colors=q.colors,parts=join(q),spot=s) for q,s in zip(plants(),spots())]
    pathlib.Path("Meadow/Resources/plants.json").write_text(json.dumps(pl,separators=(",",":"))+"\n")
    print(len(sp),"sprites,",len(pl),"plants")
if __name__=="__main__": write()
