"""Original procedurally composed PCM sounds and custom raster icon, CC0.
No samples, fonts, third-party artwork or dependencies. Deterministic output.
"""
from pathlib import Path
import math, wave, struct, json, zlib, binascii
ROOT=Path(__file__).resolve().parents[1]/'WakeForce'
sounds=ROOT/'Resources'; sounds.mkdir(exist_ok=True)
for name,notes,beat in [('Ignition',[440,554.365,659.255,880],0.4),('Pulse',[329.628,493.883,659.255,493.883],0.3),('Daybreak',[523.251,659.255,783.991,1046.502],0.6)]:
    rate=22050; duration=12; frames=bytearray()
    for i in range(rate*duration):
        t=i/rate; phase=t%beat; note=notes[int(t/beat)%len(notes)]
        envelope=min(1,phase/0.025)*min(1,max(0,(beat-phase-0.04)/0.08))
        # Warm fundamentals, restrained harmonics, no full-scale peaks.
        signal=(math.sin(2*math.pi*note*t)+0.25*math.sin(4*math.pi*note*t)+0.1*math.sin(6*math.pi*note*t))/1.35
        frames.extend(struct.pack('<h',int(0.65*32767*envelope*signal)))
    with wave.open(str(sounds/(name+'.wav')),'wb') as audio:
        audio.setnchannels(1); audio.setsampwidth(2); audio.setframerate(rate); audio.writeframes(frames)
for name in ['Siren','Reveille']:
    rate=22050; frames=bytearray(); phase=0.0
    for i in range(rate*12):
        t=i/rate
        if name=='Siren':
            frequency=650+450*(0.5+0.5*math.sin(2*math.pi*2.5*t))
            pulse=t%0.5; envelope=min(1,pulse/0.008)*min(1,max(0,(0.46-pulse)/0.015))
        else:
            frequency=[784,988,1175,988][int(t/0.14)%4]
            pulse=t%0.14; envelope=min(1,pulse/0.006)*min(1,max(0,(0.125-pulse)/0.01))
        phase+=2*math.pi*frequency/rate
        signal=(math.sin(phase)+0.3*math.sin(3*phase))/1.3
        frames.extend(struct.pack('<h',int(0.82*32767*envelope*signal)))
    with wave.open(str(sounds/(name+'.wav')),'wb') as audio:
        audio.setnchannels(1); audio.setsampwidth(2); audio.setframerate(rate); audio.writeframes(frames)
assets=ROOT/'Assets.xcassets'; icon=assets/'AppIcon.appiconset'; icon.mkdir(parents=True,exist_ok=True)
(assets/'Contents.json').write_text(json.dumps({'info':{'author':'xcode','version':1}}))
def distance_segment(x,y,ax,ay,bx,by):
    dx=bx-ax;dy=by-ay; u=max(0,min(1,((x-ax)*dx+(y-ay)*dy)/(dx*dx+dy*dy)))
    return math.hypot(x-ax-u*dx,y-ay-u*dy)
size=1024; rows=[]
for y in range(size):
    row=bytearray([0])
    for x in range(size):
        # Rising sun/clock: thick orange ring, open horizon and forward clock hands.
        d=math.hypot(x-512,y-495)
        ring=abs(d-260)<37 and y<650
        horizon=distance_segment(x,y,232,700,792,700)<34
        hand=distance_segment(x,y,512,495,512,340)<30 or distance_segment(x,y,512,495,635,550)<30
        ray=(distance_segment(x,y,512,126,512,170)<24 or distance_segment(x,y,203,212,237,246)<24 or distance_segment(x,y,821,212,787,246)<24)
        if ring or horizon or hand or ray:
            ratio=y/1024; color=(255,int(155-95*ratio),int(35+15*ratio))
        else:
            glow=max(0,1-math.hypot(x-512,y-470)/650); color=(int(15+14*glow),int(16+9*glow),int(20+8*glow))
        row.extend(color)
    rows.append(row)
def chunk(name,data): return struct.pack('>I',len(data))+name+data+struct.pack('>I',binascii.crc32(name+data)&0xffffffff)
png=b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',size,size,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(b''.join(rows),9))+chunk(b'IEND',b'')
(icon/'AppIcon.png').write_bytes(png)
(icon/'Contents.json').write_text(json.dumps({'images':[{'filename':'AppIcon.png','idiom':'universal','platform':'ios','size':'1024x1024'}],'info':{'author':'xcode','version':1}},indent=2))
print('Generated five 12-second PCM sounds and opaque 1024px app icon')
