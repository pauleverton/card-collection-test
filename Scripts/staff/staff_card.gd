@tool
class_name StaffCard
extends Resource
## A player or a member of the management team: WHO they are. Everything they DO is in their
## Abilities (see Scripts/abilities/ability.gd): card boosts, repeats, coins, energy, luck...
## Each ability has its own "when" (from a minute, a score, some zones), so a staff member with
## two effects that switch on at different times gets two abilities.
## Players: 7 owned, 3 picked per match, a limited number of games a season.
## Management: 2 owned, always play, no games limit.

@export var display_name: String = ""
@export_multiline var description: String = ""
@export_enum("player", "management") var role: String = "player":
	set(value):
		role = value
		notify_property_list_changed()   ## shows or hides Appearances in the Inspector
@export_enum("common","uncommon","rare","special") var rarity: String = "common"
## The card-type badge on his tile ("none" = no badge). Only the badge: it changes no numbers.
## Bosses also look at it (Tiki-Taka switches off everyone with a defending badge), and so
## does "Repeat staff" (e.g. the Assistant Manager repeats staff with an attacking badge).
@export var badge_type: String = "none"
## Where he stands on the team sheet's whiteboard. "auto" = from his badge (goalkeeper badge =
## goalkeeper, defending = defence, attacking = attack, anything else = midfield). Set it when
## the badge would put him in the wrong place (Midfield Enforcer: defending badge, plays in
## midfield). Picture only, except that only one goalkeeper can be picked.
@export_enum("auto", "goalkeeper", "defence", "midfield", "attack") var position: String = "auto"
## Games this player can play per season. 0 = use DEFAULT_APPEARANCES
## (the dial that moves every ordinary player at once). Players only.
@export var appearances: int = 0
## What he does. Most staff need one; add a second when an effect needs a different "when".
@export var abilities: Array[Ability] = []
## Optional artwork. Empty = the tile shows his initials instead.
@export var art: Texture2D

const DEFAULT_APPEARANCES := 3
const WHEN_WORDS := {"any": "any score", "winning": "when winning", "drawing": "when drawing",
		"losing": "when losing", "not_winning": "when not winning", "not_losing": "when not losing"}

func is_player() -> bool:
	return role == "player"

func is_management() -> bool:
	return role == "management"

func max_appearances() -> int:
	return appearances if appearances > 0 else DEFAULT_APPEARANCES

## The type his badge shows ("" = no badge).
func shown_type() -> String:
	return "" if badge_type == "none" else badge_type

## His line on the pitch: "goalkeeper", "defence", "midfield" or "attack" (Position, or his badge).
func line() -> String:
	if position != "auto":
		return position
	match badge_type:
		"goalkeeper":
			return "goalkeeper"
		"defending":
			return "defence"
		"attacking":
			return "attack"
	return "midfield"

## Lines in pitch order, from the back: how squads are listed on screen.
const LINE_ORDER := ["goalkeeper", "defence", "midfield", "attack"]

## Staff listed in pitch order (keeper, defence, midfield, attack); players in the same line
## keep the order they were in. Only changes how lists are shown, never the squad itself.
static func by_position(staff: Array) -> Array:
	var sorted := []
	for line_name in LINE_ORDER:
		sorted.append_array(staff.filter(func(s): return s.line() == line_name))
	return sorted

## A keeper = a player whose line is goalkeeper. Only one can be picked for a match.
func is_keeper() -> bool:
	return is_player() and line() == "goalkeeper"

## His abilities that are switched on right now (empty slots skipped).
func active_abilities(m: MatchRules) -> Array:
	return abilities.filter(func(a): return a != null and a.is_active(m))

## The ability whose on/off state his match tile shows: the first one with a "when"
## (a minute, a score or some zones). null = always on, so no chip.
func chip_ability() -> Ability:
	for a in abilities:
		if a != null and a.has_conditions():
			return a
	return null

## The first ability that switches on at a minute (for the clock line), or null.
func timed_ability() -> Ability:
	for a in abilities:
		if a != null and a.active_from_minute > 0:
			return a
	return null

## "FROM 75'" for someone who switches on later in the match ("" if on from kick-off).
func timed_text() -> String:
	var a := timed_ability()
	return "" if a == null else "FROM %d'" % a.active_from_minute

## "any score", "when losing" … for that ability.
func when_text() -> String:
	var a := timed_ability()
	return "" if a == null else WHEN_WORDS.get(a.when_score, "")

## Dropdown for the badge, from the same list as the cards; Appearances hidden for management.
func _validate_property(property: Dictionary) -> void:
	if property.name == "badge_type":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(["none"] + CardTags.TYPES)
	elif property.name == "appearances" and role == "management":
		property.usage = PROPERTY_USAGE_NO_EDITOR
