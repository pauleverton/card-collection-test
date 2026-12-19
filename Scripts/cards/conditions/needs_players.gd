## The card can only be played with Count players from Line on the pitch (subs who came on count,
## the bench and a boss's victims don't), OR Count OTHER cards of Card Type in your hand
## ("same" = this card's type). Swarm: 2 defence. Double up: 1 (and 1 + Count players animate).
@tool
class_name NeedsPlayers
extends CardCondition

@export_range(1, 5) var count: int = 1
@export_enum("defence", "midfield", "attack", "goalkeeper") var line: String = "defence"
@export var card_type: String = "same"

func _validate_property(property: Dictionary) -> void:
	if property.name == "card_type":
		property.hint = PROPERTY_HINT_ENUM
		property.hint_string = ",".join(["same"] + CardTags.TYPES)

func met(_m: MatchRules, card: ActionCard) -> bool:
	var type: String = card.card_type if card_type == "same" else card_type
	var cards: int = DeckState.hand.filter(func(c): return c.card_type == type).size()
	if card.card_type == type and DeckState.hand.has(card):
		cards -= 1                                    ## the card itself doesn't count
	var players: int = RunState.active_players().filter(func(p): return p.line() == line).size()
	return cards >= count or players >= count

func why(_m: MatchRules, card: ActionCard) -> String:
	var type: String = card.card_type if card_type == "same" else card_type
	return "%s needs %s on the pitch, or %s in your hand." % [card.display_name,
			_how_many(count, MatchRules.LINE_PLAYERS.get(line, "player")),
			_how_many(count, "other %s card" % type)]

## "2 defenders", "1 other defending card".
func _how_many(n: int, thing: String) -> String:
	return "%d %s%s" % [n, thing, "" if n == 1 else "s"]
