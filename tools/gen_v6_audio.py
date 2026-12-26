import numpy as np, wave, base64, re, os
SR = 22050
OUT = "/workspace/blackswan-racing-game/app/src/main/assets/www/audio"
rng = np.random.default_rng(6)

def save(name, x, peak=0.89):
    x = np.asarray(x, dtype=np.float64)
    m = np.max(np.abs(x)) or 1
    x = x / m * peak
    d = (x * 32767).astype(np.int16)
    p = os.path.join(OUT, name + ".wav")
    with wave.open(p, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(d.tobytes())
    return p

def fft_band(x, lo, hi, soft=0.15):
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1/SR)
    g = np.ones_like(f)
    g *= 1/(1+(lo/np.maximum(f,1))**4)
    g *= 1/(1+(f/hi)**4)
    return np.fft.irfft(X*g, len(x))

def t_(d): return np.arange(int(SR*d))/SR

# crowd cheer: many voice-like formant noises + claps + swell
d = 5.0; t = t_(d); n = len(t)
crowd = np.zeros(n)
for i in range(70):
    f0 = rng.uniform(180, 520)
    v = np.zeros(n)
    for h, a in [(1,1),(2,.6),(3,.45),(4,.25)]:
        v += a*np.sin(2*np.pi*f0*h*t + rng.uniform(0,6.28) + 2.5*np.sin(2*np.pi*rng.uniform(4,7)*t))
    env = 0.5 + 0.5*np.sin(2*np.pi*rng.uniform(0.6,2.2)*t + rng.uniform(0,6))
    crowd += v*env*rng.uniform(0.3,1)
crowd = fft_band(crowd, 250, 3800)
noise = fft_band(rng.standard_normal(n), 800, 6000)*0.9
claps = np.zeros(n)
for i in range(160):
    s = rng.integers(0, n-800)
    L = int(SR*0.03)
    claps[s:s+L] += rng.standard_normal(L)*np.exp(-np.arange(L)/(SR*0.006))*rng.uniform(0.5,1.5)
swell = np.minimum(1, t/0.6) * np.minimum(1, (d-t)/1.2)
save("crowd_cheer", (crowd*0.5 + noise*0.6 + claps*0.8)*swell)

# ratchet wrench: series of clicks with metallic ring
d=1.4; t=t_(d); n=len(t); x=np.zeros(n)
for k in range(14):
    s=int((0.03+k*0.075)*SR); L=int(SR*0.06)
    tt=np.arange(L)/SR
    x[s:s+L] += (np.sin(2*np.pi*2600*tt)+0.6*np.sin(2*np.pi*4100*tt)+0.4*rng.standard_normal(L))*np.exp(-tt/0.012)
# hydraulic hiss tail
s=int(1.05*SR); L=n-s
x[s:] += fft_band(rng.standard_normal(L),1500,7000)*np.linspace(0.5,0,L)*0.6
save("garage_wrench", x)

# paint spray hiss
d=1.3; t=t_(d); n=len(t)
x = fft_band(rng.standard_normal(n), 2500, 9500)
env = np.minimum(1, t/0.04)*np.where(t<1.0, 1, np.maximum(0,(1.3-t)/0.3))
save("paint_spray", x*env*(0.85+0.15*np.sin(2*np.pi*30*t)))

# gear shift: mechanical clunk + turbo blow-off whoosh
d=0.9; t=t_(d); n=len(t); x=np.zeros(n)
L=int(SR*0.08); tt=np.arange(L)/SR
x[:L] += (np.sin(2*np.pi*140*tt)*1.2 + np.sin(2*np.pi*900*tt)*0.5 + rng.standard_normal(L)*0.5)*np.exp(-tt/0.02)
whoosh = fft_band(rng.standard_normal(n), 1800, 8000)
wenv = np.where(t>0.07, np.exp(-(t-0.07)/0.22), 0)*np.minimum(1, np.maximum(0,(t-0.07))/0.02)
save("gear_shift", x + whoosh*wenv*1.4)

# wind rush loop (2s, loopable)
d=2.0; t=t_(d); n=len(t)
x = fft_band(rng.standard_normal(n), 120, 2500)
x *= 0.8+0.2*np.sin(2*np.pi*1.5*t)
fade=int(SR*0.1)
x[:fade] = x[:fade]*np.linspace(0,1,fade) + x[-fade:]*np.linspace(1,0,fade)
save("wind_rush", x[:n-fade])

# brake squeal loop
d=1.5; t=t_(d); n=len(t)
f = 3100 + 250*np.sin(2*np.pi*7*t)
x = np.sin(2*np.pi*np.cumsum(f)/SR) + 0.5*np.sin(2*np.pi*np.cumsum(f*1.5)/SR) + 0.3*fft_band(rng.standard_normal(n),2000,6000)
fade=int(SR*0.08)
x[:fade] = x[:fade]*np.linspace(0,1,fade) + x[-fade:]*np.linspace(1,0,fade)
save("brake_squeal", x[:n-fade])

# jet turbine ignition boom
d=1.8; t=t_(d); n=len(t)
boom = np.sin(2*np.pi*np.cumsum(90*np.exp(-t*2)+35)/SR)*np.exp(-t/0.35)
whine_f = 600 + 3200*np.minimum(1, t/1.2)
whine = np.sin(2*np.pi*np.cumsum(whine_f)/SR)*np.minimum(1,t/0.3)*np.exp(-np.maximum(0,t-1.0)/0.3)*0.35
roar = fft_band(rng.standard_normal(n), 80, 3000)*np.exp(-t/0.6)
save("jet_ignition", boom*1.3 + whine + roar*0.8)

# launch burnout
d=1.8; t=t_(d); n=len(t)
sq = np.sin(2*np.pi*np.cumsum(1800+900*t)/SR)*0.6
x = (sq + fft_band(rng.standard_normal(n),1500,7000))*np.minimum(1,t/0.1)*np.exp(-np.maximum(0,t-0.9)/0.35)
save("launch_burnout", x)

# ui click
d=0.12; t=t_(d)
x=(np.sin(2*np.pi*1800*t)+0.5*np.sin(2*np.pi*3200*t))*np.exp(-t/0.018)
save("ui_click", x)

# rebuild base64 bundle
keys = ['engine_v12','nitro_roar','tire_screech','crash_metal','fire_burn','explosion','police_siren','heli_rotor','bomb_whistle','rocket_launch','weapon_pickup',
        'crowd_cheer','garage_wrench','paint_spray','gear_shift','wind_rush','brake_squeal','jet_ignition','launch_burnout','ui_click']
lines = ["// Bundled realistic WAV audio assets for Blackswan Car Racing v6.0 (base64 for reliable Android WebView decoding)", "window.BS_AUDIO_B64 = {"]
for k in keys:
    b = base64.b64encode(open(os.path.join(OUT, k+".wav"),"rb").read()).decode()
    lines.append(f'  "{k}": "{b}",')
lines.append("};")
open("/workspace/blackswan-racing-game/app/src/main/assets/www/js/audio-assets.js","w").write("\n".join(lines)+"\n")
print("done", len(keys))
