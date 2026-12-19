## Played while defending, it wins the ball where it is (Gegenpress). Like any ball won with a
## card: if you then can't play anything, it's cleared one zone upfield.
@tool
class_name WinBall
extends CardEffect

func stage() -> Stage:
	return Stage.AFTER

func order() -> int:
	return 70

func apply(m: MatchRules, card: ActionCard, play: Dictionary, events: Array) -> void:
	if play.get("had_ball", false) or m.has_ball or m.match_over:
		return
	events.append({"type": "pressed", "card": card.display_name})
	m._win_ball(events, true)

func summary() -> Dictionary:
	return {"Wins the ball": 1}
