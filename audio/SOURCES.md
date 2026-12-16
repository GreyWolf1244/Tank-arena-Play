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
- hit_1, kill_1, zone_ours_1, zone_lost_1, power_1, perk_1: voice clips generated in ElevenLabs (custom "Tank Commander - Female" voice) and supplied by Daniel on 2026-12-03. Trimmed and normalised to -14 LUFS.

## Music
| File | Track | Artist | Source | License |
|---|---|---|---|---|
| music/garage.ogg | Garage Music (2:57) | Alex Morgan (alex-morgan) | https://pixabay.com/music/electro-garage-music-601099/ | Pixabay Content License |
| music/loading.ogg | Sport (1:17) | Dmitrii Kolesnikov (The_Mountain) | https://pixabay.com/music/trap-sport-509556/ | Pixabay Content License; YouTube Content ID registered (certificate: https://pixabay.com/music/509556/license/) |

| music/intro.ogg | Sport - Sports Rock Music (1:57) | Andrii Poradovskyi (lNPLUSMUSIC) | https://pixabay.com/music/hard-rock-sport-sports-rock-music-597971/ | Pixabay Content License; YouTube Content ID registered |

All three were picked by Daniel (2026-12-04). garage and loading are at -16 LUFS; intro is at -15 LUFS and plays over the match intro (its first big hit, at 14.10 s, is the intro's hard cut).

## Match intro narrators (audio/voice/narrator_1..3.ogg)
Generated in ElevenLabs by Daniel and supplied on 2026-12-04: narrator_1 (male, "Ladies and gentlemen..."), narrator_2 (female, "This is the top competition..."), narrator_3 (male, "Indeed. Here, only the best survive..."). Normalised to -14 LUFS.

## Intro sound effects (made in code)
sfx_jet_flyby.ogg, sfx_heli_loop.ogg and sfx_garage_door.ogg are synthesised from noise and tones by tools/make_intro_sfx.py (no outside source).

## Ripoff chain gun (2026-12-04)
- `chaingun_shot.ogg`: the first round of "autocannon 20MM" by DennisH18 (https://pixabay.com/sound-effects/film-special-effects-autocannon-20mm-143113/), trimmed to 0.78 s with a fade, normalised to -14 LUFS. Played per round at a slightly raised pitch. Pixabay Content License.
- `chaingun_spindown.ogg`: "minigun_Overheat" from freesound_community on Pixabay (https://pixabay.com/sound-effects/search/minigun/, item 84899), faded, -18 LUFS. Plays when the barrels wind down after a burst. Pixabay Content License.
| music/boot.ogg | Cinematic Action Rock Trailer Intro (0:37), the boot trailer before the garage | Loka_music (Andrey Yefremov) | https://pixabay.com/music/hard-rock-cinematic-action-rock-trailer-intro-626289/ | Pixabay Content License; YouTube Content ID registered (certificate: https://pixabay.com/music/626289/license/) |

## Pulse (2026-12-07)
- `heal_pulse.ogg`: "forceField_000" from Kenney's Sci-Fi Sounds pack (https://kenney.nl/assets/sci-fi-sounds), mono, -14 LUFS. The healing pulse when the canisters slam down (pitched down a little); also the repair drone launching (pitched up, quieter). CC0.
- `canister_rise.ogg`: "doorOpen_000" from the same Kenney Sci-Fi Sounds pack, mono, -16 LUFS. The canisters rising out of the turret. CC0.

## Vehement (2026-12-07)
- `mine_stick.ogg`: "impactMetal_002" from Kenney's Sci-Fi Sounds pack (https://kenney.nl/assets/sci-fi-sounds), mono, -14 LUFS. The sticky mine clamping onto a wall, the floor or a tank. CC0.
- `mine_blast.ogg`: "lowFrequency_explosion_000" from the same Kenney pack, mono, -12 LUFS. The low end of the mine's explosion, layered over explosion.ogg. CC0.
- `burn_fire.ogg`: "thrusterFire_000" from the same Kenney pack, mono, faded in and out over its 5 s, -18 LUFS. Plays once on a tank that catches fire (Burn I lasts 5 s). CC0.
- `mine_beep.ogg`: a 1.85 kHz sine blip made with ffmpeg (no outside source). The mine's arming beeps, faster toward the blast.
- Vehement's cannon is the existing cannon_heavy.ogg pitched down to 0.72 with explosion.ogg at 0.55 under it.
- `ui_type_tick.ogg`: a 30 ms band-passed noise tick with a faint 1.9 kHz sine made with ffmpeg (no outside source). The garage quote bubble types with it, every other letter, quietly.

## Crew chief end-of-match and respawn lines (2026-12-07)
Generated in ElevenLabs by Daniel ("Tank Commander - Female" voice) and supplied on 2026-12-07; matched to their roles by transcribing with faster-whisper (base). Mono 44.1 kHz Vorbis. Each was gained to about -14 LUFS and run through a peak limiter (-1.7 dBFS); the humming clip came in very quiet (-35.8 LUFS) and got about +22 dB.
- `voice/win_1.ogg`: "It's not over until we say it's over. Oh, wait. It is over." (5.4 s; -19.4 -> -15.2 LUFS). Your team wins (random pick with win_2).
- `voice/win_2.ogg`: humming, "Hmm, bum, bum, bum, bum." (3.5 s; -35.8 -> -13.9 LUFS). Your team wins.
- `voice/lose_1.ogg`: "Okay, okay, guess they can take that one, but we let them, right?" (5.2 s; -20.8 -> -16.2 LUFS). Your team loses.
- `voice/respawn_1.ogg`: "Hold on, team. Help is on the way." (2.6 s; -17.3 -> -14.8 LUFS). You respawn (at most once per 20 s).

## Team intro (scripts/intro/team_intro.gd), all supplied by Daniel on 2026-12-07
| File | Used for | Source | License |
|---|---|---|---|
| music/team_intro.ogg | Team intro music. Cut from 51.42 s to the end (36.1 s), so the track's drop at 60.42 s lands at 9.00 s; 0.35 s fade-in; loudness-normalised to -14 LUFS. 160 BPM. | "Trap - Trap Beat" by ViacheslavStarostin (Pixabay id 639216), https://pixabay.com/music/trap-trap-trap-beat-639216/ | Pixabay Content License; the page says Content ID Registered (YouTube may flag videos; the composer's certificate clears it) |
| crowd_hey.ogg | Crowd chanting HEY on the beat through the buildup (sped up x1.2 with ffmpeg atempo so the chants fall on the 160 BPM beat; -16 LUFS) | Pixabay sound effect id 272059, "crowd shouting hey hey hey" (file 11325622-crowd-shouting-hey-hey-hey-272059.mp3) | Pixabay Content License |
| crowd_cheer.ogg | Stadium cheer that swells on the drop and sits under the individual intros (-16 LUFS) | Pixabay sound effect id 435357, "crowd cheering in stadium" by vishiv (file vishiv-crowd-cheering-in-stadium-435357.mp3) | Pixabay Content License |
| voice/narrator_team.ogg | Narrator in the buildup: "Let's meet the contestants!" (transcribed with faster-whisper small.en); music ducks under it (Music.duck) | ElevenLabs clip ("Sports Narrator" voice, generated 2026-12-07 20:46) supplied by Daniel | Daniel-supplied (ElevenLabs output) |

Banner slams and glitch ticks reuse cannon_heavy.ogg and ui_type_tick.ogg; the smoke burst reuses mine_blast.ogg and missile_launch.ogg (all listed above).

## Enforcer (2026-12-07)
- `clamp_fire.ogg`: "laserLarge_001" from Kenney's Sci-Fi Sounds pack (https://kenney.nl/assets/sci-fi-sounds), mono, -14 LUFS. The tread clamp leaving the gun (played at pitch 0.85). CC0.
- `clamp_latch.ogg`: "impactMetal_003" with "forceField_003" 7 dB under it, both from the same Kenney pack, mixed with ffmpeg, mono, -14 LUFS. The clamp latching onto a tank's tracks. CC0.
- `shock_zap.ogg`: an electric crackle made with ffmpeg (random-gated noise bursts plus a 110 Hz sawtooth buzz, band-limited 300 Hz-9 kHz, 0.95 s decay; no outside source) layered with "forceField_001" from the same Kenney pack (pitched up 1.25x, -6 dB), mono, -14 LUFS. A tank getting shocked by Electric Charge. CC0 + generated.
- GSL Credits count-ups (end of match, garage counter) reuse ui_type_tick.ogg.

## Ghost (2026-12-07)
- `ghost_cloak.ogg`: "forceField_002" from Kenney's Sci-Fi Sounds pack (https://kenney.nl/assets/sci-fi-sounds) reversed, pitched down to 0.85x and flanged, with "computerNoise_001" from the same pack 9 dB under it (first 0.9 s, faded out), mixed with ffmpeg, mono, -14 LUFS (1.12 s). The Ghost flickering out (The Unseen). CC0.
- `ghost_decloak.ogg`: "forceField_004" from the same Kenney pack pitched up 1.15x and flanged, with "laserSmall_002" pitched down to 0.7x 6 dB under it, mixed with ffmpeg, mono, -14 LUFS (0.83 s). The cloak breaking (time up, firing or a hit). CC0.

## Relentless (2026-12-07)
- `emp_blast.ogg`: "lowFrequency_explosion_000" from Kenney's Sci-Fi Sounds pack (https://kenney.nl/assets/sci-fi-sounds), with "forceField_000" pitched down to 0.7x and "laserLarge_002" pitched down to 0.55x under it, plus an ffmpeg electric crackle (randomly gated white noise, band-limited 400 Hz-9 kHz, 1.3 s fade), mixed with ffmpeg, mono, -14 LUFS (2.0 s). EMP Heaven going off. CC0 + generated.
- The Armor-piercing solutions chain gun reuses `chaingun_shot.ogg`; tanks caught in the EMP reuse `shock_zap.ogg`.

## Mirage (2026-12-08)
- No new sound files. The chain gun reuses `chaingun_shot.ogg` (pitched 0.86-0.94, one per round); hologram materialize reuses `ghost_cloak.ogg` (1.35x), the hologram shatter `ghost_decloak.ogg` (1.5x) with `shock_zap.ogg` (1.6x, quiet); The real me reuses `emp_blast.ogg` (1.7x, quiet).

## Lockdown (2026-12-08)
- No new sound files. The pierce round reuses `cannon_heavy.ogg` (0.62x) layered with `explosion.ogg` (0.5x); the legs deploying reuse `clamp_latch.ogg` (0.62x) with `canister_rise.ogg` (0.7x, quiet), feet down `mine_stick.ogg` (0.55x), folding back `clamp_latch.ogg` (0.8x); Shoot and move reuses `missile_launch.ogg` (1.3x, quiet).

## Unlock cinematic (2026-12-08)
- `music/unlock.ogg`: "Sports Action version 5 (Natural Emotions)" by bombinsound, Pixabay (https://pixabay.com/music/, id 576138), sent by Daniel. Pixabay Content License (free to use, no attribution required; credited here anyway). Trimmed to the first 14.6 s with a 1.4 s fade-out from 13.2 s, loudness-normalised to about -14 LUFS, Vorbis q5 (ffmpeg). Played on the Music bus from 0.6 s into the cinematic so its first hit lands on the screen switching on; the spotlight, the showcase cuts and the name banner are timed to its hits (spectral-flux onsets, ~184.6 bpm).
- No other new files. The dark-room hum reuses `engine_loop.ogg` (0.42x, quiet, fades under the music); the screen powering up `ghost_decloak.ogg` (0.62x) with `shock_zap.ogg` (0.55x, quiet); the spotlight clunk `clamp_latch.ogg` (0.5x) with `mine_stick.ogg` (0.55x); the turret traverse `drum_spin.ogg` (0.5x, quiet); the showcase shot `cannon_heavy.ogg` (0.7-0.8x) with `explosion.ogg` (0.6x, quiet).

## MATCH FOUND banner (2026-12-09)
- No new sound files. The whoosh as the bar slides in reuses `sfx_jet_flyby.ogg` (synthesised by tools/make_intro_sfx.py, 1.8x, faded out at 0.9 s); the bar slam `mine_stick.ogg` (Kenney CC0 "impactMetal_002", 0.62x with a 0.45x layer under it); the badge landing `clamp_latch.ogg` (Kenney CC0 mix, 1.15x); the letters landing `mine_stick.ogg` (0.85x).

### Paradox (2026-12-15)
- `paradox_rewind.ogg`: derived from `ghost_decloak.ogg` (Kenney CC0, see above) mixed with an ffmpeg-generated reverse sine chirp. The Rewind snap-back. CC0.
- Other Paradox sounds reuse existing files (timestamp, afterimage blast).

### Armour hit sounds (Daniel's picks, 2026-12-15)
All trimmed, faded, mono, -14 LUFS with ffmpeg. Played by `Sfx.play_hit` on every shell hit on a tank.
- `hit_blocked_1.ogg`: [Hitting big metal container by AudioPapkin](https://pixabay.com/sound-effects/film-special-effects-hitting-big-metal-container-361821/). Blocked shell (random with take 2). Pixabay Content License.
- `hit_blocked_2.ogg`: "impactPlate_heavy_000" from Kenney's Impact Sounds pack (https://kenney.nl/assets/impact-sounds). Blocked shell. CC0.
- `hit_pen.ogg`: [Hammer Steel Impact by Universfield](https://pixabay.com/sound-effects/film-special-effects-hammer-steel-impact-454390/). Penetrating hit. Pixabay Content License.
- `hit_ricochet.ogg`: [bullet ricochet on a metal surface 1 by Kebabus16](https://pixabay.com/sound-effects/film-special-effects-bullet-ricochet-on-a-metal-surface-1-432479/). Ricochet. Pixabay Content License.
