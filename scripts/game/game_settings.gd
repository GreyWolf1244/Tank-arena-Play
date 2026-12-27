class_name GameSettings
extends RefCounted
## Player settings kept on this device (user://settings.cfg), apart from progress.
##
## Tank models (Daniel, 2026-12-25): "detailed" = the Meshy AI model where a tank has one,
## "classic" = the code-built model. Default CLASSIC (Daniel, 2026-12-26; a7ea014 had defaulted to
## detailed as Hark's pick). A missing key reads as classic. No migration is needed: the old code
## only wrote the key when the player pressed a button that changed it (pressing the selected
## default saved nothing), so a saved "detailed" is always a deliberate choice and stays.
## A tank without a Meshy model always shows its code model. Purely a local look:
## gameplay (hitboxes, gun pivot, muzzle) is the same either way and nothing goes over the net,
## so in an online match each player sees their own choice.
## Tests: TANK_MODELS=classic|detailed overrides the saved choice (and isn't saved).

const PATH := "user://settings.cfg"
const MODELS_DETAILED := "detailed"
const MODELS_CLASSIC := "classic"
## [value, label] in menu order.
const MODELS_DEFAULT := MODELS_CLASSIC
const MODEL_CHOICES: Array = [[MODELS_CLASSIC, "Classic"], [MODELS_DETAILED, "Detailed (Meshy)"]]

static var _loaded := false
static var _tank_models := MODELS_DEFAULT


static func tank_models() -> String:
	_load()
	return _tank_models


static func set_tank_models(value: String, save := true) -> void:
	if value != MODELS_DETAILED and value != MODELS_CLASSIC:
		return
	_load()
	if value == _tank_models:
		return
	_tank_models = value
	if save:
		var cf := ConfigFile.new()
		cf.load(PATH) # keep any other settings
		cf.set_value("graphics", "tank_models", value)
		cf.save(PATH)
	Events.tank_models_changed.emit(value)


## True when this tank should be drawn with its Meshy model.
static func use_meshy(d: TankData) -> bool:
	return tank_models() == MODELS_DETAILED and d != null and MeshyModel.available(d)


## Art key for pre-rendered tank pictures (loading art, Progression card): "<key>_classic" when
## the setting is Classic and that picture exists in `dir` with extension `ext`, else `key`.
static func art_key(key: String, dir: String, ext: String) -> String:
	if tank_models() == MODELS_CLASSIC and ResourceLoader.exists("%s/%s_classic.%s" % [dir, key, ext]):
		return key + "_classic"
	return key


## Re-reads the saved file (tests).
static func reload() -> void:
	_loaded = false
	_load()


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_tank_models = MODELS_DEFAULT
	var cf := ConfigFile.new()
	if cf.load(PATH) == OK:
		var v := str(cf.get_value("graphics", "tank_models", MODELS_DEFAULT))
		if v == MODELS_DETAILED or v == MODELS_CLASSIC:
			_tank_models = v
	var env := OS.get_environment("TANK_MODELS")
	if env == MODELS_DETAILED or env == MODELS_CLASSIC:
		_tank_models = env
