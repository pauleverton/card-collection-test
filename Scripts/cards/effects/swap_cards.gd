## Pick up to Up To OTHER cards in your hand (you can pick none): they go to the discard pile and
## you draw that many (Square ball 2). The match screen asks you to pick before it's played.
@tool
class_name SwapCards
extends CardEffect

@export_range(1, 5) var up_to: int = 2

func order() -> int:
	return 10

func apply(_m: MatchRules, card: ActionCard, play: Dictionary, events: Array) -> void:
	var picked: Array = play.get("picked", [])
	var swapped: int = DeckState.discard_cards(picked.slice(0, up_to))
	DeckState.draw(swapped)
	events.append({"type": "swap", "card": card.display_name, "swapped": swapped})

func pointless(_m: MatchRules, _card: ActionCard) -> bool:
	return DeckState.hand.size() <= 1          ## nothing else in your hand to swap

func summary() -> Dictionary:
	return {"Swaps": up_to}
