#!/usr/bin/env python3
"""
SUHAILA v10.2.0 — Need for Speed-level Studio DSP Audio Generator
Generates 22 rich, clean, zero-clipping OGG Vorbis assets using NumPy + ffmpeg.
All loops use equal-power crossfading for completely seamless looping.
"""
import os
import subprocess
import tempfile
import wave
import numpy as np

SR = 44100
OUT_DIR = "/workspace/blackswan-racing-game/godot/assets/audio"
os.makedirs(OUT_DIR, exist_ok=True)
rng = np.random.default_rng(20261020)

def normalize(sig, peak=0.88):
    m = float(np.max(np.abs(sig)))
    if m < 1e-9:
        return sig
    return sig * (peak / m)

def soft_clip(sig, drive=1.0):
    return np.tanh(sig * drive) / np.tanh(max(drive, 1e-5))

def one_pole_lp(sig, cutoff_hz):
    # Fast vectorized-ish block or direct IIR via exponential moving average
    # Using FFT lowpass for crisp, zero-phase or causal-like clean filtering in NumPy!
    n = len(sig)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    H = 1.0 / np.sqrt(1.0 + (freqs / max(cutoff_hz, 1.0)) ** 4)
    return np.fft.irfft(np.fft.rfft(sig) * H, n=n)

def bandpass(sig, low_hz, high_hz, order=4):
    n = len(sig)
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    hp = 1.0 / np.sqrt(1.0 + (max(low_hz, 1.0) / np.maximum(freqs, 1e-3)) ** (2 * order))
    lp = 1.0 / np.sqrt(1.0 + (freqs / max(high_hz, 2.0)) ** (2 * order))
    return np.fft.irfft(np.fft.rfft(sig) * hp * lp, n=n)

def make_seamless_loop(sig, xfade_sec=0.25):
    xf = int(xfade_sec * SR)
    if len(sig) <= xf * 2:
        return sig
    body = sig[:-xf].copy()
    tail = sig[-xf:]
    t = np.linspace(0.0, np.pi * 0.5, xf, endpoint=False)
    fade_in = np.sin(t)
    fade_out = np.cos(t)
    body[:xf] = body[:xf] * fade_in + tail * fade_out
    return body

def save_ogg(name, sig, bitrate="96k", stereo=False):
    if stereo and sig.ndim == 2:
        s = normalize(sig, 0.88)
        pcm = np.clip(s * 32767.0, -32767, 32767).astype(np.int16)
        interleaved = pcm.T.reshape(-1)
        ch = 2
    else:
        s = normalize(sig, 0.88)
        pcm = np.clip(s * 32767.0, -32767, 32767).astype(np.int16)
        interleaved = pcm
        ch = 1
    out_ogg = os.path.join(OUT_DIR, f"{name}.ogg")
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
        wav_path = tf.name
    try:
        with wave.open(wav_path, "wb") as wf:
            wf.setnchannels(ch)
            wf.setsampwidth(2)
            wf.setframerate(SR)
            wf.writeframes(interleaved.tobytes())
        cmd = [
            "ffmpeg", "-y", "-loglevel", "error",
            "-i", wav_path,
            "-c:a", "libvorbis", "-b:a", bitrate,
            out_ogg
        ]
        subprocess.run(cmd, check=True)
    finally:
        if os.path.exists(wav_path):
            os.remove(wav_path)
    sz = os.path.getsize(out_ogg)
    print(f"  [OK] {name}.ogg ({sz/1024:.1f} KB)")

# =====================================================================
# 1. ENGINE LOOPS (V10/V12 layered idle, mid growl, high scream)
# =====================================================================
def gen_engine_loop(base_hz, dur, harmonics, grit, lfo_hz, lp_hz):
    n = int((dur + 0.35) * SR)
    t = np.arange(n) / SR
    # Subtle natural firing jitter
    jitter = 0.008 * np.sin(2 * np.pi * lfo_hz * t) + 0.004 * np.sin(2 * np.pi * (lfo_hz * 1.73) * t)
    phase = 2 * np.pi * base_hz * np.cumsum(1.0 + jitter) / SR
    sig = np.zeros(n)
    for k, amp in harmonics:
        sig += amp * np.sin(k * phase + (k * 0.37))
    # Exhaust/intake air texture
    noise = bandpass(rng.standard_normal(n), base_hz * 1.5, lp_hz * 0.9, order=2)
    sig = sig + noise * grit
    sig = soft_clip(sig, drive=1.45)
    sig = one_pole_lp(sig, lp_hz)
    return make_seamless_loop(sig, 0.35)

print("Generating Engine, Gear & Nitro SFX...")
# Deep warm V12 idle rumble
save_ogg("engine_idle_loop", gen_engine_loop(
    56.0, 3.0,
    [(0.5, 0.45), (1.0, 1.0), (1.5, 0.55), (2.0, 0.72), (3.0, 0.42), (4.0, 0.25), (6.0, 0.12)],
    grit=0.14, lfo_hz=5.5, lp_hz=420.0
), bitrate="80k")

# Throaty mid-range V10/V12 growl
save_ogg("engine_mid_loop", gen_engine_loop(
    118.0, 3.0,
    [(0.5, 0.30), (1.0, 0.95), (1.5, 0.45), (2.0, 0.85), (2.5, 0.38), (3.0, 0.62), (4.0, 0.40), (5.0, 0.26), (6.0, 0.18)],
    grit=0.18, lfo_hz=7.0, lp_hz=1150.0
), bitrate="80k")

# Exotic high-RPM supercar scream
save_ogg("engine_high_loop", gen_engine_loop(
    235.0, 3.0,
    [(0.5, 0.22), (1.0, 0.90), (1.5, 0.35), (2.0, 0.88), (3.0, 0.70), (4.0, 0.48), (5.0, 0.32), (6.0, 0.20), (8.0, 0.12)],
    grit=0.15, lfo_hz=9.5, lp_hz=2600.0
), bitrate="80k")

# Turbo blow-off valve (crisp flutter psshh)
def gen_turbo_bov():
    n = int(0.46 * SR)
    t = np.arange(n) / SR
    env = np.exp(-t * 8.5) * (1.0 - np.exp(-t * 140.0))
    flutter = 0.65 + 0.35 * np.sin(2 * np.pi * 24.0 * t) * np.exp(-t * 3.0)
    hiss = bandpass(rng.standard_normal(n), 1800.0, 6800.0, order=3)
    whistle = np.sin(2 * np.pi * (3400.0 * np.exp(-t * 2.8) + 900.0) * t) * 0.22
    return (hiss * 0.85 + whistle) * env * flutter
save_ogg("turbo_bov", gen_turbo_bov(), bitrate="80k")

# Exhaust backfire crackle / double-pop on downshift
def gen_exhaust_pop():
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    sig = np.zeros(n)
    for onset, amp, decay in [(0.01, 1.0, 38.0), (0.095, 0.72, 42.0), (0.17, 0.45, 48.0)]:
        dt = np.maximum(0.0, t - onset)
        m = (t >= onset).astype(float)
        env = np.exp(-dt * decay) * m
        thump = np.sin(2 * np.pi * (145.0 * np.exp(-dt * 18.0) + 48.0) * dt) * env
        crack = bandpass(rng.standard_normal(n), 220.0, 2600.0, order=2) * env * 0.9
        sig += amp * (thump * 0.75 + crack * 0.65)
    return soft_clip(sig, 1.8)
save_ogg("exhaust_pop", gen_exhaust_pop(), bitrate="80k")

# Nitro Whoosh + Rising Turbine Whine
def gen_nitro_whoosh():
    n = int(1.25 * SR)
    t = np.arange(n) / SR
    env = (1.0 - np.exp(-t * 28.0)) * np.exp(-np.maximum(0.0, t - 0.35) * 2.6)
    sub = np.sin(2 * np.pi * (90.0 * np.exp(-t * 2.5) + 42.0) * t) * np.exp(-t * 3.0) * 0.75
    whoosh = bandpass(rng.standard_normal(n), 260.0, 3400.0, order=2) * 0.85
    # Rising jet turbine whine
    f_turb = 750.0 + 1850.0 * (1.0 - np.exp(-t * 2.4))
    turb = np.sin(2 * np.pi * np.cumsum(f_turb) / SR) * 0.28 * np.exp(-np.maximum(0.0, t - 0.5) * 2.0)
    turb2 = np.sin(2 * np.pi * np.cumsum(f_turb * 1.5) / SR) * 0.14 * np.exp(-np.maximum(0.0, t - 0.5) * 2.2)
    return soft_clip((sub + whoosh + turb + turb2) * env, 1.4)
save_ogg("nitro_whoosh", gen_nitro_whoosh(), bitrate="96k")

# =====================================================================
# 2. DRIFT TIRE SCREECH & OFF-TRACK GRAVEL/GRASS LOOPS
# =====================================================================
print("Generating Drift & Off-Track Loops...")
def gen_tire_screech_loop():
    dur = 2.2
    n = int((dur + 0.3) * SR)
    t = np.arange(n) / SR
    # Multi-resonant rubber squeal formants
    mod = 1.0 + 0.035 * np.sin(2 * np.pi * 6.5 * t) + 0.02 * np.sin(2 * np.pi * 13.0 * t)
    p1 = 2 * np.pi * np.cumsum(1180.0 * mod) / SR
    p2 = 2 * np.pi * np.cumsum(1740.0 * (2.0 - mod)) / SR
    p3 = 2 * np.pi * np.cumsum(2420.0 * mod) / SR
    squeal = 0.52 * np.sin(p1) + 0.34 * np.sin(p2) + 0.18 * np.sin(p3)
    grit = bandpass(rng.standard_normal(n), 900.0, 4200.0, order=3) * 0.65
    sig = soft_clip((squeal * 0.65 + grit * 0.55) * (0.82 + 0.18 * np.sin(2 * np.pi * 4.2 * t)), 1.5)
    sig = bandpass(sig, 650.0, 4600.0, order=2)
    return make_seamless_loop(sig, 0.3)
save_ogg("tire_screech_loop", gen_tire_screech_loop(), bitrate="80k")

def gen_offtrack_gravel_loop():
    dur = 2.2
    n = int((dur + 0.3) * SR)
    # Continuous dirt rumble + granular pebble impacts + grass swish
    base = bandpass(rng.standard_normal(n), 90.0, 650.0, order=2) * 0.65
    swish = bandpass(rng.standard_normal(n), 1400.0, 5200.0, order=2) * 0.40
    # Granular pebble clicks
    pebbles = np.zeros(n)
    impulses = rng.integers(0, n - 400, size=140)
    for idx in impulses:
        amp = rng.uniform(0.25, 0.9)
        L = rng.integers(120, 320)
        dt = np.arange(L) / SR
        pebbles[idx:idx+L] += amp * rng.standard_normal(L) * np.exp(-dt * 65.0)
    pebbles = bandpass(pebbles, 800.0, 5800.0, order=2) * 0.75
    return make_seamless_loop(soft_clip(base + swish + pebbles, 1.3), 0.3)
save_ogg("offtrack_gravel_loop", gen_offtrack_gravel_loop(), bitrate="80k")

# =====================================================================
# 3. COLLISIONS (Light/Med/Heavy), METAL SCRAPE & LAYERED EXPLOSION
# =====================================================================
print("Generating Collisions, Scrape & Layered Explosion...")
def gen_crash_light():
    n = int(0.36 * SR)
    t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * (120.0 * np.exp(-t * 20.0) + 42.0) * t) * np.exp(-t * 16.0)
    crunch = bandpass(rng.standard_normal(n), 180.0, 1400.0, order=2) * np.exp(-t * 22.0) * 0.55
    return soft_clip(thud * 0.85 + crunch, 1.5)
save_ogg("crash_light", gen_crash_light(), bitrate="80k")

def gen_crash_medium():
    n = int(0.58 * SR)
    t = np.arange(n) / SR
    thud = np.sin(2 * np.pi * (140.0 * np.exp(-t * 16.0) + 38.0) * t) * np.exp(-t * 10.0)
    metal = (np.sin(2 * np.pi * 410.0 * t) + 0.7 * np.sin(2 * np.pi * 685.0 * t) + 0.5 * np.sin(2 * np.pi * 1120.0 * t)) * np.exp(-t * 13.0) * 0.35
    crunch = bandpass(rng.standard_normal(n), 220.0, 3600.0, order=2) * np.exp(-t * 9.5) * 0.9
    return soft_clip(thud * 0.85 + metal + crunch, 1.9)
save_ogg("crash_medium", gen_crash_medium(), bitrate="80k")

def gen_crash_heavy():
    n = int(0.95 * SR)
    t = np.arange(n) / SR
    slam = np.sin(2 * np.pi * (155.0 * np.exp(-t * 12.0) + 32.0) * t) * np.exp(-t * 6.0)
    crunch = bandpass(rng.standard_normal(n), 160.0, 4200.0, order=2) * np.exp(-t * 5.2) * 1.05
    # Crisp glass shatter bursts
    glass = np.zeros(n)
    for k in range(38):
        onset = int(rng.uniform(0.03, 0.52) * SR)
        L = min(n - onset, int(rng.uniform(0.03, 0.14) * SR))
        if L <= 10:
            continue
        dt = np.arange(L) / SR
        f = rng.uniform(3200.0, 7800.0)
        glass[onset:onset+L] += rng.uniform(0.15, 0.45) * np.sin(2 * np.pi * f * dt) * np.exp(-dt * 28.0)
    glass_n = bandpass(rng.standard_normal(n), 3800.0, 9500.0, order=3) * np.exp(-np.maximum(0.0, t - 0.04) * 7.0) * (t >= 0.04) * 0.45
    return soft_clip(slam * 0.95 + crunch + glass + glass_n, 2.0)
save_ogg("crash_heavy", gen_crash_heavy(), bitrate="96k")

def gen_metal_scrape_loop():
    dur = 2.0
    n = int((dur + 0.3) * SR)
    t = np.arange(n) / SR
    grind = bandpass(rng.standard_normal(n), 600.0, 5200.0, order=2) * (0.7 + 0.3 * np.sin(2 * np.pi * 11.0 * t))
    ring = (0.45 * np.sin(2 * np.pi * 890.0 * t) + 0.35 * np.sin(2 * np.pi * 1470.0 * t) + 0.25 * np.sin(2 * np.pi * 2340.0 * t)) * 0.35
    return make_seamless_loop(soft_clip(grind * 0.8 + ring, 1.6), 0.3)
save_ogg("metal_scrape_loop", gen_metal_scrape_loop(), bitrate="80k")

def gen_explosion_layered():
    n = int(1.55 * SR)
    t = np.arange(n) / SR
    # 1. Deep sub-bass boom
    sub_f = 95.0 * np.exp(-t * 6.5) + 28.0
    sub = np.sin(2 * np.pi * np.cumsum(sub_f) / SR) * np.exp(-t * 2.6) * 1.15
    # 2. Fiery mid-roar crackle
    roar = bandpass(rng.standard_normal(n), 75.0, 950.0, order=2) * np.exp(-t * 2.3) * 1.10
    crackle = bandpass(rng.standard_normal(n), 1500.0, 6200.0, order=2) * np.exp(-t * 3.8) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 19.0 * t))) * 0.55
    # 3. Metallic debris scatter
    debris = np.zeros(n)
    for k in range(28):
        onset = int(rng.uniform(0.08, 0.95) * SR)
        L = min(n - onset, int(rng.uniform(0.04, 0.18) * SR))
        if L <= 10:
            continue
        dt = np.arange(L) / SR
        f = rng.uniform(550.0, 2900.0)
        debris[onset:onset+L] += rng.uniform(0.12, 0.38) * np.sin(2 * np.pi * f * dt) * np.exp(-dt * 18.0)
    return soft_clip(sub + roar + crackle + debris, 1.9)
save_ogg("explosion_layered", gen_explosion_layered(), bitrate="96k")

# =====================================================================
# 4. POLICE CHASE (Doppler Siren Loop + Radio Dispatch Chirps)
# =====================================================================
print("Generating Police Chase Siren & Radio Dispatch...")
def gen_police_siren_loop():
    dur = 3.0
    n = int(dur * SR)
    t = np.arange(n) / SR
    # 2 exact cycles in 3.0s -> 1.5s per wail cycle -> perfectly seamless!
    f_wail = 690.0 + 430.0 * (0.5 - 0.5 * np.cos(2 * np.pi * (2.0 / dur) * t))
    ph = 2 * np.pi * np.cumsum(f_wail) / SR
    # Horn-speaker rich harmonic siren
    sig = 0.72 * np.sin(ph) + 0.36 * np.sin(2 * ph) + 0.18 * np.sin(3 * ph) + 0.08 * np.sin(4 * ph)
    sig = bandpass(soft_clip(sig, 1.5), 450.0, 3400.0, order=2)
    return sig
save_ogg("police_siren_loop", gen_police_siren_loop(), bitrate="80k")

def gen_police_radio(mode="start"):
    n = int(0.88 * SR)
    t = np.arange(n) / SR
    static = bandpass(rng.standard_normal(n), 750.0, 2900.0, order=3) * 0.32
    sig = np.zeros(n)
    # Squelch open chirp
    if mode == "start":
        beeps = [(0.02, 0.06, 1480.0), (0.09, 0.06, 1860.0), (0.76, 0.07, 1180.0)]
        cadence_f = 5.5
    elif mode == "escalate":
        beeps = [(0.02, 0.05, 1920.0), (0.08, 0.05, 2240.0), (0.14, 0.05, 1920.0), (0.76, 0.07, 1400.0)]
        cadence_f = 8.0
    else: # escape
        beeps = [(0.02, 0.07, 1600.0), (0.10, 0.08, 1200.0), (0.72, 0.08, 980.0)]
        cadence_f = 4.5
    for start_s, dur_s, freq in beeps:
        m = ((t >= start_s) & (t < start_s + dur_s)).astype(float)
        sig += np.sin(2 * np.pi * freq * t) * m * 0.55
    # Muffled voice-band dispatch cadence in middle
    mid_m = ((t >= 0.20) & (t < 0.72)).astype(float)
    syllables = np.maximum(0.0, np.sin(2 * np.pi * cadence_f * t)) * mid_m
    voice_sim = (0.5 * np.sin(2 * np.pi * 210.0 * t) + 0.35 * np.sin(2 * np.pi * 430.0 * t) + 0.3 * static) * syllables
    voice_sim = bandpass(voice_sim, 600.0, 2600.0, order=3)
    env = ((t >= 0.01) & (t <= 0.84)).astype(float)
    return soft_clip((sig + voice_sim * 0.85 + static * 0.45) * env, 1.4)

save_ogg("police_radio_start", gen_police_radio("start"), bitrate="80k")
save_ogg("police_radio_escalate", gen_police_radio("escalate"), bitrate="80k")
save_ogg("police_radio_escape", gen_police_radio("escape"), bitrate="80k")

# =====================================================================
# 5. PLAYER DUAL-TONE HORN, TRAFFIC HONK & NEAR-MISS DOPPLER WHOOSH
# =====================================================================
print("Generating Horn, Traffic Honk & Near-Miss Whoosh...")
def gen_horn(f1, f2, dur):
    n = int(dur * SR)
    t = np.arange(n) / SR
    attack = 1.0 - np.exp(-t * 95.0)
    release = np.minimum(1.0, np.maximum(0.0, (dur - t) / 0.055))
    env = attack * release
    s = np.zeros(n)
    for k, a in [(1, 0.75), (2, 0.48), (3, 0.32), (4, 0.18), (5, 0.10)]:
        s += a * (np.sin(2 * np.pi * f1 * k * t) + np.sin(2 * np.pi * f2 * k * t))
    s = bandpass(soft_clip(s, 1.4), 260.0, 3600.0, order=2)
    return s * env

save_ogg("car_horn_dual", gen_horn(415.0, 523.25, 0.58), bitrate="80k")
save_ogg("traffic_horn_short", gen_horn(370.0, 466.16, 0.30), bitrate="80k")

def gen_near_miss_whoosh():
    n = int(0.56 * SR)
    t = np.arange(n) / SR
    # Sharp Gaussian-like envelope peaking at t=0.22s with Doppler downward sweep
    env = np.exp(-((t - 0.21) / 0.11) ** 2)
    noise = rng.standard_normal(n)
    # Time-varying Doppler sweep via blending high-pass and low-pass filtered noise across time
    hi_air = bandpass(noise, 1200.0, 5200.0, order=2)
    mid_air = bandpass(noise, 350.0, 1600.0, order=2)
    lo_air = bandpass(noise, 85.0, 420.0, order=2)
    w_hi = np.clip(1.0 - t / 0.30, 0.0, 1.0)
    w_lo = np.clip((t - 0.16) / 0.32, 0.0, 1.0)
    w_mid = 1.0 - 0.5 * (w_hi + w_lo)
    doppler_tone = np.sin(2 * np.pi * np.cumsum(380.0 * np.exp(-t * 3.8) + 90.0) / SR) * 0.24
    return soft_clip((hi_air * w_hi * 0.9 + mid_air * w_mid * 0.8 + lo_air * w_lo * 1.0 + doppler_tone) * env, 1.5)
save_ogg("near_miss_whoosh", gen_near_miss_whoosh(), bitrate="80k")

# =====================================================================
# 6. DYNAMIC SOUNDTRACKS (Garage Chill Synth & NFS Race Synthwave/Rock)
# =====================================================================
print("Generating Dynamic Garage & Race Soundtracks...")

def note_hz(midi):
    return 440.0 * (2.0 ** ((midi - 69.0) / 12.0))

def gen_bgm_garage():
    # 100 BPM, 16 bars = 38.4s -> use 8 bars = 19.2s seamless loop (lean APK, lush stereo!)
    bpm = 100.0
    beat = 60.0 / bpm
    bars = 8
    dur = bars * 4 * beat # 19.2s exact
    n = int(round(dur * SR))
    t = np.arange(n) / SR
    L = np.zeros(n)
    R = np.zeros(n)

    # Atmospheric minor progression: Am9 -> Fmaj7 -> Dm9 -> Em7 (2 bars each)
    chords = [
        (45, [57, 60, 64, 67, 71]),
        (41, [53, 57, 60, 64, 69]),
        (38, [50, 53, 57, 60, 64]),
        (40, [52, 55, 59, 62, 67]),
    ]
    bar_s = 4 * beat
    for ci, (bass_m, pad_notes) in enumerate(chords):
        st = int(ci * 2 * bar_s * SR)
        en = min(n, int((ci + 1) * 2 * bar_s * SR))
        dt = np.arange(en - st) / SR
        env = np.minimum(1.0, dt / 0.25) * np.minimum(1.0, np.maximum(0.0, (en - st) / SR - dt) / 0.25)
        # Warm stereo detuned synth pad
        pL = np.zeros(en - st)
        pR = np.zeros(en - st)
        for m in pad_notes:
            f = note_hz(m)
            pL += 0.14 * (np.sin(2 * np.pi * f * 0.997 * dt) + 0.35 * np.sin(4 * np.pi * f * dt))
            pR += 0.14 * (np.sin(2 * np.pi * f * 1.003 * dt) + 0.35 * np.sin(4 * np.pi * f * dt))
        L[st:en] += pL * env * 0.55
        R[st:en] += pR * env * 0.55

        # Deep warm pulsing sub-bass
        bf = note_hz(bass_m)
        pulse = 0.65 + 0.35 * np.sin(2 * np.pi * (1.0 / beat) * dt - np.pi * 0.5)
        bass = (0.75 * np.sin(2 * np.pi * bf * dt) + 0.30 * np.sin(4 * np.pi * bf * dt)) * pulse * env
        L[st:en] += bass * 0.45
        R[st:en] += bass * 0.45

        # Sleek 8th-note glass arpeggio
        step_s = beat * 0.5
        steps = int(round((2 * bar_s) / step_s))
        for si in range(steps):
            ast = st + int(si * step_s * SR)
            aen = min(n, ast + int(step_s * 1.2 * SR))
            if aen <= ast:
                continue
            adt = np.arange(aen - ast) / SR
            m_note = pad_notes[si % len(pad_notes)] + 12
            af = note_hz(m_note)
            aenv = np.exp(-adt * 7.5) * (1.0 - np.exp(-adt * 180.0))
            tone = (np.sin(2 * np.pi * af * adt) + 0.25 * np.sin(4 * np.pi * af * adt)) * aenv * 0.18
            pan = 0.5 + 0.35 * np.sin(si * 0.9)
            L[ast:aen] += tone * (1.0 - pan)
            R[ast:aen] += tone * pan

    # Subtle chill electronic pulse kick on beats 1 and 3
    for b in range(bars * 4):
        if b % 2 == 0:
            kst = int(b * beat * SR)
            ken = min(n, kst + int(0.22 * SR))
            kdt = np.arange(ken - kst) / SR
            kf = 110.0 * np.exp(-kdt * 28.0) + 46.0
            kick = np.sin(2 * np.pi * np.cumsum(kf) / SR) * np.exp(-kdt * 12.0) * 0.42
            L[kst:ken] += kick
            R[kst:ken] += kick

    L = one_pole_lp(soft_clip(L, 1.15), 6500.0)
    R = one_pole_lp(soft_clip(R, 1.15), 6500.0)
    return np.vstack([L, R])

save_ogg("bgm_garage_chill", gen_bgm_garage(), bitrate="96k", stereo=True)

def gen_bgm_race_nfs():
    # 136 BPM adrenaline dark synthwave / electronic breakbeat / motorsport rock (8 bars = 14.1176s exact loop)
    bpm = 136.0
    beat = 60.0 / bpm
    bars = 8
    dur = bars * 4 * beat
    n = int(round(dur * SR))
    L = np.zeros(n)
    R = np.zeros(n)

    # Dark motorsport progression: Em -> C -> D -> Bm (2 bars each)
    prog = [
        (40, [52, 55, 59, 64], [64, 67, 71, 74, 71, 67, 64, 62]),
        (36, [48, 52, 55, 60], [60, 64, 67, 72, 71, 67, 64, 60]),
        (38, [50, 54, 57, 62], [62, 66, 69, 74, 71, 69, 66, 62]),
        (35, [47, 50, 54, 59], [59, 62, 66, 71, 69, 66, 62, 59]),
    ]
    sixteenth = beat * 0.25
    total_16 = bars * 16

    for s16 in range(total_16):
        bar = s16 // 16
        step = s16 % 16
        pi = (bar // 2) % len(prog)
        bass_m, chord_ms, riff_ms = prog[pi]
        st = int(round(s16 * sixteenth * SR))

        # 1. Punchy electronic breakbeat Kick (steps 0, 3, 6, 8, 10, 14 variations)
        if step in (0, 6, 8, 10) or (bar % 2 == 1 and step == 14):
            ken = min(n, st + int(0.18 * SR))
            dt = np.arange(ken - st) / SR
            kf = 165.0 * np.exp(-dt * 38.0) + 48.0
            kick = np.sin(2 * np.pi * np.cumsum(kf) / SR) * np.exp(-dt * 15.0) * 0.72
            click = np.sin(2 * np.pi * 1200.0 * dt) * np.exp(-dt * 95.0) * 0.22
            L[st:ken] += kick + click
            R[st:ken] += kick + click

        # 2. Snappy Motorsport Snare on beats 2 & 4 (steps 4, 12)
        if step in (4, 12):
            sen = min(n, st + int(0.19 * SR))
            dt = np.arange(sen - st) / SR
            body = np.sin(2 * np.pi * (210.0 * np.exp(-dt * 22.0) + 120.0) * dt) * np.exp(-dt * 22.0) * 0.45
            sn_n = bandpass(rng.standard_normal(sen - st), 1100.0, 7500.0, order=2) * np.exp(-dt * 18.0) * 0.52
            L[st:sen] += body + sn_n
            R[st:sen] += body + sn_n

        # 3. Driving 16th hi-hats
        hen = min(n, st + int(0.065 * SR))
        hdt = np.arange(hen - st) / SR
        hat_amp = 0.22 if step % 2 == 0 else 0.12
        hat = bandpass(rng.standard_normal(hen - st), 6200.0, 12000.0, order=2) * np.exp(-hdt * 55.0) * hat_amp
        L[st:hen] += hat * 0.9
        R[st:hen] += hat * 1.1

        # 4. Driving dark synthwave 16th rolling bassline (with octave jump!)
        ben = min(n, st + int(sixteenth * 0.95 * SR))
        bdt = np.arange(ben - st) / SR
        bm = bass_m + (12 if step % 4 == 2 else 0)
        bf = note_hz(bm)
        # Rich band-limited saw approximation
        saw = (np.sin(2 * np.pi * bf * bdt) + 0.52 * np.sin(4 * np.pi * bf * bdt)
               + 0.34 * np.sin(6 * np.pi * bf * bdt) + 0.22 * np.sin(8 * np.pi * bf * bdt)
               + 0.14 * np.sin(10 * np.pi * bf * bdt))
        benv = np.exp(-bdt * 9.0) * (1.0 - np.exp(-bdt * 220.0))
        bsig = soft_clip(saw * 0.42, 1.6) * benv
        L[st:ben] += bsig * 0.52
        R[st:ben] += bsig * 0.52

        # 5. Adrenaline synthwave / rock lead riff (every 8th note)
        if step % 2 == 0:
            ren = min(n, st + int(sixteenth * 1.9 * SR))
            rdt = np.arange(ren - st) / SR
            rm = riff_ms[(step // 2) % len(riff_ms)] + (12 if bar % 4 >= 2 else 0)
            rf = note_hz(rm)
            lead_l = (np.sin(2 * np.pi * rf * 0.996 * rdt) + 0.45 * np.sin(4 * np.pi * rf * 0.996 * rdt) + 0.25 * np.sin(6 * np.pi * rf * rdt))
            lead_r = (np.sin(2 * np.pi * rf * 1.004 * rdt) + 0.45 * np.sin(4 * np.pi * rf * 1.004 * rdt) + 0.25 * np.sin(6 * np.pi * rf * rdt))
            renv = np.exp(-rdt * 5.5) * (1.0 - np.exp(-rdt * 160.0))
            L[st:ren] += soft_clip(lead_l * 0.28, 1.7) * renv * 0.42
            R[st:ren] += soft_clip(lead_r * 0.28, 1.7) * renv * 0.42

        # 6. Power-chord rock/synth stabs on beat 1 of each bar
        if step == 0:
            cen = min(n, st + int(beat * 2.2 * SR))
            cdt = np.arange(cen - st) / SR
            cenv = np.exp(-cdt * 2.2) * (1.0 - np.exp(-cdt * 120.0))
            cL = np.zeros(cen - st)
            cR = np.zeros(cen - st)
            for cm in chord_ms:
                cf = note_hz(cm)
                cL += 0.18 * (np.sin(2 * np.pi * cf * 0.995 * cdt) + 0.5 * np.sin(4 * np.pi * cf * cdt))
                cR += 0.18 * (np.sin(2 * np.pi * cf * 1.005 * cdt) + 0.5 * np.sin(4 * np.pi * cf * cdt))
            L[st:cen] += soft_clip(cL, 1.8) * cenv * 0.42
            R[st:cen] += soft_clip(cR, 1.8) * cenv * 0.42

    L = one_pole_lp(soft_clip(L, 1.35), 9500.0)
    R = one_pole_lp(soft_clip(R, 1.35), 9500.0)
    return np.vstack([L, R])

save_ogg("bgm_race_nfs", gen_bgm_race_nfs(), bitrate="96k", stereo=True)
print("ALL 22 NFS AUDIO ASSETS GENERATED SUCCESSFULLY!")
