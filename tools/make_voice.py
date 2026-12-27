#!/usr/bin/env python3
"""Records everything Meadow says, ahead of time, with an AI voice.

Writes Meadow/Resources/Voice/*.m4a and voice.json (what is said -> file name).
Setup: pip install kokoro-onnx soundfile numpy, plus ffmpeg, plus the two model
files from github.com/thewh1teagle/kokoro-onnx/releases (model-files-v1.0).
Run from the repository root:
    python3 tools/make_voice.py kokoro-v1.0.onnx voices-v1.0.bin
"""
import json, pathlib, re, subprocess, sys
import numpy as np

OUT=pathlib.Path("Meadow/Resources/Voice"); RATE=24000; VOICE="af_heart"
LINES=["This letter says.","These letters say.","Now you say it.","Trace the letter, and help the vine grow.",
 "Which one says.","That one says.","What sound does this start with?","Slide your finger along. What's the word?",
 "Read the word. Then find its picture.","Let's build.","This word is.","We learn this one by heart.",
 "You read it. Then open the leaves.","Your plant is thirsty. Hold the watering can over it.","Look how much it grew!",
 "Choose a seed to plant.","The meadow is resting now. Come back tomorrow.",
 "Your meadow is full. Tap any plant to read its story again.","Someone has come to live in your meadow.",
 "Welcome to your meadow. Tap the seed to begin."]
# sound -> (phonemes to speak, how to cut the sound out of them)
SOUNDS={"a":("ˈæ.","vowel"),"e":("ˈɛ.","vowel"),"i":("ˈɪ.","vowel"),"o":("ˈɑ.","vowel"),"u":("ˈʌ.","vowel"),
 "m":("mmm.","vowel"),"n":("nnn.","vowel"),"l":("hˈɪl.","tail"),"ng":("ɹˈɪŋ.","tail"),
 "s":("mˈɪs.","hiss"),"f":("ˈɔf.","hiss"),"sh":("wˈɪʃ.","hiss"),"th":("bˈæθ.","hiss"),"z":("bˈʌz.","buzz"),"v":("ɡˈɪv.","buzz"),
 "t":("hˈæt.","burst"),"p":("ˈʌp.","burst"),"k":("bˈæk.","burst"),"ch":("mˈʌʧ.","burst"),"x":("fˈɑks.","burst"),
 "h":("hˈʌ","breath"),"b":("bˈʌ","start"),"d":("dˈʌ","start"),"g":("ɡˈʌ","start"),"j":("ʤˈʌ","start"),
 "r":("ɹˈʌ","start"),"w":("wˈʌ","start"),"y":("jˈʌ","start"),"qu":("kwˈʌ","start")}

def frames(a):
    h=RATE//100; level=[]; low=[]
    for i in range(0,len(a)-2*h,h):
        w=a[i:i+2*h]*np.hanning(2*h); s=np.abs(np.fft.rfft(w))**2; f=np.fft.rfftfreq(2*h,1/RATE)
        level.append(10*np.log10(w.var()+1e-9)); low.append(s[f<1000].sum()/(s.sum()+1e-15))
    return np.array(level),np.array(low),h
def lengthen(a,seconds):
    """Overlaps copies of a steady sound to hold it for longer."""
    n=int(seconds*RATE)
    if len(a)>=n: return a[:n]
    fade=min(len(a)//3,RATE//25); out=a.copy()
    while len(out)<n:
        r=np.linspace(0,np.pi/2,fade); mid=a[len(a)//6:-len(a)//6 or None] if len(a)>6*fade else a
        out=np.concatenate([out[:-fade],out[-fade:]*np.cos(r)+mid[:fade]*np.sin(r),mid[fade:]])
    return out[:n]
def finish(a,rise=.012,fall=.05,peak=.13):
    a=a.astype(np.float64); r,f=int(rise*RATE),min(int(fall*RATE),len(a)//2)
    a[:r]*=np.linspace(0,1,r); a[-f:]*=np.linspace(1,0,f)**1.5
    loud=np.sqrt(np.mean(np.sort(a**2)[len(a)//2:])); a*=peak/(loud+1e-9)
    return np.clip(a,-.97,.97)
def cut(a,how):
    v,low,h=frames(a); on=np.where(v>-48)[0]; first,last=on[0],on[-1]+1
    if how=="vowel": return finish(a[first*h:min(last,first+48)*h],fall=.12)
    if how=="tail": return finish(lengthen(a[(last-22)*h:(last-3)*h],.5),fall=.12)
    if how in("hiss","buzz"):
        i=last-1
        while i>first and (low[i]<.6 or v[i]<-42): i-=1
        return finish(lengthen(a[(i+(3 if how=="hiss" else -14))*h:(last-3)*h],.55),rise=.04,fall=.12)
    if how=="burst":
        i=last-1
        while i>first and v[i]>-46: i-=1
        return finish(a[i*h:(last+3)*h],rise=.003)
    if how=="breath":
        i=first
        while low[i]>.6 or v[i]>-26: i+=1
        j=i
        while low[j]<.6 and v[j]<-26: j+=1
        return finish(lengthen(a[i*h:j*h],.32),rise=.04,fall=.1,peak=.08)
    loud=np.where(v>-20)[0][0]
    return finish(a[first*h:(loud+11)*h],fall=.07)

AT_END={"x","ng","ck","ff","ll","ss","zz"}
def slug(t): return "v-"+re.sub(r"[^a-z]+","-",t.lower().replace("'","")).strip("-")
def what_is_said():
    c=json.load(open("Meadow/Resources/curriculum.json")); plants=json.load(open("Meadow/Resources/plants.json"))
    said=list(LINES)+[p["text"] for l in c["lessons"] for p in l["pages"]]
    said+=[w["text"] for l in c["lessons"] for w in l["words"]]+[h for l in c["lessons"] for h in l["heartWords"]]
    said+=sorted({w.strip(".,!?").lower() for l in c["lessons"] for p in l["pages"] for w in p["text"].split()})
    said+=[l["visitor"] for l in c["lessons"]]
    said+=[("like the end of " if g["text"] in AT_END else "as in ")+g["example"] for g in c["graphemes"]]
    said+=[f"You grew {'an' if p['name'][0] in 'aeiou' else 'a'} {p['name']}." for p in plants]
    out={}
    for t in said: out.setdefault("I" if t=="i" else t,None)
    return list(out)
# Said alone, these need spelling out to come out right.
SPOKEN={"a":"ɐ","the":"ðə","to":"tˈuː","of":"ˈʌv","I":"ˈaɪ","has":"hˈæz","was":"wˈʌz","he":"hˈiː","she":"ʃˈiː","we":"wˈiː","is":"ˈɪz","as":"ˈæz","this":"ðˈɪs","us":"ˈʌs","am":"ˈæm"}

def main():
    from kokoro_onnx import Kokoro
    import soundfile as sf
    k=Kokoro(*sys.argv[1:3]); OUT.mkdir(parents=True,exist_ok=True); manifest={}
    # Existing recordings are kept, so delete one (or all) to record it again.
    def save(name,a):
        sf.write("/tmp/voice.wav",a,RATE)
        subprocess.run(["ffmpeg","-y","-loglevel","error","-i","/tmp/voice.wav","-c:a","aac","-b:a","56k",str(OUT/f"{name}.m4a")],check=True)
    have=lambda name: (OUT/f"{name}.m4a").exists()
    for s,(ph,how) in SOUNDS.items():
      if not have(f"v-sound-{s}"): save(f"v-sound-{s}",cut(k.create(ph,voice=VOICE,speed=.8,is_phonemes=True)[0],how))
    for t in what_is_said():
        name=slug(t); assert name not in manifest.values(),(t,name)
        manifest[t]=name
        if have(name): continue
        if t in SPOKEN: a,_=k.create(SPOKEN[t]+".",voice=VOICE,speed=.8,is_phonemes=True)
        else: a,_=k.create(t if t[-1] in ".!?" else t+".",voice=VOICE,speed=.8 if " " not in t else .86,lang="en-us")
        v,_,h=frames(a); on=np.where(v>-55)[0]; a=a[max(0,on[0]-3)*h:(on[-1]+8)*h]
        save(name,finish(a,.01,.04))
    for f in OUT.glob("*.m4a"):
        if f.stem not in manifest.values() and not f.stem.startswith("v-sound-"): f.unlink()
    json.dump(manifest,open("Meadow/Resources/voice.json","w"),ensure_ascii=False,indent=0)
    print(len(manifest),"lines and",len(SOUNDS),"sounds")
if __name__=="__main__": main()
