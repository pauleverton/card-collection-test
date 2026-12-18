# action_card.gd — what an action card IS (tag, cost, value…). One .tres per card in Resources/cards.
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
@export var draw_count: int = 0
@export var energy_boost: int = 0
## Chance (0–1) that this card scores outright, for long-range shots.
@export_range(0.0, 1.0, 0.01) var chance: float = 0.0
## How many copies go in the starting deck. Only read for cards in the starting_cards folder.
@export_range(0, 10) var starting_copies: int = 1
## How many copies you get when you win or pick this card (reward, training). Nutmeg: 4.
@export_range(1, 10) var copies_when_added: int = 1
## Optional artwork. Empty = the card face simply leaves it out.
@export var art: Texture2D
@export_group("Needs players")
## The card can only be played with this many players from Needs Line on the pitch (subs who
## came on count, the bench doesn't), OR this many OTHER cards of Needs Card Type in your hand.
## 0 = no condition. Swarm: 2 (defence), Double up: 1.
@export_range(0, 5) var needs_count: int = 0
@export_enum("defence", "midfield", "attack", "goalkeeper") var needs_line: String = "defence"
## Which cards in your hand count: "same" = the same type as this card.
@export var needs_card_type: String = "same"
@export_group("From the discard pile")
## Cards you take back from your discard pile when you play it, newest first (Tactical Foul: 2).
## Like Draw Count: only while the ball hasn't changed hands. 0 = none.
@export_range(0, 5) var discard_draw_count: int = 0
## Which cards it takes back: "any", or only cards of this type (Tactical Foul+: defending).
@export var discard_draw_type: String = "any"
@export_group("Hand and ball")
## Pick up to this many OTHER cards in your hand to discard, then draw that many (Square ball: 2).
## You can pick none. Like Draw Count: only while the ball hasn't changed hands. 0 = no picking.
@export_range(0, 5) var swap_up_to: int = 0
## Takes the ball back this many zones, towards your own goal, with an empty build-up bar there
## (Check back: 1). Only while you keep the ball; greyed out if there's no room to go back. 0 = none.
@export_range(0, 2) var goes_back_zones: int = 0


## Turns tag and card_type into dropdowns built from CardTags, so there's only one list.
func _validate_property(property: Dictionary) -> void:
	if property.name == "tag":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(CardTags.TAGS)
	elif property.name == "card_type":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(CardTags.TYPES)
	elif property.name == "needs_card_type":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(["same"] + CardTags.TYPES)
	elif property.name == "discard_draw_type":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(["any"] + CardTags.TYPES)

func can_upgrade() -> bool:
	return upgrades_to != null
