## Take cards back from your discard pile into your hand, newest first (Tactical Foul 2).
## Card Type: "any", or only that type (Tactical Foul+: defending). Never the card itself.
@tool
class_name TakeFromDiscard
extends CardEffect

@export_range(0, 5) var count: int = 2
@export var card_type: String = "any"

func _validate_property(property: Dictionary) -> void:
	if property.name == "card_type":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(["any"] + CardTags.TYPES)

func order() -> int:
	return 50

func apply(_m: MatchRules, card: ActionCard, play: Dictionary, _events: Array) -> void:
	play["boost_event"] = true
	play["recalled"] = play.get("recalled", 0) + DeckState.draw_from_discard(count, card_type, card)
	play["recall_type"] = card_type

func pointless(_m: MatchRules, _card: ActionCard) -> bool:
	return DeckState.count_in_discard(card_type) == 0

func why_pointless(_m: MatchRules, card: ActionCard) -> String:
	if card_type == "any":
		return "%s: nothing in your discard pile to bring back." % card.display_name
	return "%s: no %s cards in your discard pile to bring back." % [card.display_name, card_type]

func summary() -> Dictionary:
	return {"From the discard pile": count}
