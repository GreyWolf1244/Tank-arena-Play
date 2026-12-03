# Regenerates audio/voice/ from tools/voice_lines.json with Kokoro TTS.
# pip install kokoro-onnx soundfile; download kokoro-v1.0.onnx + voices-v1.0.bin from
# https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0 , then:
#   python3 tools/gen_voice.py tools/voice_lines.json audio/voice af_bella
import json, sys, soundfile as sf, subprocess, os
from kokoro_onnx import Kokoro
k = Kokoro("kokoro-v1.0.onnx", "voices-v1.0.bin")
lines = json.load(open(sys.argv[1])); out = sys.argv[2]; voice = sys.argv[3] if len(sys.argv) > 3 else "af_bella"
for cat, arr in lines.items():
    for i, t in enumerate(arr):
        s, sr = k.create(t, voice=voice, speed=1.08, lang="en-us")
        sf.write("/tmp/v.wav", s, sr)
        dst = f"{out}/{cat}_{i+1}.ogg"
        subprocess.run(["ffmpeg","-y","-loglevel","error","-i","/tmp/v.wav","-af","silenceremove=start_periods=1:start_threshold=-50dB,areverse,silenceremove=start_periods=1:start_threshold=-50dB,areverse,highpass=f=90,acompressor=threshold=-18dB:ratio=3,loudnorm=I=-14:TP=-1.5","-ar","44100","-c:a","libvorbis","-q:a","5",dst], check=True)
        print(dst, round(len(s)/sr,2))
