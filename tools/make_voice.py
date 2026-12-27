#!/usr/bin/env python3
"""Records everything Meadow says, ahead of time, with an ElevenLabs voice.

Writes Meadow/Resources/Voice/*.m4a and voice.json (what is said -> file name).
Needs numpy, ffmpeg and an ElevenLabs key, which is read from the environment
and never saved. The app itself needs no key. Run from the repository root:
    ELEVENLABS_API_KEY=... python3 tools/make_voice.py
"""
import json, os, pathlib, re, subprocess, urllib.request
import numpy as np

OUT=pathlib.Path("Meadow/Resources/Voice"); RATE=24000
VOICE="EXAVITQu4vr4xnSDxMaL"; MODEL="eleven_v4"  # Sarah
LINES=["This letter says.","These letters say.","Now you say it.","Trace the letter, and help the vine grow.",
 "Which one says.","That one says.","What sound does this start with?","Slide your finger along. What's the word?",
 "Read the word. Then find its picture.","Let's build.","This word is.","We learn this one by heart.",
 "You read it. Then open the leaves.","Your plant is thirsty. Hold the watering can over it.","Look how much it grew!",
 "Choose a seed to plant.","The meadow is resting now. Come back tomorrow.",
 "Your meadow is full. Tap any plant to read its story again.","Someone has come to live in your meadow.",
 "Welcome to your meadow. Tap the seed to begin.",
 "Welcome to your meadow. Tap the robin to play a listening game.","Which one starts with.","starts with.","Which one rhymes with.",
 "They rhyme. They sound the same at the end.","I'll say a word very slowly.","Which one is it?","Tap the drum for each part of the word.",
 "The robin liked listening with you.","Look, a new blossom on the tree.","Ask a grown-up to write your name on the sign.",
 "This sign is for your name. Listen to the sounds in it.","Now put your name on the sign. Which letter comes first?","That's your name!",
 "Catch the fish that says.","Look, a water lily opened on your pond.","Read the word. Then find it in the grass.",
 "Choose one to keep in your meadow.","Where should it live? Tap a spot."]
# sound -> (phonemes to speak, how to cut the sound out of them)
SOUNDS={"a":("æ","whole"),"e":("ɛ","whole"),"i":("ɪ","whole"),"o":("ɑ","whole"),"u":("ʌ","whole"),
 "m":("mmm","whole"),"n":("nnn","whole"),"ng":("ŋŋŋ","whole"),"l":("lː","whole"),
 "s":("sss","whole"),"f":("fff","whole"),"sh":("ʃʃʃ","whole"),"th":("θθθ","whole"),"z":("zː","whole"),"v":("vvv","whole"),
 "t":("hæt","burst"),"p":("ʌp","burst"),"k":("bæk","burst"),"ch":("mʌtʃ","burst"),"x":("ks","whole"),
 "h":("h","whole"),"b":("bə","start"),"d":("də","start"),"g":("ɡə","start"),"j":("dʒə","start"),
 "r":("ɹː","start"),"w":("wə","start"),"y":("jə","start"),"qu":("kwə","start"),
 "ee":("iː","whole")}

def frames(a):
    h=RATE//100; level=[]; low=[]
    for i in range(0,len(a)-2*h,h):
        w=a[i:i+2*h]*np.hanning(2*h); s=np.abs(np.fft.rfft(w))**2; f=np.fft.rfftfreq(2*h,1/RATE)
        level.append(10*np.log10(w.var()+1e-9)); low.append(s[f<1000].sum()/(s.sum()+1e-15))
    return np.array(level),np.array(low),h
def finish(a,rise=.012,fall=.05,peak=.13):
    a=a.astype(np.float64); r,f=int(rise*RATE),min(int(fall*RATE),len(a)//2)
    a[:r]*=np.linspace(0,1,r); a[-f:]*=np.linspace(1,0,f)**1.5
    loud=np.sqrt(np.mean(np.sort(a**2)[len(a)//2:])); a*=peak/(loud+1e-9)
    return np.clip(a,-.97,.97)
def cut(a,how):
    v,low,h=frames(a); on=np.where(v>-48)[0]; first,last=on[0],on[-1]+1
    if how=="whole":
        on=np.where(v>v.max()-30)[0]
        return finish(a[max(0,on[0]-1)*h:min(on[-1]+1,on[0]+90)*h],rise=.02,fall=.15)
    high=v+10*np.log10(1.0001-low)  # how loud it is above the hum of the voice
    if how=="burst":
        vowel=int(np.argmax(v)); gap=vowel+int(np.argmin(v[vowel:vowel+45]))
        while gap>vowel and v[gap-1]<v[gap]+3: gap-=1
        peak=gap+int(np.argmax(high[gap:gap+25])); i=peak
        while i>vowel and high[i-1]>high[peak]-25: i-=1
        j=peak
        while j<len(v)-1 and v[j]>v[peak]-28: j+=1
        return finish(a[max(0,i-1)*h:(j+1)*h],rise=.003,fall=.06)
    opens=int(np.where(high>high.max()-14)[0][0])
    return finish(a[first*h:(opens+12)*h],fall=.07)

AT_END={"x","ng","ck","ff","ll","ss","zz"}
# The beats of a word, as the listening games say them.
PARTS={"rob":"ˈɹɑb","in":"ɪn","rab":"ˈɹæb","bit":"bɪt","hedge":"ˈhɛdʒ","hog":"hɑɡ","ig":"ˈɪɡ","loo":"luː","but":"ˈbʌt","ter":"tɚ","fly":"flaɪ","um":"ʌm","brel":"ˈbɹɛl","la":"lə","oc":"ˈɑk","to":"tə","pus":"pʊs"}
def slug(t): return "v-"+re.sub(r"[^a-z]+","-",t.lower().replace("'","")).strip("-")
def what_is_said():
    c=json.load(open("Meadow/Resources/curriculum.json")); plants=json.load(open("Meadow/Resources/plants.json"))
    said=list(LINES)+[p["text"] for l in c["lessons"] for p in l["pages"]]
    said+=[w["text"] for l in c["lessons"] for w in l["words"]]+[h for l in c["lessons"] for h in l["heartWords"]]
    said+=sorted({w.strip(".,!?").lower() for l in c["lessons"] for p in l["pages"] for w in p["text"].split()})
    said+=[l["visitor"] for l in c["lessons"]]
    said+=[("like the end of " if g["text"] in AT_END else "as in ")+g["example"] for g in c["graphemes"]]
    said+=[f"You grew {'an' if p['name'][0] in 'aeiou' else 'a'} {p['name']}." for p in plants]
    games=json.load(open("Meadow/Resources/listening.json"))
    said+=[b["word"] for b in games["beats"]]+["beat "+b for b in PARTS]+[w for f in games["first"] for w in f["words"]]+[w for r in games["rhymes"] for w in r]+games["slow"]
    out={}
    for t in said: out.setdefault("I" if t=="i" else t,None)
    return list(out)
# Said alone, these need spelling out to come out right.
SPOKEN={"a":"ə","the":"ðə","to":"tuː","of":"ʌv","I":"aɪ","has":"hæz","was":"wʌz","he":"hiː","she":"ʃiː","we":"wiː","is":"ɪz","as":"æz","this":"ðɪs","us":"ʌs","am":"æm","pot":"pɑt","vet":"vɛt"}
# Every take comes out a little differently. These sounded clearest on a take other than the first.
TAKES={"I nap in a cap.":2,"Can I nap on Dad?":2,
 "I had a big quilt.":2,"A chick hops up to us.":2,"He can sing it in the bath.":2,"The king went to bed.":2,"tap":2,"pan":2,"kit":2,"sock":2,"I":2,"can":2,"had":2,"pats":2,"still":2,"like the end of fox":2,"Tap a tin.":3,"Mud on the rug!":3,"sit":3,"pig":3,"as in igloo":3,"owl":4,"igloo":3,"/h":2}

def speak(text,take=1):
    ask=urllib.request.Request(f"https://api.elevenlabs.io/v1/text-to-speech/{VOICE}?output_format=pcm_{RATE}",
        json.dumps({"text":text,"model_id":MODEL,"seed":take}).encode(),
        {"xi-api-key":os.environ["ELEVENLABS_API_KEY"],"content-type":"application/json"})
    with urllib.request.urlopen(ask,timeout=90) as r: a=np.frombuffer(r.read(),"<i2")/32768
    return a*.6/np.abs(a).max()
def script(t):
    if t.startswith("beat "): return f"/{PARTS[t[5:]]}/"
    return f"/{SPOKEN[t]}/" if t in SPOKEN else t if t[-1] in ".!?" else t+"."
def trim(a):
    v,_,h=frames(a); on=np.where(v>-50)[0]
    return finish(a[max(0,on[0]-3)*h:(on[-1]+8)*h],.01,.06)

def main():
    OUT.mkdir(parents=True,exist_ok=True); manifest={}
    # Existing recordings are kept, so delete one (or all) to record it again.
    def save(name,a):
        subprocess.run(["ffmpeg","-y","-loglevel","error","-f","s16le","-ar",str(RATE),"-ac","1","-i","-",
            "-c:a","aac","-b:a","64k",str(OUT/f"{name}.m4a")],input=(a*32767).astype("<i2").tobytes(),check=True)
    have=lambda name: (OUT/f"{name}.m4a").exists()
    for s,(ph,how) in SOUNDS.items():
        if not have(f"v-sound-{s}"): save(f"v-sound-{s}",cut(speak(f"/{ph}/",TAKES.get("/"+s,1)),how))
    for t in what_is_said():
        name=slug(t); assert name not in manifest.values(),(t,name)
        manifest[t]=name
        if not have(name): save(name,trim(speak(script(t),TAKES.get(t,1))))
    for f in OUT.glob("*.m4a"):
        if f.stem not in manifest.values() and not f.stem.startswith("v-sound-"): f.unlink()
    json.dump(manifest,open("Meadow/Resources/voice.json","w"),ensure_ascii=False,indent=0)
    print(len(manifest),"lines and",len(SOUNDS),"sounds")
if __name__=="__main__": main()
