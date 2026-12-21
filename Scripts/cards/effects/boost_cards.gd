## All your cards' values go up by Percent until you lose the ball (Gegenpress 25). Two of them
## add up. Starts only if you have the ball once the card is done.
@tool
class_name BoostCards
extends CardEffect

@export_range(5, 200, 5) var percent: int = 25

func stage() -> Stage:
	return Stage.AFTER

func order() -> int:
	return 80

func apply(m: MatchRules, card: ActionCard, _play: Dictionary, events: Array) -> void:
	if not m.has_ball or m.match_over:
		return
	m.possession_boost += percent
	events.append({"type": "boost_until_lost", "card": card.display_name, "percent": m.possession_boost})

func needs_next_card() -> bool:
	return true

func summary() -> Dictionary:
	return {"Boost %": percent}
