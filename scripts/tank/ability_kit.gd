class_name AbilityKit
extends Node
## Each tank's two abilities (Daniel's design doc, Dec 3 2026):
##   Power Play  charges up and fires with F.
##   Perk        passive, triggers by itself when its condition is met.
##
##   Strongarm  Relentless: every penetrating hit on an enemy tank earns a Relentless Mark.
##              At 4 marks, F spends them: reload time -50% and armor -10% for 5 s.
##              (Marks don't build while Relentless is running, and reset on death.)
##              Veteran at this: when HP drops to 30%, +15% armor and speed for 8 s,
##              once per life.
##
##   Wasp       Swarm of Angry Bees: charges over time (20 s). F launches an autonomous drone
##              that hunts the enemy you're engaged with (last one you hit, else the one
##              nearest your aim) and shoots down at it, then dives and self-destructs at 10 s.
##              Speed Demon: each penetrating hit with your gun gives a Speed Mark for 5 s:
##              +10% top speed and -10% reload time each, up to 3 (a 4th refreshes the oldest).
##
##   HAMR-9     Lost you... Psych!: charges from 6 penetrating hits. F shows lock markers on
##              every enemy (through walls) for up to 8 s; aim near one and fire to launch three
##              missiles (300 each) that climb toward it, turn over it and dive straight down.
##              Bots pick their target and launch at once. Not fired in time = marks kept.
##              Strike Master: a missile kill instantly refills the clip.
##
##   Ripoff     Controlled Destruction: charges from penetrating chain-gun hits (24 fill it,
##              Hark's pick). F calls in a GuidedMissile from high above that the driver steers
##              (the tank sits still meanwhile); 1000 damage. While it flies, every enemy shows a
##              lock icon to the whole team, until 3 s after it explodes (reveal_until).
##              Fast as what?: below 80% HP, three penetrating gun hits give +30% top speed
##              for 5 s. Hits only count while below 80% and while the boost is off.
##
##   Duo        Death from the sky: enabled at 10 penetrating gun hits (Daniel's doc,
##              2026-12-05; hits while the Skyguard is up don't count; they carry over death). F calls in the Skyguard (scripts/weapons/skyguard.gd): a flyby
##              scattering cannon rounds, a 4 s machine-gun run on one enemy, then it leaves.
##              You can't hide: any gun hit (bounces too) marks that enemy for 1 s on every ally's
##              screen (through walls); marked enemies take 1.5x from the Skyguard.
##
##   Commander  Eat This: charges over time (25 s) and faster with hits (damage dealt). F loads
##              a volley: the next shot fires three shells in quick succession (0.12 s apart).
##              Loaded volleys wait until you fire (no time limit) and survive nothing: death clears them.
##              Who needs a bullseye?: three penetrating gun hits within 7 s launch six HE rockets
##              (90 each, small splash) from the roof pods at the tank you just hit. Hits from the
##              rockets don't count toward the next volley of rockets. The pods then reload for
##              12 s (Hark's balance call).
##
##   Pulse      And the backup has arrived: charges over time (22 s) and faster with hits (damage
##              dealt, like Commander). F raises the two canisters (PulseModel.pose): they climb out
##              spinning, hover, then slam down at PulseModel.PULSE_AT and a healing pulse gives
##              every ally within HEAL_RADIUS up to HEAL_AMOUNT HP (never past max HP). Allies
##              only: Pulse itself is covered by the perk (Hark's call).
##              The backup has backup: below 50% HP a RepairDrone flies out and heals Pulse
##              DRONE_HEAL_RATE HP/s for REPAIR_TIME s; the 10 s cooldown starts when it leaves.
##
##   Vehement   Go boom: charges from 2 penetrating gun hits (Daniel's doc: "two successful
##              hits"; Hark reads a successful hit as a penetrating one). F lobs a StickyMine out
##              of the gun at the aim point: it sticks to whatever it hits (wall, floor, enemy tank,
##              riding along on a tank) and blows 1 s later: 400 within 2 m of a hull, down to
##              30% at 8 m, full 400 on the tank it's stuck to; enemies only.
##              Overcharge: any penetrating gun hit charges the next round (barrel glows orange):
##              guaranteed penetration (ricochets still ricochet) and Burn I on a pen: 5% of the
##              target's max HP per second for 5 s (Burn, doesn't stack, a new burn restarts it).
##              Mine hits don't count toward either.
##
##   Enforcer   Going somewhere?: charges over time (20 s) and faster with hits (damage dealt, like
##              Commander and Pulse; Hark's pick). F shoots a TreadClamp out of the gun (150 m/s,
##              110 m): on an enemy tank it latches on and locks its tracks for 5 s (no driving or
##              hull turning; turret, gun, Power Play and perk still work). A miss gives 30% of
##              the charge back (Hark's pick).
##              Oh. You thought.: every time Enforcer is hit (any hit that lands on it from an
##              enemy, bounces and non-pens too; Hark's pick), its shots for the next 4 s are
##              charged rounds (the timer goes back to 4 s on every hit). A charged round that
##              deals damage adds 40 Electric Charge (Tank.add_shock); at 100 the target is
##              shocked for 3 s: no driving, turret or firing, and it loses 30% of its Power
##              Play charge. Buildup decays 5/s after 3 s without new charge.
##
##   Ghost      The Unseen: charges over time (24 s) and faster with hits (damage dealt, like
##              Commander/Pulse/Enforcer; Hark's pick). F flickers the Ghost out of sight for 8 s
##              (Tank.set_cloaked): enemies see nothing but a faint shimmer while it moves, no
##              health plate or name tag, and bots and auto-targeting weapons lose it (bots get
##              1.2 s of blind fire at the last place they saw it, Hark's pick). Allies and the
##              Ghost's own driver see it see-through and purple. Firing breaks it; so does any
##              enemy hit that lands on it (shells incl. bounces and non-pens, missiles, rockets,
##              drone, mine, Skyguard, a tread clamp latching on); Burn ticks don't (Hark's pick).
##              The charge doesn't build while cloaked (Hark's pick).
##              Cloak Aid Kit: while cloaked, +15% speed (top speed too) and 5% of max HP back
##              per second (65 HP/s on 1300).
##
##   Relentless EMP Heaven: charges over time (30 s) and with every penetrating main-gun hit
##   (the tank)  (+10% each; Hark's picks). F sets off an EMP centred on the tank: every enemy tank
##              within EMP_RADIUS (30 m; enemies only, cloaked Ghosts too) has whatever Power
##              Play it's running stopped on the spot (stop_power_play: Strongarm's Relentless
##              buff, Wasp's drone, HAMR-9's lock-on, Commander's loaded volley, Ripoff's guided
##              missile, Duo's Skyguard, Pulse's rising canisters, Vehement's mine and Overcharge,
##              Enforcer's clamp and charged rounds, Ghost's cloak, another Relentless's chain
##              gun), loses 15% of its MAXIMUM Power Play charge (hit-count kits lose that share
##              of their goal in hits, at least one), and is EMP'D for 2 s: no Power Play and no
##              charge gained (Hark's pick). The internal id is "relentless_tank" because
##              Strongarm's Power Play above already owns the name Relentless (RELENTLESS_*).
##              Armor-piercing solutions: three penetrating main-gun hits within 6 s and the
##              turret-top remote weapon station joins in: 6 chain-gun rounds (100 damage, 250 mm
##              pen) 0.14 s apart at the tank just hit (else the enemy nearest the gun's aim in
##              front, else the aim point); it then rearms for 8 s (hits don't count meanwhile).
##              Chain-gun hits never count toward the perk or the EMP.
##
##   Mirage     Holographic Copies: charges over time (26 s) and with damage dealt (1/3000 per point,
##   (APC light) a full mag of hits is about 45%; Hark's picks); it doesn't build while holograms
##              are out. F deploys two MirageHolograms, one each side of the Mirage (it flickers
##              with them, so for that moment all three look the same). They are bot-driven copies:
##              same model, tag, plate, flashes, tracers and sounds, 500 HP each, up to 10 s; their
##              shells are fake (the target sees hit marker / damage number / shake / HP-bar
##              flicker, nothing real happens). Shot down they shatter in a holographic glitch: no
##              wreck, no kill, no score. Hits on holograms don't charge anyone's Power Play or perk.
##              The real me: once both holograms are gone (timed out or destroyed), +40% damage and
##              +40% speed for 8 s. The Mirage dying clears them and there's no perk; an EMP on the
##              Mirage itself dispels them with no perk, an EMP that only catches holograms counts
##              as destroying them (Hark's picks).
##
##   Lockdown   Locked and loaded: charges from 4 penetrating main-gun hits (Hark's pick; hits while
##   (support/  stabilized and the pierce round's own hit don't count). F folds out the four
##   sniper)    stabilizer legs (0.7 s, gun blocked), then the tank is LOCKED in place for up to
##              10 s (no driving or hull turning; the turret still turns): aim time drops a lot
##              (aim_mult 6.5, 2.6 s -> ~0.4 s) and the next shot is the pierce round (Shell.pierce:
##              x2.5 flat damage, always penetrates, 1.6x faster, through walls / cover / shield
##              walls / aircraft until the first enemy tank, shatters a Mirage hologram on its line
##              and flies on). Firing, the 10 s running out, or a fresh F press retracts the legs
##              (0.5 s, gun blocked). Tank.is_immobilized() is true from deploy to retract.
##              Shoot and move: when the legs finish retracting (after firing, timeout or cancel),
##              +30% driving speed for 5 s. An EMP (Relentless) retracts the legs with no perk;
##              a shock stun doesn't cancel but its time counts toward the 10 s; death and
##              MatchReset fold the legs at once (Hark's picks, 2026-12-08).
##
##   Scatter    Hit the nail on the head: charges over time (30 s) and with damage dealt by
##   (suppressor) penetrating gun pellets (1/2500 per point, a full 5-pellet hit is about 30%;
##              Hark's picks); nothing builds while it runs. F opens the door in the right of the
##              turret bustle (ScatterModel: the door swings up, the rocket pod slides out) and
##              four rockets leave the pod one by one (0.45 s apart) straight up, climb and dive
##              onto their targets: 500 on the tank they strike (or within 2.5 m of a centre),
##              splash out to 6.5 m (Missile; Hark's picks). Each rocket picks its own target as it leaves (Hark's pick): the enemy
##              nearest the driver's aim line (within 25 deg, 180 m), else the one this tank is
##              fighting, else the nearest within 180 m, else it dives on the aim point. Cloaked
##              Ghosts are never picked. The gun keeps working meanwhile. EMP Heaven stops the
##              rest of the salvo (rockets in the air fly on) and shuts the door.
##              Explosive ammo: a pellet that would ricochet off armour explodes instead (Shell.
##              explosive): 60 within 1 m of a hull, down to 30% at 4 m, every enemy nearby
##              (Hark's picks). Blast hits charge nothing.
##              The gun (Tank._launch_pellets): five pellets of 150 per shot, one down the aim line
##              and four on a ring 1.4 deg round it, damage full to 35 m, down to 50% at 110 m
##              (pen to 70%), pen 185 mm, 40 mm calibre so it never overmatches (Hark's picks).
##
##   Paradox    Rewind (Daniel's doc): charges over time (28 s) and with damage dealt by penetrating
##   (temporal) gun hits (1/3000 per point, a 180 hit is 6%; Hark's picks); nothing builds while a
##              timestamp is set. F places a timestamp: the whole charge is spent there and then
##              (the Power Play never comes back from a rewind: "does not reset Power Play"). F again
##              within REWIND_WINDOW (10 s) rewinds Paradox to its state at the timestamp: position,
##              hull heading, turret and gun, HP (Hark's pick: never lower than now, so a rewind
##              only ever heals), reload, ammo and clip state; speed comes back as 0 (Hark's pick).
##              Not within REWIND_MIN (0.3 s) of the stamp, not while shocked. If F doesn't come in
##              10 s the timestamp runs out and the charge is gone (Hark's pick). Only the driver sees
##              the timestamp (PowerPlayFx.TimestampMarker: a faint cyan ghost, a clock ring, a
##              beam); everyone sees the rewind (a purple-cyan ghost trail back to the stamp,
##              flashes, the rewind sound; PowerPlayFx.paradox_rewind). An enemy Relentless's EMP
##              cancels a set timestamp (Hark's pick; the charge stays spent).
##              Temporal residue: every rewind leaves a ParadoxAfterimage on the spot it jumped
##              from that soaks every hit for 3 s, then explodes for 500 (enemies only, full within
##              3 m of a hull, down to 35% at 7 m; see ParadoxAfterimage).
##
##   Demolisher Missile rain (Daniel's doc, 2026-12-17): charges over time (28 s) and with damage
##   (assault)  dealt (1/1000 per point; Hark's picks). F calls in a bomber: the driver watches from
##              its dark bomb bay as the doors crack open, the swarm drops out, then drops ahead of
##              them as the point missile and steers it for at most 3 s; after that it flies on
##              its course. The swarm (8 x 180) follows and dives onto where it hit (MissileRain).
##              The Demolisher is invulnerable until it's all over.
##              Burning sensation: every main-gun hit builds Fire Charge on the target (35 a pen,
##              15 a bounce or non-pen; Hark's picks); at 100 it clears and Burn II starts: 7% of
##              max HP per second for 3 s (Tank.add_fire_charge).
##
##   Titan      Hold the Line (Daniel's doc, 2026-12-18): charges over time (30 s) and with damage
##   (super-    dealt by penetrating gun hits (1/1000 per point; Hark's picks); nothing builds while
##   heavy)     it runs. F folds the two huge side walls out (TitanModel.pose_walls: they swing out
##              round their front hinges and their upper slabs slide up, ~0.9 s) and holds them for
##              HOLD_TIME (8 s, Hark's pick). The walls are real armour on the flanks and front
##              quarters: shells and missiles that land on them are absorbed (ArmorZone.absorbs,
##              no hull damage), and physical blockers on the tank's body. Meanwhile the Titan
##              drives at HOLD_SPEED (40%), and every ally within HOLD_ALLY_RADIUS (14 m) takes 35%
##              less damage (Tank.scaled_damage; a faint shield ring shows under them). Then the
##              walls fold back in (0.7 s). An enemy EMP folds them at once (Return Fire kept).
##              Daniel, 2026-12-19: while Hold the Line runs the Titan's whole front and both sides
##              are invincible (titan_blocks): a hit on any front / side / lower hull or turret
##              zone deals nothing (reported as blocked, info.shielded), and so does splash or a
##              ram arriving from outside the rear arc (REAR_ARC, 45 deg either side of dead
##              astern; AbilityKit.titan_splash_block). Only the rear zones and the rear arc hurt.
##              Return Fire (Daniel, 2026-12-19): every enemy hit that lands on the Titan while
##              Hold the Line runs (walls, hull or turret; blocked, absorbed and non-penetrating
##              hits included) adds RF_PER_HIT, except ricochets, which give nothing. Before: only
##              hits the walls absorbed. It adds RF_PER_HIT
##              (12%) of Return Fire charge, scaled by the hit's damage against a 200 shell
##              (x0.25..x2.5); the charge cuts the Titan's reload by up to RF_MAX_CUT (60%) at full
##              charge. It holds for RF_HOLD (8 s) after Hold the Line ends, then drains (RF_DECAY
##              a second). Death clears it. (Hark's picks.)
##
##   Mimic      Adaptability (Daniel's doc, 2026-12-18): charges over time only (25 s, Hark's pick;
##   (assault/  the doc says over time). F adapts to the class of the last enemy tank that hit it
##   adaptive)  (mm_next: TankData.role_class of the shooter; a Mirage hologram or Paradox
##              afterimage counts as its owner's class, missiles / mines / burn / drones as the
##              firing tank's; medium when nothing has hit it yet, Hark's pick) for mm_dur:
##                Light   +50% speed
##                Medium  +25% speed, +25% armour
##                Heavy   +75% max HP (the same HP added now, taken back in proportion at the end,
##                        never below 1) and a slow heal (1.5% of base max HP a second, Hark's pick)
##                Assault 20% faster reload (reload time / 1.2)
##                Support heals 7% of max HP a second (never past max HP)
##              The armour panels flip into a class shape and the hex panels / strips take the
##              class colour (MimicModel), and flip back when it ends. An enemy EMP ends it.
##              Evolution: every activation makes the next one MIMIC_STEP (1.5 s) longer, from 6 s
##              to at most 15 s; it carries through deaths and resets each match (Hark's picks).
##
##   Ram        Coming through (Daniel's doc, 2026-12-19): charges over time (22 s, Hark's pick) and
##   (heavy/    with penetrating gun hits. F fires the rear thrusters for RAM_TIME (5 s): top speed
##   ramming)   x RAM_SPEED (1.8, ~90 km/h), acceleration x RAM_ACCEL (2.2 in all), grip x
##              RAM_TRACTION (keeps its turn rate at speed). It takes no ram damage meanwhile.
##              Explosive contact: a ram on an enemy during Coming through (Tank._ram_hit, the usual
##              ram damage first) sets off a small ENERGY blast at the contact point: RAM_BONUS
##              (250) extra damage and a knockback away and a little up, scaled down for heavier
##              hulls; each such ram adds RAM_EXTEND (2 s), at most RAM_MAX_EXT (2) per activation
##              (one per enemy per ram cooldown). An enemy EMP ends it. (Hark's picks.)
##
## Power Plays that charge over time use charge_time; mark-based ones fill `charge` from marks.
## Drone rounds (info.source == "drone") don't earn marks.

const INFO := {
	"strongarm": ["Relentless", "Veteran at this", 0.0],
	"wasp": ["Swarm of Angry Bees", "Speed Demon", 20.0],
	"hamr-9": ["Lost you... Psych!", "Strike Master", 0.0],
	"commander": ["Eat This", "Who needs a bullseye?", 25.0],
	"ripoff": ["Controlled Destruction", "Fast as what?", 0.0],
	"duo": ["Death from the sky", "You can't hide", 0.0],
	"pulse": ["And the backup has arrived", "The backup has backup", 22.0],
	"vehement": ["Go boom", "Overcharge", 0.0],
	"enforcer": ["Going somewhere?", "Oh. You thought.", 20.0],
	"ghost": ["The Unseen", "Cloak Aid Kit", 24.0],
	"relentless_tank": ["EMP Heaven", "Armor-piercing solutions", 30.0],
	"mirage": ["Holographic Copies", "The real me", 26.0],
	"lockdown": ["Locked and loaded", "Shoot and move", 0.0],
	"scatter": ["Hit the nail on the head", "Explosive ammo", 30.0],
	"paradox": ["Rewind", "Temporal residue", 28.0],
	"demolisher": ["Missile rain", "Burning sensation", 28.0],
	"titan": ["Hold the Line", "Return Fire", 30.0],
	"mimic": ["Adaptability", "Evolution", 25.0],
	"ram": ["Coming through", "Explosive contact", 22.0],
}
## Short Power Play / Perk lines for the Collection page cards (Hark's wording, 2026-12-09,
## condensed from the garage blurbs, which follow Daniel's units doc): [power play, perk].
const SHORT := {
	"strongarm": ["Every hit earns a mark. At 4 marks, halve your reload for 5 s (armour -10% while it runs).", "At 30% HP: +15% armour and speed for 8 s."],
	"wasp": ["Launch a drone that hunts your target from above for 10 s, then dives in and blows up.", "Every hit adds a Speed Mark: +10% speed, -10% reload for 5 s (up to 3)."],
	"hamr-9": ["After 6 hits, lock onto every enemy, even behind walls, and fire 3 diving missiles (300 each).", "A missile kill refills your clip instantly."],
	"commander": ["Load a volley: your next shot fires three shells.", "Land 3 hits within 7 s and six HE rockets (90 each) launch from the roof pods."],
	"ripoff": ["Hits charge it. Steer a 1000-damage missile yourself; your team sees every enemy until it blows.", "Below 80% HP, 3 hits give +30% top speed for 5 s."],
	"duo": ["After 10 hits, call in the Skyguard attack helicopter to strafe the enemy team.", "Every hit marks that enemy for your team for 1 s. Marked enemies take 1.5x from the Skyguard."],
	"pulse": ["Slam down a healing pulse: every ally within 28 m gets up to 500 HP back.", "Below 50% HP a repair drone heals you 45 HP a second for 6 s."],
	"vehement": ["After 2 hits, lob a sticky mine. It clamps on and blows 1 s later: 400 damage around it.", "Every hit overcharges your next round: armour can't stop it and it sets the target on fire."],
	"enforcer": ["Fire a tread clamp that locks an enemy's tracks for 5 s. Miss and you keep 30% of the charge.", "Get hit and your shots carry Electric Charge for 4 s. At 100 the target is shocked for 3 s."],
	"ghost": ["Vanish for 8 s: enemies can't see or target you. Firing or getting hit brings you back.", "While invisible: +15% speed and heal 5% of your max HP every second."],
	"relentless_tank": ["EMP around you (30 m): enemy Power Plays shut down and lose 15% of their max charge.", "Land 3 hits within 6 s and the roof chain gun adds 6 armour-piercing rounds (100 each)."],
	"mirage": ["Deploy two holograms that drive and fire like you for 10 s. Their hits look real but do nothing.", "Once both holograms are gone: +40% damage and +40% speed for 8 s."],
	"lockdown": ["After 4 hits, lock the stabilizer legs: your next shot deals 2.5x, always pens and goes through walls.", "When the legs fold back in: +30% driving speed for 5 s."],
	"scatter": ["A turret door opens and 4 rockets launch skyward, then dive onto your targets: 500 damage each.", "Pellets that would ricochet explode instead, hurting every enemy close by."],
	"titan": ["Fold out two huge side walls for 8 s: your front and sides can't be hurt, only your rear. You slow down; allies within 14 m take 35% less damage.", "Every hit that lands during Hold the Line (blocked too, not ricochets) builds charge that cuts your reload by up to 60%."],
	"ram": ["Fire up the thrusters for 5 s: much faster acceleration and top speed. Drive into enemies to ram them.", "Boosted rams blow up between you: +250 damage and a knockback, and +2 s of boost (twice at most)."],
	"mimic": ["Copy the class of the last tank that hit you for 6 s: speed, armour, max HP, reload or healing.", "Every Adaptability lasts 1.5 s longer than the last, up to 15 s."],
	"paradox": ["Place a timestamp, then press again within 10 s to snap back to it: position, HP and reload.", "Rewinding leaves an afterimage that soaks enemy fire for 3 s, then explodes for 500."],
	"demolisher": ["Drop from a bomber's bay and steer the lead of a missile swarm for 3 s. You can't be hurt until it lands.", "Hits build Fire Charge. At 100 the target takes Burn II: 7% of its max HP a second for 3 s."],
}
const RAM_TIME := 5.0 ## Ram: Coming through (Daniel's doc)
const RAM_SPEED := 1.8 ## Ram: top speed while boosting (Hark's pick: 50 -> ~90 km/h)
const RAM_ACCEL := 2.2 ## Ram: acceleration while boosting, all in (Hark's pick)
const RAM_TRACTION := 1.8 ## Ram: grip while boosting (turn rate kept at the higher speed)
const RAM_BONUS := 250 ## Ram: Explosive contact extra damage (Hark's pick)
const RAM_EXTEND := 2.0 ## Ram: s added per boosted ram (Daniel's doc)
const RAM_MAX_EXT := 2 ## Ram: extensions per activation (Daniel's doc)
const RAM_KNOCK := 11.0 ## Ram: knockback m/s on an equal hull (Hark's pick)
const RAM_KNOCK_UP := 3.0 ## Ram: lift m/s on an equal hull
const RAM_BLAST_SIZE := 0.6 ## Ram: ExplosionFx size (small)
const RAM_FLARE_UP := 0.25 ## Ram: s for the thrusters to flare up
const RAM_FLARE_DOWN := 0.6 ## Ram: s for them to die down
const MIMIC_BASE_TIME := 6.0 ## Mimic: first Adaptability (Daniel's doc)
const MIMIC_STEP := 1.5 ## Mimic: Evolution, +s per activation (Hark's pick)
const MIMIC_MAX_TIME := 15.0 ## Mimic: Evolution cap (Daniel's doc)
const MIMIC_FLIP := 0.6 ## Mimic: s for the panels to flip (either way)
const ADAPT_LIGHT_SPEED := 1.5
const ADAPT_MED_SPEED := 1.25
const ADAPT_MED_ARMOR := 1.25
const ADAPT_HEAVY_HP := 1.75
const ADAPT_HEAVY_HEAL := 0.015 ## of base max HP a second (Hark's pick: "heals slowly")
const ADAPT_ASSAULT_RELOAD := 1.0 / 1.2 ## 20% faster reload
const ADAPT_SUPPORT_HEAL := 0.07 ## of max HP a second
const ADAPT_CLASSES := ["light", "medium", "heavy", "assault", "support"]
const HOLD_TIME := 8.0 ## Titan: s of Hold the Line (Hark's pick)
const HOLD_SPEED := 0.4 ## Titan: speed while the walls are out (Hark's pick)
const HOLD_DEPLOY := 0.9 ## s for the walls to fold out
const HOLD_RETRACT := 0.7 ## s for the walls to fold back in
const HOLD_ALLY_RADIUS := 14.0 ## m (Hark's pick)
const HOLD_ALLY_MULT := 0.65 ## allies near the Titan take 35% less damage (Hark's pick)
const REAR_ARC := 45.0 ## Titan: deg either side of dead astern that can still hurt it in Hold the Line
const RF_PER_HIT := 0.12 ## Return Fire charge per absorbed 200-damage hit (Hark's pick)
const RF_REF_DAMAGE := 200.0
const RF_MAX_CUT := 0.6 ## Daniel's doc: reload cut by up to 60%
const RF_HOLD := 8.0 ## s the charge holds after Hold the Line ends (Hark's pick)
const RF_DECAY := 0.25 ## charge lost per second after that (Hark's pick)
const FIRE_PEN := 35.0 ## Demolisher: Fire Charge per penetrating main-gun hit (Hark's pick)
const FIRE_GLANCE := 15.0 ## per bounce or non-pen (Hark's pick)
# Lockdown (Hark's picks 2026-12-08 unless marked).
const REWIND_WINDOW := 10.0 ## Daniel's doc: s to rewind after the timestamp
const REWIND_MIN := 0.3 ## Hark's pick: s after the stamp before F can rewind (no double-tap accidents)
const PARADOX_DAMAGE_CHARGE := 1.0 / 3000.0 ## Hark's pick
const NAIL_ROCKETS := 4 ## Daniel's doc: 500 x 4
const NAIL_DAMAGE := 500 ## Daniel's doc
const NAIL_DIRECT := 2.5 ## Hark's pick: full damage within this of the target's centre
const NAIL_SPLASH := 6.5 ## Hark's pick
const NAIL_FIRST := 0.65 ## s after F: the door is open and the pod out
const NAIL_EVERY := 0.45 ## s between rockets (Hark's pick)
const NAIL_CLOSE := 2.25 ## s: the pod starts back in
const NAIL_END := 2.75 ## s: door shut
const NAIL_RANGE := 180.0 ## Hark's pick
const NAIL_CONE := deg_to_rad(25.0) ## Hark's pick: aim-line target pick
const SCATTER_DAMAGE_CHARGE := 1.0 / 2500.0 ## Hark's pick
const LOCK_HITS := 4 ## penetrating main-gun hits to fill Locked and loaded
const LOCK_DEPLOY := 0.7 ## s, legs folding out (gun blocked)
const LOCK_RETRACT := 0.5 ## s, legs folding back (gun blocked)
const LOCK_MAX := 10.0 ## s locked before the legs retract by themselves
const LOCK_AIM := 6.5 ## aim_mult while locked: 2.6 s aim time -> ~0.4 s
const PIERCE_DAMAGE := 2.5 ## "greatly increased damage", flat (no damage roll)
const PIERCE_SPEED := 1.6 ## the pierce round flies 1.6x the normal shell speed
const SHOOT_MOVE_TIME := 5.0 ## Daniel's doc
const SHOOT_MOVE_BONUS := 1.3 ## Daniel's doc: +30% driving speed
enum { LD_IDLE, LD_DEPLOY, LD_LOCKED, LD_RETRACT }
# Relentless the tank (id "relentless_tank"; RELENTLESS_* below are Strongarm's Power Play).
const EMP_RADIUS := 30.0 ## Hark's pick (m, centre to centre)
const EMP_DRAIN := 0.15 ## Daniel's card: 15% of the MAX Power Play charge
const EMP_LOCKOUT := 2.0 ## Hark's pick: EMP'D, no Power Play and no charge gained
const EMP_HIT_CHARGE := 0.1 ## Hark's pick: per penetrating main-gun hit
const APS_HITS := 3 ## Daniel's card
const APS_WINDOW := 6.0 ## Daniel's card
const APS_ROUNDS := 6 ## Daniel's card
const APS_DAMAGE := 100 ## Daniel's card
const APS_PEN := 250.0 ## Hark's pick
const APS_CALIBER := 30.0
const APS_SPEED := 450.0
const APS_EVERY := 0.14 ## Hark's pick: ~7 rounds/s, the burst lasts under a second
const APS_SPREAD := 0.35 ## deg
const APS_COOLDOWN := 8.0 ## Hark's pick: rearm time after a burst
const APS_SLEW := deg_to_rad(260.0) ## RWS turn rate while firing
const APS_CONE := deg_to_rad(50.0) ## fallback target: enemy within this of the gun's aim line
const APS_RANGE := 160.0
const CLOAK_TIME := 8.0 ## Daniel's card
const CLOAK_SPEED := 1.15 ## Daniel's card: +15% while invisible
const CLOAK_HEAL := 0.05 ## Daniel's card: 5% of max HP per second while invisible
const CHARGED_TIME := 4.0 ## Enforcer: Daniel's card
const VEHEMENT_HITS := 2 ## Daniel's doc
const HEAL_AMOUNT := 500 ## Daniel's doc
const HEAL_RADIUS := 28.0 ## Hark's pick
const REPAIR_HP := 0.5 ## Daniel's doc: the drone comes out below 50% HP
const REPAIR_TIME := 6.0 ## Hark's pick
const REPAIR_RATE := 45.0 ## Hark's pick: HP per second while the drone works (270 a sortie)
const REPAIR_COOLDOWN := 10.0 ## Daniel's doc; counts from when the drone leaves
const DUO_HITS := 10
const MIRAGE_DAMAGE_CHARGE := 1.0 / 3000.0 ## Hark's pick: per point of real damage dealt
const REAL_ME_TIME := 8.0 ## Daniel's doc
const REAL_ME_BONUS := 1.4 ## Daniel's doc: +40% damage and +40% speed
const MARK_TIME := 1.0
const MARK_BONUS := 1.5

## "You can't hide" marks: tank instance id -> engine-clock second the mark ends.
static var marked_until := {}
## Titan kits with Hold the Line running (host), or shown running (online clients): untyped,
## kits get freed with their tanks.
static var titans: Array = []


static func is_marked(t: Node) -> bool:
	return marked_until.get(t.get_instance_id(), 0.0) > Time.get_ticks_msec() / 1000.0

const RIPOFF_HITS := 40 ## Hark's pick: most of one 50-round belt landing fills Controlled Destruction
const FAST_HP := 0.8
const FAST_HITS := 3
const FAST_TIME := 5.0
const FAST_BONUS := 1.3
const REVEAL_AFTER := 3.0

## Controlled Destruction's lock icons, per team: seconds (engine clock) until they go away.
static var reveal_until: Array[float] = [0.0, 0.0]


static func revealed_for(team: int) -> bool:
	return Time.get_ticks_msec() / 1000.0 < reveal_until[team]


const DAMAGE_CHARGE := 1.0 / 1000.0 ## time-charged Power Plays: charge per point of damage dealt

const RELENTLESS_MARKS := 4
const RELENTLESS_TIME := 5.0
const RELENTLESS_RELOAD := 0.5
const RELENTLESS_ARMOR := 0.9
const VETERAN_HP := 0.3
const VETERAN_TIME := 8.0
const VETERAN_BONUS := 1.15
const DRONE_TIME := 10.0
const SPEED_MARKS := 3
const SPEED_MARK_TIME := 5.0
const ENGAGED_MEMORY := 8.0
const STRIKE_MARKS := 6
const LOCK_TIME := 8.0
const LOCK_CONE := deg_to_rad(14.0) ## how close to an enemy you must aim to select it
const MISSILES := 3
const VOLLEY_SHOTS := 3
const BULLSEYE_HITS := 3
const BULLSEYE_WINDOW := 7.0
const ROCKETS := 6
const ROCKET_DAMAGE := 90
const BULLSEYE_COOLDOWN := 12.0 ## Hark's balance call: without it a steady 2 s gun re-triggers every 6 s

var tank: Tank
var id := ""
var active_name := ""
var passive_name := ""
var charge_time := 10.0 ## seconds to fill from empty (0 = not time-charged)
var charge := 0.0 ## 0..1
var marks := 0

## Seconds left on each running effect (for the HUD).
var active_left := 0.0
var passive_left := 0.0
var passive_cooldown := 0.0
var passive_used := false
var speed_marks: Array[float] = [] ## seconds left on each Speed Mark

var _engaged: Tank
var _engaged_t := 99.0
var _drone: Node3D
var targeting := false ## HAMR-9 lock-on mode: the fire button launches missiles
var locked: Tank ## enemy currently selected in lock-on mode
var _fire_was_down := false
var _hold_fire := false ## swallow the rest of the click that launched the missiles
var volley_loaded := false ## Commander: the next shot is a three-shell volley
var _hit_times: Array[float] = [] ## Commander: times of recent penetrating gun hits
var _clock := 0.0
var guiding: GuidedMissile ## Ripoff / Demolisher: the missile this tank is flying
var rain: MissileRain ## Demolisher: Missile rain while it runs
var _fast_hits := 0
var skyguard: Skyguard ## Duo: the helicopter while it's up
var pulse_t := -1.0 ## Pulse: seconds into the canister animation (-1 = idle)
var _pulse_fired := false
var repair_drone: RepairDrone ## Pulse: the perk's drone while it's out
var overcharged := false ## Vehement: the next round is charged (Overcharge)
var mine: StickyMine ## Vehement: the last mine fired
var clamp_shot: TreadClamp ## Enforcer: the clamp while it flies
var _barrel_arcs: ElectricArcs ## Enforcer: arcs along the barrel while rounds are charged
var cloak_left := 0.0 ## Ghost: seconds of The Unseen left (0 = visible)
var _heal_acc := 0.0 ## Ghost: Cloak Aid Kit HP not yet handed out (whole points only)
var cloak_breaks := {} ## Ghost: how each cloak ended ("time", "fired", "hit") -> count (tests)
var emp_left := 0.0 ## any kit: seconds of EMP'D left (Relentless's EMP Heaven hit this tank)
var _emp_hold_charge := 0.0 ## charge / marks frozen while EMP'D
var _emp_hold_marks := 0
var emp_t := -99.0 ## engine-clock second this tank was last EMP'D (HUD screen flicker)
var emp_fired_t := -99.0 ## Relentless: engine-clock second its last EMP went off (HUD text)
var emp_caught := 0 ## Relentless: enemies the last EMP caught
var emp_stopped: Array = [] ## Relentless: "<kit id>:<what>" for each Power Play the last EMP stopped
var aps_left := 0 ## Relentless: chain-gun rounds still to fire in this burst
var aps_target: Tank ## Relentless: who the chain gun is shooting at
var aps_fired := 0 ## Relentless: chain-gun rounds fired in total (tests)
var aps_bursts := 0 ## Relentless: bursts fired (tests)
var _aps_t := 0.0
var _aps_round: TankData
var holos: Array = [] ## Mirage: its holograms from the last deploy (untyped: they get freed)
var holo_live := false ## Mirage: a deployment is out; The real me fires when it empties
var holo_deploys := 0 ## Mirage: deploys (tests)
var real_me_fires := 0 ## Mirage: perk triggers (tests)
var net_holos := 0 ## online client: live holograms, from the host
var _rm_fx: CPUParticles3D ## Mirage: The real me afterimage pixels
var ld_state := LD_IDLE ## Lockdown: stabilizer state
var ld_t := 0.0 ## Lockdown: seconds in the current state
var ld_leg := 0.0 ## Lockdown: leg pose, 0 folded .. 1 deployed
var _ld_perk_ok := false ## Lockdown: Shoot and move follows when the legs are in
var ld_ends := {} ## Lockdown: how each lock ended ("fired", "time", "cancel", "emp") -> count (tests)
var ld_pierce_shots := 0 ## Lockdown: pierce rounds fired (tests)
var shoot_move_fires := 0 ## Lockdown: perk triggers (tests)
var sc_t := -1.0 ## Scatter: seconds into Hit the nail on the head (-1 = idle)
var sc_fired := 0 ## Scatter: rockets launched in this salvo
var sc_salvos := 0 ## Scatter: salvos started (tests)
var sc_rockets_total := 0 ## Scatter: rockets launched in total (tests)
var sc_rockets: Array = [] ## Scatter: this salvo's rockets (untyped: they get freed)
var _sc_net_on := false ## online client: the host says the door is open
var rw_stamp := {} ## Paradox: the timestamp (empty = none set)
var rw_left := 0.0 ## Paradox: seconds left to rewind (0 = no timestamp)
var rw_stamps := 0 ## Paradox: timestamps placed (tests)
var rw_rewinds := 0 ## Paradox: rewinds (tests)
var rw_ends := {} ## Paradox: how each timestamp ended ("rewind", "expired", "emp", "death") -> count (tests)
var afterimage: Node ## Paradox: the last afterimage (untyped use: it gets freed)
var _rw_marker: Node ## Paradox: the driver's timestamp marker (untyped use: it gets freed)
var _rw_net_on := false ## online client: the host says a timestamp is set
var rm_left := 0.0 ## Ram: seconds of Coming through left (0 = not boosting)
var rm_total := 0.0 ## Ram: length of the running boost incl. extensions (HUD bar)
var rm_ext := 0 ## Ram: extensions used this activation (0..RAM_MAX_EXT)
var rm_flare := 0.0 ## Ram: thruster flare 0 idle .. 1 full boost
var rm_uses := 0 ## Ram: boosts started (tests / bot_sim)
var rm_blasts := 0 ## Ram: Explosive contacts set off (tests / bot_sim)
var rm_bonus_dmg := 0 ## Ram: extra damage the blasts dealt (tests / bot_sim)
var rm_ends := {} ## Ram: how each boost ended ("time", "emp", "death") -> count (tests)
var _rm_net_on := false ## online client: the host says it is boosting
var mm_left := 0.0 ## Mimic: seconds of Adaptability left (0 = not adapted)
var mm_total := 0.0 ## Mimic: length of the running Adaptability (HUD bar)
var mm_class := "" ## Mimic: the class it adapted to ("" = none running)
var mm_next := "medium" ## Mimic: class of the last enemy that hit it (what F adapts to)
var mm_dur := MIMIC_BASE_TIME ## Mimic: Evolution, how long the next Adaptability lasts
var mm_flip := 0.0 ## Mimic: panel flip 0 stowed .. 1 flipped
var mm_shape := "medium" ## Mimic: class pose the panels flip into (kept while flipping back)
var mm_uses := 0 ## Mimic: Adaptabilities started (tests)
var mm_ends := {} ## Mimic: how each ended ("time", "emp", "death") -> count (tests)
var mm_healed := 0 ## Mimic: HP its Heavy/Support heals gave back (tests)
var _mm_heal_acc := 0.0
var _mm_base_hp := 0 ## Mimic: max HP before a Heavy boost (0 = none applied)
var _mm_net_on := false ## online client: the host says it is adapted
var tt_left := 0.0 ## Titan: seconds of Hold the Line left (0 = walls not held out)
var tt_wall := 0.0 ## Titan: wall pose, 0 stowed .. 1 out
var tt_holds := 0 ## Titan: Hold the Lines started (tests)
var tt_absorbed := 0 ## Titan: hits the walls absorbed (tests)
var tt_absorbed_dmg := 0 ## Titan: damage the walls absorbed (tests)
var tt_ends := {} ## Titan: how each Hold the Line ended ("time", "emp", "death") -> count (tests)
var rf_charge := 0.0 ## Titan: Return Fire charge 0..1 (reload cut = RF_MAX_CUT x this)
var rf_hold := 0.0 ## Titan: seconds before the Return Fire charge starts draining
var _tt_net_on := false ## online client: the host says the walls are out
var hit_taken_t := -99.0 ## any kit: _clock of the last enemy hit that landed on this tank (bots)
var _shield_ring: MeshInstance3D ## any tank: the faint ring while a Titan's Hold the Line covers it
var _ab_prev := false ## Lockdown: the ability button last frame (a fresh press cancels)
var _sm_fx: CPUParticles3D ## Lockdown: Shoot and move exhaust streaks
## A Mirage hologram's own kit: nothing runs (no Power Play, no perk, no charge).
var dummy := false
## Online client: the host runs every Power Play and Perk; this copy only shows the state the
## host sends (Net applies it) and keeps the speed/reload modifiers in step for driving.
var net_passive := false


## A person drives this tank: the player here, or another player over the network.
func _human() -> bool:
	return tank.is_player or tank.net_human


func _ready() -> void:
	id = tank.data.key()
	var info: Array = INFO.get(id, ["Power Play", "Perk", 10.0])
	active_name = info[0]
	passive_name = info[1]
	charge_time = info[2]
	Events.shell_hit.connect(_on_shell_hit)
	Events.tank_destroyed.connect(_on_kill)
	Events.tank_clamped.connect(func(t: Node, _by: Node) -> void:
		if t == tank and cloak_left > 0.0:
			break_cloak("hit"))
	tank.destroyed.connect(_on_destroyed)
	tank.respawned.connect(_on_respawned)
	if id == "mimic":
		Events.tank_damaged.connect(_mm_on_damaged)


func is_ready() -> bool:
	if dummy or holo_live or ld_state != LD_IDLE or sc_t >= 0.0 or rw_left > 0.0 or _rw_net_on:
		return false
	if tt_left > 0.0 or tt_wall > 0.0 or _tt_net_on:
		return false
	if mm_left > 0.0 or _mm_net_on:
		return false
	if rm_left > 0.0 or _rm_net_on:
		return false
	return charge >= 1.0 and active_left <= 0.0 and not volley_loaded and not is_guiding() and not rain_live() and not skyguard_up() \
		and not clamp_flying() and cloak_left <= 0.0 and emp_left <= 0.0 and aps_left <= 0


## Ghost: The Unseen is running.
func is_cloaked() -> bool:
	return cloak_left > 0.0


## Tank calls this when its gun fires (Ghost: firing breaks the cloak).
func notify_fired() -> void:
	if cloak_left > 0.0:
		break_cloak("fired")


## The Unseen ends: time ran out, the Ghost fired, or something hit it. Flicker back in.
func break_cloak(why: String) -> void:
	if cloak_left <= 0.0:
		return
	cloak_left = 0.0
	passive_left = 0.0
	_heal_acc = 0.0
	cloak_breaks[why] = int(cloak_breaks.get(why, 0)) + 1
	tank.set_cloaked(false, true)
	if tank.is_inside_tree():
		Effects.flash(tank.get_parent(), tank.get_center() + Vector3(0, 0.5, 0), Color(0.6, 0.35, 1.0, 0.8), 5.5, 0.35)
		Sfx.play_at(tank.get_parent(), Sfx.GHOST_DECLOAK, tank.get_center(), 2.0 if tank.is_player else 0.0, 1.0, 16.0, 160.0)
	_apply_modifiers()


func clamp_flying() -> bool:
	return clamp_shot != null and is_instance_valid(clamp_shot) and not clamp_shot.is_queued_for_deletion() and clamp_shot.target == null


## Enforcer's perk is running: the shots it fires now carry Electric Charge.
func charged_rounds() -> bool:
	return id == "enforcer" and passive_left > 0.0 and tank.alive


## Electric Charge's shock: lose `frac` of the Power Play charge (marks for mark-based tanks).
func drain_charge(frac: float) -> void:
	if uses_marks():
		marks = maxi(marks - roundi(marks * frac), 0)
		charge = float(marks) / mark_goal()
	else:
		charge = maxf(charge * (1.0 - frac), 0.0)


func is_guiding() -> bool:
	return guiding != null and is_instance_valid(guiding) and not guiding.is_queued_for_deletion() and not guiding.held


## Demolisher: Missile rain is running (bay, flight or the swarm still coming down).
func rain_live() -> bool:
	return rain != null and is_instance_valid(rain) and not rain.is_queued_for_deletion()


## Demolisher: the bomb-bay cinematic is on screen.
func rain_intro() -> bool:
	return rain_live() and rain.intro_running()


## The driver's view is a missile's (or the bay's): the tank sits still, input steers the missile.
func in_missile_view() -> bool:
	return is_guiding() or rain_intro()


## Tank calls this when it fires: returns how many extra shells to follow (Eat This).
func take_volley() -> int:
	if not volley_loaded:
		return 0
	volley_loaded = false
	return VOLLEY_SHOTS - 1


func uses_marks() -> bool:
	return id == "strongarm" or id == "hamr-9" or id == "duo" or id == "vehement" or id == "lockdown"


func mark_goal() -> int:
	if id == "duo":
		return DUO_HITS
	if id == "vehement":
		return VEHEMENT_HITS
	if id == "lockdown":
		return LOCK_HITS
	return STRIKE_MARKS if id == "hamr-9" else RELENTLESS_MARKS


func skyguard_up() -> bool:
	return skyguard != null and is_instance_valid(skyguard) and not skyguard.is_queued_for_deletion()


## True while the fire button belongs to the Power Play (HAMR-9 lock-on, Ripoff missile).
func blocks_gun() -> bool:
	if ld_state == LD_DEPLOY or ld_state == LD_RETRACT:
		return true # Lockdown: legs moving
	if rain_intro():
		_hold_fire = _human()
		return true
	if is_guiding():
		_hold_fire = _human()
		return true
	if _hold_fire and not tank.intent.fire:
		_hold_fire = false # the launch click was released
	return targeting or _hold_fire


func _physics_process(delta: float) -> void:
	if dummy:
		return
	_tick_shield_ring()
	if net_passive:
		_apply_modifiers()
		if id == "titan":
			_tt_net_tick(delta)
		if id == "mimic":
			_mm_net_tick(delta)
		if id == "ram":
			_rm_net_tick(delta)
		if id == "mirage":
			_clock += delta
			_real_me_fx(passive_left > 0.0 and tank.alive)
		if id == "lockdown":
			_clock += delta
			_ld_net_tick(delta)
		if id == "scatter":
			_sc_net_tick(delta)
		if id == "paradox":
			_rw_net_tick(delta)
		return
	if not tank.alive:
		return
	if charge_time > 0.0 and cloak_left <= 0.0 and not holo_live and sc_t < 0.0 and rw_left <= 0.0 and not rain_live() and tt_left <= 0.0 \
			and mm_left <= 0.0 and rm_left <= 0.0:
		charge = minf(charge + delta / charge_time, 1.0)
	elif uses_marks():
		charge = float(marks) / mark_goal()
	if emp_left > 0.0:
		# EMP'D: nothing builds (time, hits or marks) until it wears off.
		emp_left = maxf(emp_left - delta, 0.0)
		marks = mini(marks, _emp_hold_marks)
		charge = minf(charge, _emp_hold_charge)
	_engaged_t += delta
	_clock += delta
	if tank.intent.ability and is_ready() and not tank.is_stunned():
		_activate()
	elif id == "lockdown" and ld_state == LD_LOCKED and tank.intent.ability and not _ab_prev:
		_ld_retract(true, "cancel") # a fresh F press while locked (not the press that deployed)
	elif id == "paradox" and rw_left > 0.0 and tank.intent.ability and not _ab_prev and not tank.is_stunned() \
			and REWIND_WINDOW - rw_left >= REWIND_MIN:
		rewind() # a fresh F press while a timestamp is set (not the press that placed it)
	_ab_prev = tank.intent.ability
	if rw_left > 0.0:
		rw_left = maxf(rw_left - delta, 0.0)
		if rw_left <= 0.0:
			_rw_end("expired")
	if pulse_t >= 0.0:
		_tick_pulse(delta)
	if sc_t >= 0.0:
		_tick_nail(delta)
	active_left = maxf(active_left - delta, 0.0)
	if targeting:
		_tick_targeting()
	_tick_passive(delta)
	_apply_modifiers()


# ---------------------------------------------------------------- Power Play

func _activate() -> void:
	if id == "hamr-9":
		_start_targeting()
		return
	charge = 0.0
	match id:
		"strongarm":
			marks = 0
			active_left = RELENTLESS_TIME
			tank.reload_left *= RELENTLESS_RELOAD
			Effects.flash(tank.get_parent(), tank.get_center(), Color(1.0, 0.55, 0.15), 6.0, 0.35)
			Effects.flash(tank.get_parent(), tank.get_muzzle_position(), Color(1.0, 0.8, 0.4), 2.5, 0.3)
		"commander":
			volley_loaded = true
			Effects.flash(tank.get_parent(), tank.get_muzzle_position(), Color(1.0, 0.6, 0.15), 2.8, 0.35)
		"wasp":
			active_left = DRONE_TIME
			var d := Drone.new()
			d.owner_tank = tank
			d.target = engaged_target()
			tank.get_parent().add_child(d)
			d.global_position = tank.get_center() + Vector3(0, 2.5, 0) + tank.global_basis.z * 1.5
			_drone = d
			Effects.flash(tank.get_parent(), d.global_position, Color(1.0, 0.8, 0.2), 2.5, 0.3)
		"ripoff":
			_call_missile()
		"duo":
			marks = 0
			_call_skyguard()
		"pulse":
			pulse_t = 0.0
			_pulse_fired = false
			active_left = PulseModel.ANIM_END
		"vehement":
			marks = 0
			_fire_mine()
		"enforcer":
			_fire_clamp()
		"ghost":
			_cloak()
		"relentless_tank":
			_emp_blast()
		"mirage":
			_deploy_holos()
		"lockdown":
			marks = 0
			_ld_deploy()
		"scatter":
			_nail_start()
		"paradox":
			_rw_place()
		"demolisher":
			_call_rain()
		"titan":
			_tt_start()
		"mimic":
			_mm_start()
		"ram":
			_rm_start()
	PowerPlayFx.activate(tank, id)
	Events.ability_used.emit(tank, active_name)


func _start_targeting() -> void:
	if not _human():
		# Bots skip the lock-on screen: hit whoever they're fighting, else the nearest enemy.
		var t := engaged_target()
		if t == null:
			t = nearest_enemy(250.0)
		if t != null:
			_launch(t)
		return
	targeting = true
	active_left = LOCK_TIME
	_fire_was_down = true # the click must start after F
	locked = null
	Events.ability_used.emit(tank, active_name)


func _tick_targeting() -> void:
	if active_left <= 0.0:
		targeting = false # timed out: marks are kept, try again
		locked = null
		return
	locked = _aim_pick()
	var down := tank.intent.fire
	if down and not _fire_was_down and locked != null:
		_launch(locked)
	_fire_was_down = down


## Enemy nearest the aim line (any range, walls ignored).
func _aim_pick() -> Tank:
	if not tank.intent.has_aim:
		return null
	var eye := tank.get_center() + Vector3(0, 1.5, 0)
	var aim_dir := (tank.intent.aim_point - eye).normalized()
	var best: Tank = null
	var best_a := LOCK_CONE
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or t.team == tank.team or t.is_hidden_from(tank.team):
			continue
		var a := aim_dir.angle_to((t.get_center() - eye).normalized())
		if a < best_a:
			best_a = a
			best = t
	return best


func enemies() -> Array[Tank]:
	var out: Array[Tank] = []
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t.alive and t.team != tank.team and not t.is_hidden_from(tank.team):
			out.append(t)
	return out


func nearest_enemy(max_d: float) -> Tank:
	var best: Tank = null
	for t in enemies():
		var d := t.global_position.distance_to(tank.global_position)
		if d < max_d:
			max_d = d
			best = t
	return best


func _launch(t: Tank) -> void:
	_hold_fire = _human()
	targeting = false
	locked = null
	marks = 0
	charge = 0.0
	active_left = 0.0
	PowerPlayFx.activate(tank, id)
	for i in MISSILES:
		var m := Missile.new()
		m.owner_tank = tank
		m.target = t
		m.side = -1.0 if i % 2 == 0 else 1.0
		m.delay = i * 0.18
		m.spread = Vector3((i - 1) * 1.4, 0, (i % 2) * 1.2 - 0.6)
		m.killed.connect(_on_missile_kill)
		tank.get_parent().add_child(m)
		var pod := tank.turret.global_transform * Vector3(m.side * 0.62, 1.3, 0.3 + HamrModel.TURRET_SHIFT)
		m.global_position = pod
	if not _human():
		Events.ability_used.emit(tank, active_name)


## Go boom: lob the sticky mine out of the gun. The player's lands where they aim; bots lead
## the tank they're fighting.
func _fire_mine() -> void:
	var aim := tank.get_muzzle_position() + tank.get_gun_direction() * 60.0
	if tank.intent.has_aim:
		aim = tank.intent.aim_point
	if not tank.is_player:
		var t := engaged_target()
		if t == null:
			t = nearest_enemy(StickyMine.SPEED * 1.6)
		if t != null:
			var flight := tank.get_muzzle_position().distance_to(t.get_center()) / StickyMine.SPEED
			aim = t.get_center() + t.velocity * flight
	var mn := StickyMine.new()
	tank.get_parent().add_child(mn)
	mn.launch(tank, aim)
	mine = mn
	Effects.flash(tank.get_parent(), tank.get_muzzle_position(), Color(1.0, 0.55, 0.15), 3.0, 0.25)
	Sfx.play_at(tank.get_parent(), Sfx.CANNON, tank.get_muzzle_position(), 0.0 if tank.is_player else -3.0, 1.35, 20.0, 260.0)
	Sfx.play_at(tank.get_parent(), Sfx.MISSILE_LAUNCH, tank.get_muzzle_position(), -2.0, 0.75, 16.0, 200.0)


## Going somewhere?: the tread clamp leaves the gun. The player's flies down the barrel line;
## bots lead the tank they're fighting.
func _fire_clamp() -> void:
	var dir := tank.get_gun_direction()
	if not tank.is_player:
		var t := engaged_target()
		if t == null:
			t = nearest_enemy(TreadClamp.RANGE)
		if t != null:
			var from := tank.get_muzzle_position()
			var flight := from.distance_to(t.get_center()) / TreadClamp.SPEED
			dir = (t.get_center() + t.velocity * flight - from).normalized()
	var c := TreadClamp.new()
	tank.get_parent().add_child(c)
	c.launch(tank, dir)
	clamp_shot = c
	c.finished.connect(func(hit: bool) -> void:
		if not hit and is_instance_valid(tank) and tank.alive:
			charge = maxf(charge, TreadClamp.MISS_REFUND))
	Effects.flash(tank.get_parent(), tank.get_muzzle_position(), Color(0.45, 0.75, 1.0), 2.6, 0.22)


## The Unseen: flicker out of sight for CLOAK_TIME.
func _cloak() -> void:
	cloak_left = CLOAK_TIME
	passive_left = CLOAK_TIME
	_heal_acc = 0.0
	tank.set_cloaked(true, true)
	Effects.flash(tank.get_parent(), tank.get_center() + Vector3(0, 0.5, 0), Color(0.6, 0.35, 1.0, 0.8), 6.0, 0.4)
	Sfx.play_at(tank.get_parent(), Sfx.GHOST_CLOAK, tank.get_center(), 2.0 if tank.is_player else 0.0, 1.0, 16.0, 160.0)


## Holographic Copies: two holograms, flanking the Mirage left and right.
func _deploy_holos() -> void:
	holos.clear()
	holo_live = true
	holo_deploys += 1
	for side: float in [-1.0, 1.0]:
		var h := MirageHologram.make(tank, side, MirageHologram.spawn_transform(tank, side))
		tank.get_parent().add_child(h)
		holos.append(h)
		if Net.is_host():
			Net.register_holo(h)
		_holo_bot(h)
	active_left = MirageHologram.HOLO_LIFE
	MirageHologram.flicker_tank(tank, MirageHologram.MATERIALIZE)
	MirageHologram.materialize_fx(tank)


## Each hologram gets its own bot driver (BotController knows a hologram and fake-pushes).
func _holo_bot(h: MirageHologram) -> void:
	var main := tank.get_tree().current_scene
	var bot := BotController.new()
	bot.name = "Bot"
	bot.tank = h
	bot.arena = MirageHologram.find_arena(tank)
	bot.game = main.get("game") as MatchState if main != null else null
	bot.personality = "holo"
	h.add_child(bot)


## Live holograms from the last deploy.
func holo_count() -> int:
	if net_passive:
		return net_holos
	var n := 0
	for h in holos: # untyped: may be freed
		if h != null and is_instance_valid(h) and not h.gone:
			n += 1
	return n


## A hologram calls this as it goes (MirageHologram.vanish). The perk check runs in _tick_passive.
func holo_gone(_h: Node) -> void:
	pass


## Clears every hologram of the last deploy. perk_ok false: The real me won't follow (the Mirage
## died, an EMP hit the Mirage, a match reset).
func dispel_holos(why: String, perk_ok := false) -> void:
	if not perk_ok:
		holo_live = false
		active_left = 0.0
	for h in holos: # untyped: may be freed
		if h != null and is_instance_valid(h) and not h.gone:
			h.vanish(why)
	if not perk_ok:
		holos.clear()


func _tick_mirage(_delta: float) -> void:
	if holo_live:
		var n := 0
		var left := 0.0
		for h in holos: # untyped: may be freed
			if h != null and is_instance_valid(h) and not h.gone:
				n += 1
				left = maxf(left, h.life_left)
		active_left = left
		if n == 0:
			holo_live = false
			holos.clear()
			active_left = 0.0
			if tank.alive:
				_real_me_start()
	_real_me_fx(passive_left > 0.0 and tank.alive)


## The real me: +40% damage and speed for 8 s.
func _real_me_start() -> void:
	passive_left = REAL_ME_TIME
	real_me_fires += 1
	if tank.is_inside_tree():
		Effects.flash(tank.get_parent(), tank.get_center() + Vector3(0, 0.4, 0), Color(0.4, 0.8, 1.0, 0.8), 6.5, 0.4)
		PowerPlayFx._ring(tank.get_parent(), tank.global_position + Vector3(0, 0.15, 0), Color(0.35, 0.8, 1.0), 9.0, 0.5)
		Sfx.play_at(tank.get_parent(), Sfx.EMP_BLAST, tank.get_center(), -4.0 if tank.is_player else -7.0, 1.7, 14.0, 160.0)
	Events.ability_used.emit(tank, passive_name)


## The real me on the tank: light strips burn bright, blue pixel afterimages stream off the hull.
func _real_me_fx(on: bool) -> void:
	if id != "mirage":
		return
	MirageModel.set_buff(tank, on, _clock)
	var have := _rm_fx != null and is_instance_valid(_rm_fx)
	if on and not have:
		var p := CPUParticles3D.new()
		p.name = "RealMeFx"
		p.amount = 56
		p.lifetime = 0.8
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		var s := tank.data.hull_size
		p.emission_box_extents = Vector3(s.x * 0.5, s.y * 0.6, s.z * 0.5)
		p.position = Vector3(0, Tank.GROUND_CLEARANCE + s.y * 0.6, 0)
		p.direction = Vector3.UP
		p.spread = 25.0
		p.initial_velocity_min = 0.5
		p.initial_velocity_max = 1.6
		p.gravity = Vector3(0, 1.2, 0)
		p.scale_amount_min = 0.12
		p.scale_amount_max = 0.28
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE
		p.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.vertex_color_use_as_albedo = true
		p.material_override = mat
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(0.55, 0.88, 1.0, 0.9), Color(0.2, 0.5, 1.0, 0.0)])
		p.color_ramp = g
		tank.add_child(p)
		p.emitting = true
		_rm_fx = p
	elif have:
		_rm_fx.emitting = on
		if not on and not _rm_fx.is_queued_for_deletion():
			_rm_fx.queue_free()
			_rm_fx = null


# ---------------------------------------------------------------- Lockdown

## Lockdown: legs are out or moving (deploying, locked or retracting): the tank can't drive.
func is_stabilized() -> bool:
	return ld_state != LD_IDLE


## Lockdown: locked with the pierce round in the gun.
func pierce_loaded() -> bool:
	return ld_state == LD_LOCKED


## Tank calls this when it fires: true = this is the pierce round (the legs start retracting).
func take_pierce() -> bool:
	if ld_state != LD_LOCKED or net_passive:
		return false
	ld_pierce_shots += 1
	_ld_retract(true, "fired")
	return true


func _ld_deploy() -> void:
	ld_state = LD_DEPLOY
	ld_t = 0.0
	_ld_perk_ok = false
	tank.current_speed = 0.0
	tank.lat_speed = 0.0
	if tank.is_inside_tree():
		Effects.flash(tank.get_parent(), tank.global_position + Vector3(0, 0.4, 0), Color(1.0, 0.35, 0.2, 0.7), 6.0, 0.4)
		Sfx.play_at(tank.get_parent(), Sfx.CLAMP_LATCH, tank.get_center(), 0.0 if tank.is_player else -3.0, 0.62, 16.0, 180.0)
		Sfx.play_at(tank.get_parent(), Sfx.CANISTER_RISE, tank.get_center(), -4.0 if tank.is_player else -7.0, 0.7, 14.0, 140.0)


## The legs fold back in. perk_ok: Shoot and move follows once they are in (not after an EMP).
func _ld_retract(perk_ok: bool, why: String) -> void:
	if ld_state == LD_IDLE:
		return
	if ld_state == LD_RETRACT:
		_ld_perk_ok = _ld_perk_ok and perk_ok
		return
	ld_state = LD_RETRACT
	ld_t = 0.0
	_ld_perk_ok = perk_ok
	ld_ends[why] = int(ld_ends.get(why, 0)) + 1
	LockdownModel.set_charged(tank, false)
	if tank.is_inside_tree():
		Sfx.play_at(tank.get_parent(), Sfx.CLAMP_LATCH, tank.get_center(), -2.0 if tank.is_player else -5.0, 0.8, 14.0, 150.0)


func _tick_lockdown(delta: float) -> void:
	ld_t += delta
	match ld_state:
		LD_DEPLOY:
			ld_leg = minf(ld_leg + delta / LOCK_DEPLOY, 1.0)
			if ld_leg >= 1.0:
				ld_state = LD_LOCKED
				ld_t = 0.0
				if tank.is_inside_tree():
					# Feet down: a dust puff at each foot and a heavy clunk.
					for l in tank.get_meta("lockdown_legs", []):
						var leg: Node3D = l[0]
						if is_instance_valid(leg):
							var foot := leg.global_transform * Vector3(0, -LockdownModel.LEG_LEN, 0)
							Effects.flash(tank.get_parent(), foot + Vector3(0, 0.2, 0), Color(0.72, 0.66, 0.56, 0.5), 2.4, 0.4)
					Sfx.play_at(tank.get_parent(), Sfx.MINE_STICK, tank.get_center(), 2.0 if tank.is_player else -1.0, 0.55, 16.0, 180.0)
		LD_LOCKED:
			if ld_t >= LOCK_MAX:
				_ld_retract(true, "time")
		LD_RETRACT:
			ld_leg = maxf(ld_leg - delta / LOCK_RETRACT, 0.0)
			if ld_leg <= 0.0:
				ld_state = LD_IDLE
				ld_t = 0.0
				if _ld_perk_ok and tank.alive:
					_shoot_move_start()
				_ld_perk_ok = false
	LockdownModel.pose_legs(tank, ld_leg)
	LockdownModel.set_charged(tank, ld_state == LD_LOCKED, _clock)
	_shoot_move_fx(passive_left > 0.0 and tank.alive)


## Online client: the host runs the states; legs follow the state Net sets from the status flags.
func _ld_net_tick(delta: float) -> void:
	var out := ld_state == LD_DEPLOY or ld_state == LD_LOCKED
	ld_leg = move_toward(ld_leg, 1.0 if out else 0.0, delta / (LOCK_DEPLOY if out else LOCK_RETRACT))
	LockdownModel.pose_legs(tank, ld_leg)
	LockdownModel.set_charged(tank, ld_state == LD_LOCKED, _clock)
	_shoot_move_fx(passive_left > 0.0 and tank.alive)


## Net: the host's view of this Lockdown (status flags 16 stabilized, 64 retracting).
func ld_net_state(stabilized: bool, retracting: bool) -> void:
	if stabilized:
		ld_state = LD_LOCKED
	elif retracting:
		ld_state = LD_RETRACT
	else:
		ld_state = LD_IDLE


## Shoot and move: +30% driving speed for 5 s.
func _shoot_move_start() -> void:
	passive_left = SHOOT_MOVE_TIME
	shoot_move_fires += 1
	if tank.is_inside_tree():
		Effects.flash(tank.get_parent(), tank.get_center(), Color(1.0, 0.35, 0.18, 0.8), 5.5, 0.35)
		PowerPlayFx._ring(tank.get_parent(), tank.global_position + Vector3(0, 0.15, 0), Color(1.0, 0.3, 0.15), 7.0, 0.45)
		Sfx.play_at(tank.get_parent(), Sfx.MISSILE_LAUNCH, tank.get_center(), -4.0 if tank.is_player else -7.0, 1.3, 14.0, 150.0)
	Events.ability_used.emit(tank, passive_name)


## Shoot and move on the tank: red streaks blowing back off the rear deck while it runs.
func _shoot_move_fx(on: bool) -> void:
	var have := _sm_fx != null and is_instance_valid(_sm_fx)
	if on and not have:
		var p := CPUParticles3D.new()
		p.name = "ShootMoveFx"
		p.amount = 40
		p.lifetime = 0.5
		p.local_coords = false
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		var s := tank.data.hull_size
		p.emission_box_extents = Vector3(s.x * 0.45, 0.2, 0.3)
		p.position = Vector3(0, Tank.GROUND_CLEARANCE + s.y * 0.8, s.z * 0.5)
		p.direction = Vector3(0, 0.3, 1)
		p.spread = 15.0
		p.initial_velocity_min = 3.0
		p.initial_velocity_max = 6.0
		p.gravity = Vector3.ZERO
		p.scale_amount_min = 0.1
		p.scale_amount_max = 0.22
		var bm := BoxMesh.new()
		bm.size = Vector3(1, 1, 2.5)
		p.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.vertex_color_use_as_albedo = true
		p.material_override = mat
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 1.0])
		g.colors = PackedColorArray([Color(1.0, 0.45, 0.25, 0.9), Color(1.0, 0.1, 0.05, 0.0)])
		p.color_ramp = g
		tank.add_child(p)
		p.emitting = true
		_sm_fx = p
	elif have and not on:
		if not _sm_fx.is_queued_for_deletion():
			_sm_fx.queue_free()
		_sm_fx = null


# ---------------------------------------------------------------- Scatter: Hit the nail on the head

func _nail_start() -> void:
	sc_t = 0.0
	sc_fired = 0
	sc_salvos += 1
	sc_rockets.clear()
	ScatterModel.pose(tank, 0.0, 0.0, NAIL_ROCKETS)
	if tank.is_inside_tree():
		Sfx.play_at(tank.get_parent(), Sfx.CANISTER_RISE, tank.turret.global_position, 0.0 if tank.is_player else -3.0, 1.15, 14.0, 160.0)


## The door/pod pose at `t` s into the salvo.
static func nail_pose(t: float) -> Vector2:
	if t < 0.0:
		return Vector2.ZERO
	if t < NAIL_CLOSE:
		return Vector2(clampf(t / 0.4, 0.0, 1.0), clampf((t - 0.15) / 0.4, 0.0, 1.0))
	return Vector2(clampf(1.0 - (t - NAIL_CLOSE - 0.18) / 0.32, 0.0, 1.0), clampf(1.0 - (t - NAIL_CLOSE) / 0.3, 0.0, 1.0))


func _tick_nail(delta: float) -> void:
	sc_t += delta
	while sc_fired < NAIL_ROCKETS and sc_t >= NAIL_FIRST + sc_fired * NAIL_EVERY:
		_nail_launch(sc_fired)
		sc_fired += 1
	var p := nail_pose(sc_t)
	ScatterModel.pose(tank, p.x, p.y, NAIL_ROCKETS - sc_fired)
	if sc_t >= NAIL_END:
		sc_t = -1.0
		ScatterModel.pose(tank, 0.0, 0.0, NAIL_ROCKETS)


func _nail_launch(i: int) -> void:
	if not tank.is_inside_tree():
		return
	var r := Missile.new()
	r.owner_tank = tank
	r.target = nail_target()
	r.damage = NAIL_DAMAGE
	r.splash = NAIL_SPLASH
	r.direct_radius = NAIL_DIRECT
	r.source = "nail"
	r.pop_up = true
	r.full_on_contact = true
	r.model_scale = 0.9
	if r.target == null:
		r.aim_fallback = tank.intent.aim_point if tank.intent.has_aim else tank.get_muzzle_position() - tank.gun.global_basis.z * 60.0
	r.spread = Vector3(randf_range(-0.5, 0.5), 0.0, randf_range(-0.5, 0.5))
	tank.get_parent().add_child(r)
	r.global_position = ScatterModel.tube_mouth(tank, i)
	sc_rockets.append(r)
	sc_rockets_total += 1
	Effects.flash(tank.get_parent(), r.global_position, Color(1.0, 0.75, 0.3), 1.8, 0.25)


## Who the next rocket goes for (see the header): aim line, then the fight, then the nearest.
func nail_target() -> Tank:
	var best: Tank = null
	if _human() and tank.intent.has_aim:
		var from := tank.get_muzzle_position()
		var aim := (tank.intent.aim_point - from).normalized()
		var best_a := NAIL_CONE
		for e in enemies():
			var to := e.get_center() - from
			if to.length() > NAIL_RANGE:
				continue
			var a := aim.angle_to(to)
			if a < best_a:
				best_a = a
				best = e
		if best != null:
			return best
	var eng := engaged_target()
	if eng != null and eng.global_position.distance_to(tank.global_position) <= NAIL_RANGE:
		return eng
	return nearest_enemy(NAIL_RANGE)


## Death / match reset: door shut, pod in, a full pod, nothing more to launch.
func _sc_clear() -> void:
	sc_t = -1.0
	sc_fired = 0
	_sc_net_on = false
	if id == "scatter":
		ScatterModel.pose(tank, 0.0, 0.0, NAIL_ROCKETS)


## Online client: the host says the salvo is running (`on`): play the door locally.
func sc_net_state(on: bool) -> void:
	if on and not _sc_net_on:
		sc_t = 0.0
		sc_fired = 0
	_sc_net_on = on


func _sc_net_tick(delta: float) -> void:
	if sc_t < 0.0:
		return
	sc_t += delta
	if _sc_net_on:
		sc_t = minf(sc_t, NAIL_CLOSE - 0.01) # hold open until the host says it's done
	while sc_fired < NAIL_ROCKETS and sc_t >= NAIL_FIRST + sc_fired * NAIL_EVERY:
		sc_fired += 1
	var p := nail_pose(sc_t)
	ScatterModel.pose(tank, p.x, p.y, NAIL_ROCKETS - sc_fired)
	if sc_t >= NAIL_END:
		sc_t = -1.0
		ScatterModel.pose(tank, 0.0, 0.0, NAIL_ROCKETS)


# ---------------------------------------------------------------- Paradox: Rewind

## The timestamp: everything a rewind puts back.
func _rw_place() -> void:
	rw_stamp = {
		"xf": tank.global_transform, "yaw": tank._yaw, "up": tank._up,
		"turret": tank.turret.rotation, "gun": tank.gun.rotation, "hp": tank.hp,
		"reload": tank.reload_left, "reload_total": tank.reload_total, "ammo": tank.ammo,
		"clip": tank.clip_reloading,
	}
	rw_left = REWIND_WINDOW
	rw_stamps += 1
	ParadoxModel.set_charge(tank, true)
	if tank.is_inside_tree():
		PowerPlayFx.paradox_stamp(tank)
		_rw_show_marker(tank.global_transform)
		if Net.is_host():
			Net.fx("paradox_stamp", tank, tank.global_position, 0.0)


## The driver's own marker at the timestamp: the player here (or your own tank online).
func _rw_show_marker(_xf: Transform3D) -> void:
	_rw_hide_marker()
	if not (tank.is_player or tank.net_mode == Tank.NetMode.LOCAL) or not tank.is_inside_tree():
		return
	_rw_marker = PowerPlayFx.TimestampMarker.make(tank, REWIND_WINDOW)


func _rw_hide_marker() -> void:
	if _rw_marker != null and is_instance_valid(_rw_marker):
		_rw_marker.queue_free()
	_rw_marker = null


## F again: back to the timestamp, leaving the afterimage where we were.
func rewind() -> void:
	if rw_stamp.is_empty() or not tank.alive:
		return
	var from := tank.global_transform
	var st := rw_stamp
	_rw_end("rewind")
	rw_rewinds += 1
	var a: ParadoxAfterimage = ParadoxAfterimage.make_from(tank, from) if tank.is_inside_tree() else null
	var to: Transform3D = st.xf
	tank.global_transform = to
	tank._yaw = float(st.yaw)
	tank._up = st.up
	tank.velocity = Vector3.ZERO
	tank.current_speed = 0.0
	tank.lat_speed = 0.0
	tank.turret.rotation = st.turret
	tank.gun.rotation = st.gun
	var hp := maxi(int(st.hp), tank.hp)
	if hp != tank.hp:
		tank.hp = hp
		tank.hp_changed.emit(hp, tank.data.max_hp)
	tank.reload_left = float(st.reload)
	tank.reload_total = maxf(float(st.reload_total), 0.01)
	tank.ammo = int(st.ammo)
	tank.clip_reloading = bool(st.clip)
	if a != null:
		# Added once Paradox has jumped, so the two bodies never overlap (an overlap pushed the
		# afterimage into the ground).
		tank.get_parent().add_child(a)
		afterimage = a
		if Net.is_host():
			Net.register_holo(a)
	if tank.net_mode == Tank.NetMode.REMOTE:
		# The driver's game owns its hull: ignore its reports until it has jumped too.
		tank.warp += 1
		tank.net_has = false
	if tank.is_inside_tree():
		PowerPlayFx.paradox_rewind(tank, from, to)
		if Net.is_host():
			Net.rewind_fx(tank, from.origin)
	Events.ability_used.emit(tank, passive_name)


## The timestamp is used up or gone (why: rewind, expired, emp, death). The charge was spent
## when it was placed, so nothing comes back.
func _rw_end(why: String) -> void:
	if rw_stamp.is_empty() and rw_left <= 0.0:
		return
	rw_ends[why] = int(rw_ends.get(why, 0)) + 1
	rw_stamp = {}
	rw_left = 0.0
	ParadoxModel.set_charge(tank, false)
	_rw_hide_marker()
	if why != "rewind" and why != "death" and tank.is_inside_tree():
		Effects.flash(tank.get_parent(), tank.get_center() + Vector3(0, 0.8, 0), Color(0.5, 0.4, 1.0, 0.5), 3.0, 0.25)


## Match reset: no timestamp, no afterimage.
func _rw_clear() -> void:
	rw_stamp = {}
	rw_left = 0.0
	_rw_net_on = false
	_rw_hide_marker()
	if id == "paradox":
		ParadoxModel.set_charge(tank, false)
	if afterimage != null and is_instance_valid(afterimage):
		afterimage.queue_free()
	afterimage = null


## Online client: the host says a timestamp is set (`on`, `left` s to go).
func rw_net_state(on: bool, left: float) -> void:
	if on != _rw_net_on:
		ParadoxModel.set_charge(tank, on)
		if not on:
			_rw_hide_marker()
	_rw_net_on = on
	rw_left = left if on else 0.0


func _rw_net_tick(delta: float) -> void:
	if _rw_net_on:
		rw_left = maxf(rw_left - delta, 0.0)


## Death / match reset: legs folded at once, nothing loaded, no perk.
func _ld_clear() -> void:
	ld_state = LD_IDLE
	ld_t = 0.0
	ld_leg = 0.0
	_ld_perk_ok = false
	_ab_prev = false
	if id == "lockdown":
		LockdownModel.pose_legs(tank, 0.0)
		LockdownModel.set_charged(tank, false)
		_shoot_move_fx(false)


## EMP Heaven: the blast itself. Every living enemy tank within EMP_RADIUS (cloaked or not).
func _emp_blast() -> void:
	PowerPlayFx.emp_blast(tank, EMP_RADIUS)
	emp_fired_t = Time.get_ticks_msec() / 1000.0
	emp_caught = 0
	emp_stopped.clear()
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == null or not t.alive or t.team == tank.team:
			continue
		if t.get_center().distance_to(tank.get_center()) > EMP_RADIUS:
			continue
		emp_caught += 1
		if t is MirageHologram:
			# Counterplay (Hark's pick): the EMP dispels a hologram on the spot.
			(t as MirageHologram).vanish("emp")
			emp_stopped.append("mirage:hologram")
			continue
		if t.kit == null:
			continue
		var what := t.kit.emp_hit(tank)
		if what != "":
			emp_stopped.append("%s:%s" % [t.kit.id, what])


## This tank was caught in an enemy Relentless's EMP: stop the Power Play, drain 15% of the max
## charge, EMP'D for EMP_LOCKOUT. Returns what was stopped ("" = nothing was running).
func emp_hit(by: Node) -> String:
	var what := stop_power_play()
	drain_max(EMP_DRAIN)
	emp_left = EMP_LOCKOUT
	_emp_hold_charge = charge
	_emp_hold_marks = marks
	emp_t = Time.get_ticks_msec() / 1000.0
	if tank.is_inside_tree():
		var s := tank.data.hull_size
		var ts := tank.data.turret_size
		var fx := ElectricArcs.new()
		fx.boxes = [
			AABB(Vector3(-s.x * 0.5, 0.2, -s.z * 0.5), Vector3(s.x, s.y + 0.4, s.z)),
			AABB(Vector3(-ts.x * 0.5, Tank.GROUND_CLEARANCE + s.y, tank.data.turret_offset_z - ts.z * 0.5), Vector3(ts.x, ts.y + 0.3, ts.z)),
		]
		fx.bolts = 8
		fx.segments = 7
		fx.width = 0.08
		fx.light_energy = 2.5
		fx.life = 1.1
		tank.add_child(fx)
		Effects.flash(tank.get_parent(), tank.get_center() + Vector3(0, 0.6, 0), Color(0.55, 0.8, 1.0), 4.5, 0.3)
		Effects.floating_text(tank.get_parent(), tank.get_center() + Vector3(0, 2.4, 0), "EMP'D", Color(0.55, 0.8, 1.0), 104)
		Sfx.play_at(tank.get_parent(), Sfx.SHOCK_ZAP, tank.get_center(), 0.0, 1.15, 14.0, 160.0)
	Events.tank_emped.emit(tank, by, what)
	return what


## True while this tank has a Power Play (or an EMP-able charged state) running.
func pp_active() -> bool:
	return not _running_states(false).is_empty()


## Stops whatever this kit has running (EMP Heaven). Returns what stopped, comma-separated.
func stop_power_play() -> String:
	var out := _running_states(true)
	_apply_modifiers()
	return ",".join(out)


## What "active" means per kit (Hark's picks, 2026-12-07); `stop` shuts each one down cleanly.
func _running_states(stop: bool) -> PackedStringArray:
	var out := PackedStringArray()
	match id:
		"strongarm":
			if active_left > 0.0: # the Relentless buff (-50% reload, -10% armour)
				out.append("relentless buff")
				if stop:
					active_left = 0.0
		"wasp":
			if _drone != null and is_instance_valid(_drone) and not _drone.is_queued_for_deletion():
				out.append("drone")
				if stop:
					(_drone as Drone).fizzle()
					_drone = null
					active_left = 0.0
		"hamr-9":
			if targeting: # the lock-on screen; missiles already in the air fly on
				out.append("lock-on")
				if stop:
					targeting = false
					locked = null
					active_left = 0.0
		"commander":
			if volley_loaded or tank._volley_left > 0:
				out.append("volley")
				if stop:
					volley_loaded = false
					tank._volley_left = 0
		"ripoff":
			if is_guiding():
				out.append("guided missile") # loses guidance and goes off where it is
				if stop:
					guiding._detonate = true
		"demolisher":
			if is_guiding():
				out.append("missile rain") # the point missile goes off where it is
				if stop:
					guiding._detonate = true
		"ram":
			if rm_left > 0.0:
				out.append("coming through") # thrusters cut at once
				if stop:
					_rm_end("emp")
		"mimic":
			if mm_left > 0.0:
				out.append("adapt:" + mm_class) # the boost ends at once, panels flip back
				if stop:
					_mm_end("emp")
		"titan":
			if tt_left > 0.0:
				out.append("walls") # fold back in at once; Return Fire charge kept (Hark's pick)
				if stop:
					_tt_end("emp")
		"duo":
			if skyguard_up() and skyguard._phase != Skyguard.Phase.EXIT:
				out.append("skyguard")
				if stop:
					skyguard.leave()
		"pulse":
			if pulse_t >= 0.0 and not _pulse_fired: # canisters up, the heal hasn't gone out
				out.append("canisters")
				if stop:
					pulse_t = -1.0
					active_left = 0.0
					PulseModel.pose(tank, -1.0)
		"vehement":
			if mine != null and is_instance_valid(mine) and mine.is_live():
				out.append("mine")
				if stop:
					mine.fizzle()
			if overcharged:
				out.append("overcharge")
				if stop:
					overcharged = false
					VehementModel.set_charged(tank, false)
		"enforcer":
			if clamp_shot != null and is_instance_valid(clamp_shot) and not clamp_shot.is_queued_for_deletion() and not clamp_shot._done:
				out.append("clamp")
				if stop:
					clamp_shot.fizzle()
			if passive_left > 0.0:
				out.append("charged rounds")
				if stop:
					passive_left = 0.0
					_show_charged(false)
		"ghost":
			if cloak_left > 0.0:
				out.append("cloak")
				if stop:
					break_cloak("emp")
		"mirage":
			if holo_live and holo_count() > 0:
				out.append("holograms") # dispelled, and no The real me (Hark's pick)
				if stop:
					dispel_holos("emp", false)
			if passive_left > 0.0:
				out.append("real me")
				if stop:
					passive_left = 0.0
					_real_me_fx(false)
		"lockdown":
			if ld_state != LD_IDLE and not (ld_state == LD_RETRACT and not _ld_perk_ok):
				out.append("stabilizers") # legs retract, and no Shoot and move (Hark's pick)
				if stop:
					if ld_state == LD_RETRACT:
						_ld_perk_ok = false
						ld_ends["emp"] = int(ld_ends.get("emp", 0)) + 1
					else:
						_ld_retract(false, "emp")
		"paradox":
			if rw_left > 0.0:
				out.append("timestamp") # cancelled; the charge stays spent (Hark's pick)
				if stop:
					_rw_end("emp")
		"scatter":
			if sc_t >= 0.0 and sc_fired < NAIL_ROCKETS:
				out.append("rocket salvo") # rockets in the air fly on; the rest stay in the pod
				if stop:
					sc_fired = NAIL_ROCKETS
					sc_t = maxf(sc_t, NAIL_CLOSE)
		"relentless_tank":
			if aps_left > 0:
				out.append("chain gun")
				if stop:
					aps_left = 0
					aps_target = null
					passive_cooldown = APS_COOLDOWN
	return out


## Lose `frac` of the MAXIMUM Power Play charge (EMP Heaven). Hit-count kits lose that share of
## their goal in hits, rounded, at least one.
func drain_max(frac: float) -> void:
	if uses_marks():
		marks = maxi(marks - maxi(1, roundi(mark_goal() * frac)), 0)
		charge = float(marks) / mark_goal()
	else:
		charge = maxf(charge - frac, 0.0)


## Armor-piercing solutions: the RWS chain gun joins in on `t`.
func _aps_start(t: Tank) -> void:
	aps_target = t
	aps_left = APS_ROUNDS
	_aps_t = 0.22 # the RWS slews on first
	aps_bursts += 1
	passive_left = 1.2
	Effects.flash(tank.get_parent(), RelentlessTankModel.rws_muzzle(tank), Color(1.0, 0.6, 0.25), 0.6, 0.15)
	Events.ability_used.emit(tank, passive_name)


## Chain-gun target: the tank it was started on while alive and seen, else the enemy nearest
## the main gun's aim line in front (APS_CONE, APS_RANGE, line of sight).
func _aps_pick() -> Tank:
	var t := aps_target
	if t != null and is_instance_valid(t) and t.alive and not t.is_hidden_from(tank.team):
		return t
	var from := RelentlessTankModel.rws_muzzle(tank)
	var aim_dir := tank.get_gun_direction()
	var space := tank.get_world_3d().direct_space_state
	var best: Tank = null
	var best_a := APS_CONE
	for e in enemies():
		var to := e.get_center() - from
		if to.length() > APS_RANGE:
			continue
		var a := aim_dir.angle_to(to)
		if a >= best_a:
			continue
		var q := PhysicsRayQueryParameters3D.create(from, e.get_center(), Tank.LAYER_WORLD)
		if not space.intersect_ray(q).is_empty():
			continue
		best_a = a
		best = e
	aps_target = best
	return best


func _tick_aps(delta: float) -> void:
	if aps_left <= 0:
		# Idle: the RWS follows the main gun's aim at a lazy pace.
		var look := tank.get_muzzle_position() + tank.get_gun_direction() * 60.0
		RelentlessTankModel.aim_rws(tank, look, deg_to_rad(70.0), delta)
		return
	var t := _aps_pick()
	var aim: Vector3
	if t != null:
		var from := RelentlessTankModel.rws_muzzle(tank)
		aim = t.get_center() + t.velocity * (from.distance_to(t.get_center()) / APS_SPEED)
	elif tank.intent.has_aim:
		aim = tank.intent.aim_point
	else:
		aim = tank.get_muzzle_position() + tank.get_gun_direction() * 80.0
	var err := RelentlessTankModel.aim_rws(tank, aim, APS_SLEW, delta)
	passive_left = maxf(passive_left, 0.3)
	_aps_t -= delta
	if _aps_t > 0.0 or (err > 0.12 and _aps_t > -0.35):
		return
	_aps_fire(aim)
	_aps_t = APS_EVERY
	aps_left -= 1
	if aps_left <= 0:
		aps_target = null
		passive_cooldown = APS_COOLDOWN
		passive_left = 0.6


func _aps_fire(aim: Vector3) -> void:
	if _aps_round == null:
		_aps_round = TankData.new()
		_aps_round.shell_damage = APS_DAMAGE
		_aps_round.shell_penetration = APS_PEN
		_aps_round.shell_caliber = APS_CALIBER
	var from := RelentlessTankModel.rws_muzzle(tank)
	var dir := Tank.random_in_cone((aim - from).normalized(), deg_to_rad(APS_SPREAD))
	var s := Shell.new()
	s.setup(tank, dir * APS_SPEED, _aps_round)
	s.source = "aps"
	s.tracer_scale = 0.7
	s._color = Color(1.0, 0.62, 0.3)
	tank.get_parent().add_child(s)
	s.global_position = from
	aps_fired += 1
	Effects.flash(tank.get_parent(), from + dir * 0.25, Color(1.0, 0.82, 0.45), 0.7, 0.06)
	Effects.flash(tank.get_parent(), from + dir * 0.6, Color(1.0, 0.55, 0.2, 0.8), 0.45, 0.05)
	_aps_streak(from, dir, minf(from.distance_to(aim) + 2.0, APS_RANGE))


static var _streak_mesh: BoxMesh

## A bright tracer streak along the round's path that fades in a tenth of a second, so the
## burst reads on screen (the round itself crosses 30 m in a frame or two).
func _aps_streak(from: Vector3, dir: Vector3, length: float) -> void:
	if _streak_mesh == null:
		_streak_mesh = BoxMesh.new()
		_streak_mesh.size = Vector3(0.1, 0.1, 1.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _streak_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(1.0, 0.62, 0.28, 0.9)
	mi.material_override = mat
	tank.get_parent().add_child(mi)
	var up := Vector3.UP if absf(dir.y) < 0.98 else Vector3.RIGHT
	mi.global_transform = Transform3D(Basis.looking_at(dir, up) * Basis.from_scale(Vector3(1, 1, length)), from + dir * length * 0.5)
	var tw := mi.create_tween()
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.12)
	tw.tween_callback(mi.queue_free)
	Sfx.play_at(tank.get_parent(), Sfx.CHAINGUN, from, -1.0 if tank.is_player else -4.0, randf_range(0.95, 1.05), 16.0, 220.0)


## Overcharge: Tank calls this when it fires; true = this round is the charged one.
func take_overcharge() -> bool:
	if not overcharged:
		return false
	overcharged = false
	return true


## And the backup has arrived: canisters up, spin, slam, heal.
func _tick_pulse(delta: float) -> void:
	pulse_t += delta
	PulseModel.pose(tank, pulse_t)
	if not _pulse_fired and pulse_t >= PulseModel.PULSE_AT:
		_pulse_fired = true
		_heal_pulse()
	if pulse_t >= PulseModel.ANIM_END:
		pulse_t = -1.0
		PulseModel.pose(tank, -1.0)


## The healing pulse itself: every living ally in range (not Pulse) gets up to HEAL_AMOUNT.
func _heal_pulse() -> void:
	PowerPlayFx.heal_pulse(tank, HEAL_RADIUS)
	for t in allies_in_heal_range():
		var got := t.heal(HEAL_AMOUNT, tank)
		if got > 0:
			Effects.floating_text(t.get_parent(), t.get_center() + Vector3(0, 1.2, 0), "+%d" % got, Color(0.35, 1.0, 0.5), 110)
			Effects.flash(t.get_parent(), t.get_center(), Color(0.3, 1.0, 0.5, 0.55), 5.0, 0.45)


func allies_in_heal_range() -> Array[Tank]:
	var out: Array[Tank] = []
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if t == tank or not t.alive or t.team != tank.team or t is MirageHologram:
			continue
		if t.global_position.distance_to(tank.global_position) <= HEAL_RADIUS:
			out.append(t)
	return out


## How much HP a pulse right now would actually restore (bots use it to decide).
func heal_value() -> int:
	var v := 0
	for t in allies_in_heal_range():
		v += mini(HEAL_AMOUNT, t.data.max_hp - t.hp)
	return v


## The Backup has backup: the repair drone flies out of the bustle.
func _deploy_repair_drone() -> void:
	var d := RepairDrone.new()
	d.owner_tank = tank
	d.lifetime = REPAIR_TIME
	d.rate = REPAIR_RATE
	tank.get_parent().add_child(d)
	d.global_position = tank.turret.global_transform * Vector3(0, 1.2, 1.1)
	Sfx.play_at(tank.get_parent(), Sfx.HEAL_PULSE, d.global_position, -9.0, 1.6, 10.0, 90.0)
	repair_drone = d
	d.finished.connect(func() -> void:
		passive_cooldown = REPAIR_COOLDOWN
		passive_left = 0.0)
	passive_left = REPAIR_TIME
	Events.ability_used.emit(tank, passive_name)


func repair_drone_up() -> bool:
	return repair_drone != null and is_instance_valid(repair_drone) and not repair_drone.is_queued_for_deletion() and not repair_drone.leaving


## Death from the sky: the Skyguard comes in over the wall behind the Duo.
func _call_skyguard() -> void:
	var h := Skyguard.new()
	h.owner_tank = tank
	h.team = tank.team
	h.focus = engaged_target()
	tank.get_parent().add_child(h)
	h.enter_from(tank)
	skyguard = h
	Effects.flash(tank.get_parent(), tank.turret.global_position + Vector3(0, 1.4, 0), Color(0.3, 0.6, 1.0), 2.5, 0.4)


## Controlled Destruction: the missile comes in from high above, aimed where the driver looks.
func _call_missile() -> void:
	var gm := GuidedMissile.new()
	gm.owner_tank = tank
	gm.player_controlled = tank.is_player and tank.net_mode == Tank.NetMode.NONE and tank.get_node_or_null("PlayerController") != null
	gm.remote = tank.net_mode == Tank.NetMode.REMOTE
	gm.target = engaged_target() if not _human() else null
	if gm.target == null and not _human():
		gm.target = nearest_enemy(400.0)
	tank.get_parent().add_child(gm)
	var aim_dir := -tank.turret.global_basis.z
	if tank.intent.has_aim:
		aim_dir = tank.intent.aim_point - tank.global_position
	if gm.target != null:
		aim_dir = gm.target.global_position - tank.global_position
	gm.launch_from(tank, aim_dir)
	guiding = gm
	reveal_until[tank.team] = INF
	var team := tank.team
	gm.exploded.connect(func() -> void:
		reveal_until[team] = Time.get_ticks_msec() / 1000.0 + REVEAL_AFTER)
	Effects.flash(tank.get_parent(), tank.turret.global_position + Vector3(0, 1.6, 0), Color(0.3, 0.9, 1.0), 2.5, 0.4)


## Missile rain: the bomber comes over, aimed where the driver looks (bots: at their target).
func _call_rain() -> void:
	var r := MissileRain.new()
	r.owner_tank = tank
	r.intro = tank.is_player and tank.net_mode == Tank.NetMode.NONE and tank.get_node_or_null("PlayerController") != null
	r.remote = tank.net_mode == Tank.NetMode.REMOTE
	r.target = engaged_target() if not _human() else null
	if r.target == null and not _human():
		r.target = nearest_enemy(400.0)
	tank.get_parent().add_child(r)
	var aim := tank.global_position - tank.turret.global_basis.z * 60.0
	if tank.intent.has_aim:
		aim = tank.intent.aim_point
	if r.target != null:
		aim = r.target.get_center()
	rain = r
	r.start(aim)


## Who needs a bullseye?: six HE rockets from the roof pods at `t`.
func _launch_rockets(t: Tank) -> void:
	passive_left = 2.5 # flash the perk on the HUD
	passive_cooldown = BULLSEYE_COOLDOWN
	for i in ROCKETS:
		var r := Missile.new()
		r.owner_tank = tank
		r.target = t
		r.direct = true
		r.damage = ROCKET_DAMAGE
		r.splash = 3.5
		r.direct_radius = 2.2
		r.source = "rocket"
		r.model_scale = 0.7
		r.side = -1.0 if i % 2 == 0 else 1.0
		r.delay = i * 0.12
		r.spread = Vector3(randf_range(-0.6, 0.6), randf_range(0.1, 0.5), randf_range(-0.8, 0.8))
		tank.get_parent().add_child(r)
		var pod: Vector3 = CommanderModel.POD_POS[i % 2]
		r.global_position = tank.turret.global_transform * (pod + Vector3((i / 2 - 1) * 0.17, 0.0, -0.4 + CommanderModel.TURRET_SHIFT))
	Effects.flash(tank.get_parent(), tank.turret.global_transform * (CommanderModel.POD_POS[0] + Vector3(0.62, 0, 0)), Color(1.0, 0.6, 0.2), 3.0, 0.3)
	Events.ability_used.emit(tank, passive_name)


## Strike Master: a missile kill refills the clip.
func _on_missile_kill() -> void:
	if not tank.alive:
		return
	tank.refill_clip()
	passive_left = 2.0 # flash the perk on the HUD
	Effects.flash(tank.get_parent(), tank.get_muzzle_position(), Color(1.0, 0.35, 0.15), 3.0, 0.35)
	Events.ability_used.emit(tank, passive_name)


## The enemy this tank is fighting: the last one it hit (recently), else the one nearest
## its aim point, else the nearest it can see.
func engaged_target() -> Tank:
	if _engaged != null and is_instance_valid(_engaged) and _engaged.alive and _engaged_t < ENGAGED_MEMORY \
			and not _engaged.is_hidden_from(tank.team):
		return _engaged
	var space := tank.get_world_3d().direct_space_state
	var best: Tank = null
	var best_score := INF
	for n in tank.get_tree().get_nodes_in_group("tanks"):
		var t := n as Tank
		if not t.alive or t.team == tank.team or t.is_hidden_from(tank.team):
			continue
		var d := t.global_position.distance_to(tank.global_position)
		if d > 120.0:
			continue
		var q := PhysicsRayQueryParameters3D.create(tank.get_center() + Vector3(0, 1.5, 0), t.get_center(), Tank.LAYER_WORLD)
		if not space.intersect_ray(q).is_empty():
			continue
		var score := d
		if tank.intent.has_aim:
			score = minf(score, t.global_position.distance_to(tank.intent.aim_point) * 0.5)
		if score < best_score:
			best_score = score
			best = t
	return best


# ---------------------------------------------------------------- Perk

func _tick_passive(delta: float) -> void:
	passive_cooldown = maxf(passive_cooldown - delta, 0.0)
	passive_left = maxf(passive_left - delta, 0.0)
	match id:
		"strongarm":
			if not passive_used and tank.hp <= tank.data.max_hp * VETERAN_HP:
				passive_used = true
				passive_left = VETERAN_TIME
				Effects.flash(tank.get_parent(), tank.get_center(), Color(0.95, 0.85, 0.3), 5.0, 0.4)
				Events.ability_used.emit(tank, passive_name)
		"ripoff":
			if tank.hp > tank.data.max_hp * FAST_HP:
				_fast_hits = 0
		"pulse":
			if repair_drone_up():
				passive_cooldown = REPAIR_COOLDOWN # holds until the drone leaves
				passive_left = maxf(repair_drone.lifetime - repair_drone.life, 0.0)
			elif passive_cooldown <= 0.0 and tank.hp < tank.data.max_hp * REPAIR_HP:
				_deploy_repair_drone()
		"vehement":
			passive_left = 1.0 if overcharged else 0.0
			VehementModel.set_charged(tank, overcharged, _clock)
		"enforcer":
			_show_charged(passive_left > 0.0)
		"relentless_tank":
			_tick_aps(delta)
		"mirage":
			_tick_mirage(delta)
		"lockdown":
			_tick_lockdown(delta)
		"titan":
			_tick_titan(delta)
		"mimic":
			_tick_mimic(delta)
		"ram":
			_tick_ram(delta)
		"ghost":
			if cloak_left > 0.0:
				cloak_left = maxf(cloak_left - delta, 0.0)
				passive_left = cloak_left
				# Cloak Aid Kit: 5% of max HP a second, handed out in whole points.
				_heal_acc += tank.data.max_hp * CLOAK_HEAL * delta
				var whole := int(_heal_acc)
				if whole > 0:
					_heal_acc -= whole
					tank.heal(whole, tank)
				if cloak_left <= 0.0:
					cloak_left = 0.001 # let break_cloak run its reveal
					break_cloak("time")
		"wasp":
			for i in range(speed_marks.size() - 1, -1, -1):
				speed_marks[i] -= delta
				if speed_marks[i] <= 0.0:
					speed_marks.remove_at(i)
			passive_left = speed_marks.max() if not speed_marks.is_empty() else 0.0


## Enforcer: barrel band glow and arcs along the barrel while rounds are charged.
func _show_charged(on: bool) -> void:
	EnforcerModel.set_charged(tank, on, _clock)
	var have := _barrel_arcs != null and is_instance_valid(_barrel_arcs)
	if on and not have:
		var L := tank.data.barrel_length
		var a := ElectricArcs.new()
		a.name = "ChargeArcs"
		a.boxes = [AABB(Vector3(-0.3, -0.3, -L - 0.15), Vector3(0.6, 0.6, L - 1.0))]
		a.bolts = 3
		a.segments = 8
		a.width = 0.03
		a.jitter = 0.04
		a.sparks = false
		a.light_energy = 1.0
		tank.gun.add_child(a)
		_barrel_arcs = a
	elif not on and have:
		_barrel_arcs.queue_free()
		_barrel_arcs = null


func _apply_modifiers() -> void:
	var speed := 1.0
	var armor := 1.0
	var reload := 1.0
	var glow := 1.0
	if id == "strongarm":
		if active_left > 0.0:
			reload *= RELENTLESS_RELOAD
			armor *= RELENTLESS_ARMOR
			glow = 2.2
		if passive_left > 0.0:
			armor *= VETERAN_BONUS
			speed *= VETERAN_BONUS
	if id == "ripoff" and passive_left > 0.0:
		speed *= FAST_BONUS
		glow = 1.8
	if id == "ghost" and cloak_left > 0.0:
		speed *= CLOAK_SPEED
		glow = 1.6
	var dmg := 1.0
	if id == "mirage" and passive_left > 0.0:
		speed *= REAL_ME_BONUS
		dmg *= REAL_ME_BONUS
		glow = 2.4
	if id == "wasp":
		var n := speed_marks.size()
		speed *= 1.0 + 0.1 * n
		reload *= 1.0 - 0.1 * n
		glow = 1.0 + 0.4 * n
	if id == "titan":
		if tt_left > 0.0 or _tt_net_on:
			speed *= HOLD_SPEED
			glow = 1.6
		reload *= 1.0 - RF_MAX_CUT * clampf(rf_charge, 0.0, 1.0)
		if rf_charge > 0.0:
			glow = maxf(glow, 1.0 + 1.6 * rf_charge)
	if id == "mimic" and (mm_left > 0.0 or _mm_net_on):
		match mm_class:
			"light":
				speed *= ADAPT_LIGHT_SPEED
			"medium":
				speed *= ADAPT_MED_SPEED
				armor *= ADAPT_MED_ARMOR
			"assault":
				reload *= ADAPT_ASSAULT_RELOAD
		glow = 1.7
	var accel := 1.0
	var grip := 1.0
	if id == "ram" and (rm_left > 0.0 or _rm_net_on) and tank.alive:
		speed *= RAM_SPEED
		accel = RAM_ACCEL / RAM_SPEED # (the tank already scales acceleration by speed_mult)
		grip = RAM_TRACTION
		glow = 2.0
	tank.accel_mult = accel
	tank.traction = grip
	if id == "lockdown":
		if passive_left > 0.0:
			speed *= SHOOT_MOVE_BONUS
			glow = 1.8
		tank.aim_mult = LOCK_AIM if ld_state == LD_LOCKED else 1.0
	tank.speed_mult = speed
	tank.damage_mult = dmg
	tank.reload_mult = reload
	tank.set_glow(glow)
	for z in tank.armor_zones:
		if z.base_thickness < 0.0:
			z.base_thickness = z.thickness
		z.thickness = z.base_thickness * armor


# ---------------------------------------------------------------- events

func _on_shell_hit(info: Dictionary) -> void:
	if net_passive or dummy or info.get("fake", false):
		return # a hologram's fake shell: nothing real happens
	if info.target == tank and info.get("result", -1) != -1 and info.shooter is Node and is_instance_valid(info.shooter) \
			and info.shooter.get("team") != tank.team:
		hit_taken_t = _clock # bots: "taking fire"
		if id == "mimic":
			_mm_note(info.shooter) # a bounce counts as an attack too
		if id == "titan" and tt_left > 0.0 and info.result != ArmorMath.Result.RICOCHET:
			# Return Fire: any landed hit in Hold the Line (blocked / absorbed too), not ricochets.
			var nd := int(info.get("nominal", 0))
			if nd <= 0:
				nd = int(info.get("damage", 0))
			if nd <= 0 and info.shooter is Tank and (info.shooter as Tank).data != null:
				nd = (info.shooter as Tank).data.shell_damage
			_rf_add(nd)
	if cloak_left > 0.0 and info.target == tank and info.get("result", -1) != -1 and info.shooter is Node \
			and is_instance_valid(info.shooter) and info.shooter.get("team") != tank.team:
		break_cloak("hit") # The Unseen: anything that lands on the Ghost gives it away
	if id == "enforcer" and info.target == tank and tank.alive and info.shooter is Tank \
			and is_instance_valid(info.shooter) and info.shooter.team != tank.team:
		# Oh. You thought.: hit by an enemy = charged rounds for 4 s (refreshes on every hit).
		if passive_left <= 0.0:
			Effects.flash(tank.get_parent(), tank.get_muzzle_position(), Color(0.45, 0.75, 1.0), 1.8, 0.3)
			Events.ability_used.emit(tank, passive_name)
		passive_left = CHARGED_TIME
		return
	if info.shooter != tank or info.target == null or not (info.target is Tank):
		return
	var t := info.target as Tank
	if t.team == tank.team or t is MirageHologram:
		return # hits on a Mirage hologram charge nothing (Hark's pick)
	var from_gun: bool = info.get("source", "") == ""
	if from_gun:
		_engaged = t
		_engaged_t = 0.0
	if id == "demolisher" and from_gun and info.result != -1:
		# Burning sensation: every gun hit builds Fire Charge on the target.
		var pen: bool = info.result == ArmorMath.Result.PENETRATION
		if t.add_fire_charge(FIRE_PEN if pen else FIRE_GLANCE, tank):
			passive_left = Tank.BURN2_TIME
			Events.ability_used.emit(tank, passive_name)
		if pen and not rain_live():
			charge = minf(charge + info.damage * DAMAGE_CHARGE, 1.0) # (held while EMP'D)
		return
	if id == "duo" and from_gun and info.result != -1:
		# You can't hide: any hit on the tank marks it (bounces too).
		marked_until[t.get_instance_id()] = Time.get_ticks_msec() / 1000.0 + MARK_TIME
		passive_left = MARK_TIME
	if info.result != ArmorMath.Result.PENETRATION or not from_gun:
		return
	if id == "mirage":
		if not holo_live:
			charge = minf(charge + info.damage * MIRAGE_DAMAGE_CHARGE, 1.0)
		return
	if id == "scatter":
		if sc_t < 0.0:
			charge = minf(charge + info.damage * SCATTER_DAMAGE_CHARGE, 1.0) # (held while EMP'D)
		return
	if id == "paradox":
		if rw_left <= 0.0:
			charge = minf(charge + info.damage * PARADOX_DAMAGE_CHARGE, 1.0) # (held while EMP'D)
		return
	if id == "titan":
		if tt_left <= 0.0:
			charge = minf(charge + info.damage * DAMAGE_CHARGE, 1.0) # (held while EMP'D)
		return
	if id == "mimic":
		return # Adaptability charges over time only
	if id == "ram":
		if rm_left <= 0.0:
			charge = minf(charge + info.damage * DAMAGE_CHARGE, 1.0) # (held while EMP'D)
		return
	if id == "lockdown":
		# Locked and loaded: 4 penetrating main-gun hits. Not while stabilized, and the pierce
		# round's own hit doesn't count.
		if ld_state == LD_IDLE and not info.get("pierce", false):
			marks = mini(marks + 1, LOCK_HITS)
		return
	if id == "relentless_tank":
		charge = minf(charge + EMP_HIT_CHARGE, 1.0) # (held while EMP'D)
		if aps_left > 0 or passive_cooldown > 0.0:
			return # firing or rearming: hits don't count toward the next burst
		_hit_times.append(_clock)
		while not _hit_times.is_empty() and _clock - _hit_times[0] > APS_WINDOW:
			_hit_times.pop_front()
		if _hit_times.size() >= APS_HITS:
			_hit_times.clear()
			_aps_start(t)
		return
	if id == "commander":
		charge = minf(charge + info.damage * DAMAGE_CHARGE, 1.0)
		_hit_times.append(_clock)
		while not _hit_times.is_empty() and _clock - _hit_times[0] > BULLSEYE_WINDOW:
			_hit_times.pop_front()
		if _hit_times.size() >= BULLSEYE_HITS and passive_cooldown <= 0.0:
			_hit_times.clear()
			_launch_rockets(t)
		return
	if id == "duo":
		if not skyguard_up():
			marks = mini(marks + 1, DUO_HITS)
		return
	if id == "ripoff":
		if not is_guiding():
			charge = minf(charge + 1.0 / RIPOFF_HITS, 1.0)
		if passive_left <= 0.0 and tank.hp <= tank.data.max_hp * FAST_HP:
			_fast_hits += 1
			if _fast_hits >= FAST_HITS:
				_fast_hits = 0
				passive_left = FAST_TIME
				Effects.flash(tank.get_parent(), tank.get_center(), Color(1.0, 0.45, 0.1), 5.0, 0.4)
				Events.ability_used.emit(tank, passive_name)
		return
	if id == "vehement":
		if not overcharged:
			overcharged = true
			Effects.flash(tank.get_parent(), tank.get_muzzle_position(), Color(1.0, 0.5, 0.1), 1.8, 0.3)
			Events.ability_used.emit(tank, passive_name)
		marks = mini(marks + 1, VEHEMENT_HITS)
		return
	if id == "wasp":
		if speed_marks.size() < SPEED_MARKS:
			speed_marks.append(SPEED_MARK_TIME)
		else:
			var oldest := 0
			for i in speed_marks.size():
				if speed_marks[i] < speed_marks[oldest]:
					oldest = i
			speed_marks[oldest] = SPEED_MARK_TIME
		return
	if uses_marks():
		if active_left <= 0.0:
			marks = mini(marks + 1, mark_goal())
	elif charge_time > 0.0:
		charge = minf(charge + info.damage * DAMAGE_CHARGE, 1.0)


func _on_kill(victim: Node, killer: Node) -> void:
	pass # Duo used to charge on kills; it charges on hits since 2026-12-05


func _on_destroyed() -> void:
	if is_guiding():
		guiding._detonate = true # the missile goes off where it is
	_fast_hits = 0
	targeting = false
	locked = null
	active_left = 0.0
	passive_left = 0.0
	if id != "duo": # Duo's hit count carries over a death (Hark's call)
		marks = 0
		charge = 0.0
	speed_marks.clear()
	volley_loaded = false
	if id == "vehement":
		overcharged = false
		VehementModel.set_charged(tank, false)
	if id == "enforcer":
		_show_charged(false)
	if id == "ghost":
		cloak_left = 0.0
		_heal_acc = 0.0
		tank.set_cloaked(false, false)
	if id == "pulse":
		pulse_t = -1.0
		PulseModel.set_lit(tank, false)
	emp_left = 0.0
	aps_left = 0
	aps_target = null
	if id == "relentless_tank":
		RelentlessTankModel.reset_rws(tank)
	if id == "mirage":
		dispel_holos("owner", false) # the Mirage died: its holograms go, no The real me
		_real_me_fx(false)
	_ld_clear()
	_sc_clear()
	if rw_left > 0.0:
		_rw_end("death")
	_tt_clear()
	_mm_clear("death", false)
	_rm_clear("death")
	if repair_drone_up():
		repair_drone.leave()
	_hit_times.clear()
	_apply_modifiers()


func _on_respawned() -> void:
	passive_used = false
	if id == "mimic":
		_mm_clear("", false) # stowed and lit again; Evolution and the last attacker carry over
	if id == "pulse":
		PulseModel.set_lit(tank, true)
		passive_cooldown = 0.0
	if id != "duo":
		marks = 0
		charge = 0.0


## Everything back to a fresh match start (cinematics hand over with this, see MatchReset):
## no charge, no marks or hit counts (Duo's too), no buffs, nothing in the air.
func reset_all() -> void:
	# Untyped on purpose: one of these may already be freed (MatchReset clears mines and
	# drones first), and a typed loop variable errors on a freed object, which aborted the
	# whole hand-over on web and left a black screen after the broadcast intro.
	if rain_live():
		tank.invulnerable = false
	for v in [guiding, rain, skyguard, _drone, repair_drone, mine, clamp_shot, _barrel_arcs]:
		if v == null or not is_instance_valid(v):
			continue
		var n := v as Node
		if n.get_parent() != null:
			n.get_parent().remove_child(n)
		n.queue_free()
	guiding = null
	rain = null
	skyguard = null
	_drone = null
	repair_drone = null
	mine = null
	clamp_shot = null
	_barrel_arcs = null
	charge = 0.0
	marks = 0
	active_left = 0.0
	passive_left = 0.0
	passive_cooldown = 0.0
	passive_used = false
	speed_marks.clear()
	_engaged = null
	_engaged_t = 99.0
	targeting = false
	locked = null
	_fire_was_down = false
	_hold_fire = false
	volley_loaded = false
	_hit_times.clear()
	_fast_hits = 0
	pulse_t = -1.0
	_pulse_fired = false
	overcharged = false
	if id == "vehement":
		VehementModel.set_charged(tank, false)
	if id == "enforcer":
		EnforcerModel.set_charged(tank, false)
	cloak_left = 0.0
	_heal_acc = 0.0
	emp_left = 0.0
	emp_t = -99.0
	emp_fired_t = -99.0
	aps_left = 0
	aps_target = null
	_aps_t = 0.0
	if id == "relentless_tank":
		RelentlessTankModel.reset_rws(tank)
	for h in holos: # untyped: MatchReset may have freed them already
		if h != null and is_instance_valid(h):
			if h.get_parent() != null:
				h.get_parent().remove_child(h)
			h.queue_free()
	holos.clear()
	holo_live = false
	net_holos = 0
	if id == "mirage":
		_real_me_fx(false)
	_ld_clear()
	_sc_clear()
	sc_rockets.clear()
	_rw_clear()
	_tt_clear()
	_mm_clear("", true)
	_rm_clear("")
	hit_taken_t = -99.0
	if id == "ghost":
		tank.set_cloaked(false, false)
	if id == "pulse":
		PulseModel.pose(tank, -1.0)
		PulseModel.set_lit(tank, true)
	_apply_modifiers()


## True when nothing from earlier play is carried (tests/team_intro_test.tscn checks it).
func is_fresh() -> bool:
	return charge == 0.0 and marks == 0 and _fast_hits == 0 and _hit_times.is_empty() \
		and not overcharged and not volley_loaded and speed_marks.is_empty() and active_left == 0.0 \
		and passive_left == 0.0 and not targeting and pulse_t < 0.0 and not is_guiding() \
		and not skyguard_up() and not repair_drone_up() and not rain_live() and (mine == null or not is_instance_valid(mine)) \
		and not clamp_flying() and (_barrel_arcs == null or not is_instance_valid(_barrel_arcs)) \
		and cloak_left == 0.0 and not tank.is_cloaked() and emp_left == 0.0 and aps_left == 0 \
		and holos.is_empty() and not holo_live and ld_state == LD_IDLE and ld_leg == 0.0 and sc_t < 0.0 and rw_left <= 0.0 \
		and tt_left <= 0.0 and tt_wall == 0.0 and rf_charge == 0.0 \
		and rm_left <= 0.0 and rm_flare == 0.0 and rm_ext == 0 \
		and mm_left <= 0.0 and mm_flip == 0.0 and mm_dur == MIMIC_BASE_TIME and mm_next == "medium"


## Short status for the HUD's Power Play line ("2/4 MARKS", "READY", "3.2 s").
func get_active_status() -> String:
	if emp_left > 0.0:
		return "EMP'D %.1fs" % emp_left
	if id == "lockdown" and ld_state != LD_IDLE:
		match ld_state:
			LD_DEPLOY:
				return "DEPLOYING"
			LD_LOCKED:
				return "LOCKED - FIRE!  %.0f s" % ceil(maxf(LOCK_MAX - ld_t, 0.0))
			_:
				return "RETRACTING"
	if id == "mirage" and (holo_live or net_holos > 0) and holo_count() > 0:
		return "HOLOGRAMS %d  %.1fs" % [holo_count(), active_left]
	if cloak_left > 0.0:
		return "CLOAKED %.1fs" % cloak_left
	if id == "ram" and (rm_left > 0.0 or _rm_net_on):
		return "BOOST  %.1fs" % rm_left
	if id == "mimic" and (mm_left > 0.0 or _mm_net_on):
		return "%s  %.1fs" % [mm_class.to_upper(), mm_left]
	if id == "mimic":
		return "NEXT: %s" % mm_next.to_upper()
	if id == "titan" and (tt_left > 0.0 or _tt_net_on):
		return "WALLS UP  %.1fs" % tt_left
	if id == "titan" and tt_wall > 0.0:
		return "WALLS FOLDING IN"
	if id == "paradox" and (rw_left > 0.0 or _rw_net_on):
		return "REWIND READY  %.1fs" % rw_left
	if id == "scatter" and (sc_t >= 0.0 or _sc_net_on):
		return "ROCKETS AWAY  %d/%d" % [sc_fired, NAIL_ROCKETS] if not net_passive else "ROCKETS AWAY"
	if rain_intro():
		return "BOMB BAY"
	if is_guiding() and guiding.rain:
		return ("STEERING  %.1f s" % maxf(guiding.control_time - guiding._life, 0.0)) if guiding.in_control() else "ON COURSE"
	if is_guiding():
		return "STEERING  %.0f s" % ceil(GuidedMissile.MAX_LIFE - guiding._life)
	if rain_live():
		return "SWARM INBOUND  %d" % rain.swarm_alive()
	if pulse_t >= 0.0:
		return "BACKUP INBOUND"
	if targeting:
		return ("LOCKED - FIRE!" if locked != null else "AIM AT A TARGET") + "  %.0f s" % ceil(active_left)
	if active_left > 0.0:
		return "%.1f s" % active_left
	if volley_loaded:
		return "LOADED - FIRE!"
	if clamp_flying():
		return "CLAMP AWAY"
	if is_ready():
		return "READY"
	if skyguard_up():
		return "SKYGUARD INBOUND"
	if uses_marks():
		return "%d/%d %s" % [marks, mark_goal(), "MARKS" if id == "strongarm" else "HITS"]
	return "%d%%" % int(charge * 100.0)


func get_passive_status() -> String:
	if id == "ram":
		return "+2s  %d/%d" % [rm_ext, RAM_MAX_EXT] if ram_boosting() else ""
	if id == "mimic":
		return "NEXT %.1fs%s" % [mm_dur, "  (MAX)" if mm_dur >= MIMIC_MAX_TIME else ""]
	if id == "titan":
		if rf_charge > 0.0:
			var cut := roundi(RF_MAX_CUT * 100.0 * rf_charge)
			if tt_left > 0.0 or _tt_net_on or rf_hold > 0.0:
				return "RELOAD -%d%%" % cut
			return "RELOAD -%d%%  fading" % cut
		return "absorb hits during Hold the Line"
	if id == "paradox":
		if afterimage != null and is_instance_valid(afterimage) and not afterimage.gone:
			return "RESIDUE  %.1fs" % afterimage.life_left
		return "afterimage on rewind"
	if id == "scatter":
		return "ricochets explode"
	if id == "wasp":
		return "%d/%d MARKS" % [speed_marks.size(), SPEED_MARKS] + ("  %.0f s" % ceil(passive_left) if passive_left > 0.0 else "")
	if id == "duo":
		return "TARGET MARKED" if passive_left > 0.0 else "hits mark enemies"
	if id == "vehement":
		return "CHARGED - NEXT ROUND BURNS" if overcharged else "penetrate to charge"
	if id == "mirage":
		if passive_left > 0.0:
			return "+40%% DMG  +40%% SPEED  %.1fs" % passive_left
		if holo_count() > 0:
			return "when both holograms are gone"
		return "after Holographic Copies"
	if id == "lockdown":
		if passive_left > 0.0:
			return "+30%% SPEED  %.1fs" % passive_left
		return "when the stabilizers retract"
	if id == "relentless_tank":
		if aps_left > 0:
			return "CHAIN GUN FIRING  %d" % aps_left
		if passive_cooldown > 0.0:
			return "rearming %ds" % int(ceil(passive_cooldown))
		var hn := 0
		for h in _hit_times:
			if _clock - h <= APS_WINDOW:
				hn += 1
		return "%d/%d HITS in 6 s" % [hn, APS_HITS]
	if id == "ghost":
		return ("+15%% SPEED  +%d HP/s  %.1fs" % [roundi(tank.data.max_hp * CLOAK_HEAL), cloak_left]) if cloak_left > 0.0 else "while cloaked"
	if id == "enforcer":
		return ("CHARGED ROUNDS %.1fs" % passive_left) if passive_left > 0.0 else "get hit to charge"
	if id == "pulse":
		if repair_drone_up():
			return "DRONE REPAIRING  %.0f s" % ceil(passive_left)
		if passive_cooldown > 0.0:
			return "drone back in %ds" % int(ceil(passive_cooldown))
		return "below 50% HP"
	if id == "ripoff":
		if passive_left > 0.0:
			return "+30%% SPEED  %.0f s" % ceil(passive_left)
		if tank.hp > tank.data.max_hp * FAST_HP:
			return "below 80% HP"
		return "%d/%d HITS" % [_fast_hits, FAST_HITS]
	if passive_left > 0.0:
		if id == "commander":
			return "ROCKETS AWAY"
		return "CLIP REFILLED" if id == "hamr-9" else "ACTIVE %.0f s" % ceil(passive_left)
	if id == "strongarm":
		return "used" if passive_used else "at 30% HP"
	if id == "hamr-9":
		return "on missile kill"
	if id == "commander":
		var n := 0
		for h in _hit_times:
			if _clock - h <= BULLSEYE_WINDOW:
				n += 1
		if passive_left > 0.0:
			return "ROCKETS AWAY"
		if passive_cooldown > 0.0:
			return "reloading pods %ds" % int(ceil(passive_cooldown))
		return "%d/%d HITS in 7 s" % [n, BULLSEYE_HITS]
	if id == "wasp":
		return "%d/%d MARKS" % [speed_marks.size(), SPEED_MARKS] + ("  %.0f s" % ceil(passive_left) if passive_left > 0.0 else "")
	if passive_cooldown > 0.0:
		return "%ds" % int(ceil(passive_cooldown))
	return "armed"


# ---------------------------------------------------------------- Titan: Hold the Line / Return Fire

## Titan: Hold the Line is running (here on the host, or as the host reports it online).
func holding() -> bool:
	return id == "titan" and (tt_left > 0.0 or _tt_net_on) and tank.alive


func _tt_start() -> void:
	tt_left = HOLD_TIME
	tt_holds += 1
	rf_hold = 0.0
	_titan_register(true)
	if tank.is_inside_tree():
		Effects.flash(tank.get_parent(), tank.get_center(), Color(0.35, 0.9, 1.0, 0.7), 7.0, 0.4)
		Sfx.play_at(tank.get_parent(), Sfx.CLAMP_LATCH, tank.get_center(), 1.0 if tank.is_player else -2.0, 0.55, 18.0, 200.0)
		Sfx.play_at(tank.get_parent(), Sfx.CANISTER_RISE, tank.get_center(), -3.0 if tank.is_player else -6.0, 0.6, 16.0, 160.0)


## Hold the Line ends: the walls fold back in, Return Fire holds then drains.
func _tt_end(why: String) -> void:
	if tt_left <= 0.0:
		return
	tt_left = 0.0
	rf_hold = RF_HOLD
	tt_ends[why] = int(tt_ends.get(why, 0)) + 1
	_titan_register(false)
	if tank.is_inside_tree():
		Sfx.play_at(tank.get_parent(), Sfx.CLAMP_LATCH, tank.get_center(), -2.0 if tank.is_player else -5.0, 0.7, 16.0, 160.0)
	_apply_modifiers()


## Death / reset: walls in at once, Return Fire gone.
func _tt_clear() -> void:
	if id != "titan":
		return
	if tt_left > 0.0:
		tt_ends["death"] = int(tt_ends.get("death", 0)) + 1
	tt_left = 0.0
	tt_wall = 0.0
	rf_charge = 0.0
	rf_hold = 0.0
	_tt_net_on = false
	_titan_register(false)
	TitanModel.pose_walls(tank, 0.0)


func _tick_titan(delta: float) -> void:
	if tt_left > 0.0:
		tt_left = maxf(tt_left - delta, 0.0)
		if tt_left <= 0.0:
			tt_left = 0.001 # let _tt_end run
			_tt_end("time")
	var want := 1.0 if tt_left > 0.0 else 0.0
	tt_wall = move_toward(tt_wall, want, delta / (HOLD_DEPLOY if want > 0.0 else HOLD_RETRACT))
	TitanModel.pose_walls(tank, tt_wall)
	if tt_left <= 0.0 and rf_charge > 0.0:
		if rf_hold > 0.0:
			rf_hold = maxf(rf_hold - delta, 0.0)
		else:
			rf_charge = maxf(rf_charge - RF_DECAY * delta, 0.0)
	passive_left = rf_charge


## Online client: walls follow the host's flag.
func _tt_net_tick(delta: float) -> void:
	var want := 1.0 if _tt_net_on and tank.alive else 0.0
	tt_wall = move_toward(tt_wall, want, delta / (HOLD_DEPLOY if want > 0.0 else HOLD_RETRACT))
	TitanModel.pose_walls(tank, tt_wall)
	if _tt_net_on:
		tt_left = maxf(tt_left - delta, 0.0)


## Net: the host's view of this Titan (status flag 512, seconds left in x[7]).
func tt_net_state(on: bool, left: float) -> void:
	if on != _tt_net_on:
		_tt_net_on = on
		_titan_register(on)
		if on and tank.is_inside_tree():
			Sfx.play_at(tank.get_parent(), Sfx.CLAMP_LATCH, tank.get_center(), 1.0 if tank.is_player else -2.0, 0.55, 18.0, 200.0)
	tt_left = left if on else 0.0


## A hit landed on a deployed wall (Shell / Missile): nothing reaches the hull. While Hold the Line
## runs it charges Return Fire, scaled by the hit's damage.
func absorb_hit(damage: int, _by: Node) -> void:
	if not tank.alive:
		return
	tt_absorbed += 1
	tt_absorbed_dmg += maxi(damage, 0)
	hit_taken_t = _clock # (Return Fire charges from the hit's report, _on_shell_hit)


## Return Fire: one landed hit's worth, scaled by its damage against a 200 shell.
func _rf_add(damage: int) -> void:
	if tt_left <= 0.0 or net_passive or not tank.alive:
		return
	var was := rf_charge
	rf_charge = minf(rf_charge + RF_PER_HIT * clampf(float(damage) / RF_REF_DAMAGE, 0.25, 2.5), 1.0)
	if was <= 0.0 and rf_charge > 0.0:
		Events.ability_used.emit(tank, passive_name)
	_apply_modifiers()


## Titan in Hold the Line: true when a hit on `zone` (a zone name, "" when not a plate hit)
## arriving from `from` (a world point it came from; Vector3.INF = unknown) deals nothing: every
## zone but the rear ones, and anything from outside the rear arc. Unknown direction and no zone
## (burn, a bare apply_hit): not blocked.
func titan_blocks(from: Vector3, zone: String) -> bool:
	if id != "titan" or not tank.alive or not (tt_left > 0.0 or _tt_net_on):
		return false
	if zone != "":
		if zone.ends_with("_rear"):
			return false
		if zone != "hull_roof" and zone != "turret_roof":
			return true # front, sides, lower plate, walls
	if from == Vector3.INF:
		return false
	var to := from - tank.global_position
	to.y = 0.0
	if to.length() < 0.5:
		return true # right on top of it: not from behind
	var back := tank.global_basis.z
	back.y = 0.0
	return to.normalized().dot(back.normalized()) < cos(deg_to_rad(REAR_ARC))


## Splash / ram helper for the weapons: if `t` is a Titan whose Hold the Line blocks a blast at
## `at`, report it as a blocked hit (damage 0, nominal `dmg` for Return Fire) and return true so
## the caller skips the damage.
static func titan_splash_block(t: Tank, at: Vector3, shooter: Node, dmg: int, zone: String, source: String) -> bool:
	if t == null or t.kit == null or not t.kit.titan_blocks(at, ""):
		return false
	Events.shell_hit.emit({
		"shooter": shooter, "target": t, "zone": zone, "position": t.get_center(),
		"result": ArmorMath.Result.NO_PENETRATION, "damage": 0, "effective": 0.0, "angle": 0.0,
		"overmatch": false, "source": source, "shielded": true, "nominal": dmg,
	})
	return true


## Return Fire reload cut right now (0..RF_MAX_CUT).
func return_fire_cut() -> float:
	return RF_MAX_CUT * clampf(rf_charge, 0.0, 1.0)


func _titan_register(on: bool) -> void:
	for i in range(titans.size() - 1, -1, -1):
		var k = titans[i]
		if k == null or not is_instance_valid(k) or k == self:
			titans.remove_at(i)
	if on:
		titans.append(self)


## Damage share a hit on `t` keeps: HOLD_ALLY_MULT when an allied Titan (not `t` itself) holding
## the line is within HOLD_ALLY_RADIUS, else 1.
static func titan_damage_mult(t: Node) -> float:
	if titans.is_empty() or t == null or not is_instance_valid(t) or not (t is Tank):
		return 1.0
	var me := t as Tank
	for k in titans:
		if k == null or not is_instance_valid(k):
			continue
		var kt = k.tank
		if kt == null or not is_instance_valid(kt) or kt == me or not kt.alive or kt.team != me.team:
			continue
		if not k.holding():
			continue
		if (kt as Tank).global_position.distance_to(me.global_position) <= HOLD_ALLY_RADIUS:
			return HOLD_ALLY_MULT
	return 1.0


## Any tank: a faint team-cyan ring under it while an allied Titan's Hold the Line covers it.
func _tick_shield_ring() -> void:
	var on := not titans.is_empty() and tank.alive and titan_damage_mult(tank) < 1.0 and not tank.is_cloaked()
	var have := _shield_ring != null and is_instance_valid(_shield_ring)
	if on and not have:
		var mi := MeshInstance3D.new()
		mi.name = "TitanShield"
		var tm := TorusMesh.new()
		var r := maxf(tank.data.hull_size.x, tank.data.hull_size.z) * 0.62
		tm.inner_radius = r - 0.16
		tm.outer_radius = r
		tm.rings = 40
		tm.ring_segments = 4
		mi.mesh = tm
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.albedo_color = Color(0.35, 0.9, 1.0, 0.45)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.scale = Vector3(1, 0.3, 1)
		mi.position = Vector3(0, 0.18, 0)
		tank.add_child(mi)
		_shield_ring = mi
	elif have and not on:
		_shield_ring.queue_free()
		_shield_ring = null
	elif have:
		var mat2 := _shield_ring.material_override as StandardMaterial3D
		mat2.albedo_color.a = 0.32 + 0.14 * sin(_clock * 4.0)


func _exit_tree() -> void:
	_titan_register(false)


# ---------------------------------------------------------------- Mimic: Adaptability / Evolution

## The class a hit from `n` counts as: a Mirage hologram / Paradox afterimage counts as its
## owner; any tank its TankData.role_class (medium when unset). "" for no tank.
static func class_of(n) -> String:
	if n == null or not is_instance_valid(n):
		return ""
	if n is MirageHologram and n.source != null and is_instance_valid(n.source):
		n = n.source
	if not (n is Tank) or (n as Tank).data == null:
		return ""
	var c := String((n as Tank).data.role_class)
	return c if c in ADAPT_CLASSES else "medium"


## Mimic: an enemy attacked it (a hit landed, bounces too, or damage from anything it fired).
func _mm_note(by) -> void:
	if by == null or not is_instance_valid(by) or by == tank:
		return
	var src = by
	if by is MirageHologram and by.source != null and is_instance_valid(by.source):
		src = by.source
	if src.get("team") == tank.team:
		return
	var c := class_of(by)
	if c != "":
		mm_next = c


func _mm_on_damaged(t: Node, _amount: int, attacker: Node) -> void:
	if t == tank and not net_passive:
		_mm_note(attacker)


## Adaptability is running (here on the host, or as the host reports it online).
func adapting() -> bool:
	return id == "mimic" and (mm_left > 0.0 or _mm_net_on) and tank.alive


func _mm_start() -> void:
	mm_class = mm_next
	mm_shape = mm_class
	mm_total = mm_dur
	mm_left = mm_dur
	mm_uses += 1
	mm_dur = minf(mm_dur + MIMIC_STEP, MIMIC_MAX_TIME) # Evolution: the next one lasts longer
	_mm_heal_acc = 0.0
	if mm_class == "heavy":
		_mm_heavy_on()
	if tank.is_inside_tree():
		var col: Color = MimicModel.CLASS_COLORS.get(mm_class, Color.WHITE)
		Effects.flash(tank.get_parent(), tank.get_center(), Color(col, 0.75), 6.0, 0.4)
		Effects.floating_text(tank.get_parent(), tank.get_center() + Vector3(0, 2.6, 0), "ADAPT: " + mm_class.to_upper(), col, 96)
		Sfx.play_at(tank.get_parent(), Sfx.CLAMP_LATCH, tank.get_center(), 0.0 if tank.is_player else -3.0, 0.8, 16.0, 180.0)
		Sfx.play_at(tank.get_parent(), Sfx.CANISTER_RISE, tank.get_center(), -4.0 if tank.is_player else -7.0, 1.15, 14.0, 140.0)
	_apply_modifiers()


## Heavy: max HP x1.75 on this tank's own TankData copy (Tank duplicates it for the Mimic), and
## the same HP added now.
func _mm_heavy_on() -> void:
	if _mm_base_hp > 0:
		return
	_mm_base_hp = tank.data.max_hp
	var boosted := roundi(_mm_base_hp * ADAPT_HEAVY_HP)
	tank.data.max_hp = boosted
	tank.hp = mini(tank.hp + (boosted - _mm_base_hp), boosted)
	tank.hp_changed.emit(tank.hp, tank.data.max_hp)


## Heavy ends: max HP back, current HP scaled down in proportion (never to 0 here).
func _mm_heavy_off(scale_hp: bool) -> void:
	if _mm_base_hp <= 0:
		return
	var boosted := tank.data.max_hp
	tank.data.max_hp = _mm_base_hp
	if scale_hp and tank.alive:
		tank.hp = clampi(roundi(float(tank.hp) * float(_mm_base_hp) / float(maxi(boosted, 1))), 1, _mm_base_hp)
	else:
		tank.hp = mini(tank.hp, _mm_base_hp)
	_mm_base_hp = 0
	tank.hp_changed.emit(tank.hp, tank.data.max_hp)


## Adaptability ends (time ran out, or an EMP): the boost goes, the panels flip back.
func _mm_end(why: String) -> void:
	if mm_left <= 0.0 and mm_class == "":
		return
	mm_left = 0.0
	mm_ends[why] = int(mm_ends.get(why, 0)) + 1
	_mm_heavy_off(true)
	mm_class = ""
	if tank.is_inside_tree():
		Sfx.play_at(tank.get_parent(), Sfx.CLAMP_LATCH, tank.get_center(), -3.0 if tank.is_player else -6.0, 0.95, 14.0, 140.0)
	_apply_modifiers()


## Death / new match: boost off at once, panels stowed. Evolution and the last attacker carry
## over a death; a new match (`full`) resets them.
func _mm_clear(why: String, full: bool) -> void:
	if id != "mimic":
		return
	if mm_left > 0.0 and why != "":
		mm_ends[why] = int(mm_ends.get(why, 0)) + 1
	mm_left = 0.0
	mm_class = ""
	_mm_heavy_off(false)
	_mm_net_on = false
	_mm_heal_acc = 0.0
	mm_flip = 0.0
	if full:
		mm_dur = MIMIC_BASE_TIME
		mm_next = "medium"
		mm_shape = "medium"
	MimicModel.pose_adapt(tank, 0.0, mm_shape)
	if tank.alive:
		MimicModel.set_adapt_color(tank, MimicModel.CLASS_COLORS[MimicModel.IDLE], 1.0)
	else:
		MimicModel.set_dead(tank)


func _tick_mimic(delta: float) -> void:
	if mm_left > 0.0:
		mm_left = maxf(mm_left - delta, 0.0)
		var heal_rate := 0.0
		if mm_class == "heavy":
			heal_rate = ADAPT_HEAVY_HEAL * float(_mm_base_hp if _mm_base_hp > 0 else tank.data.max_hp)
		elif mm_class == "support":
			heal_rate = ADAPT_SUPPORT_HEAL * float(tank.data.max_hp)
		if heal_rate > 0.0 and tank.hp < tank.data.max_hp:
			_mm_heal_acc += heal_rate * delta
			var whole := int(_mm_heal_acc)
			if whole > 0:
				_mm_heal_acc -= whole
				mm_healed += tank.heal(whole, tank)
		if mm_left <= 0.0:
			mm_left = 0.001 # let _mm_end run
			_mm_end("time")
	_mm_pose(delta, mm_left > 0.0)
	passive_left = 0.0


## Panels and colour follow the boost (host and offline: the kit's own state; clients: the flag).
func _mm_pose(delta: float, on: bool) -> void:
	mm_flip = move_toward(mm_flip, 1.0 if on else 0.0, delta / MIMIC_FLIP)
	MimicModel.pose_adapt(tank, mm_flip, mm_shape)
	if not tank.alive:
		return
	var idle: Color = MimicModel.CLASS_COLORS[MimicModel.IDLE]
	var col: Color = MimicModel.CLASS_COLORS.get(mm_shape, idle)
	var pulse := 1.0 + (0.25 * sin(_clock * 6.0) if on else 0.0)
	MimicModel.set_adapt_color(tank, idle.lerp(col, mm_flip), lerpf(1.0, 1.5, mm_flip) * pulse)


## Online client: the boost and its look follow the host's flag (1024) and class.
func _mm_net_tick(delta: float) -> void:
	_clock += delta
	if _mm_net_on:
		mm_left = maxf(mm_left - delta, 0.0)
	_mm_pose(delta, _mm_net_on and tank.alive)


## Net: the host's view of this Mimic (status flag 1024, seconds left in x[7], class index in
## x[8], max HP in x[9]).
func mm_net_state(on: bool, left: float, cls: int, max_hp: int) -> void:
	if on and cls >= 0 and cls < ADAPT_CLASSES.size():
		mm_class = ADAPT_CLASSES[cls]
		mm_shape = mm_class
	if on != _mm_net_on:
		_mm_net_on = on
		if on and tank.is_inside_tree():
			Sfx.play_at(tank.get_parent(), Sfx.CLAMP_LATCH, tank.get_center(), 0.0 if tank.is_player else -3.0, 0.8, 16.0, 180.0)
		if not on:
			mm_class = ""
	mm_left = left if on else 0.0
	var want := max_hp if (on and max_hp > 0) else (tank.data.max_hp if _mm_base_hp <= 0 else _mm_base_hp)
	if on and max_hp > 0 and _mm_base_hp <= 0 and max_hp != tank.data.max_hp:
		_mm_base_hp = tank.data.max_hp
	if not on and _mm_base_hp > 0:
		want = _mm_base_hp
		_mm_base_hp = 0
	if want != tank.data.max_hp:
		tank.data.max_hp = want
		tank.hp_changed.emit(tank.hp, tank.data.max_hp)
	_apply_modifiers()


static func class_index(c: String) -> int:
	return ADAPT_CLASSES.find(c)


# ---------------------------------------------------------------- Ram: Coming through / Explosive contact

## Coming through is running (here on the host, or as the host reports it online).
func ram_boosting() -> bool:
	return id == "ram" and (rm_left > 0.0 or _rm_net_on) and tank.alive


func _rm_start() -> void:
	rm_left = RAM_TIME
	rm_total = RAM_TIME
	rm_ext = 0
	rm_uses += 1
	if tank.is_inside_tree():
		Sfx.play_at(tank.get_parent(), Sfx.MISSILE_LAUNCH, tank.get_center(), 2.0 if tank.is_player else -1.0, 0.55, 18.0, 200.0)
		Sfx.play_at(tank.get_parent(), Sfx.CANISTER_RISE, tank.get_center(), -3.0 if tank.is_player else -6.0, 1.4, 14.0, 140.0)
	_apply_modifiers()


## Coming through ends (time ran out, or an EMP): thrusters cut, back to normal speed.
func _rm_end(why: String) -> void:
	if rm_left <= 0.0:
		return
	rm_left = 0.0
	rm_ends[why] = int(rm_ends.get(why, 0)) + 1
	if tank.is_inside_tree():
		Sfx.play_at(tank.get_parent(), Sfx.CHAINGUN_SPINDOWN, tank.get_center(), -4.0 if tank.is_player else -8.0, 0.6, 14.0, 140.0)
	_apply_modifiers()


## Death / new match: boost off at once, thrusters idle.
func _rm_clear(why: String) -> void:
	if id != "ram":
		return
	if rm_left > 0.0 and why != "":
		rm_ends[why] = int(rm_ends.get(why, 0)) + 1
	rm_left = 0.0
	rm_ext = 0
	rm_flare = 0.0
	_rm_net_on = false
	RamModel.set_boost(tank, 0.0, tank.alive)
	_apply_modifiers()


func _tick_ram(delta: float) -> void:
	if rm_left > 0.0:
		rm_left = maxf(rm_left - delta, 0.0)
		if rm_left <= 0.0:
			rm_left = 0.001 # let _rm_end run
			_rm_end("time")
	_rm_pose(delta, rm_left > 0.0 and tank.alive)
	passive_left = 0.0


func _rm_pose(delta: float, on: bool) -> void:
	rm_flare = move_toward(rm_flare, 1.0 if on else 0.0, delta / (RAM_FLARE_UP if on else RAM_FLARE_DOWN))
	RamModel.set_boost(tank, rm_flare, tank.alive)


## Online client: thrusters follow the host's flag (2048).
func _rm_net_tick(delta: float) -> void:
	_clock += delta
	if _rm_net_on:
		rm_left = maxf(rm_left - delta, 0.0)
	_rm_pose(delta, _rm_net_on and tank.alive)


## Net: the host's view of this Ram (status flag 2048, seconds left x[7], extensions used x[8]).
func rm_net_state(on: bool, left: float, ext: int) -> void:
	if on != _rm_net_on:
		_rm_net_on = on
		if on and tank.is_inside_tree():
			Sfx.play_at(tank.get_parent(), Sfx.MISSILE_LAUNCH, tank.get_center(), 2.0 if tank.is_player else -1.0, 0.55, 18.0, 200.0)
	if on:
		rm_left = left
		rm_ext = ext
		rm_total = RAM_TIME + RAM_EXTEND * ext
	else:
		rm_left = 0.0
		rm_ext = 0
	_apply_modifiers()


## Tank._ram_hit: this tank rammed `other` (an enemy, cooldown clear) at `at`. During Coming
## through that sets off Explosive contact.
func on_ram(other: Tank, at: Vector3, _closing: float) -> void:
	if id != "ram" or net_passive or rm_left <= 0.0 or not tank.alive:
		return
	if other == null or not is_instance_valid(other) or other.team == tank.team or other is MirageHologram:
		return
	rm_blasts += 1
	var parent := tank.get_parent()
	PowerPlayFx.ram_blast(parent, at)
	if other.alive and not (other.kit != null and other.kit.ram_boosting()) \
			and not AbilityKit.titan_splash_block(other, tank.global_position, tank, RAM_BONUS, "ram", "ram_blast"):
		var before := other.hp
		other.apply_hit(RAM_BONUS, tank)
		var got := before - other.hp
		rm_bonus_dmg += got
		Events.shell_hit.emit({
			"shooter": tank, "target": other, "zone": "ram", "position": at,
			"result": ArmorMath.Result.PENETRATION, "damage": got, "effective": 0.0, "angle": 0.0,
			"overmatch": false, "source": "ram_blast",
		})
	if other.alive:
		var dir := other.global_position - tank.global_position
		dir.y = 0.0
		dir = dir.normalized() if dir.length() > 0.01 else -tank.global_basis.z
		var k := clampf(sqrt(tank.hull_volume() / other.hull_volume()), 0.45, 1.25)
		other.knock(dir * RAM_KNOCK * k + Vector3.UP * RAM_KNOCK_UP * k)
	if rm_ext < RAM_MAX_EXT:
		rm_ext += 1
		rm_left += RAM_EXTEND
		rm_total += RAM_EXTEND
		if parent != null:
			Effects.floating_text(parent, tank.get_center() + Vector3(0, 2.8, 0), "+2s", Color(1.0, 0.78, 0.2), 96)
	Events.ability_used.emit(tank, passive_name)
