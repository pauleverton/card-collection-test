## Only playable as your FIRST move after they win the ball off you (Gegenpress). Not after their
## kick-off or a clearance, and not once you've played a card, let them through or lunged.
@tool
class_name JustLostBall
extends CardCondition

func met(m: MatchRules, _card: ActionCard) -> bool:
	return not m.has_ball and m.just_lost_ball

func why(m: MatchRules, card: ActionCard) -> String:
	if m.has_ball:
		return ""
	return "%s: only straight after you lose the ball." % card.display_name
