"""Synthesises the intro's sound effects (jet flyby, helicopter rotor loop, garage door)
with numpy. Run: python3 tools/make_intro_sfx.py  -> audio/sfx_*.wav, then ffmpeg to ogg."""
import numpy as np, wave, subprocess, os
SR = 44100
rng = np.random.default_rng(7)

def lowpass(x, cutoff):  # one-pole, cutoff may be an array (Hz)
    cutoff = np.broadcast_to(np.asarray(cutoff, float), x.shape)
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x); s = 0.0
    for i in range(len(x)):
        s = (1 - a[i]) * x[i] + a[i] * s; y[i] = s
    return y

def save(name, x, stereo=None):
    x = x / (np.max(np.abs(x)) + 1e-9) * 0.89
    data = (x * 32767).astype(np.int16)
    path = f"/tmp/{name}.wav"
    with wave.open(path, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(data.tobytes())
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", path, "-c:a", "libvorbis", "-q:a", "5", f"audio/{name}.ogg"], check=True)

# Jet flyby: roar that swells as the jets pass overhead at 0.55 s, then a falling rumble.
n = int(SR * 4.5); t = np.arange(n) / SR
peak = 0.55
env = np.where(t < peak, np.exp(-((t - peak) / 0.28) ** 2), np.exp(-(t - peak) / 1.1))
cut = np.where(t < peak, 2600 + 3000 * np.exp(-((t - peak) / 0.3) ** 2), 300 + 2300 * np.exp(-(t - peak) / 0.5))
noise = rng.standard_normal(n)
roar = lowpass(noise, cut) * 2.5 + lowpass(noise, 120) * 6.0
whine_f = np.where(t < peak, 1900.0, 1900.0 * (0.62 + 0.38 * np.exp(-(t - peak) / 0.25)))
whine = np.sin(2 * np.pi * np.cumsum(whine_f) / SR) * 0.08
crack = np.exp(-np.maximum(t - peak + 0.03, 0) / 0.08) * (t > peak - 0.03) * lowpass(noise, 1500) * 3.0
save("sfx_jet_flyby", (roar + whine) * env + crack)

# Helicopter: 2 s seamless loop, 11 blade slaps plus a turbine whine.
n = int(SR * 2.0); t = np.arange(n) / SR
rate = 11 / 2.0
phase = (t * rate) % 1.0
slap = np.exp(-phase / 0.06)
noise = rng.standard_normal(n)
body = lowpass(noise, 380) * slap * 5.0 + np.sin(2 * np.pi * 22 * t) * slap * 0.9
turb = np.sin(2 * np.pi * 1180 * t) * 0.025 + lowpass(noise, 4000) * 0.05
x = body + turb
fade = int(SR * 0.02)  # tiny crossfade at the loop seam
x[:fade] = x[:fade] * np.linspace(0, 1, fade) + x[-fade:] * np.linspace(1, 0, fade)
save("sfx_heli_loop", x)

# Garage door: a clank, then a motor rumble rising for 1.6 s.
n = int(SR * 1.8); t = np.arange(n) / SR
noise = rng.standard_normal(n)
clank = sum(np.sin(2 * np.pi * f * t) * np.exp(-t / 0.18) for f in (310, 523, 887)) * 0.5
rumble = lowpass(noise, 90 + 120 * t) * 7.0 * np.minimum(t / 0.3, 1.0) * np.exp(-np.maximum(t - 1.4, 0) / 0.2)
rattle = lowpass(noise, 2500) * (0.5 + 0.5 * np.sin(2 * np.pi * 14 * t)) * 0.25 * np.minimum(t / 0.2, 1)
save("sfx_garage_door", clank + rumble + rattle)
print("ok")
