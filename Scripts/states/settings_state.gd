extends Node
## Autoload: player settings that last between sessions (game speed, how the hand is sorted).
## Saved to user://settings.cfg so the choice is remembered next time the game starts.

## Speed presets, in the order the menu shows them. 1.0 = original pace, 0.0 = no animation.
const SPEEDS := {"Slow": 1.0, "Normal": 0.85, "Fast": 0.5, "Instant": 0.0}
const DEFAULT_SPEED := "Normal"
const SAVE_PATH := "user://settings.cfg"

var speed_name: String = DEFAULT_SPEED
## How long animations take, as a multiplier. Every animation in the match runs through t().
var anim_time: float = SPEEDS[DEFAULT_SPEED]
## How the cards in your hand are sorted on screen: "type" (move, attacking, defending...) or "cost".
const HAND_SORTS := ["type", "cost"]
var hand_sort: String = "type"

func _ready() -> void:
	load_settings()

## Scale an animation length by the current speed. Use it everywhere instead of a bare number.
func t(seconds: float) -> float:
	return seconds * anim_time

## Called by the menu: change the speed and remember it.
func set_speed(preset: String) -> void:
	if not SPEEDS.has(preset):
		return
	speed_name = preset
	anim_time = SPEEDS[preset]
	save_settings()

## Called by the match screen's Sort toggle: change how the hand is sorted and remember it.
func set_hand_sort(sort: String) -> void:
	if not HAND_SORTS.has(sort):
		return
	hand_sort = sort
	save_settings()

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("game", "speed", speed_name)
	cfg.set_value("game", "hand_sort", hand_sort)
	cfg.save(SAVE_PATH)

func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return                        ## first launch: no file yet, keep the default
	var sort: String = cfg.get_value("game", "hand_sort", "type")
	if HAND_SORTS.has(sort):
		hand_sort = sort
	var saved: String = cfg.get_value("game", "speed", DEFAULT_SPEED)
	if SPEEDS.has(saved):
		speed_name = saved
		anim_time = SPEEDS[saved]
