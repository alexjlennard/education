#!/usr/bin/env python3
"""Three quiet sound effects, made from scratch. Writes Meadow/Resources/fx-*.wav."""
import wave
import numpy as np
R=22050; q=np.random.default_rng(4)
def low(x,k):
    f=np.fft.rfft(x); hz=np.fft.rfftfreq(len(x),1/R); return np.fft.irfft(f/(1+(hz/k)**4),len(x))
def save(name,a,peak):
    a=a/np.abs(a).max()*peak
    with wave.open(f"Meadow/Resources/fx-{name}.wav","wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((a*32767).astype("<i2").tobytes())
n=int(R*3.2); water=low(q.normal(size=n),900)*.5
for _ in range(60):
    i=q.integers(0,n-R//8); t=np.arange(R//10)/R; f=q.uniform(500,1300)
    water[i:i+len(t)]+=np.sin(2*np.pi*(f*t+f*3*t*t))*np.exp(-t*45)*q.uniform(.1,.5)
ramp=int(R*.35); water[:ramp]*=np.linspace(0,1,ramp); water[-ramp:]*=np.linspace(1,0,ramp); save("water",water,.22)
n=int(R*.7); t=np.arange(n)/R; save("leaves",(q.normal(size=n)-low(q.normal(size=n),1500))*np.sin(np.pi*t/.7)**2*(1+.6*np.sin(2*np.pi*9*t)),.08)
t=np.arange(int(R*1.6))/R; note=sum(np.where(t>=d,np.sin(2*np.pi*f*(t-d))*np.exp(-np.clip(t-d,0,9)*4)*np.clip((t-d)/.012,0,1),0) for f,d in((392,0),(523.25,.22),(659.25,.44))); save("grow",note,.16)
