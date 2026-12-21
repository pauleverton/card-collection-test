## The next Count cards of Card Type you play come back to your hand instead of the discard pile,
## until you lose the ball (Keep ball: 3 move cards).
@tool
class_name ReturnCards
extends CardEffect

@export_range(1, 5) var count: int = 3
@export var card_type: String = "move"

func _validate_property(property: Dictionary) -> void:
	if property.name == "card_type":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(CardTags.TYPES)

func stage() -> Stage:
	return Stage.AFTER

func order() -> int:
	return 81

func apply(m: MatchRules, card: ActionCard, _play: Dictionary, events: Array) -> void:
	if not m.has_ball or m.match_over:
		return
	m.keep_left += count
	m.keep_type = card_type
	events.append({"type": "keep_ball", "card": card.display_name, "left": m.keep_left, "kind": m.keep_type})

func needs_next_card() -> bool:
	return true

func summary() -> Dictionary:
	return {"Cards back to hand": count}
