# action_card.gd — what an action card IS (tag, cost, value…). One .tres per card in Resources/cards.
# What it DOES beyond its tag is its list of Effects (Scripts/cards/effects/), and what it needs
# before it can be played is its list of Conditions (Scripts/cards/conditions/).
@tool
class_name ActionCard
extends Resource

@export var display_name: String
@export_multiline var description: String
@export var card_type: String = ""
@export var tag: String = "pass"
@export_enum("common","uncommon","rare","special") var card_rarity:String="common"
@export var base_value: int = 10
@export var energy_cost: int = 1
@export var upgrades_to: ActionCard
## When this card can be played at all.
@export_enum("any", "attacking", "defending") var usable_when: String = "any"
## Zones this card can be played in. None ticked = it can't be played anywhere.
@export_flags("Your box", "Your half", "Midfield", "Their half", "Their box") var play_zones: int = 0
## Chance (0–1): Long Shot's goal, Lump it!'s hold-up. Read by those tags.
@export_range(0.0, 1.0, 0.01) var chance: float = 0.0
## How many copies go in the starting deck. Only read for cards in the starting_cards folder.
@export_range(0, 10) var starting_copies: int = 1
## How many copies you get when you win or pick this card (reward, training). Nutmeg: 4.
@export_range(1, 10) var copies_when_added: int = 1
## Optional artwork. Empty = the card face simply leaves it out.
@export var art: Texture2D
## What else it does when played: Add Element, then pick one (GainEnergy, DrawCards, WinBall...).
## The order doesn't matter: each kind of effect has its own place in a play.
@export var effects: Array[CardEffect] = []
## What must be true before it can be played (NeedsPlayers, JustLostBall). All of them.
@export var conditions: Array[CardCondition] = []



## Turns tag and card_type into dropdowns built from CardTags, so there's only one list.
func _validate_property(property: Dictionary) -> void:
	if property.name == "tag":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(CardTags.TAGS)
	elif property.name == "card_type":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(CardTags.TYPES)

func can_upgrade() -> bool:
	return upgrades_to != null

## Its first effect of this kind, or null: card.effect(SwapCards).
func effect(kind: Script) -> CardEffect:
	for e in effects:
		if e != null and e.get_script() == kind:
			return e
	return null

## How many cards it lets you swap (Square ball 2; 0 = it isn't a swap card).
func swap_limit() -> int:
	var e := effect(SwapCards)
	return e.up_to if e != null else 0

## How many players its NeedsPlayers condition asks for (Double up 1; 0 = none).
func players_needed() -> int:
	for c in conditions:
		if c is NeedsPlayers:
			return c.count
	return 0

## Everything its effects add up to, for training's "what an upgrade changes".
func effect_summary() -> Dictionary:
	var total := {}
	for e in effects:
		if e == null:
			continue
		var s: Dictionary = e.summary()
		for key in s:
			total[key] = total.get(key, 0) + s[key]
	return total
