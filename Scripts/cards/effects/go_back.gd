## The ball goes back Zones towards your own goal, and the build-up starts again from empty
## against that zone's press (Check back 1). Only while you keep the ball.
@tool
class_name GoBack
extends CardEffect

@export_range(1, 2) var zones: int = 1

func order() -> int:
	return 20

func apply(m: MatchRules, card: ActionCard, _play: Dictionary, events: Array) -> void:
	if not m.has_ball:
		return
	m.zone = maxi(m.zone - zones, 0)
	m._flip_press()
	events.append({"type": "went_back", "card": card.display_name, "zone": MatchRules.ZONE_NAMES[m.zone], "index": m.zone})

func blocker(m: MatchRules, card: ActionCard) -> String:
	if m.zone < zones:
		return "%s: you're already back in your own box." % card.display_name
	return ""

func summary() -> Dictionary:
	return {"Goes back": zones}
