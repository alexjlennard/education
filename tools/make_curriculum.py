#!/usr/bin/env python3
"""Source of truth for the lessons. Writes Meadow/Resources/curriculum.json.

Refuses to write if any word or story uses a letter pattern that has not been
taught yet. Run from the repository root: python3 tools/make_curriculum.py
"""
import json, re, sys

# grapheme -> (sound id, IPA, example for the grown-up recording it)
G = {
 "a":("a","æ","ant"), "t":("t","t","tap"), "s":("s","s","sun"), "p":("p","p","pig"),
 "i":("i","ɪ","in"), "n":("n","n","net"), "m":("m","m","map"), "d":("d","d","dog"),
 "g":("g","ɡ","goat"), "o":("o","ɒ","on"), "c":("k","k","cat"), "k":("k","k","kid"),
 "ck":("k","k","duck"), "e":("e","ɛ","egg"), "u":("u","ʌ","up"), "r":("r","ɹ","red"),
 "h":("h","h","hat"), "b":("b","b","bed"), "f":("f","f","fan"), "l":("l","l","leg"),
 "ff":("f","f","off"), "ll":("l","l","bell"), "ss":("s","s","moss"), "j":("j","dʒ","jam"),
 "v":("v","v","van"), "w":("w","w","web"), "x":("x","ks","fox"), "y":("y","j","yes"),
 "z":("z","z","zip"), "zz":("z","z","buzz"), "qu":("qu","kw","quilt"),
 "sh":("sh","ʃ","ship"), "ch":("ch","tʃ","chin"), "th":("th","θ","thin"), "ng":("ng","ŋ","ring"),
}
# (new graphemes, new heart words, "word[=picture] ...", story title, [(sentence, picture)])
L = [
 ("a t","", "at","",[]),
 ("s p","", "sat pat tap=🚰 sap","",[]),
 ("i n","a", "pin=📌 pan=🍳 ant=🐜 nap=😴 sit tin=🥫","Tap",[
   ("Nan sat.","👵🪑"),("Tap a pan.","🍳"),("Tap a tin.","🥫"),("Nan naps.","😴")]),
 ("m d","the is", "map=🗺️ dad=👨 sad=😢 man mat dip","Sam naps",[
   ("Sam is sad.","👦😢"),("Dad sits.","👨🪑"),("Dad pats Sam.","👨👦"),("Sam naps.","👦💤")]),
 ("g o","", "dog=🐶 pig=🐷 pot=🍲 top dig mop=🧹","On the mat",[
   ("The dog sat on the mat.","🐶"),("A pig sat on the dog.","🐷🐶"),("The dog is sad.","🐶💧"),("The pig and the dog nap on the mat.","🐷🐶💤")]),
 ("c k","I", "cat=🐱 cap=🧢 kid=🧒 cot camp=🏕️ kit","I am a cat",[
   ("I am a cat.","🐱"),("I nap in a cap.","🐱🧢"),("I nap on a mat.","🐱💤"),("Can I nap on Dad?","🐱👨"),("I can.","👨🐱💤")]),
 ("ck e","to", "sock=🧦 pen=🖊️ net=🥅 ten=🔟 nest=🪺 tent=⛺","The tent",[
   ("Ted and Meg get in the tent.","👦👧⛺"),("The dog gets in the tent.","🐶⛺"),("Ted can nap in it.","👦💤"),("The dog got a sock.","🐶🧦")]),
 ("u r","go", "sun=☀️ duck=🦆 cup=🥤 rat=🐀 truck=🚚 drum=🥁","Duck in the mud",[
   ("The sun is up.","☀️"),("A duck can run.","🦆"),("The duck ran in the mud.","🦆🟤"),("Mud on the rug!","🐾"),("The duck sat in the sun.","🦆☀️")]),
 ("h b","has", "hat=🎩 bed=🛏️ bus=🚌 hen=🐔 bug=🐛 crab=🦀","The hen and the bug",[
   ("A hen has a big red hat.","🐔👒"),("A bug is in the hat.","🐛👒"),("Is the hen mad?","🐔"),("The hen is not mad.","🐔🤎"),("The bug can nap in the hat.","🐛💤")]),
 ("f l","no", "leg=🦵 log=🪵 frog=🐸 flag=🚩 milk=🥛 fog=🌫️","Frog on a log",[
   ("Frog is on a log.","🐸🪵"),("The log is in the pond.","🪵💧"),("It is damp and soft.","🌿"),("A big fog slid in.","🌫️"),("Frog sat in the fog.","🐸🌫️")]),
 ("ff ll ss","we", "bell=🔔 hill=⛰️ doll=🪆 dress=👗 puff=💨 moss","Up the hill",[
   ("We go up the hill.","⛰️"),("We sit on the soft moss.","🌿"),("I can smell the mint.","🌱"),("The sun sets.","🌅"),("We go to bed.","🛏️")]),
 ("j v","he", "van=🚐 jet=✈️ jam=🍓 jug=🫗 vest=🦺 jump","Jen the vet",[
   ("Jen is a vet.","👩‍⚕️"),("Jen has a red van.","🚐"),("A sick hen is in the van.","🐔🚐"),("Jen can help the hen.","👩‍⚕️🐔"),("The hen can hop!","🐔")]),
 ("w x","was", "fox=🦊 box=📦 web=🕸️ six=6️⃣ swim=🏊 wet","Fox in a box",[
   ("A fox sat in a box.","🦊📦"),("Drip, drop, drip.","💧💧💧"),("The grass was wet.","🌧️"),("Fox was snug in the box.","🦊📦"),("Fox slept well.","🦊💤")]),
 ("y z zz","my", "zip=🤐 yam=🍠 yes buzz=🐝 yak=🐂 fizz","My yak",[
   ("My yak has a red hat.","🐂🎩"),("Yes, a red hat!","🎩"),("My yak has a vest.","🐂🦺"),("I zip it up.","🦺"),("My yak is snug.","🐂")]),
 ("qu","", "quilt quiz squid=🦑 quick quack=🦆","The quilt",[
   ("I had a big quilt.","🛏️"),("The cat got in the quilt.","🐱"),("The dog got in the quilt.","🐶"),("Is it a big quilt?","🐱🐶"),("Yes. We fit.","🐱🧒🐶")]),
 ("sh","she", "fish=🐟 ship=🚢 shell=🐚 brush=🪥 shop=🏪 shed","The shell",[
   ("She has a shell.","👧🐚"),("She got it on the sand.","🏖️"),("It has a hush in it.","🐚"),("Hush, hush, hush.","🌊"),("She sat in the sun.","👧☀️")]),
 ("ch","of", "chick=🐤 chin lunch=🥪 chess=♟️ chest bench","Lunch on a bench",[
   ("We sit on a bench.","👨👧"),("I munch on a plum.","🟣"),("Dad has a bun.","👨🥯"),("A chick hops up to us.","🐤"),("The chick gets a bit of bun.","🐤🥯")]),
 ("th","this", "bath=🛁 moth thin thick path=🛤️ cloth","The moth",[
   ("A moth sat on my lamp.","💡"),("It is thin and soft.","🤎"),("I sit still.","🧒"),("The moth is still.","💡"),("This moth is my pal.","🧒🤎")]),
 ("ng","said", "ring=💍 king=👑 wing=🪽 swing song=🎵 long","The long song",[
   ("The king has a long song.","🤴🎵"),("He can sing it on the swing.","🤴🌳"),("He can sing it in the bath.","🤴🛁"),("Hush, said the cat.","🐱"),("The king went to bed.","🤴🛏️")]),
 ("","", "frog=🐸 ship=🚢 lunch=🥪 swing quilt shelf","The sun has set",[
   ("The sun has set.","🌅"),("The duck is still on the pond.","🦆"),("The frog is still on the log.","🐸🪵"),("The fox has a long rest in the den.","🦊💤"),("This is the end.","🌙")]),
]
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
    for n,(new,hw,words,title,pages) in enumerate(L,1):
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
            t,_,pic = item.partition("=")
            ws.append({"text":t,"graphemes":check(t,"word"),"picture":pic})
        for s,_ in pages:
            for w in re.findall(r"[A-Za-z]+",s):
                if w.lower() not in hearts: check(w.lower(),"story")
        lessons.append({"graphemes":new.split(),"heartWords":hw.split(),"words":ws,"title":title,
                        "pages":[{"text":s,"picture":p} for s,p in pages]})
    if errs: sys.exit("\n".join(errs))
    out={"graphemes":[{"text":k,"sound":s,"ipa":i,"example":e} for k,(s,i,e) in G.items()],"lessons":lessons}
    with open("Meadow/Resources/curriculum.json","w",encoding="utf-8") as f:
        json.dump(out,f,ensure_ascii=False,indent=1); f.write("\n")
    print(f"{len(lessons)} lessons, {sum(len(l['words']) for l in lessons)} words, {sum(len(l['pages']) for l in lessons)} pages")

if __name__=="__main__": main()
