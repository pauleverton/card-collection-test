## Playing it takes Times as many minutes as a normal action (Time wasting 2).
@tool
class_name TakesLonger
extends CardEffect

@export_range(1.0, 5.0, 0.5) var times: float = 2.0

func stage() -> Stage:
	return Stage.AFTER

func order() -> int:
	return 90

func apply(m: MatchRules, card: ActionCard, _play: Dictionary, events: Array) -> void:
	if times <= 1.0:
		return
	var extra := roundi(ClockRules.minutes_per_action(m) * (times - 1.0))
	m._extra_minutes += extra
	events.append({"type": "time_wasted", "card": card.display_name, "minutes": extra})

func summary() -> Dictionary:
	return {"Time used": times}
