#!/usr/bin/env python3
"""Source of truth for the lessons. Writes Meadow/Resources/curriculum.json.

Refuses to write if any word or story uses a letter pattern that has not been
taught yet. Run from the repository root: python3 tools/make_curriculum.py
"""
import json, pathlib, re, sys

# grapheme -> (sound id, IPA, example for the grown-up recording it)
G = {
 "a":("a","æ","ant"), "t":("t","t","tap"), "s":("s","s","sun"), "p":("p","p","pig"),
 "i":("i","ɪ","igloo"), "n":("n","n","net"), "m":("m","m","map"), "d":("d","d","dog"),
 "g":("g","ɡ","goat"), "o":("o","ɒ","octopus"), "c":("k","k","cat"), "k":("k","k","kite"),
 "ck":("k","k","duck"), "e":("e","ɛ","egg"), "u":("u","ʌ","umbrella"), "r":("r","ɹ","rat"),
 "h":("h","h","hat"), "b":("b","b","bed"), "f":("f","f","fish"), "l":("l","l","leg"),
 "ff":("f","f","puff"), "ll":("l","l","bell"), "ss":("s","s","moss"), "j":("j","dʒ","jam"),
 "v":("v","v","van"), "w":("w","w","web"), "x":("x","ks","fox"), "y":("y","j","yak"),
 "z":("z","z","zip"), "zz":("z","z","buzz"), "qu":("qu","kw","quilt"),
 "sh":("sh","ʃ","ship"), "ch":("ch","tʃ","chick"), "th":("th","θ","thumb"), "ng":("ng","ŋ","king"),
}
# (new graphemes, new heart words, words, visitor, story title, pages)
# A word marked * has a picture in the art catalog. A visitor moves into the
# meadow when the lesson's plant is fully grown.
# A page is (sentence, "background; sprite x y height ...") on a 300 x 200 stage,
# where x is the middle and y the bottom. "f" flips a sprite, "r-90" turns it.
L = [
 ("a t","", "at","snail","",[]),
 ("s p","", "sat pat tap* sap","bee","",[]),
 ("i n","a", "pin* pan* ant* nap* sit tin*","ant","Tap",[
   ("Nan sat.","room; seat 120 186 118 f; nan 126 176 128; cat 222 188 62"),
   ("Tap a pan.","room; nan 100 188 134; pan 206 170 84"),
   ("Tap a tin.","room; nan 100 188 134; tin 200 188 74; cat 256 190 58 f"),
   ("Nan naps.","room; seat 130 186 118 f; nan-asleep 136 176 128; zzz 204 86 44; cat-asleep 230 190 58 f")]),
 ("m d","the is", "map* dad* man* mat* sad* dip","butterfly","Sam naps",[
   ("Sam is sad.","room; sad 150 188 134"),
   ("Dad sits.","room; seat 190 186 118; dad 184 178 128; sad 92 188 112"),
   ("Dad pats Sam.","room; dad 130 188 138; sam 212 188 112"),
   ("Sam naps.","room; mat 150 194 60; sam-asleep 150 184 118; zzz 210 92 42; dad 48 190 126")]),
 ("g o","", "dog* pig* pot* mop* top dig","pig","On the mat",[
   ("The dog sat on the mat.","room; mat 150 196 80; dog 150 184 100"),
   ("A pig sat on the dog.","room; mat 150 196 80; dog 146 186 98; pig 138 112 84"),
   ("The dog is sad.","room; mat 150 196 80; pig 194 186 92; dog-asleep 88 190 88 f; drops 76 116 34"),
   ("The pig and the dog nap on the mat.","nightroom; mat 150 198 100; pig-asleep 196 186 88 f; dog-asleep 106 186 92; zzz 158 88 42")]),
 ("c k","I", "cat* cap* kid* camp* cot kit","cat","I am a cat",[
   ("I am a cat.","field; cat 150 188 140"),
   ("I nap in a cap.","room; cap 150 200 130; cat-asleep 144 158 84"),
   ("I nap on a mat.","room; mat 150 196 80; cat-asleep 150 184 104; zzz 214 92 42"),
   ("Can I nap on Dad?","room; seat 196 186 124; dad 190 178 132; cat 84 188 90"),
   ("I can.","room; seat 156 186 124; dad-asleep 150 178 132; cat-asleep 154 172 66; zzz 220 78 42")]),
 ("ck e","to", "sock* pen* net* ten* nest* tent*","dog","The tent",[
   ("Ted and Meg get in the tent.","field; tent 206 188 142; ted 74 188 100; meg 124 190 100"),
   ("The dog gets in the tent.","tent; ted 84 186 104; meg 224 186 104; dog 154 190 92"),
   ("Ted can nap in it.","tent; ted 88 186 104; zzz 132 84 40; meg 226 186 104; dog-asleep 160 190 86"),
   ("The dog got a sock.","field; tent 60 180 112; dog 158 190 108; sock 236 192 62 r80")]),
 ("u r","go", "sun* duck* cup* rat* truck* drum*","duck","Duck in the mud",[
   ("The sun is up.","field; sun 226 84 80; duck 100 188 90"),
   ("A duck can run.","field; duck 190 184 104; tree 48 170 120"),
   ("The duck ran in the mud.","field; mud 156 198 110; duck 150 188 104; spots 150 192 70"),
   ("Mud on the rug!","room; rug 150 198 110; spots 142 188 84; duck 206 184 92"),
   ("The duck sat in the sun.","field; sun 70 90 84; duck 180 190 110")]),
 ("h b","has", "hat* bed* bus* hen* bug* crab*","hen","The hen and the bug",[
   ("A hen has a big red hat.","field; hen 146 190 122; redhat 170 104 58"),
   ("A bug is in the hat.","field; hen 74 188 104; bug 206 156 56; redhat 206 196 92"),
   ("Is the hen mad?","field; hen 130 190 132; bug 234 192 52 f"),
   ("The hen is not mad.","field; hen 110 190 122; bug 206 190 66 f"),
   ("The bug can nap in the hat.","night; bug 192 162 58; redhat 192 198 96; zzz 240 104 40; hen 76 190 100")]),
 ("f l","no", "leg* log* frog* flag* milk* fog*","frog","Frog on a log",[
   ("Frog is on a log.","field; log 156 206 116; frog 150 152 88"),
   ("The log is in the pond.","pond; log 160 204 112; frog 156 152 82"),
   ("It is damp and soft.","pond; log 150 206 126; moss 150 152 60"),
   ("A big fog slid in.","fog; log 160 204 112; fog 90 150 96; fog 222 128 90"),
   ("Frog sat in the fog.","fog; log 156 204 112; frog 152 152 86; fog 236 174 80; fog 62 190 74")]),
 ("ff ll ss","we", "bell* hill* doll* dress* puff* moss*","sheep","Up the hill",[
   ("We go up the hill.","hill; dad 96 178 100; girl 164 134 84"),
   ("We sit on the soft moss.","hill; moss 190 134 92; dad 164 122 96; girl 224 122 82"),
   ("I can smell the mint.","hill; mint 206 138 78; girl 142 156 100"),
   ("The sun sets.","sunset; dad 96 190 100; girl 156 192 80"),
   ("We go to bed.","nightroom; bed-red 220 192 112; bed 84 194 112; girl 152 194 84")]),
 ("j v","he", "van* jet* jam* jug* vest* jump","rabbit","Jen the vet",[
   ("Jen is a vet.","room; jen 140 190 142; cat 230 190 74 f"),
   ("Jen has a red van.","road; van 188 192 114; jen 62 192 124"),
   ("A sick hen is in the van.","road; van 140 192 146; hen 113 121 50"),
   ("Jen can help the hen.","room; jen 110 190 138; hen 214 190 84 f"),
   ("The hen can hop!","field; hen 170 150 96; jen 66 192 130; chick 256 194 54 f")]),
 ("w x","was", "fox* box* web* six* swim* wet","fox","Fox in a box",[
   ("A fox sat in a box.","field; fox 146 162 102; boxfront 150 202 112"),
   ("Drip, drop, drip.","rain; fox 146 162 102; boxfront 150 202 112"),
   ("The grass was wet.","rain; mint 60 192 60; moss 220 194 70; mint 250 188 52"),
   ("Fox was snug in the box.","rain; tree 236 178 140; fox 118 164 98; boxfront 122 202 108"),
   ("Fox slept well.","night; fox-asleep 146 164 102; boxfront 150 202 112; zzz 216 92 44")]),
 ("y z zz","my", "zip* yam* buzz* yak* fizz yes","yak","My yak",[
   ("My yak has a red hat.","field; yak 150 190 140; redhat 177 91 58"),
   ("Yes, a red hat!","field; girlup 76 190 106; redhat 196 180 118"),
   ("My yak has a vest.","field; yak 118 190 128; vest 236 186 92"),
   ("I zip it up.","field; girl 84 190 110; vest 200 188 120; zip 200 186 104"),
   ("My yak is snug.","night; yak 140 190 138; redhat 167 91 56; girl 246 192 88")]),
 ("qu","", "quilt* squid* quack* quiz quick","hedgehog","The quilt",[
   ("I had a big quilt.","room; bed 158 194 140; quilt 184 178 70; girl 48 192 94"),
   ("The cat got in the quilt.","room; cat 150 152 96; quilt 150 200 96"),
   ("The dog got in the quilt.","room; cat 104 152 88; dog 194 150 90; quilt 150 202 104"),
   ("Is it a big quilt?","room; quilt 196 188 128; girl 66 190 104; cat 116 194 62"),
   ("Yes. We fit.","nightroom; cat-asleep 86 152 80; girl-asleep 150 152 92; dog-asleep 216 152 84; quilt 104 204 96; quilt 194 204 96")]),
 ("sh","she", "fish* ship* shell* brush* shop* shed","crab","The shell",[
   ("She has a shell.","beach; girl 130 190 118; shell 200 176 58"),
   ("She got it on the sand.","beach; shell 172 190 76; crab 250 194 58; girl 72 188 104"),
   ("It has a hush in it.","beach; shell 150 186 130"),
   ("Hush, hush, hush.","beach; ship 206 112 70; shell 82 192 66"),
   ("She sat in the sun.","beach; sun 232 82 72; girl 130 192 112; shell 206 194 46")]),
 ("ch","of", "chick* lunch* chess* bench* chest chin","chick","Lunch on a bench",[
   ("We sit on a bench.","field; bench 150 192 118; dad 112 182 116; girl 192 182 100"),
   ("I munch on a plum.","field; girl 120 190 122; plum 200 156 58"),
   ("Dad has a bun.","field; dad 120 190 136; bun 206 150 58"),
   ("A chick hops up to us.","field; bench 90 188 108; dad 70 178 108; girl 124 178 90; chick 238 194 66 f"),
   ("The chick gets a bit of bun.","field; chick 126 192 104; bun 224 194 48")]),
 ("th","this", "bath* moth* path* thin thick cloth","moth","The moth",[
   ("A moth sat on my lamp.","nightroom; lamp 150 192 134; moth 168 116 60"),
   ("It is thin and soft.","nightroom; moth 150 166 130"),
   ("I sit still.","nightroom; seat 146 188 118 f; girl 152 178 116; lamp 250 190 100"),
   ("The moth is still.","nightroom; lamp 160 194 140; moth 128 104 56"),
   ("This moth is my pal.","nightroom; girlup 130 190 118; moth 206 98 64")]),
 ("ng","said", "ring* king* wing* swing* song* long","swan","The long song",[
   ("The king has a long song.","room; king 120 190 138; song 206 110 66; song 256 78 40"),
   ("He can sing it on the swing.","field; swing 160 194 160; king 160 176 104; song 252 96 44"),
   ("He can sing it in the bath.","room; king 128 142 110; bath 150 194 124; song 234 88 46"),
   ("Hush, said the cat.","nightroom; cat 140 190 124"),
   ("The king went to bed.","nightroom; bed-red 194 194 134; king 70 192 116; cat-asleep 262 196 50 f")]),
 ("","", "frog* ship* lunch* swing* quilt* shelf","owl","The sun has set",[
   ("The sun has set.","sunset; duck 80 190 62"),
   ("The duck is still on the pond.","pond; duck 160 182 88"),
   ("The frog is still on the log.","pond; log 160 204 112; frog 156 152 84"),
   ("The fox has a long rest in the den.","night; fox-asleep 150 190 118; zzz 222 98 42"),
   ("This is the end.","night; owl 78 186 92; frog 150 194 56; duck 210 192 66; cat-asleep 264 194 62 f")]),
]
PICTURES = {"kid": "girl", "buzz": "bee", "quack": "mallard", "mat": "doormat"}

def scene(text):
    bg,*items=[x.strip() for x in text.split(";")]
    out=[]
    for it in items:
        name,x,y,h,*opt=it.split()
        out.append({"art":name,"x":int(x),"y":int(y),"size":int(h),
                    "flip":"f" in opt,"turn":next((int(o[1:]) for o in opt if o[0]=="r"),0)})
    return {"background":"bg-"+bg,"sprites":out}

VOICED = set("a e i o u b d g l m n r v w y z j ng ll th".split())

def split(w):
    out=[]; i=0
    while i<len(w):
        g = w[i:i+2] if w[i:i+2] in G else w[i]
        if g not in G: raise ValueError(f"unknown letter {g!r} in {w}")
        out.append(g); i+=len(g)
    return out

def main():
    known, hearts, lessons, errs = set(), set(), [], []
    for n,(new,hw,words,visitor,title,pages) in enumerate(L,1):
        known |= set(new.split()); hearts |= {h.lower() for h in hw.split()}
        def check(w, where):
            gs = split(w)
            miss = [g for g in gs if g not in known]
            if miss: errs.append(f"lesson {n} {where}: {w} needs {miss}")
            if len(gs)>2 and gs[-1]=="s" and gs[-2] in VOICED-{"a","e","i","o","u"} : errs.append(f"lesson {n} {where}: {w} ends in a z sound")
            for a,b in zip(gs,gs[1:]):
                if a=="n" and b in("k","g","c","x"): errs.append(f"lesson {n}: {w} n sounds like ng")
            return gs
        ws=[]
        for item in words.split():
            t=item.rstrip("*"); pic=PICTURES.get(t,t) if item!=t else ""
            ws.append({"text":t,"graphemes":check(t,"word"),"picture":pic})
        for s,_ in pages:
            for w in re.findall(r"[A-Za-z]+",s):
                if w.lower() not in hearts: check(w.lower(),"story")
        lessons.append({"graphemes":new.split(),"heartWords":hw.split(),"words":ws,"visitor":visitor,"title":title,
                        "pages":[{"text":s,"scene":scene(p)} for s,p in pages]})
    art={p.parent.name[:-9] for p in pathlib.Path("Meadow/Assets.xcassets/Art").glob("*.imageset/*.svg")}
    used={w["picture"] for l in lessons for w in l["words"] if w["picture"]}|{l["visitor"] for l in lessons}
    for l in lessons:
        for q in l["pages"]: used|={q["scene"]["background"]}|{x["art"] for x in q["scene"]["sprites"]}
    used|={PICTURES.get(x[2],x[2]) for x in G.values()}
    errs+=[f"no art called {a}" for a in sorted(used-art)]
    if errs: sys.exit("\n".join(errs))
    out={"graphemes":[{"text":k,"sound":s,"ipa":i,"example":e,"picture":PICTURES.get(e,e)} for k,(s,i,e) in G.items()],"lessons":lessons}
    with open("Meadow/Resources/curriculum.json","w",encoding="utf-8") as f:
        json.dump(out,f,ensure_ascii=False,indent=1); f.write("\n")
    print(f"{len(lessons)} lessons, {sum(len(l['words']) for l in lessons)} words, {sum(len(l['pages']) for l in lessons)} pages")

if __name__=="__main__": main()
