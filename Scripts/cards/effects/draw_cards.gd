## Draw cards from the draw pile when it's played (Retain 2, Dribble 1, Check back 3).
## Free Until Played: each card drawn costs 0 until you play it (One-Two's return pass); those
## aren't drawn if the play gave away a penalty.
@tool
class_name DrawCards
extends CardEffect

@export_range(0, 10) var count: int = 1
@export var free_until_played: bool = false

func order() -> int:
	return 60

func apply(m: MatchRules, _card: ActionCard, play: Dictionary, events: Array) -> void:
	if free_until_played:
		if m.penalty:
			return                       ## fouled: the ball never came back
		for i in count:
			var drawn: ActionCard = DeckState.draw_free()
			if drawn != null:
				events.append({"type": "drew_free", "card": drawn.display_name})
		return
	DeckState.draw(count)
	play["boost_event"] = true
	play["drew"] = play.get("drew", 0) + count

func summary() -> Dictionary:
	return {"Free draws" if free_until_played else "Draws": count}
