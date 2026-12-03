# Audio sources

Every sound in the game is royalty-free. Primary source: Pixabay (Pixabay Content License: free to use, no attribution required). Backup: Kenney.nl (CC0).

| File | Used for | Source link | License |
|---|---|---|---|
| cannon_heavy.ogg | Strongarm (medium) main gun; tank destruction boom (pitched down) | [Powerful Cannon Shot 02 by Universfield](https://pixabay.com/sound-effects/horror-powerful-cannon-shot-02-487887/) | Pixabay Content License |
| cannon_light.ogg | Wasp (light) main gun; drone self-destruct (pitched down) | [Cannon Shot by Universfield](https://pixabay.com/sound-effects/film-special-effects-cannon-shot-352459/) | Pixabay Content License |
| mg_burst.ogg | Wasp drone machine-gun burst (first 0.75 s, faded) | [Clean Machine Gun Burst by freesound_community](https://pixabay.com/sound-effects/film-special-effects-clean-machine-gun-burst-98224/) | Pixabay Content License |
| engine_loop.ogg | Tank engine loop (pitch and volume follow speed) | [Driving Tank Engine by freesound_community](https://pixabay.com/sound-effects/technology-driving-tank-engine-88503/) (trimmed, cross-faded into a seamless 4.7 s loop) | Pixabay Content License |
| missile_launch.ogg | HAMR-9 missile launch | [Launching Missile](https://pixabay.com/sound-effects/film-special-effects-launching-missile-313226/) | Pixabay Content License |
| explosion.ogg | HAMR-9 missile impact | [Short Explosion 1 by audley_fergine](https://pixabay.com/sound-effects/film-special-effects-short-explosion-1-405398/) | Pixabay Content License |
| clip_reload.ogg | Magazine (clip) reload finishing (HAMR-9) | [Gun Reload 2 by DRAGON-STUDIO](https://pixabay.com/sound-effects/film-special-effects-gun-reload-2-511308/) | Pixabay Content License |
| drum_spin.ogg | HAMR-9 barrel drum spinning after a shot (first 0.45 s, faded) | [Mechanical Robotic Motor by freesound_community](https://pixabay.com/sound-effects/film-special-effects-mechanical-robotic-motor-37130/) | Pixabay Content License |

Converted to mono OGG Vorbis with ffmpeg (loudness-normalised). Downloaded 2026-12-03.

## Crew chief voice (audio/voice/)
- All `audio/voice/*.ogg` lines were generated with Kokoro TTS 82M v1.0 (voice `af_bella`) through kokoro-onnx: https://github.com/hexgrad/kokoro , https://github.com/thewh1teagle/kokoro-onnx
- License: Apache-2.0 (model and voices). No attribution required; credited here anyway.
- Script: tools/voice_lines.json (category -> lines). Files are `<category>_<n>.ogg`, trimmed, compressed, normalised to -14 LUFS.
