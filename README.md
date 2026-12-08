# Overmatch

(Formerly Tank Arena. The stadium the matches are played in is still called Tank Arena; the repo and Android package id keep the old name so links and installed copies keep working.)

A browser game made in Godot 4.7: drive a futuristic, brightly colored tank in a 5v5 arena against bots.
High-action shooter meets tank game, with World of Tanks Blitz style armor.

**Play:** https://greywolf1244.github.io/Tank-arena-Play/ (built automatically from `main` by GitHub Actions)

## Main menu

Pick a tank and a mode: **Zone Control** (hold the center, first to 100) or **Team Deathmatch** (first team to 12 kills). Both are 5v5 with bots; bots drive the tanks in the roster. **ONLINE** plays the same modes against other people (see Online below).

## Online (2026-12-07)

**ONLINE** next to PLAY in the garage opens the online screen: pick Team Deathmatch or Zone Control, then **QUICK MATCH** (drops you into an open lobby for that mode, or opens one), **CREATE ROOM** (a private room with a 4-letter code to share) or type a code and **JOIN**. You play as your gamer tag in the tank selected in the garage.

The lobby lists both teams (team colour, tier badge, tag, tank). Teams go by join order (1st blue, 2nd red, 3rd blue...), up to 10 players. The first player in is the host: they see **Fill empty slots with bots** (on by default) and **START** (needs 2+ players). Bots on: empty slots up to 5v5 are bots. Bots off: humans only, so two players is a 1v1. Everyone else sees the toggle read-only.

How it works (the same model as Oxide): the host's game runs the whole match (bots, shells, armour, damage, Power Plays, perks, the zone, the score, the clock). Clients send their controls 20 times a second and drive their own hull locally so it answers at once; the host follows that hull and fires, aims and scores it. The host sends 15 snapshots a second (every tank's pose, turret, HP; shells, hits, kills, Power Play effects, drones/missiles/mines/clamps/the Skyguard, statuses like clamp, shock, cloak, burn and EMP), and clients draw everything 0.13 s behind, interpolated. About 14 KB/s per client in a full 5v5. The loading screen stays (it waits for every player, "WAITING FOR PLAYERS"); the broadcast and team intros are skipped online because their staged battles can't be kept in step. The end-of-match cinematic and the GSL Credits payout run on each player's own machine. If the host leaves, everyone else gets "Host left the match" and goes back to the garage (no host migration). A client who leaves mid-match is taken over by a bot. Offline PLAY is untouched and never touches the network. The Android build now asks for the INTERNET permission (needed for online).

Code: `scripts/autoload/net.gd` (Net autoload), `scripts/ui/online_lobby.gd` (the screen), relay in `server/` (Node + ws, `/status` health check). The relay address is `Net.RELAY_URL` (default `wss://overmatch-relay.onrender.com`). Override it for testing with `?relay=ws://localhost:8080` on the web build, or `OVERMATCH_RELAY=ws://...` / `--relay=ws://...` on desktop. While the free server is asleep the game shows "Server waking up... N s" (up to a minute), then "Can't reach server" after 100 s.

Test: start the relay (`cd server && npm ci && PORT=8090 node server.js`), then run `tests/net_test.tscn` headless once per player with `NET_ROLE=host|client OVERMATCH_RELAY=ws://127.0.0.1:8090 NET_SCENARIO=bots|duel NET_HUMANS=3|2 NET_BOTS=1|0 NET_TEST_BOT=drive NET_NAME=<tag>` (host first; `NET_MODE=zone` for Zone Control, `NET_ROOM_FILE=<path>` to go through a private room code instead of Quick Match). `bots` = 3 players, 5v5 with bots, host quits mid-match; `duel` = 1v1 humans only, a client shot damages the host, score and match end sync, credits paid. Stills: `tests/online_shot.tscn` (`SHOT=choose|waking|host|client`, needs a display).

### Deploying the relay on Render (one time, Daniel)
The relay isn't live yet; until it is, ONLINE shows "Server waking up..." and then "Can't reach server". `render.yaml` in the repo root describes the service.
1. Sign in at https://render.com with GitHub and let Render see the `GreyWolf1244/Tank-arena-Play` repo.
2. **New > Blueprint**, pick the repo; Render reads `render.yaml` and creates the free web service **overmatch-relay** (Node, root `server/`, `npm ci`, `node server.js`, health check `/status`). Press **Apply**.
3. When it's live, check `https://overmatch-relay.onrender.com/status` shows `{"lobbies":0,"waiting":0}`. If Render gave the service a different address, put it in `Net.RELAY_URL` (as `wss://...`) and push.
The free tier sleeps after ~15 minutes without players; the first player after that waits up to a minute while it wakes.

## Sound
Cannon shots (heavy for Strongarm, sharper for Wasp), drone machine-gun bursts, destruction booms and a looping engine whose pitch and volume follow speed and throttle. All positional 3D audio from Pixabay; see audio/SOURCES.md. Code: scripts/fx/sfx.gd.

## Tanks

Each tank has a **Power Play** (charges, fire with F) and a **Perk** (passive, triggers on a condition).

- **Strongarm** (medium, starter): HP 1500, damage 220, reload 2.5 s, 65 km/h.
  - Power Play *Relentless*: each penetrating hit on an enemy earns a Relentless Mark. At 4 marks, F resets them and gives -50% reload time and -10% armor for 5 s. Marks don't build while it runs.
  - Perk *Veteran at this*: at 30% HP, +15% armor and speed for 8 s (once per life).
  - Model: `scripts/tank/models/strongarm_model.gd`; textures from `tools/gen_tank_textures.py` (camo per team, panel normal map, tracks, emblem, hull numbers).


### Wasp (light)
HP 1300, damage 180, reload 1.5 s, top speed 70 km/h (Daniel's numbers). Hark's picks: pen 210 mm, hull armour 70/45/30, turret 110/60/40, roofs 20 mm, hull turn 80°/s, traverse 85°/s.
- **Power Play: Swarm of Angry Bees** (charges over 20 s). Launches an autonomous drone that circles above your current target (the last enemy you hit, else the one nearest your aim) and shoots down at its thin roof, then dives in and self-destructs (up to 160 blast damage) after 10 s.
- **Perk: Speed Demon.** Each penetrating gun hit gives a Speed Mark for 5 s: +10% top speed and -10% reload each, max 3. Drone hits don't count.


### HAMR-9 (striker)
HP 1600, damage 90 per shell, 0.7 s between shells, 6-round clip, 8 s clip reload, top speed 50 km/h (Daniel's numbers). Hark's picks: pen 195 mm, hull armour 130/80/50, turret 190/110/70, roofs 35 mm, hull turn 44°/s, traverse 50°/s. The twin-barrel drum spins a half turn after every shot.
- **Power Play: Lost you... Psych!** Charges from 6 penetrating hits. F shows lock markers on every enemy, through walls, for 8 s; aim near one and click to launch 3 missiles (300 each) that climb toward it, turn over it and dive straight down. Not fired in 8 s = the charge is kept.
- **Perk: Strike Master.** A missile kill refills the clip instantly.

### Commander (heavy/assault)
HP 1800, damage 120, reload 2 s, top speed 60 km/h (Daniel's numbers). Hark's picks: pen 225 mm, hull armour 145/85/55, turret 220/120/75, roofs 35-40 mm, hull turn 46°/s, traverse 48°/s. Olive woodland camo with orange and white slashes, two rocket pods on the turret roof.
- **Power Play: Eat This** (charges over 25 s, faster with hits). F loads a volley: your next shot fires three shells, 0.12 s apart.
- **Perk: Who needs a bullseye?** Land 3 penetrating gun hits within 7 s and the roof pods fire six HE rockets (90 each, small splash) at the tank you just hit. Then the pods reload for 12 s. Test: `tests/commander_test.tscn`.

### Ripoff (light)
HP 1000, damage 45 per round, 0.08 s per round (750 rounds a minute), 50-round belt, 10 s belt reload, top speed 70 km/h (Daniel's numbers, 2026-12-05 doc). Hark's picks: pen 130 mm, hull armour 60/40/25, turret 80/50/30, roofs 20 mm, hull turn 76°/s, traverse 80°/s. Black with orange and white slashes, 07 and GSL on the flanks, a six-barrel minigun that spins up while you fire and winds down with a whine.
- **Power Play: Controlled Destruction.** Charges from penetrating gun hits (40 fill it, Hark's pick). F calls in a missile from high above that you steer yourself (mouse or WASD, click to detonate early, 12 s of fuel); 1000 damage at the blast, down to 30% at 10 m. Your tank sits still while you fly it. While it flies, your whole team sees lock icons on every enemy, through walls, until 3 s after it explodes.
- **Perk: Fast as what?** Below 80% HP, 3 penetrating hits give +30% top speed for 5 s. Test: `tests/ripoff_test.tscn`.

### Duo (striker)
HP 1600, damage 200, reload 2.5 s, top speed 65 km/h (Daniel's numbers). Hark's picks: pen 220 mm, hull armour 120/75/45, turret 180/100/60, roofs 30 mm, hull turn 54°/s, traverse 56°/s. Black with blue and white slashes, sensor boxes round the turret, long gun with white bands.
- **Power Play: Death from the sky.** Enabled at 10 penetrating hits (hits while the Skyguard is up don't count; the count carries over a death, Hark's call). F calls in the Skyguard attack helicopter (800 HP, 120 km/h, 120°/s turn, from its card): it comes over the wall behind you, strafes every enemy on a flyby with cannon rounds (35 each, 340 mm pen), then hoses one enemy with its machine gun for 4 s (18 a round, 300 mm pen, 12 a second); about 96% of its armour hits penetrate, even on Commanders and climbs out. Enemy shells can shoot it down.
- **Perk: You can't hide.** Any hit from your gun marks that enemy for 1 s on your whole team's screens, through walls; marked enemies take 1.5x from the Skyguard. Test: `tests/duo_test.tscn`.

### Pulse (support/medic)
*"Pinned down? Need an assist? Well, the backup has ARRIVED!"* The game's first support tank.
HP 1400, damage 150, reload 2 s, top speed 60 km/h (Daniel's numbers). Hark's picks: pen 200 mm, hull armour 125/80/50, turret 190/105/65, roofs 30 mm, hull turn 50°/s, traverse 52°/s. White with teal-green bands and dark grey panels, 12 on the flanks, nose and turret, a green cross with PULSE on the skirts, blue headlights, one sensor box on the turret and two healing canisters sitting flush in the turret bustle.
- **Power Play: And the backup has arrived** (charges over 22 s, faster with hits: each hit adds its damage / 1000). F raises the canisters: they climb out spinning with glowing green bands (0.95 s), hover at full spin (0.5 s), then slam back down, and a green healing ring races out along the ground: every ally within 28 m gets up to 500 HP back (never past max HP) with a green "+500" and a green flash on their health plate. It heals allies only; Pulse itself has the perk. Bots fire it when it would restore 400+ HP or a teammate in range is under 40%, and drive toward hurt teammates while it's ready.
- **Perk: The backup has backup.** Below 50% HP a small repair drone lifts out of the bustle, hovers over Pulse and plays a green repair beam on the hull: 45 HP a second for 6 s (270 HP). The 10 s cooldown starts when the drone leaves. Test: `tests/pulse_test.tscn` (SHOTS=1 for stills, DRONE_SHOT=1 for the drone, MOVIE=1 with --write-movie for the Power Play).

### Vehement (heavy)
*"Who needs speed? Just blow them up and you no longer have problems!"* The biggest tank in the game: a 4.7 x 8.0 m hull (HAMR-9 is 4.3 x 7.2, Commander 4.4 x 7.6) on very wide exposed tracks with six big road wheels a side, and set well back on it a huge, tall, slab-sided box of a turret (3.6 x 1.85 x 5.4 m, two thirds of the hull's length) with a heavy square mantlet and a short, fat 152 mm gun. Olive and dark-grey camo with bold orange and white diagonal stripes, 01 on the glacis and turret, GSL on the turret flanks, blue-white headlights and tow shackles (`camo_vehement.jpg` via `python3 tools/gen_tank_textures.py vehement`).
HP 2000, damage 600, reload 8 s, top speed 45 km/h (Daniel's numbers). Hark's picks: pen 260 mm (the highest in the game), caliber 152 mm (overmatches plates under 51 mm), shell speed 250 m/s, hull armour 180/110/70 (lower plate 150), turret 280/160/100, roofs 45/50 mm (the heaviest in the game: no normal round gets through the turret front head-on), hull turn 36°/s, traverse 34°/s. Its shot is the loudest in the game (heavy cannon pitched down with an explosion under it), with a fat muzzle fireball, a dust ring and a big recoil: the barrel slams back 0.8 m and the hull rocks.
- **Power Play: Go boom.** Charges from 2 penetrating gun hits. F lobs a sticky mine out of the gun at your aim point (55 m/s, low arc). It sticks to whatever it hits: walls, the floor, or an enemy tank, riding along on it (and turning with the turret if it lands there); it flies through teammates. It beeps faster and faster and blows 1 s later: 400 damage to the tank it's stuck to and to any enemy within 2 m of the blast, falling off to 30% (120) at 8 m. No friendly fire and no self-damage, like everything else. Bots lob it at whoever they're fighting within 85 m, leading a moving target.
- **Perk: Overcharge.** Every penetrating gun hit charges your next round: the barrel bands and muzzle ring glow orange and the HUD says OVERCHARGED. That round can't be stopped by armour (a ricochet angle still ricochets, and the bounce spends the charge) and a penetration sets the target on fire, Burn I: 5% of its max HP a second for 5 s (orange flames and smoke on the tank, an orange flicker on its health plate). Burns don't stack: catching fire again restarts the 5 s. Mine hits don't charge either ability. Test: `tests/vehement_test.tscn` (SHOTS=mine or SHOTS=burn with `--fixed-fps 60` for stills, MOVIE=1 with `--write-movie` for the Power Play). Silhouettes side by side: `tests/silhouette_shot.tscn` (TANKS=id,id,...).

### Enforcer (medium)
*"Just doin' my job…"* Black/charcoal armour with big angular white panels crossed by blue diagonal stripes (`camo_enforcer.jpg` and `hazard.jpg` via `python3 tools/gen_tank_textures.py enforcer`), GSL on the turret flanks, 04 on the hull sides (numbers.png slot 14, was 51), a heavy ram bumper with yellow-black hazard blocks and blue headlight strips, six road wheels behind segmented side skirts, an angular faceted turret with a box sensor / camera on the roof and a tall antenna, and a long gun with a blue band near a thick muzzle (`scripts/tank/models/enforcer_model.gd`).
HP 1600, damage 200, reload 2 s, top speed 65 km/h (Daniel's numbers). Hark's picks: pen 230 mm, caliber 105 mm, shell speed 300 m/s, hull armour 115/70/45 (lower 100, roof 30), turret 175/100/60 (roof 30), hull turn 54°/s, traverse 56°/s, aim time 1.9 s (between Strongarm and Duo).
- **Power Play: Going somewhere?** Charges over 20 s and faster with hits (damage / 1000, like Commander and Pulse). F shoots a tread clamp down the gun line (150 m/s, nearly flat, 110 m range, `scripts/weapons/tread_clamp.gd`). On an enemy tank it latches onto both tracks (yellow-black jaws with blue coils, crawling blue arcs and sparks, "CLAMPED" over it) and locks them for 5 s: no driving, no hull turning, but its turret, gun, Power Play and perk all still work. A new clamp restarts the 5 s. A miss (wall, floor, wreck, out of range) gives 30% of the charge back. Bots clamp whoever they're fighting within 88 m when they can see it and it's moving or closer than 45 m (and not clamped already), leading it.
- **Perk: Oh. You thought.** Every time an enemy hit lands on Enforcer (bounces and non-pens count, so do missiles, mines, rockets and drone rounds; burn ticks don't), its shots for the next 4 s are charged rounds: blue tracer, the barrel band pulses and arcs crawl along the barrel, HUD "CHARGED ROUNDS 3.2s". Every hit resets the timer to 4 s.
- **Electric Charge** (works on any tank, `Tank.add_shock`): a charged round that deals damage adds 40. At 100 the tank is SHOCKED for 3 s: no driving, no turret or gun movement, no firing and no Power Play, sparks and arcs all over it, and it loses 30% of its current Power Play charge (marks for mark-based tanks, rounded). While shocked it takes no new charge; after the shock the buildup is 0 (three charged hits for the next one). The buildup decays 5 a second once 3 s pass without new charge. The meter shows under every health plate and above your HP panel ("ELECTRIC CHARGE 40 / 100", then "SHOCKED 2.1s").
Sounds: clamp_fire / clamp_latch / shock_zap (Kenney Sci-Fi Sounds CC0, the zap layered with an ffmpeg crackle). Tests: `tests/enforcer_test.tscn` (`--fixed-fps 60`), stills `tests/enforcer_shot.tscn` (SHOTS=views,clamp,stun,charged) and `tests/enforcer_hud_shot.tscn` (TANK=enforcer INTRO=0 TEAMINTRO=0).

### Ghost (flanker)
*"BEHIND YOU!!!"* Low, long and sleek (3.8 x 7.6 m, the lowest roof in the game at 1.4 m): an angular wedge hull in black/charcoal with bold purple and white diagonal camo bands (`camo_ghost.jpg` via `python3 tools/gen_tank_textures.py ghost`), 09 in white on the turret sides (numbers.png slot 6, the same 09 as HAMR-9: only the player's own tank wears it, so they never meet), purple-white headlight strips in the front corners, seven road wheels a side behind angular side skirts, a flat wedge turret with a sensor box with purple-blue lenses on the roof and a whip antenna, and a long gun with white and purple bands near a thick slotted muzzle (`scripts/tank/models/ghost_model.gd`). The camo has no specular highlight so the black stays black at glancing angles.
HP 1300, damage 150, reload 1.7 s, top speed 70 km/h (Daniel's numbers). Hark's picks (a light flanker, like Wasp): pen 200 mm, caliber 80 mm, shell speed 330 m/s, hull armour 70/45/30 (lower 60, roof 20), turret 110/60/40 (roof 20), hull turn 78°/s, traverse 82°/s, aim time 1.4 s, light-tank engine and cannon sounds.
- **Power Play: The Unseen** (charges over 24 s and faster with hits, damage / 1000; the charge doesn't build while cloaked: Hark's picks). F flickers the Ghost out (ring and pillar in purple, a purple flash, `ghost_cloak.ogg`) for 8 s, HUD "CLOAKED 8.0s" with a draining purple bar. Enemies see nothing: no hull, no health plate, no name tag, no lock or MARKED reticles, only a very faint shimmer while it's rolling (alpha up to 0.07 at full speed, nothing at a standstill). Bots can't see or target it: a bot fighting it loses it and fires at the spot it vanished from for 1.2 s, then forgets it; the drone, missiles, the guided missile's autopilot and the Skyguard lose it too (a missile in flight flies on to where it was). Its own driver and its allies see it see-through (28% alpha) and tinted purple. Firing breaks it, and so does any enemy hit that lands on it: shells including bounces and non-pens, missiles, rockets, the drone, a mine, the Skyguard, a tread clamp latching on. Burn ticks don't (Hark's pick). The reveal flickers it back in with `ghost_decloak.ogg`. The engine runs 9 dB quieter while cloaked (tracks raise no dust in this game, so there's nothing else to hide). No shaders: the cloak swaps the tank's merged meshes to alpha-blended copies of its own StandardMaterial3Ds (`Tank.set_cloaked`, `Tank.is_hidden_from(team)`; `Tank.view_team` is the side the screen shows).
- **Perk: Cloak Aid Kit.** While cloaked: +15% speed (top speed 80 km/h) and 5% of max HP back a second (65 HP/s, up to 520 over a full cloak).
- **Bots** (Hark's pick): cloak in a fight when under 55% HP or when the target is 30-120 m away and the gun is reloading. Under the cloak they hold fire; hurt (under 60%) they break off to cover away from the enemy and heal; otherwise they swing round to the enemy's flank or rear (about 22 m out) and fire, which reveals them, once they're within 30 m and off its front.
Tests: `tests/ghost_test.tscn` (`--fixed-fps 60`: duration, firing and hit cancel, Burn doesn't, +15% top speed, 65 HP/s, bots/kit/HUD lose it, looks for both sides, MatchReset), stills `tests/ghost_shot.tscn` (SHOTS=views,cloak) and `tests/ghost_hud_shot.tscn` (VIEW=own TANK=ghost, or VIEW=enemy TANK=strongarm BOT_TANKS=...,ghost,...; INTRO=0 TEAMINTRO=0). `bot_sim` prints how cloaks ended (`GHOST cloaks ended by: ...`).

### Relentless (heavy modern)
*"Sorry, did I interrupt your little victory plan?"* A modern MBT in the Leopard 2A7 / Abrams mould (4.3 x 8.0 m, roof 1.65 m) in black and deep red blocky camo: steep slanted red and black blocks with boxy black panels over them and a few square "digital" pixels on the edges, riveted, chipped and dirty (`camo_relentless.jpg` via `python3 tools/gen_tank_textures.py relentless`, which also writes the plain white bold italic `emblem_gsl_white.png`). A big boxy angular turret with wedge cheeks and add-on armour blocks, GSL in white on its sides; 01 in white on the hull sides (numbers.png slot 15, the same 01 as Commander and Vehement: only the player's own tank wears it, so they never meet); white LED headlight strips on both front corners and two tow shackles on the lower front plate; seven road wheels a side behind heavy side skirts (two thicker armoured panels up front); a long thick gun with a black sleeve, a red band, a black fume extractor, a long red section and a big black muzzle brake. On the roof: a remote weapon station with a chain gun (its own moving nodes `RWS` / `RWSGun`, idling along the main gun's aim and swinging onto the perk's target), a gunner's sight and a panoramic camera head with blue lights, small sensor cubes with blue eyes on the front corners, smoke dischargers, and a whip antenna with a red tip (`scripts/tank/models/relentless_tank_model.gd`). The camo is matt with no specular and no metal so the black stays black and the red stays crimson under the arena sky.
HP 1700, damage 200, top speed 60 km/h (Daniel's numbers). Gun: magazine of 3, 1.5 s between shells, 7 s magazine reload (Daniel's numbers; the HUD shows the magazine pips like HAMR-9). Hark's picks (heavy, strong front): pen 245 mm, caliber 120 mm, shell speed 340 m/s, hull armour 175/85/50 (lower 135, roof 35), turret 270/120/70 (roof 40), hull turn 44°/s, traverse 46°/s, acceleration 14, reverse 27 km/h, aim time 1.9 s. Tier: Legendary (Hark's pick).
**Name clash:** Strongarm's Power Play is already called *Relentless* (Relentless Marks, `AbilityKit.RELENTLESS_*`). The tank's display name is "Relentless" (RELENTLESS on screen) but its internal id is `relentless_tank` everywhere: `TankData.tank_id` (new; `TankData.key()` returns it, or the lower-cased display name for tanks without one, and every place that used `display_name.to_lower()` as an id now uses `key()`), `data/tanks/relentless_tank.tres`, the kit id, `PLAYER_NUMBERS`, the menu blurb, `PowerPlayFx.COLORS`, `textures/loading/relentless_tank.jpg`, and `model = "relentless_tank"`. Its own constants are `EMP_*` and `APS_*`.
- **Power Play: EMP Heaven** (charges over 30 s and +10% per penetrating main-gun hit: Hark's picks). F sets off an EMP centred on the tank: a blue-white shockwave ring racing out to 30 m with a white ring inside it, a pale dome, a ground glow, arcs crackling round the tank, a big flash and `emp_blast.ogg` (`PowerPlayFx.emp_blast`). Every enemy tank within 30 m (centre to centre; enemies only, cloaked Ghosts included: Hark's picks): (1) whatever Power Play it has running is stopped on the spot (`AbilityKit.stop_power_play`, see below), (2) it loses 15% of its maximum Power Play charge (floor 0; hit-count tanks lose 15% of their goal in hits, rounded, at least one: Strongarm 1 of 4, HAMR-9 1 of 6, Duo 2 of 10, Vehement 1 of 2), and (3) it's EMP'D for 2 s (Hark's pick): no Power Play and no charge gained from time or hits. Caught tanks crackle with arcs and show "EMP'D"; a caught player gets a blue-white screen flicker with scanlines and glitch bars, an "EMP'D 2.0s - POWER PLAY OFFLINE" bar and an EMP'D tag under the reticle. The Relentless driver gets "EMP HEAVEN" and how many enemies and Power Plays it caught.
  What "running" means per kit (Hark's picks): Strongarm the Relentless buff ends; Wasp the drone fizzles out of the sky (no blast); HAMR-9 the lock-on screen closes (missiles already flying fly on); Commander a loaded or firing volley is lost; Ripoff the guided missile loses guidance and goes off where it is; Duo the Skyguard breaks off and leaves; Pulse rising canisters drop before the heal; Vehement a mine in flight or stuck goes dud and Overcharge is cleared; Enforcer a clamp in flight drops dead (no refund), a latched clamp lets go, and charged rounds end; Ghost the cloak breaks (`cloak_breaks["emp"]`); another Relentless's chain-gun burst stops (it rearms).
- **Perk: Armor-piercing solutions.** Three penetrating main-gun hits within 6 s and the roof RWS joins in: 6 chain-gun rounds, 100 damage and 250 mm pen each (caliber 30, 450 m/s), 0.14 s apart after a 0.22 s slew, with a muzzle flash and a bright tracer streak per round (Hark's picks). Target: the tank the third hit landed on while it's alive and visible, else the enemy nearest the main gun's aim within 50° and 160 m with line of sight, else the aim point. Then it rearms for 8 s; hits meanwhile don't count, and chain-gun hits never count toward the perk or EMP Heaven. A full magazine of three pens (3 s) sets it off.
- **Bots** (Hark's pick): EMP when 2+ enemies are within ~28 m, or any enemy in range has a Power Play running or one charged and ready. Role "Heavy Modern" fights like a heavy (30 m, angled hull).
Sounds: `emp_blast.ogg` (Kenney Sci-Fi CC0 + ffmpeg crackle); the chain gun reuses `chaingun_shot.ogg`, caught tanks `shock_zap.ogg`. Tests: `tests/relentless_test.tscn` (`--fixed-fps 60`), stills `tests/relentless_shot.tscn` (SHOTS=views,chaingun,emp) and `tests/relentless_hud_shot.tscn` (INTRO=0 TEAMINTRO=0 TANK=relentless_tank, VIEW=victim for the caught view). `bot_sim` prints `relentless={emps, caught, stopped, aps_hits}`.

### Mirage (APC light)
*"Doin’ what I do best… making the enemy team REGRET joining!"* Stats from Daniel's units doc (the reference card is for looks only): 1600 HP, 90 damage a round, 15-round chain gun (0.3 s between rounds, 5 s mag reload, the HAMR-9/Relentless magazine system), 60 km/h, class Light, tier Epic. Hark's picks: pen 165 mm, caliber 40, 400 m/s, armour hull 70/55/40/25/20 and turret 90/55/35/20, turn 70, traverse 72, aim 1.1 s, acceleration 22, dispersion 0.42. Model `scripts/tank/models/mirage_model.gd`: an angular light APC hull (3.9 x 7.4 m, roof 1.5) in blue / white / black digital-block camo (`camo_mirage.jpg` via `python3 tools/gen_tank_textures.py mirage`, matt with no metal or specular), faceted front corner blocks each with a pair of glowing blue light strips, a raised centre glacis with tow shackles, six road wheels behind straight skirts, 07 on the hull side (numbers.png slot 0, shared with Strongarm/Ripoff/Duo: player-only), a wedge turret with glowing blue cheek strips and GSL on the side (`emblem_gsl_white.png`), a sensor box with lenses on the roof, a whip antenna, and a long chain-gun barrel with a boxy double-port muzzle (a flash at each port, `chaingun_shot.ogg` per round, a short recoil jab).
- **Power Play: Holographic Copies** (charges over 26 s and +1% per 30 points of real damage dealt, so a full mag of hits is ~45%; doesn't build while holograms are out: Hark's picks). F deploys two `MirageHologram`s (`scripts/weapons/mirage_hologram.gd`), 6.5 m left and right of the Mirage (closer, behind or ahead if that's blocked), with a short holo-materialize (flicker, glowing slices, a flash); the real Mirage flickers with them so for that moment all three look the same. Each is a real `Tank` in the `tanks` group, bot-driven (BotController personality `holo`: never retreats or hides, fake-pushes 40 m ahead and 18 m out to its own side first, then pushes and strafes), with the Mirage's model, tag, number, health plate, engine, flashes, tracers and sounds, 500 HP, up to 10 s. Its shells are fake (`Tank.fake_shots` -> `Shell.fake`): the armour rules run and the hit is reported like any other (`info.fake`), so the tank hit sees the hit marker, damage number, screen shake, crew chief line and its HP bar dropping and flickering back, but loses nothing, and nothing charges, burns or shocks. Shot down (500 taken; the plate shows the Mirage's HP at deploy minus what it took) or timed out, a hologram shatters into a holographic glitch (cyan pixel cubes, glitch slices, a crackle): no wreck, no kill feed, no kill credit or score, no stats, no zone capture. Your own team sees holograms with a slight blue tint, a scanline bar and the odd blink, and "(HOLO)" on their plates; the enemy sees perfect copies. Bots (and HAMR-9 locks, drones, missiles, mines, clamps) treat holograms as real tanks. Hits on holograms charge nobody's Power Play or perk. Pulse doesn't heal them. Relentless's EMP dispels any hologram in range on the spot; an EMP that catches the Mirage itself dispels its holograms with no perk (Hark's picks).
- **Perk: The real me.** Once both holograms are gone (timed out or destroyed), +40% damage and +40% speed for 8 s: the blue light strips burn bright, blue pixel afterimages stream off the hull, and the HUD shows THE REAL ME with a draining bar. The Mirage dying clears its holograms and there's no perk.
- **Bots** (Hark's pick): deploy in a fight with a target within 110 m, or under 50% HP with an enemy about.
- **Online:** host-authoritative like everything else. The host gives holograms network ids from 1000 (`Net.register_holo`) and sends them in each snapshot's `ho` list (pose, turret, gun, plate HP, speed, firing); clients build puppet copies, pose them, and shatter one when it drops out. Their shells and fake hits ride the usual `sh`/`h` lists (hits carry the fake flag), so a client hit by a hologram gets the fake indicators. The real me syncs through the kit list (the driver) and status flag 8 (everyone else's view of the buff).
Sounds: none new; the chain gun reuses `chaingun_shot.ogg`, holograms reuse `ghost_cloak.ogg` / `ghost_decloak.ogg` / `shock_zap.ogg` (pitched), The real me `emp_blast.ogg` (pitched up, quiet). Tests: `tests/mirage_test.tscn` (`--fixed-fps 60`), `tests/net_test.tscn` scenario `mirage` (NET_TANK=mirage), stills `tests/mirage_shot.tscn` (SHOTS=views,holo) and `tests/mirage_hud_shot.tscn` (INTRO=0 TEAMINTRO=0, VIEW=own|enemy|perk). `bot_sim` prints `mirage={deploys, holo_shots, fake_hits, shot_at_holos, holos_shot_down, timed_out, real_me}`.

## GSL Credits (2026-12-07)
The start of progression; credits don't buy anything yet. Every match you play to the end pays out once, right as it ends (`scripts/game/credits.gd`), and the total is saved in `user://progress.cfg` under `[progress] credits`. Formula (Hark's pick, a typical match is about 150-400): finishing +100, win +100 (draw +50), +25 a kill, +10 an assist (you damaged the tank in the 10 s before a teammate killed it), +5 per 100 damage dealt, Zone Control only +5 per 10 s in the zone, team MVP +50, total rounded to 5. Quitting with Q before the end pays nothing. The end-of-match cinematic shows "+N GSL CREDITS" ticking up with the breakdown under the MVP banner (the old results screen shows the total), and the garage's counter (top right, the gold hex coin `textures/ui/gsl_credit.png`, drawn by `tools/make_credit_icon.py`) ticks up from the old total with a "+N" when you come back. Test: `tests/credits_test.tscn` (uses its own progress file). Garage shot with a tick: `CREDITS_TICK=250 tests/menu_shot.tscn`.

## Tank tiers (2026-12-07)
Visual only for now: no unlocks or prices. Each tank sets `tier` in its `data/tanks/<id>.tres` (`TankData.tier`: `rare`, `epic`, `legendary` or `mythic`), and `scripts/game/tiers.gd` (`Tiers`) holds each tier's colour, name and badge.

| Tier | Colour | Tanks |
|---|---|---|
| Rare | `#3D8BFF` blue, 1 pip | Strongarm, Wasp |
| Epic | `#B13DFF` violet, 2 pips | HAMR-9, Commander, Pulse, Ghost, Mirage |
| Legendary | `#FF9F1C` orange-gold, 3 pips + wings | Ripoff, Duo, Vehement, Enforcer, Relentless |
| Mythic | `#FF3B4E` crimson, 4 pips + wings + crown | none yet |

Epic leans magenta so it doesn't read as Ghost's lavender cloak UI; Legendary leans orange so it stays apart from the GSL Credit coin's yellow gold. Badges are `textures/ui/tier_<tier>.png` (128 px, a shield with a cut gem, drawn by `tools/make_tier_badges.py`; keep its colours in step with `Tiers.COLOR`). Where tiers show: the garage tank list (badge and a tier-coloured left bar and border on each card, class label kept), the info panel (a slanted ribbon with the badge and the tier name under the tank name, then class and armour), the thin inner ring on the turntable, the team intro name banners (tank name, then badge + tier name in tier colour) and the loading screen (badge + tier name before tank / class). A new tank just sets `tier`.

## Camera dynamics (2026-12-07)
The third-person camera reacts to what the tank does (`scripts/camera/camera_fx.gd`, all values at the top of the file; `TankCamera.FX_SCALE` scales everything, 0 turns it off, `CAM_FX=<n>` env overrides). Nothing rolls, and the aim ray always uses the steady camera, so none of it moves where your shot goes.
- **Recoil kick** on every shot: the view tips up and shoves back, then springs home (~0.15 s to the peak, settled by ~0.5 s), plus a little shake. Strength comes from the shell's damage: Vehement 1.0 (2.4 degrees, 0.5 m), Strongarm 0.55, Duo 0.52, Wasp 0.49, Pulse 0.44, Commander 0.38, HAMR-9 0.32, Ripoff 0.07 a round (its held burst buzzes but its shake never builds past a cap).
- **Speed FOV**: up to +6 degrees at top speed, starting at 30% speed.
- **Lag**: the view trails the hull a little when it accelerates, drifts forward when it brakes and swings out on turns (0.15 m per m/s of velocity change, max 0.6 m).
- **Landing**: a hard landing off a ramp or ledge dips the camera (up to 0.32 m and a 1.1 degree nod).
- **Shake** when you're hit (scaled by damage; a bounce is a small one) and from explosions within 55 m (missiles, Power Play missiles, sticky mines, a Skyguard crashing, tanks blowing up), fading with distance.
- **Gunner sight** stays steady: kick, shake and dip are cut to 15%, no lag, no FOV change.
Test: `tests/camera_fx_test.tscn` (headless, `--fixed-fps 60`, `TANK=<id>`; `MOVIE=1` with `--write-movie` records the player firing).

## Controls
| Input | Action |
|---|---|
| W / S | Forward / reverse |
| A / D | Turn hull |
| Mouse | Aim. The turret turns toward your aim at its own traverse speed, so it lags a moment |
| LMB | Fire |
| RMB or Left Shift (hold) | First-person gunner sight with sci-fi reticle. Mouse wheel changes zoom |
| Mouse wheel | Camera distance (third person) |
| F | Ability (when the charge ring is full) |
| Esc | Release mouse |
| Q | Back to the main menu (while the mouse is released) |

The **gun marker** circle shows where the barrel really points. Its size is your current accuracy
(it closes while you hold still) and its color is your penetration chance on the armor under it:
green = penetrates, yellow = maybe, red = won't, cyan = ricochet angle.

## Armor model
- Every plate has a thickness in mm (see `data/tanks/*.tres`).
- Effective armor = thickness / cos(impact angle), so angling your tank matters.
- Shell penetration rolls +-5% against effective armor; damage rolls +-25%.
- Impacts over 70 degrees ricochet, unless the shell overmatches (caliber more than 3x the plate).
- Armor plates are separate from the visual model, so better models can be dropped in later.

## Project layout
```
scenes/main.tscn            entry scene (practice range for now)
scripts/main.gd             spawns arena, player, targets, HUD
scripts/tank/               Tank, TankData, TankIntent, ArmorZone, ArmorMath
scripts/controllers/        PlayerController (bots will plug in the same way)
scripts/camera/             third-person + gunner sight camera
scripts/weapons/shell.gd    ray-cast shells with armor rules
scripts/ui/hud.gd           reticles, gun marker, HP, reload, callouts
scripts/controllers/bot_controller.gd  bot AI (fills the same TankIntent as the player)
scripts/game/match_state.gd zone control, score, timer, kill feed, restart
scripts/world/arena.gd      daylight stadium: concrete field, cover, grandstands, partial roof
textures/                   baked ground, concrete, container and crowd textures (no custom shaders)
tools/gen_textures.py       regenerates textures/ (pip install numpy pillow)
data/tanks/                 one .tres per tank: every stat lives here
tests/                      headless smoke test and a screenshot tool
audio/SOURCES.md            every sound's source and license
```

## Running locally
Open the folder in Godot 4.7 and press Play. Headless armor test:
`godot --headless --path . res://tests/smoke_test.tscn`
Headless bot match: `godot --headless --path . res://tests/bot_sim.tscn` (prints states as `FIGHT/<tactic>` and how many tanks sat still 4+ s as `parked`, plus Pulse heals, Vehement mine hits, overcharged pens and burn damage, Enforcer clamps fired/latched, charged pens and shocks, how Ghost cloaks ended, and Relentless EMPs (fired, enemies caught, Power Plays stopped) and chain-gun hits; a tank held still by a clamp or a shock isn't counted as parked). `BOT_TANKS=id,id,...` (9 ids, the 4 blue bots first) picks the bots' tanks. In a normal match the red team takes five tanks in list order from a random start, so every tank shows up on both sides.

**Bot fighting (2026-12-05).** Once engaged, a bot remembers its enemy for 6 s after losing sight and picks a tactic every think tick: PEEK (roll out to the last spot it had a shot from, settle, fire), HIDE (reloading or outnumbered: drive to a nearby spot the enemy can't see, found by sampling 30 points and raycasting), STRAFE (clip guns like Ripoff and HAMR-9 keep sliding sideways at fighting range), PUSH (finish a weak enemy, or drive into a zone its team doesn't own while shooting). Low HP retreats into cover instead of running home. In the zone they keep moving between spots instead of parking. In cover (HIDE, RETREAT) they shuffle a few metres forward and back while they wait, and a PEEK that stalls against something slides off sideways (2026-12-07, for Vehement's 8 s reload). Each bot rolls its own aggression.

**Power Play effects.** `scripts/fx/power_play_fx.gd`: every Power Play fires a ground shockwave ring and a light pillar in the tank's colour plus sparks (Pulse saves its ring for the heal, when the canisters slam down). The Duo also launches 8 signal flares that climb and arc over trailing smoke (one CPUParticles3D per flare). Render with `tests/powerplay_shot.tscn` (`TANK=<id>` for the ring close-up).

## Milestones
1. ~~Setup: project, repo, web build~~
2. ~~Prototype: driving, third-person camera, turret lag, firing, gunner sight~~ (plus first cut of 3)
3. ~~Armor and damage: zones, angles, pen, ricochet, overmatch, death, respawn~~
4. ~~Bots: full 5v5 (Capture, Roam, Support, Fight, Retreat states; grid pathfinding around cover)~~ plus a first cut of zone control from 6
5. ~~Abilities: one Power Play (F) + one Perk per tank~~ (Strongarm done; more tanks to come)
6. Match mode, HUD, garage / tank select, end screen
7. Art and audio pass
8. Polish and publish

## Crew chief voice
A crew chief calls out over the radio when you take a hit, knock out an enemy, capture or lose the zone, use your Power Play, or your Perk kicks in. Code: `scripts/fx/callouts.gd` (one line at a time, cooldowns per line). Clips: `audio/voice/<event>_<n>.ogg`; drop in more files with these names to add lines (hit, kill, zone_ours, zone_lost, power, perk, plus start, bounce_in, bounce_out, double, low_hp, dead, respawn, ally_down, ready, lock, one_more, thirty, win, lose, draw). Test: `tests/callout_test.tscn` (needs a display).
Win and lose lines (2026-12-07): when the match ends the crew chief waits 0.35 s for the final kill to land, then plays `win_1` or `win_2` at random (or `lose_1`); the outro music, which starts 1.2 s after the end, is ducked 11 dB under the line (`Music.duck`, on its own Music bus) and comes back up over 0.9 s. `respawn_1` plays every time you respawn, at most once every 20 s. `tests/outro_shot.tscn` prints `VOICE ...` and the music bus level.

## Android / touch controls
Every push to main also builds an APK (`.github/workflows/android.yml`) and puts it on the
[android-latest release](https://github.com/GreyWolf1244/Tank-arena-Play/releases/tag/android-latest).
Touch controls (`scripts/ui/touch_controls.gd`) turn on for Android and for the web build on a phone:
left thumb = floating drive stick, drag the right side to aim, FIRE (hold, drag to aim while firing),
SIGHT (toggle), POWER (Power Play), ZOOM (cycle), II = pause. `TOUCH_TEST=1` forces them on desktop;
`tests/touch_test.tscn` checks them. The APK is signed with the committed debug key (`android/debug.keystore`),
so new builds install over old ones.

## Performance
- Static arena meshes are merged per material, after identical materials are de-duplicated; plain-colour parts (arena and tanks) fold into one vertex-coloured mesh (`MeshUtil.merge_meshes`). A match went from about 540 to about 285 draw calls.
- `scripts/game/quality.gd` turns quality down automatically when a device can't hold 50 fps: MSAA goes off first, then the 3D resolution drops to 85%, 72% and 60%. Phones start at 85%. The level carries over between matches. Set `QUALITY=n` to force a level.
- HiDPI rendering is off in the browser, and physics runs at most 3 steps per frame. Each kind of effect is drawn once when a match starts, so shaders compile then instead of during the first fight.
- `tests/perf_probe.tscn` plays a real match and prints fps, script time and draw calls every second (`HIDE=hud|tanks|arena` shows what each part costs).
- The Android APK is a release build.

## Main menu (garage)
The menu is a 3D garage (`scripts/ui/garage.gd`). Your tank sits on a turntable pad while the camera slowly circles it. The tank list is on the left, stats and abilities are top right, and the mode selector and PLAY are bottom right (`scripts/ui/main_menu.gd`). To render it: `tests/menu_shot.tscn`, with `TANK=<id>` and `GARAGE_ANGLE=<rad>` to choose the tank and camera angle.
Idle quote bubble (`scripts/ui/quote_bubble.gd`): after 12-18 s with no click, key or tap, a holo speech bubble (`textures/ui/quote_bubble.png`, Daniel's art) flickers in over the tank, types the tank's `TankData.quote` (from Daniel's units doc) letter by letter with a quiet tick (`audio/ui_type_tick.ogg`), holds 3.2 s and flickers out. Any press or a tank change hides it. It is a SubViewport (NinePatchRect + Label; fixed width, only the plain middle band stretches in height so the quote marks and tail never stretch) shown on a world-fixed Sprite3D, aimed at where the camera will be halfway through its life, so it turns in perspective with the tank as the camera circles (about ±20 degrees). Test hooks: `QUOTE_T=<s>` freezes it that far in, `QUOTE_IDLE=<s>` sets the wait, `QUOTE_YAW=<deg>` turns it further.

## Loading screen
PLAY sets `GameConfig.show_loading`, and `main.gd` then builds the match one step per frame (the arena's `build_steps()`, the player, 9 bots, the HUD, then shader warm-up) behind `LoadingScreen` (`scripts/ui/loading_screen.gd`, bar in `loading_bar.gd`), with the tree paused until it's ready. Tests leave the flag off and build in one go. The art is the selected tank jumping a ramp while firing: re-render with `tests/loading_art.tscn` (needs a display), then run `tools/make_loading_art.sh` to write `textures/loading/<id>.jpg`. Add a render for every new tank. `tests/loading_shot.tscn` runs the whole flow.

## Match intro
Every bot match opens with a broadcast-style intro (`scripts/intro/`): a dark garage pan past
five tanks (yours last), the door light, a hard cut on the music's first big hit to three jets
trailing gold, white and black smoke, then the GSL News helicopter dropping through the open
roof for a lap of the arena before the camera turns to the battle already under way (tanks are
invulnerable until the reset). From the heli's entrance on, the camera flies its own spline
(`_cam_keys()`, a time-keyed Hermite path) instead of riding the heli: it only turns to keep
the heli framed, banks into its own turns and widens its lens in the dive. Timeline constants sit at the top of `intro_cinematic.gd`; the
clock follows the music. It can't be skipped the first time; after that Space, Enter, Esc, a
click or a tap skips (count kept in `user://progress.cfg`). `INTRO=0` turns it off;
`tests/intro_shot.tscn` (SHOTS, INTRO_START, INTRO_FIXED_DT) grabs frames.

## Team introduction (2026-12-07)
- `scripts/intro/team_intro.gd` plays every match right after the broadcast intro (also when that one is skipped, and straight after loading with `INTRO=0`). It can't be skipped. Your team is introduced: the GSL News heli runs in low toward a tunnel under the blue end stand and peels away; blue smoke blows out of the tunnel and strobes flash through it on the beat, faster and faster, while the crowd chants HEY and the narrator says "Let's meet the contestants!"; on the drop (9.0 s) the five tanks burst out. Then one intro each, every one with a near-freeze (the action slows almost to a stop for 1.5 s while the music, camera and banner keep going) and a name banner that glitch-builds and slams in behind the tank: tank 1 at ground level with a tilted camera, tank 2 in mid-air off the plaza ramp, tanks 3 and 4 drifting either side of a red dummy, shooting it to pieces and crossing, and you last, spinning on the centre star with three red tanks circling while the camera drops from straight overhead; your Power Play effect fires and hangs in the freeze, then all three blow up.
- Everything in it is a stand-in: clones of your team (same tanks, numbers and gamer tags), red dummies, and the tunnel itself are cinematic props (the map has no tunnel there), removed afterwards. Nothing in it shoots real shells or sends game events.
- Banner: Daniel's gold HUD banner in `textures/banners/team/` (cut into strips by `python3 tools/split_hud_banner.py <image>`), drawn by `scripts/intro/team_banner.gd` with the gamer tag and tank name. It's placed in the world behind its tank, a little turned for depth, and raised or slid aside until the tank covers little of the text.
- Audio: `audio/music/team_intro.ogg` ("Trap Beat" cut so its drop is at 9.0 s), `audio/crowd_hey.ogg`, `audio/crowd_cheer.ogg`, `audio/voice/narrator_team.ogg` (sources in `audio/SOURCES.md`). Timeline constants are at the top of `team_intro.gd`; the clock follows the music but never runs ahead of real time.
- Hand-over reset (`scripts/game/match_reset.gd`, also used by the broadcast intro): every tank back at its spawn with full HP, no Burn, marks, Overcharge, Power Play charge or hit counts, no mines, drones, Skyguards, missiles or shells left, scores, kills, MVP stats and kill feed cleared, the crew chief quiet during cinematics with its cooldowns reset.
- `TEAMINTRO=0` turns it off (tests only). Checks: `tests/team_intro_test.tscn` (headless, asserts the reset), `tests/team_intro_shot.tscn` (frames under a display; SHOTS, TEAMINTRO_START, TEAMINTRO_FIXED_DT, OUT_DIR).

## End of match (2026-12-05)
- `scripts/intro/end_cinematic.gd`: your team jumps a ramp at the blue end and the frame freezes mid-air; the VICTORY or DEFEAT banner builds behind them piece by piece (band, stripes, then letters). The MVP carries on, lands, skids sideways, the camera swings to a front three-quarter view and the MVP banner slams in with their stat (KILLS in deathmatch; SCORE in zone control = 3 per kill + 1 per second in the zone). Then the camera whips away and the loading screen slides in. Any key or click after the first second skips. OUTRO=0 keeps the old results screen.
- Banner pieces: `python3 tools/split_banner.py <image> <name>` writes `textures/banners/<name>/` (parts.json + one PNG per piece).
- Going back to the garage (after a match, or Q) shows the loading screen ("RETURNING TO THE GARAGE") until the garage has drawn (`LoadingScreen.back_to_garage`).
- Check: `tests/outro_shot.tscn` (run with `--fixed-fps 15`; LOSE=1, MODE=tdm).
- Bots carry random gamer tags (`scripts/game/usernames.gd`, unique per match); the kill feed and name tags use `Tank.tag()`, the player shows as YOU. When the match ends the HUD hides at once, so neither the results overlay nor the click-to-deploy screen shows before the cinematic.
- First launch asks for the player's tag (garage popup, saved in `user://progress.cfg` under `[player] tag`, 3 to 16 letters, numbers, `_ - .`). Click the PLAYER line under the title to change it. `NO_TAG_PROMPT=1` skips the popup in tests. Health plates over tanks are slanted sports-style bars with a team tab, 250 HP segment ticks and a white chunk that drains after a hit (`tests/plate_shot.tscn`, INTRO=0).
- Boot trailer (`scenes/boot.tscn`, now the main scene; `scripts/intro/boot_trailer.gd`): the GSL logo heats red hot on the hull and cools, the camera pulls back to the tank behind a garage door, the door rolls up, the tank rolls out, and on the music's drop (12.02 s) one ramp jump with black blinks and punch-ins on the beats, a drifting stop with a shot, and a fade into the garage (short version since 2026-12-06; the longer cut list is still in the file, unused). In a browser it waits behind a start card (Daniel's headphones icon `textures/ui/headphones.png`, HEADPHONES RECOMMENDED | DIRECTIONAL AUDIO, CLICK / TAP TO CONTINUE; browsers block sound until a click; `BOOT_GATE=1` shows it off-web, `tests/gate_shot.tscn` renders it). Skippable after the first watch, but never by the start click itself: a skip needs everything released since the start plus a fresh press at least 0.4 s later. Its clock follows the music but can never run ahead of real time since the start (web audio reports a huge time-since-last-mix right after the click, which made the trailer jump to its end). The console prints `BOOT: trailer begin / skipped / finished`. `BOOT=0` goes straight to the menu; `tests/boot_shot.tscn` (SHOTS=...) renders frames; `tests/boot_flow.tscn` checks it hands over to the menu.
