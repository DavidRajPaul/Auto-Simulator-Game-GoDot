"""Original procedural kitchen Foley, not field recordings. Python 3 + ffmpeg."""
import math, random, wave, subprocess, tempfile
from pathlib import Path
import numpy as np
OUT=Path(__file__).resolve().parents[2]/"assets/audio/ambient"
OUT.mkdir(parents=True,exist_ok=True)
rate=24000
rng=np.random.default_rng(188)
def write(name,y):
    y=np.clip(y,-.95,.95)
    with tempfile.NamedTemporaryFile(suffix=".wav") as f:
        with wave.open(f.name,"wb") as w:
            w.setparams((1,2,rate,len(y),"NONE","not compressed"))
            w.writeframes((y*32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg","-loglevel","error","-y","-i",f.name,"-c:a","libvorbis","-q:a","3",str(OUT/(name+".ogg"))],check=True)
t=np.arange(int(rate*.25))/rate
noise=rng.normal(0,1,len(t))
click=.25*np.diff(noise,prepend=0)*np.exp(-t*175)
for freq,amp,decay in [(940,.23,28),(1531,.16,48),(2417,.12,63),(3600,.055,72)]:
    click+=amp*np.sin(2*math.pi*freq*t)*np.exp(-t*decay)
write("parotta_contact",click)
t=np.arange(rate*5)/rate
noise=rng.normal(0,1,len(t))
sizzle=.035*np.diff(noise,prepend=0)
for i in range(480):
    start=int(rng.uniform(0,len(t)-240)); n=min(240,len(t)-start)
    sizzle[start:start+n]+=rng.uniform(.018,.10)*rng.normal(0,1,n)*np.exp(-np.arange(n)/38)
sizzle*=np.minimum(np.minimum(t/.15,(5-t)/.15),1)
write("parotta_sizzle",sizzle)
