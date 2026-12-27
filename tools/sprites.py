"""Every character and object in Meadow, drawn as small paper-cut SVGs.

Each function returns SVG markup in a 200 x 200 box, standing on y = 190.
`python3 tools/make_art.py` writes them into the asset catalog.
"""
import math

INK="#3a4541"; CREAM="#f7f0e0"; WHITE="#fffaf0"; BROWN="#9a7355"; DBROWN="#6f5341"; TAN="#cfae87"
ORANGE="#d08a5a"; DORANGE="#b5703f"; RED="#c0695c"; DRED="#a05247"; PINK="#e3b0a6"; DPINK="#cf9188"
YELLOW="#e6c878"; DYELLOW="#cfa954"; GREEN="#7f9c78"; DGREEN="#5a7a60"; LGREEN="#b5c79f"
BLUE="#8fb0bd"; DBLUE="#5f8496"; LBLUE="#c4d8dc"; LILAC="#a79bc0"; DLILAC="#83769f"
GREY="#b3b5ae"; DGREY="#767d78"; SKIN="#e6bb98"; SKIN2="#b98562"

def e(cx,cy,rx,ry=None,f=INK,rot=0,o=1):
    t=f' transform="rotate({rot} {cx} {cy})"' if rot else ""
    a=f' fill-opacity="{o}"' if o!=1 else ""
    return f'<ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry or rx}" fill="{f}"{a}{t}/>'
def p(d,f="none",s=None,w=0,o=1):
    st=f' stroke="{s}" stroke-width="{w}" stroke-linecap="round" stroke-linejoin="round"' if s else ""
    a=f' fill-opacity="{o}"' if o!=1 else ""
    return f'<path d="{d}" fill="{f}"{a}{st}/>'
def r(x,y,w,h,f,rx=0,rot=0):
    t=f' transform="rotate({rot} {x+w/2} {y+h/2})"' if rot else ""
    return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="{rx}" fill="{f}"{t}/>'
def g(body,t): return f'<g transform="{t}">{body}</g>'
# Set to 1 or -1 while drawing an animal in the middle of a step.
STEP=0
def limb(x,y,w,h,c,rx,turn): return g(r(x,y,w,h,c,rx),f"rotate({turn*STEP*13} {x+w/2} {y})") if STEP else r(x,y,w,h,c,rx)
def eye(x,y,s=5,closed=False):
    if closed: return p(f"M{x-s*1.3} {y} Q{x} {y+s*1.3} {x+s*1.3} {y}",s=INK,w=3)
    return e(x,y,s,f=INK)+e(x+s*.3,y-s*.35,s*.3,f=WHITE)
def smile(x,y,w=9): return p(f"M{x-w} {y} Q{x} {y+w*.9} {x+w} {y}",s=INK,w=3)

# ---------- animals ----------
def beast(body,dark,belly=CREAM,ears="point",tail="up",snout=None,closed=False,extra="",inner=PINK,under=""):
    """A sitting-low, four-legged animal facing right."""
    s=under
    if tail=="up": s+=p("M42 130 Q12 110 24 74",s=body,w=15)
    if tail=="curl": s+=p("M44 124 Q22 122 26 108 Q34 96 40 108 Q38 118 26 114",s=body,w=6)
    if tail=="bush": s+=p("M48 146 C10 150 -2 104 22 78 C40 92 52 112 58 128 Z",body)+p("M22 78 C10 92 8 104 12 114 C24 110 34 104 38 95 Z",belly)
    if tail=="thin": s+=p("M46 150 Q14 160 16 126",s=inner,w=6)
    if tail=="puff": s+=e(42,132,15,f=belly)
    if tail=="tuft": s+=p("M42 116 Q26 128 28 152",s=body,w=7)+e(28,158,8,12,dark)
    for x,turn in ((62,1),(82,-1)): s+=limb(x,142,17,48,dark,8,turn)
    for x,turn in ((112,1),(130,-1)): s+=limb(x,142,17,48,body,8,turn)
    s+=e(94,132,54,34,body)+e(100,148,36,16,belly)
    hx,hy=138,84
    if ears=="point": s+=p(f"M{hx-34} {hy-14} L{hx-30} {hy-56} L{hx-4} {hy-32} Z",body)+p(f"M{hx+34} {hy-14} L{hx+30} {hy-56} L{hx+4} {hy-32} Z",body)+p(f"M{hx-29} {hy-24} L{hx-26} {hy-44} L{hx-12} {hy-31} Z",inner)+p(f"M{hx+29} {hy-24} L{hx+26} {hy-44} L{hx+12} {hy-31} Z",inner)
    if ears=="long": s+=e(hx-15,hy-54,11,34,body,-8)+e(hx+15,hy-54,11,34,body,10)+e(hx-15,hy-52,5,24,inner,-8)+e(hx+15,hy-52,5,24,inner,10)
    if ears=="round": s+=e(hx-29,hy-28,16,f=body)+e(hx+29,hy-28,16,f=body)+e(hx-29,hy-27,9,f=inner)+e(hx+29,hy-27,9,f=inner)
    s+=e(hx,hy,39,35,body)
    if ears=="flop": s+=e(hx-36,hy+2,12,27,dark,14)+e(hx+36,hy+2,12,27,dark,-14)
    if snout=="pig": s+=e(hx,hy+10,17,13,dark)+e(hx-6,hy+10,3,4.5,INK)+e(hx+6,hy+10,3,4.5,INK)+smile(hx,hy+25,6)
    elif snout=="mask": s+=p(f"M{hx-38} {hy+4} Q{hx-14} {hy+2} {hx} {hy+18} Q{hx+14} {hy+2} {hx+38} {hy+4} Q{hx+30} {hy+36} {hx} {hy+36} Q{hx-30} {hy+36} {hx-38} {hy+4} Z",belly)+e(hx,hy+17,6,4.5,INK)
    else: s+=e(hx,hy+15,18,13,belly)+e(hx,hy+9,6,4.5,INK)+smile(hx,hy+17,6)
    s+=eye(hx-16,hy-5,5,closed)+eye(hx+16,hy-5,5,closed)
    return s+extra
def whiskers(): return "".join(p(f"M{138+a*22} {100+b} l{a*22} {b*.6}",s=INK,w=1.6) for a in(-1,1) for b in(-3,4))
def dog(c=False): return beast(TAN,BROWN,ears="flop",tail="up",closed=c)
def pig(c=False): return beast(PINK,DPINK,belly="#edc6be",ears="point",tail="curl",snout="pig",inner=DPINK,closed=c)
def cat(c=False): return beast("#a89c8c","#8a7e70",ears="point",tail="up",closed=c,extra=whiskers()+p("M128 52 l4 10 M138 50 l0 11 M148 52 l-4 10",s="#8a7e70",w=4))
def fox(c=False): return beast(ORANGE,DBROWN,ears="point",tail="bush",snout="mask",inner=DBROWN,closed=c)
def rabbit(c=False): return beast("#c9b79f","#b09d84",ears="long",tail="puff",closed=c)
def rat(c=False): return beast(GREY,DGREY,ears="round",tail="thin",closed=c,extra=whiskers())
def yak():
    horns=p("M106 58 Q84 48 88 24",s=CREAM,w=10)+p("M170 58 Q192 48 188 24",s=CREAM,w=10)
    fr="".join(p(f"M{x} 140 q6 24 0 38 q12 -8 14 -38 Z",DBROWN) for x in range(44,142,14))
    mop=p("M108 66 Q112 44 138 44 Q164 44 168 66 Q160 60 156 74 Q148 60 138 74 Q128 60 120 74 Q116 60 108 66Z",DBROWN)
    return beast(BROWN,DBROWN,belly=TAN,ears="none",tail="tuft",under=horns)+fr+mop
def sheep():
    s="".join(limb(x,146,13,44,DBROWN,6,turn) for x,turn in((58,1),(80,-1),(108,1),(126,-1)))
    for i in range(11):
        a=i/11*2*math.pi; s+=e(round(92+46*math.cos(a),1),round(120+26*math.sin(a),1),21,f=CREAM)
    s+=e(92,120,50,32,CREAM)
    s+=e(118,86,9,17,DBROWN,60)+e(172,86,9,17,DBROWN,-60)+e(145,92,25,29,"#8a7362")+e(145,68,22,13,CREAM)+e(132,68,11,f=CREAM)+e(158,68,11,f=CREAM)
    return s+eye(136,90,4)+eye(155,90,4)+smile(145,104,6)
def hedgehog():
    s=""
    for i in range(15):
        a=math.radians(168+i*11.5); x=92+66*math.cos(a); y=140+62*math.sin(a)
        s+=p(f"M{92+44*math.cos(a-.16):.1f} {140+42*math.sin(a-.16):.1f} L{x:.1f} {y:.1f} L{92+44*math.cos(a+.16):.1f} {140+42*math.sin(a+.16):.1f}Z",DBROWN)
    s+=p("M32 168 Q28 92 92 90 Q140 92 146 150 L146 176 L40 176Z",BROWN)
    s+=p("M124 128 Q150 120 188 160 Q180 180 130 180 Q112 160 124 128Z",TAN)+e(187,161,6,f=INK)+eye(154,148,5)+p("M160 168 q8 4 14 0",s=INK,w=3)+e(126,130,10,f=TAN)
    return s+"".join(e(x+d*STEP,184,12,7,BROWN) for x,d in((62,8),(96,-8),(136,8)))
def bird(body,wing,beak=ORANGE,comb=None,tail=True,belly=None,neck=False,legs=ORANGE,extra="",long_beak=False):
    s="".join(p(f"M{x} 150 L{x+d} 184 M{x+d-8} 187 L{x+d} 182 L{x+d+10} 187",s=legs,w=5) for x,d in((88,-9*STEP),(112,9*STEP)))
    if tail: s+=p("M54 118 L14 88 Q18 122 42 146Z",wing)
    if comb: s+="".join(e(x,y,9,11,comb) for x,y in((122,42),(135,35),(148,41)))
    s+=e(94,124,54,40,body)
    if belly: s+=e(108,136,34,25,belly)
    s+=p("M100 120 Q104 84 118 74 L160 84 Q158 112 142 134Z",body)+e(137,72,30,29,body)
    if long_beak: s+=p("M160 70 Q190 70 194 80 Q184 90 160 84Z",beak)
    else: s+=p("M163 66 L186 76 L163 85Z",beak)
    if comb: s+=e(166,94,6,10,comb)
    return s+p("M56 112 Q88 96 112 122 Q98 150 66 142 Q52 132 56 112Z",wing)+eye(146,67,5)+extra
def duck(): return bird(CREAM,"#e2d5bb",beak=DYELLOW,legs=DYELLOW,long_beak=True)
def mallard(): return bird("#c5b69c",BROWN,beak=DYELLOW,legs=DYELLOW,long_beak=True,extra=e(137,72,30,29,DGREEN)+p("M110 92 Q128 106 160 96",s=WHITE,w=6)+eye(146,67,5))
def hen(): return bird("#c98e63",DORANGE,comb=RED)
def chick(): return g(bird(YELLOW,DYELLOW,tail=False),"translate(30 48) scale(.75)")
def robin(): return g(bird(BROWN,DBROWN,beak=DYELLOW,legs=DBROWN,belly=RED,extra=e(150,84,15,13,RED)+eye(146,67,5)),"translate(20 38) scale(.8)")
def swan():
    s=p("M26 128 Q30 176 100 178 Q160 178 168 132 Q120 112 90 116 Q50 96 26 128Z",WHITE)+p("M150 146 Q172 112 150 82 Q128 50 152 32",s=WHITE,w=19)
    return s+e(155,36,17,14,WHITE)+p("M168 32 L190 42 L166 46Z",ORANGE)+p("M164 32 l8 4 l-8 5Z",INK)+eye(158,33,3.5)+p("M40 128 Q80 108 130 134 Q104 164 62 158 Q40 148 40 128Z","#ece2cd")
def owl():
    s=p("M52 62 L46 26 L84 44Z",BROWN)+p("M148 62 L154 26 L116 44Z",BROWN)+e(100,112,58,74,BROWN)+e(100,136,38,46,TAN)
    s+="".join(p(f"M{x-8} {y} q8 8 16 0",s=BROWN,w=3) for y in(118,136,154) for x in((82,100,118) if y!=136 else(91,109)))
    s+=e(78,76,24,f=CREAM)+e(122,76,24,f=CREAM)+eye(80,77,9)+eye(120,77,9)+p("M92 88 L108 88 L100 104Z",DYELLOW)
    return s+e(46,122,14,40,DBROWN,8)+e(154,122,14,40,DBROWN,-8)+p("M80 186 l0 5 M88 186 l0 5 M112 186 l0 5 M120 186 l0 5",s=DYELLOW,w=6)
def frog():
    s=e(44,158,26,30,DGREEN,-20)+e(156,158,26,30,DGREEN,20)+e(100,142,54,46,GREEN)+e(100,158,36,28,LGREEN)
    s+=e(70,78,20,f=GREEN)+e(130,78,20,f=GREEN)+e(100,100,52,34,GREEN)+e(70,76,12,f=CREAM)+e(130,76,12,f=CREAM)+eye(71,77,7)+eye(129,77,7)
    s+=p("M70 106 Q100 126 130 106",s=INK,w=3.5)+e(62,104,7,5,PINK)+e(138,104,7,5,PINK)
    return s+"".join(e(x,186,18,6,DGREEN) for x in(36,78,122,164))
def snail():
    s=p("M22 186 Q18 168 44 166 L128 166 Q140 134 146 116 Q152 100 166 104 Q184 112 176 140 Q170 178 146 187Z",TAN)
    s+=p("M158 106 L154 78 M170 108 L178 82",s=TAN,w=6)+e(154,76,6,f=INK)+e(179,80,6,f=INK)
    s+=e(80,122,52,f=DPINK)+p("M80 122 q-10 -14 6 -18 q22 0 20 24 q-6 24 -32 20 q-28 -10 -20 -40 q14 -28 46 -20",s="#b5776d",w=7)
    return s+p("M160 142 q8 4 12 -2",s=INK,w=3)
def bee():
    s=e(84,72,20,36,WHITE,-24,.85)+e(118,70,20,36,WHITE,18,.85)+e(98,122,54,38,YELLOW)
    s+=p("M80 86 Q70 122 80 158 L96 160 Q86 122 96 84Z",DBROWN)+p("M112 85 Q104 122 112 159 L127 154 Q120 122 127 91Z",DBROWN)
    return s+eye(138,114,5)+p("M136 130 q6 4 10 0",s=INK,w=3)+p("M136 88 q4 -18 16 -20 M126 85 q0 -20 10 -26",s=INK,w=3)+p("M45 116 l-14 6 l14 6Z",INK)
def ant():
    s="".join(p(f"M{x} 146 l{dx} 20 l{dx/2} 24",s=INK,w=5) for x,dx in((80,-16),(96,-4),(112,8),(124,16)))
    s+=e(52,132,34,26,DBROWN)+e(102,138,24,18,DBROWN)+e(146,122,27,25,DBROWN)
    return s+p("M150 100 q6 -26 24 -28 M138 100 q0 -26 12 -34",s=DBROWN,w=5)+e(154,118,5.5,f=WHITE)+e(155,118,3,f=INK)+p("M150 132 q8 4 14 -2",s=WHITE,w=3)
def bug():
    s="".join(p(f"M{x} 160 l{d} 24",s=INK,w=6) for x,d in((60,-10),(90,-2),(120,8)))
    s+=e(150,132,28,26,INK)+p("M28 164 Q26 84 96 84 Q160 86 158 164Z",RED)+p("M94 84 L94 164",s=DRED,w=4)+"".join(e(x,y,9,f=INK) for x,y in((62,118),(72,146),(118,112),(130,142)))
    return s+eye(162,126,5)+e(162,126,2.2,f=WHITE)+p("M160 108 q8 -18 20 -16",s=INK,w=4)+p("M158 142 q8 4 12 -1",s=WHITE,w=3)
def moth():
    s=p("M100 96 C60 26 4 50 26 104 C36 124 74 122 100 112Z","#cbbba2")+p("M100 96 C140 26 196 50 174 104 C164 124 126 122 100 112Z","#cbbba2")
    s+=p("M100 108 C60 112 40 150 66 166 C86 170 98 136 100 116Z","#b5a389")+p("M100 108 C140 112 160 150 134 166 C114 170 102 136 100 116Z","#b5a389")
    s+=e(58,84,12,f=CREAM)+e(142,84,12,f=CREAM)+e(58,84,6,f=BROWN)+e(142,84,6,f=BROWN)
    return s+e(100,116,10,36,DBROWN)+e(100,78,13,f=DBROWN)+eye(95,77,3)+eye(106,77,3)+p("M94 66 q-8 -20 -22 -20 M106 66 q8 -20 22 -20",s=DBROWN,w=3)
def butterfly(): return moth().replace("#cbbba2",BLUE).replace("#b5a389",DBLUE)
def crab():
    s="".join(p(f"M{100+a*40} {150+i*7} l{a*(26+i*4)} {8+i*2} l{a*4} {16-i*2}",s=DRED,w=6) for a in(-1,1) for i in range(3))
    s+=p("M56 132 Q28 124 32 92",s=RED,w=10)+p("M144 132 Q172 124 168 92",s=RED,w=10)
    s+=p("M32 98 Q4 82 18 50 L32 72 L44 48 Q58 82 32 98Z",RED)+p("M168 98 Q196 82 182 50 L168 72 L156 48 Q142 82 168 98Z",RED)
    s+=p("M84 114 L82 90 M116 114 L118 90",s=RED,w=6)+e(100,142,54,34,RED)+e(100,154,34,14,DPINK,o=.6)+e(82,88,9,f=CREAM)+e(118,88,9,f=CREAM)
    return s+eye(83,88,5)+eye(117,88,5)+smile(100,138,11)
def fish():
    s=p("M58 110 L12 70 Q24 110 12 150Z",DBLUE)+p("M90 66 Q116 36 140 64Z",DBLUE)+p("M46 110 Q90 50 150 74 Q188 94 188 110 Q188 128 150 148 Q90 168 46 110Z",BLUE)
    s+=p("M60 122 Q110 162 178 126 Q160 152 124 152 Q86 150 60 122Z",LBLUE)+"".join(p(f"M{x} {y} q10 10 0 20",s=DBLUE,w=3) for x,y in((84,98),(104,86),(104,110),(124,98)))
    return s+eye(158,100,7)+p("M176 122 q-8 6 -16 2",s=INK,w=3)
def squid():
    s="".join(p(f"M{x} 124 q{d} 26 {d*.3} 44 q{-d*.5} 12 {d*.4} 18",s=DLILAC,w=9) for x,d in((66,-14),(82,-8),(100,4),(118,10),(134,16)))
    return s+p("M58 80 L26 98 L62 106Z",DLILAC)+p("M142 80 L174 98 L138 106Z",DLILAC)+p("M56 126 Q50 48 100 14 Q150 48 144 126 Q100 142 56 126Z",LILAC)+eye(82,100,8)+eye(118,100,8)+smile(100,114,8)+e(70,114,7,5,PINK)+e(130,114,7,5,PINK)

# ---------- people ----------
def person(skin=SKIN,hair=DBROWN,style="short",top=BLUE,legs=DBLUE,kid=False,closed=False,extra="",arms="down",dress=False,beard=False):
    s=""
    if style=="long": s+=p("M58 62 Q54 118 66 128 L134 128 Q146 118 142 62Z",hair)
    if style=="buns": s+=e(58,34,16,f=hair)+e(142,34,16,f=hair)
    if style=="puff": s+=e(100,46,54,46,hair)
    if style=="bun": s+=e(100,10,16,f=hair)
    s+=r(78,150,17,36,legs if not dress else skin,6)+r(105,150,17,36,legs if not dress else skin,6)+e(84,187,15,6,INK)+e(116,187,15,6,INK)
    if arms=="up": s+=p("M70 116 Q44 100 40 76 M130 116 Q156 100 160 76",s=top,w=15)+e(40,72,8,f=skin)+e(160,72,8,f=skin)
    elif arms=="out": s+=p("M72 116 Q60 136 82 142 M128 116 Q146 134 162 122",s=top,w=15)+e(166,120,8,f=skin)
    else: s+=p("M72 116 Q54 132 58 150 M128 116 Q146 132 142 150",s=top,w=15)+e(58,154,8,f=skin)+e(142,154,8,f=skin)
    s+=p("M68 112 Q100 96 132 112 L"+("144 168 L56 168Z" if dress else "130 162 L70 162Z"),top)
    s+=e(100,64,42,40,skin)
    if style in("short","tuft"): s+=p("M58 64 Q56 18 102 20 Q146 20 142 64 Q134 44 112 44 Q78 46 58 64Z",hair)
    if style=="tuft": s+=p("M96 22 q2 -16 16 -16",s=hair,w=7)
    if style in("long","buns","puff","bun"): s+=p("M58 66 Q54 20 100 20 Q146 20 142 66 Q132 40 100 40 Q68 40 58 66Z",hair)
    if style=="bald": s+=p("M58 66 q-6 -18 4 -28 M142 66 q6 -18 -4 -28",s=hair,w=9)
    if beard: s+=p("M60 74 Q62 110 100 110 Q138 110 140 74 Q126 90 100 86 Q74 90 60 74Z",hair)
    s+=eye(84,66,4.8,closed)+eye(116,66,4.8,closed)+smile(100,84,8)+e(72,80,7,5,DPINK,o=.55)+e(128,80,7,5,DPINK,o=.55)
    return s+extra
def small(b): return g(b,"translate(28 53) scale(.72)")
GLASSES=p("M72 66 a12 12 0 1 0 24 0 a12 12 0 1 0 -24 0 M104 66 a12 12 0 1 0 24 0 a12 12 0 1 0 -24 0 M96 66 l8 0",s=DGREY,w=3)
def nan(c=False): return person(hair="#cfcac0",style="bun",top=LILAC,dress=True,closed=c,extra=GLASSES)
def dad(c=False): return person(skin=SKIN2,hair=INK,style="short",top=GREEN,legs=DBROWN,beard=True,closed=c,arms="out" if not c else "down")
def man(): return person(hair=BROWN,style="bald",top=TAN,legs=DGREY)
def sam(c=False): return small(person(skin=SKIN2,hair=INK,style="tuft",top=YELLOW,legs=DBLUE,closed=c))
def sad():
    b=person(skin=SKIN2,hair=INK,style="tuft",top=YELLOW,legs=DBLUE)
    return small(b.replace(smile(100,84,8),p("M91 90 Q100 81 109 90",s=INK,w=3))+e(128,82,5,8,LBLUE)+p("M76 54 l14 -5 M124 54 l-14 -5",s=INK,w=3))
def ted(): return small(person(hair=ORANGE,style="short",top=DGREEN,legs=BROWN))
def meg(): return small(person(skin=SKIN2,hair=INK,style="puff",top=RED,dress=True))
def girl(c=False): return small(person(hair=BROWN,style="buns",top=DPINK,dress=True,closed=c))
def girlup(): return small(person(hair=BROWN,style="buns",top=DPINK,dress=True,arms="up"))
def jen(): return person(hair=DBROWN,style="long",top=WHITE,legs=DBLUE,arms="out",extra=p("M86 104 Q86 132 100 132 Q114 132 114 104",s=DGREY,w=4)+e(100,136,7,f=DGREY))
def king(c=False): return g(person(hair="#cfcac0",style="short",beard=True,top=RED,dress=True,closed=c,extra=p("M64 30 L60 -8 L82 10 L100 -14 L118 10 L140 -8 L136 30Z",YELLOW)+"".join(e(x,20,5,f=RED) for x in(80,100,120))+p("M68 112 Q100 96 132 112 L134 124 Q100 110 66 124Z",WHITE)),"translate(8 16) scale(.92)")

# ---------- things ----------
def tap(): return r(30,56,90,24,GREY,10)+p("M112 68 Q150 68 150 104 L150 118",s=GREY,w=24)+r(68,30,12,30,DGREY,4)+r(46,22,56,13,DGREY,6)+r(18,46,16,44,DGREY,5)+p("M150 138 q-12 20 0 28 q12 -8 0 -28Z",BLUE)
def pin(): return p("M112 104 L64 178",s=GREY,w=6)+e(120,88,34,14,DRED,32)+p("M108 76 L128 42 L156 60 L138 96Z",RED)+e(144,48,24,12,DPINK,32)
def pan(): return r(112,104,82,15,DBROWN,7)+p("M12 98 L124 98 Q122 146 98 146 L38 146 Q14 146 12 98Z",DGREY)+e(68,98,56,12,INK)+e(68,97,28,8,WHITE)+e(68,95,11,5,YELLOW)
def tin(): return r(48,50,104,132,GREY)+e(100,182,52,13,GREY)+r(48,76,104,82,RED)+e(100,158,52,13,RED)+e(100,76,52,13,GREY)+e(100,50,52,13,CREAM)+e(100,50,40,9,GREY)+e(100,120,22,f=CREAM)+p("M100 104 q-18 12 0 32 q18 -20 0 -32Z",GREEN)
def map_(): return p("M20 52 L72 36 L128 54 L180 38 L180 158 L128 174 L72 156 L20 172Z",CREAM)+p("M72 36 L128 54 L128 174 L72 156Z","#e8dcc0")+p("M20 122 Q60 100 92 124 T180 104 L180 138 Q130 128 96 148 T20 150Z",LBLUE)+p("M42 84 q24 -14 40 6 t44 0 t30 -8",s=BROWN,w=4)+p("M142 66 l18 18 M160 66 l-18 18",s=RED,w=6)+e(48,72,9,f=GREEN)+e(100,86,8,f=GREEN)
def mop(): return r(94,10,11,118,TAN,5)+"".join(p(f"M100 126 Q{x} 140 {x+(x-100)*.5} 184",s=CREAM if i%2 else "#e2d5bb",w=13) for i,x in enumerate((64,78,92,108,122,136)))+r(74,118,52,16,DBLUE,7)
def pot(): return r(26,74,148,12,DRED,6)+p("M36 86 L164 86 L158 166 Q156 184 138 184 L62 184 Q44 184 42 166Z",RED)+e(24,108,12,9,DRED)+e(176,108,12,9,DRED)+p("M44 74 Q50 52 100 50 Q150 52 156 74Z",DPINK)+e(100,46,11,8,DRED)
def cap(): return p("M34 132 Q34 58 100 56 Q160 58 160 132Z",DBLUE)+p("M100 56 L100 132",s=BLUE,w=4)+p("M92 132 Q160 116 194 142 Q160 152 92 146Z",BLUE)+e(100,56,7,f=BLUE)+r(34,128,126,12,BLUE,5)
def tent(): return p("M100 34 L190 184 L10 184Z",DYELLOW)+p("M100 34 L122 184 L10 184Z",YELLOW)+p("M100 72 Q84 140 62 184 L122 184Z",DBROWN)+p("M100 72 Q88 140 98 184 L122 184Z",CREAM)+p("M100 34 L100 18",s=DBROWN,w=5)+p("M100 18 l22 7 l-22 8Z",RED)
def camp(): return p("M150 26 L190 168 L112 168Z",DGREEN)+g(tent(),"translate(0 38) scale(.8)")+p("M140 186 L182 178 M140 178 L182 186",s=DBROWN,w=7)+p("M160 176 Q140 158 160 132 Q180 158 160 176Z",ORANGE)+p("M160 176 Q150 164 160 152 Q170 164 160 176Z",YELLOW)
def sock(): return p("M70 20 L126 20 L126 104 Q128 118 148 126 Q182 140 170 166 Q160 184 120 176 L82 160 Q66 150 68 128Z",BLUE)+r(66,16,64,24,CREAM,7)+p("M70 58 L126 58 M70 78 L126 78",s=CREAM,w=8)+p("M148 128 Q184 142 170 166 Q160 184 128 178 Q128 146 148 128Z",DBLUE)
def pen(): return g(r(86,20,28,112,DBLUE,6)+r(86,20,28,34,INK,6)+r(108,26,7,46,GREY,3)+p("M86 132 L114 132 L100 168Z",CREAM)+p("M95 154 L105 154 L100 168Z",INK),"rotate(38 100 100)")+p("M20 178 q12 -14 22 0 t22 0",s=DBLUE,w=4)
def net(): return p("M116 116 L178 186",s=BROWN,w=10)+p("M34 74 Q20 150 58 164 Q104 160 122 88Z",CREAM,o=.9)+p("M46 92 L70 158 M70 98 L88 146 M96 98 L98 134 M34 116 L112 118 M42 142 L94 144",s=GREY,w=2.5)+g(p("M30 0 a48 26 0 1 0 -96 0 a48 26 0 1 0 96 0",s=BROWN,w=8),"translate(96 72) rotate(12)")
def dots(n):
    c=[RED,YELLOW,GREEN,BLUE,LILAC]; s=""
    for i in range(n): s+=e(34+33*(i%5),(78 if n<=5 else 74)+44*(i//5),14,f=c[i%5])
    return s
def ten(): return dots(10)
def six():
    c=[RED,YELLOW,GREEN,BLUE,LILAC,ORANGE]
    return "".join(e(52+48*(i%3),78+52*(i//3),20,f=c[i]) for i in range(6))
def nest(): return "".join(e(x,y,17,22,LBLUE,a) for x,y,a in((76,96,-10),(102,90,4),(128,98,12)))+p("M18 104 Q100 134 182 104 Q172 172 100 174 Q28 172 18 104Z",BROWN)+"".join(p(f"M{24+i*9} {116+(i%3)*9} q30 {16-i%4*7} 62 {2+i%3*5}",s=[DBROWN,TAN][i%2],w=4) for i in range(11))
def sun(): return "".join(p(f"M{100+62*math.cos(a):.0f} {100+62*math.sin(a):.0f} L{100+84*math.cos(a):.0f} {100+84*math.sin(a):.0f}",s=DYELLOW,w=9) for a in[i*math.pi/5 for i in range(10)])+e(100,100,48,f=YELLOW)
def sunset(): return p("M40 150 A60 60 0 0 1 160 150Z",ORANGE)+p("M4 150 L196 150",s=DPINK,w=6)
def moon(): return p("M120 24 A78 78 0 1 0 176 136 A62 62 0 1 1 120 24Z",YELLOW)
def cup(): return p("M138 82 Q182 80 176 114 Q170 142 130 138",s=BLUE,w=13)+p("M36 62 L146 62 L138 158 Q136 176 118 176 L64 176 Q46 176 44 158Z",BLUE)+e(91,62,55,12,DBLUE)+p("M39 98 L143 98 L141 116 L41 116Z",CREAM)
def truck(): return r(12,72,104,82,GREEN,8)+p("M122 94 L160 94 L186 124 L186 154 L122 154Z",DGREEN)+p("M134 104 L156 104 L172 124 L134 124Z",LBLUE)+r(12,150,176,10,INK,4)+wheel(48)+wheel(152)+r(26,92,76,8,LGREEN,4)
def wheel(x,y=162,q=20): return e(x,y,q,f=INK)+e(x,y,q*.45,f=GREY)
def drum(): return p("M30 74 L30 148 Q30 174 100 174 Q170 174 170 148 L170 74Z",RED)+p("M34 88 L66 164 L100 100 L134 164 L166 88",s=CREAM,w=5)+p("M30 140 Q34 172 100 174 Q166 172 170 140 L170 152 Q166 184 100 184 Q34 184 30 152Z",YELLOW)+e(100,72,70,22,CREAM)+p("M30 72 a70 22 0 1 0 140 0 a70 22 0 1 0 -140 0",s=YELLOW,w=8)+p("M84 62 L30 18 M116 62 L170 18",s=BROWN,w=7)+e(84,63,8,f=TAN)+e(116,63,8,f=TAN)
def hat(): return e(100,150,90,20,DYELLOW)+p("M46 148 Q42 66 100 64 Q158 66 154 148 Q100 164 46 148Z",YELLOW)+p("M45 124 Q100 144 155 124 L155 146 Q100 164 45 146Z",RED)
def redhat(): return e(100,150,90,20,DRED)+p("M46 148 Q42 66 100 64 Q158 66 154 148 Q100 164 46 148Z",RED)+p("M45 124 Q100 144 155 124 L155 146 Q100 164 45 146Z",CREAM)
def bed(quilt=BLUE): return r(8,68,13,122,BROWN,5)+r(179,106,13,84,BROWN,5)+r(14,138,172,30,TAN,5)+r(20,112,160,32,CREAM,10)+r(24,94,50,28,WHITE,12)+p("M74 108 Q128 98 184 112 L184 156 L74 156Z",quilt)+p("M74 108 L74 156",s=CREAM,w=7)
def bus(): return r(12,46,176,116,RED,18)+"".join(r(x,62,32,34,LBLUE,5) for x in(24,62,100))+r(142,62,32,82,LBLUE,5)+r(12,112,124,9,CREAM)+wheel(50)+wheel(140)
def leg(): return p("M66 8 L128 8 L122 124 Q122 138 146 144 Q176 150 174 170 L74 170 Q66 170 68 154Z",SKIN)+p("M68 104 L123 104 L122 124 Q122 138 146 144 Q176 150 174 170 L74 170 Q66 170 68 154Z",CREAM)+r(66,98,60,14,DPINK,6)+p("M64 8 L130 8 L128 38 L66 38Z",DBLUE)
def log(): return r(26,94,142,66,BROWN,12)+p("M44 112 L120 112 M70 128 L142 128 M40 144 L104 144",s=DBROWN,w=4)+e(166,127,20,33,TAN)+e(166,127,12,21,CREAM)+e(166,127,5,9,TAN)+p("M64 94 q-6 -26 14 -34",s=BROWN,w=9)+e(86,56,11,7,GREEN,-20)
def flag(): return r(40,18,9,172,BROWN,4)+e(44,17,8,f=DYELLOW)+p("M49 28 Q86 12 118 30 T180 28 L180 100 Q148 116 118 102 T49 102Z",RED)+p("M49 54 Q86 38 118 56 T180 54 L180 76 Q148 92 118 78 T49 78Z",CREAM)
def milk(): return p("M58 40 L142 40 L134 176 Q134 184 124 184 L76 184 Q66 184 66 176Z",LBLUE,o=.7)+p("M60 72 L140 72 L134 176 Q134 184 124 184 L76 184 Q66 184 66 176Z",WHITE)+e(100,72,40,8,CREAM)
def fog(): return "".join(p(f"M{x} {y} L{x2} {y}",s=c,w=17) for x,x2,y,c in((44,150,50,GREY),(20,122,80,"#cdd2cc"),(66,180,108,GREY),(28,140,136,"#cdd2cc"),(74,168,164,GREY)))
def bell(): return e(100,166,15,f=DBROWN)+p("M32 150 Q54 132 54 92 Q56 40 100 38 Q144 40 146 92 Q146 132 168 150 Q168 160 156 160 L44 160 Q32 160 32 150Z",YELLOW)+p("M52 110 Q100 124 148 110",s=DYELLOW,w=7)+p("M88 36 a12 12 0 1 1 24 0",s=DYELLOW,w=8)
def hill(): return e(150,58,18,f=YELLOW)+p("M2 184 Q80 28 150 116 Q180 152 198 184Z",GREEN)+p("M2 184 Q50 104 104 184Z",LGREEN)+p("M112 86 L112 62",s=DBROWN,w=6)+e(112,50,17,20,DGREEN)
def doll(): return person(skin="#edcdb0",hair=RED,style="buns",top=LILAC,dress=True,arms="up",extra=e(100,130,4,f=CREAM)+e(100,146,4,f=CREAM))
def dress(): return p("M72 24 L84 24 Q100 48 116 24 L128 24 L134 86 L176 176 Q100 196 24 176 L66 86Z",LILAC)+r(64,82,72,14,CREAM,6)+"".join(e(x,y,6,f=CREAM) for x,y in((70,130),(100,124),(132,132),(54,160),(86,158),(116,160),(148,160)))
def puff(): return e(130,96,34,f=CREAM)+e(100,80,34,f=WHITE)+e(98,114,34,f=CREAM)+e(148,120,24,f=WHITE)+p("M14 82 q24 -8 40 2 M10 104 q24 -4 42 2 M18 126 q20 -6 36 0",s=BLUE,w=6)
def van(): return p("M12 66 Q12 50 28 50 L128 50 L176 98 Q188 102 188 116 L188 154 L12 154Z",RED)+p("M112 64 L126 64 L158 98 L112 98Z",LBLUE)+r(28,64,70,34,LBLUE,6)+r(12,112,176,8,CREAM)+wheel(52)+wheel(150)+e(182,130,5,7,YELLOW)
def jet(): return p("M10 114 Q100 60 184 92 Q196 104 176 114 Q100 134 24 128Z",WHITE)+p("M94 106 L58 168 L82 168 L134 110Z",DBLUE)+p("M100 84 L74 40 L92 40 L134 82Z",BLUE)+p("M14 112 L4 62 L26 62 L50 102Z",DBLUE)+p("M150 92 q16 -4 26 6 l-22 4Z",BLUE)+"".join(e(x,102,4.5,f=DBLUE) for x in(84,100,116,132))
def jam(): return p("M40 74 Q34 82 34 96 L34 164 Q34 184 54 184 L146 184 Q166 184 166 164 L166 96 Q166 82 160 74Z",DRED)+r(44,42,112,32,CREAM,8)+p("M44 58 L156 58",s=DPINK,w=8)+e(100,130,40,30,CREAM)+p("M100 150 Q76 130 86 116 Q100 108 114 116 Q124 130 100 150Z",RED)+p("M88 116 L100 106 L112 116",s=GREEN,w=6)
def jug(): return p("M136 72 Q186 70 178 114 Q172 144 134 146",s=DBLUE,w=13)+p("M40 44 L22 34 Q34 66 48 84 Q32 116 38 154 Q42 184 66 184 L116 184 Q142 184 144 154 Q148 116 136 84 L140 44Z",BLUE)+e(90,44,50,11,DBLUE)+p("M41 120 Q90 136 145 120",s=CREAM,w=8)
def vest(): return p("M58 20 L82 20 Q100 58 118 20 L142 20 Q140 62 162 84 L158 182 L42 182 L38 84 Q60 62 58 20Z",ORANGE)+p("M100 48 L100 182",s=CREAM,w=4)+"".join(e(100,y,5,f=DBROWN) for y in(80,106,132,158))+p("M42 140 L88 140 M112 140 L158 140",s=YELLOW,w=10)
def box(): return p("M22 82 L100 104 L100 186 L22 160Z",TAN)+p("M178 82 L100 104 L100 186 L178 160Z",BROWN)+p("M22 82 L100 62 L178 82 L100 104Z",DBROWN)+p("M22 82 L2 60 L78 42 L100 62Z","#dcc09c")+p("M178 82 L198 60 L122 42 L100 62Z","#dcc09c")
def boxfront(): return p("M22 96 L178 96 L168 186 L32 186Z",TAN)+p("M22 96 L178 96 L176 112 L24 112Z",BROWN)+p("M22 96 L2 120 L8 124 L24 108Z M178 96 L198 120 L192 124 L176 108Z","#dcc09c")
def web():
    s="".join(p(f"M100 100 L{100+92*math.cos(a):.0f} {100+92*math.sin(a):.0f}",s=GREY,w=3) for a in[i*math.pi/4+.2 for i in range(8)])
    for q in(26,50,74):
        pts=[(100+q*math.cos(i*math.pi/4+.2),100+q*math.sin(i*math.pi/4+.2)) for i in range(9)]
        d=f"M{pts[0][0]:.0f} {pts[0][1]:.0f}"
        for (a,b),(c,h) in zip(pts,pts[1:]): d+=f"Q{(a+c)/2*.85+15:.0f} {(b+h)/2*.85+15:.0f} {c:.0f} {h:.0f}"
        s+=p(d,s=GREY,w=3)
    return s+e(136,120,12,14,INK)+e(136,104,8,f=INK)+e(133,103,2,f=WHITE)+e(139,103,2,f=WHITE)
def swim(): return e(116,82,27,f=SKIN)+p("M90 76 Q92 50 118 52 Q142 54 143 78Z",RED)+eye(124,86,4)+p("M124 97 q7 3 11 -2",s=INK,w=3)+p("M98 116 Q58 96 34 118",s=SKIN,w=15)+p("M8 128 q24 -20 46 0 t46 0 t46 0 t46 0 L192 172 L8 172Z",BLUE)+p("M18 150 q20 -14 40 0 t40 0 t40 0 t40 0",s=LBLUE,w=5)
def zip_(): return r(70,14,28,172,BLUE)+r(102,14,28,172,BLUE)+"".join(r(90 if i%2 else 99,24+i*9,12,6,GREY,2) for i in range(9))+p("M88 104 L112 104 L108 132 L92 132Z",DGREY)+r(96,130,8,28,YELLOW,4)+"".join(r(86,140+i*10,8,6,GREY,2)+r(106,140+i*10,8,6,GREY,2) for i in range(4))
def yam(): return p("M14 120 Q34 74 96 76 Q160 72 188 98 Q176 138 118 150 Q44 162 14 120Z",DORANGE)+p("M50 104 q12 -6 22 0 M92 124 q14 -6 24 0 M122 96 q12 -5 20 1",s=DBROWN,w=4)+e(168,108,13,16,ORANGE,-30)
def quilt():
    c=[DPINK,CREAM,BLUE,LGREEN]; s=r(16,34,168,140,DLILAC,10)
    for i in range(4):
        for j in range(3): s+=r(24+39*i,42+42*j,36,39,c[(i+j*3)%4],3)+(e(42+39*i,61+42*j,8,f=LILAC) if (i+j)%2 else "")
    return s
def ship(): return r(96,16,8,120,BROWN)+p("M92 24 L92 118 L30 118Z",CREAM)+p("M108 38 L108 118 L162 118Z",WHITE)+p("M12 130 L188 130 Q176 174 150 174 L50 174 Q24 174 12 130Z",RED)+p("M17 142 L183 142",s=CREAM,w=6)+p("M4 178 q16 -12 32 0 t32 0 t32 0 t32 0 t32 0 t32 0",s=BLUE,w=9)
def shell(): return p("M82 162 L118 162 L128 184 L72 184Z",DPINK)+p("M100 172 Q26 150 24 88 Q30 34 100 26 Q170 34 176 88 Q174 150 100 172Z",PINK)+"".join(p(f"M100 166 Q{100+(x-100)*.75} 110 {x} {y}",s=DPINK,w=5) for x,y in((40,66),(68,40),(100,30),(132,40),(160,66)))
def brush(): return g(r(20,92,112,18,BLUE,9)+r(126,86,52,20,BLUE,8)+"".join(r(130+i*8,64,6,26,CREAM if i%2 else WHITE,2) for i in range(6))+p("M130 62 q20 -20 42 -4 l0 8 l-42 0Z",LGREEN),"rotate(-18 100 100)")
def shop(): return r(26,72,148,114,CREAM)+r(40,106,58,52,LBLUE,4)+r(112,106,44,80,DBROWN,4)+e(148,148,4,f=YELLOW)+"".join(p(f"M{16+i*28} 40 L{44+i*28} 40 L{44+i*28} 78 Q{30+i*28} 94 {16+i*28} 78Z",RED if i%2==0 else WHITE) for i in range(6))+r(16,30,168,14,DRED,5)+e(56,146,10,f=RED)+e(74,146,10,f=YELLOW)+e(88,147,8,f=GREEN)
def lunch(): return p("M22 128 L112 62 L178 128Z",TAN)+p("M22 128 L178 128 L178 138 L22 138Z",LGREEN)+p("M22 138 L178 138 L174 150 L26 150Z",RED)+p("M20 150 L180 150 L176 170 L24 170Z",TAN)+e(152,52,24,f=RED)+p("M152 30 q2 -14 12 -16",s=DBROWN,w=5)+e(164,24,9,5,GREEN,-20)
def chess(): return e(100,176,54,13,DBROWN)+p("M60 170 Q66 146 82 136 L78 94 L122 94 L118 136 Q134 146 140 170Z",BROWN)+e(100,92,30,9,DBROWN)+p("M72 86 L62 42 L82 60 L100 32 L118 60 L138 42 L128 86Z",BROWN)+e(100,28,8,f=DBROWN)
def bath(): return e(66,72,17,f=WHITE)+e(90,64,20,f=WHITE)+e(116,72,18,f=WHITE)+e(138,78,13,f=WHITE)+r(12,78,176,14,CREAM,7)+p("M22 92 L178 92 Q176 160 138 164 L62 164 Q24 160 22 92Z",WHITE)+p("M62 162 L52 184 M138 162 L148 184",s=DYELLOW,w=10)+p("M162 78 L162 44 Q160 30 146 34",s=GREY,w=9)
def path(): return p("M2 90 Q100 60 198 90 L198 190 L2 190Z",LGREEN)+p("M92 78 Q136 100 88 126 Q44 152 60 190 L148 190 Q118 156 148 128 Q178 96 108 77Z",TAN)+e(38,120,17,f=DGREEN)+e(172,150,15,f=DGREEN)+r(35,128,7,16,DBROWN)
def ring(): return p("M44 126 a56 56 0 1 0 112 0 a56 56 0 1 0 -112 0",s=DYELLOW,w=15)+p("M72 42 L128 42 L144 60 L100 98 L56 60Z",LBLUE)+p("M56 60 L144 60 M84 42 L78 60 L100 98 L122 60 L116 42",s=BLUE,w=3)
def wing(): return p("M14 146 Q24 52 110 34 Q160 28 188 46 Q178 66 158 70 Q174 74 172 86 Q160 98 142 96 Q152 104 144 116 Q130 124 114 118 Q116 132 104 138 Q56 164 14 146Z",LBLUE)+p("M158 70 Q124 72 96 88 M142 96 Q112 96 88 108 M114 118 Q92 118 72 126",s=BLUE,w=5)
def song(): return p("M70 146 L70 52 L148 34 L148 128",s=DLILAC,w=10)+p("M70 54 L148 36 L148 58 L70 76Z",DLILAC)+e(52,148,23,17,LILAC,-18)+e(130,130,23,17,LILAC,-18)
# story props
def seat(): return r(46,40,12,146,BROWN,5)+r(46,110,98,14,BROWN,5)+r(132,110,12,76,BROWN,5)+r(56,54,8,58,TAN,3)
def mat(c=DPINK): return e(100,176,98,14,c)+e(100,175,80,9,CREAM)+e(100,175,66,7,c)
def rug(): return mat(BLUE)
def mud(): return e(100,176,98,14,BROWN)+e(80,172,50,6,"#b08a69")
def spots(): return "".join(e(x,y,8,5,BROWN) for x,y in((40,170),(70,178),(96,168),(130,177),(158,170)))
def moss(): return e(52,176,42,18,GREEN)+e(110,172,50,22,DGREEN)+e(160,178,34,14,GREEN)
def mint(): return "".join(e(100+a*22,y,24,13,GREEN if a>0 else DGREEN,a*-24) for y in(150,120,92) for a in(-1,1))+p("M100 188 L100 70",s=DGREEN,w=7)+e(100,66,11,20,GREEN)
def drops(): return "".join(p(f"M{x} {y} q-13 24 0 32 q13 -8 0 -32Z",BLUE) for x,y in((40,30),(92,78),(146,24),(160,116),(48,126)))
def plum(): return e(100,120,56,58,DLILAC)+p("M100 64 Q84 120 100 176",s=LILAC,w=5)+p("M100 66 q0 -24 14 -32",s=DBROWN,w=7)+e(130,42,18,10,GREEN,-20)
def bun(): return p("M22 128 Q26 64 100 62 Q174 64 178 128Z",DYELLOW)+r(18,124,164,22,CREAM,10)+p("M24 146 L176 146 Q170 172 100 172 Q30 172 24 146Z",TAN)+"".join(e(x,y,5,3,CREAM) for x,y in((70,88),(100,78),(130,90),(92,102)))
def bench(): return r(8,104,184,13,BROWN,5)+r(8,74,184,11,BROWN,5)+r(8,52,184,11,BROWN,5)+"".join(r(x,48,11,140,DBROWN,4) for x in(26,163))
def lamp(): return r(94,86,12,86,DYELLOW)+e(100,180,40,10,DYELLOW)+p("M66 24 L134 24 L160 96 L40 96Z",CREAM)+e(100,100,64,12,YELLOW,o=.6)
def swing(): return p("M20 190 L42 12 L64 190 M136 190 L158 12 L180 190 M36 14 L164 14",s=BROWN,w=10)+p("M80 14 L80 140 M120 14 L120 140",s=DGREY,w=4)+r(70,138,60,11,RED,5)
def sand(): return p("M2 190 Q40 150 100 164 Q160 150 198 190Z",YELLOW)
def tree(): return p("M86 190 Q94 140 88 100 L112 100 Q108 140 118 190Z",BROWN)+e(100,70,56,52,GREEN)+e(64,92,34,30,GREEN)+e(138,90,34,30,DGREEN)+e(84,52,24,20,LGREEN,o=.6)
def zzz(): return p("M40 150 l28 0 l-28 34 l28 0 M86 92 l36 0 l-36 42 l36 0 M136 24 l44 0 l-44 50 l44 0",s=LILAC,w=9)
def can(): return p("M118 92 L176 48",s=DBLUE,w=17)+p("M160 30 L194 60",s=DBLUE,w=13)+p("M40 84 Q8 90 20 130 Q28 152 50 152",s=DBLUE,w=11)+p("M44 78 L128 78 L134 168 Q134 176 124 176 L48 176 Q38 176 38 168Z",BLUE)+e(86,78,42,10,DBLUE)+p("M54 74 Q56 36 88 36 Q118 38 118 74",s=DBLUE,w=9)+p("M41 120 L131 120",s=LBLUE,w=9)

# pictures for letter sounds that no lesson word covers
def egg(): return e(100,112,58,74,"#dcc3a0")+e(82,92,14,22,WHITE,20)+e(100,188,44,5,TAN,o=.5)
def octopus(): return "".join(p(f"M{x} 112 q{d} 34 {d*.6} 52 q{-d*.2} 18 {d*.9} 16",s=DRED,w=14) for x,d in((62,-22),(80,-10),(100,3),(120,12),(138,24)))+e(100,86,52,52,RED)+eye(82,84,8)+eye(118,84,8)+smile(100,102,9)+e(70,102,7,5,DPINK)+e(130,102,7,5,DPINK)
def umbrella(): return p("M100 40 L100 160 Q100 182 82 182 Q68 182 68 168",s=BROWN,w=8)+p("M14 108 Q20 34 100 30 Q180 34 186 108 Q172 92 157 108 Q143 92 128 108 Q114 92 100 108 Q86 92 72 108 Q57 92 43 108 Q28 92 14 108Z",LILAC)+p("M100 30 Q70 60 72 108 Q86 92 100 108 Q114 92 128 108 Q130 60 100 30Z",DLILAC)+r(97,18,6,16,BROWN,3)
def igloo(): return p("M14 176 Q16 58 100 56 Q184 58 186 176Z",LBLUE)+p("M22 136 L178 136 M42 96 L158 96 M100 56 L100 96 M64 96 L64 136 M136 96 L136 136 M40 136 L40 176 M160 136 L160 176",s=WHITE,w=5)+p("M68 178 Q68 118 100 118 Q132 118 132 178Z",BLUE)+p("M80 178 Q80 132 100 132 Q120 132 120 178Z",DBLUE)
def goat():
    horns=p("M124 56 Q112 26 88 30",s=BROWN,w=10)+p("M152 56 Q164 26 188 30",s=BROWN,w=10)
    return beast(CREAM,"#d9ccb2",belly=WHITE,ears="none",tail="none",under=horns+p("M44 122 L26 100",s=CREAM,w=12))+e(98,84,8,17,"#d9ccb2",66)+e(178,84,8,17,"#d9ccb2",-66)+p("M128 112 L148 112 L138 136Z","#d9ccb2")
def kite(): return p("M110 16 L166 74 L98 142 L54 68Z",RED)+p("M110 16 L98 142 L54 68Z",YELLOW)+p("M98 142 Q70 150 84 168 Q98 184 66 188",s=DGREY,w=4)+p("M70 146 l18 10 l-20 8Z M100 166 l-20 6 l16 12Z",BLUE)
def thumb(): return p("M66 104 Q60 40 78 22 Q98 14 102 34 L104 84 L146 84 Q164 86 162 104 L156 164 Q152 182 132 182 L82 182 Q64 180 64 160Z",SKIN)+p("M112 108 L160 108 M112 132 L158 132 M112 156 L154 156",s=SKIN2,w=4,o=1)+e(84,36,9,12,"#f3d9c2")
def doormat(): return p("M34 62 L166 62 L190 150 L10 150Z",DPINK)+p("M46 74 L154 74 L170 138 L30 138Z",CREAM)+p("M60 86 L140 86 L150 126 L50 126Z",DPINK)+"".join(p(f"M{14+i*19} 152 l-2 12",s=DRED,w=5) for i in range(10))+"".join(p(f"M{36+i*14} 60 l1 -10",s=DRED,w=4) for i in range(10))

# places in the meadow where she plays
def sign(): return r(48,96,14,94,DBROWN,5)+r(138,96,14,94,DBROWN,5)+r(6,40,188,84,BROWN,12)+r(14,48,172,68,CREAM,8)
def post(): return r(92,92,16,98,DBROWN,6)+r(24,20,152,86,BROWN,12)+r(33,29,134,68,CREAM,8)+e(88,60,21,f=LBLUE)+p("M103 75 L122 90",s=DBROWN,w=9)+p("M88 39 a21 21 0 1 0 .1 0Z",s=DBROWN,w=6)
def waterlily(): return e(100,158,84,24,DGREEN)+p("M100 158 L176 140 L184 160Z","#9dbcc4")+"".join(p(f"M100 160 Q{100+d-16} {160-h*.5} {100+d} {160-h} Q{100+d+16} {160-h*.5} 100 160Z",c) for d,h,c in((-58,46,DPINK),(58,46,DPINK),(-34,72,PINK),(34,72,PINK),(0,86,CREAM)))+e(100,146,14,8,YELLOW)
def blossom(): return "".join(e(100,62,24,34,CREAM if i%2 else PINK,0) if i==0 else g(e(100,62,24,34,CREAM if i%2 else PINK),f"rotate({i*72} 100 100)") for i in range(5))+e(100,100,18,f=YELLOW)
def carp(c=ORANGE,d=DORANGE): return p("M150 104 Q176 66 196 62 Q186 104 196 148 Q176 142 150 112Z",d)+p("M66 52 Q100 18 132 50Z",d)+e(88,104,80,58,c)+e(88,108,54,42,CREAM)+eye(28,92,6)+p("M14 116 q8 6 16 2",s=INK,w=3)
def tallgrass(): return "".join(p(f"M{x} 190 Q{x+b*.3:.0f} {150} {x+b} {y} Q{x+b*.3+8:.0f} 150 {x+15} 190Z",c) for x,b,y,c in((4,-4,112,GREEN),(24,8,84,DGREEN),(44,-10,120,GREEN),(62,6,96,LGREEN),(82,-6,78,GREEN),(100,12,108,DGREEN),(118,-8,88,GREEN),(136,8,118,LGREEN),(154,-4,82,DGREEN),(172,10,110,GREEN)))
