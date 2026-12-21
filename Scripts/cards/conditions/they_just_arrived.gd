## Only playable on your FIRST move after they move into a new zone, before they settle (Intercept).
## Not after they win the ball off you (that's Gegenpress), a kick-off or a clearance, and not
## once you've played a card, lunged or let them through in that zone. Which zones: the card's
## Play Zones (Intercept: your half and your box).
@tool
class_name TheyJustArrived
extends CardCondition

func met(m: MatchRules, _card: ActionCard) -> bool:
	return not m.has_ball and m.they_just_arrived

func why(m: MatchRules, card: ActionCard) -> String:
	if m.has_ball:
		return ""
	return "%s: only as they move into a zone." % card.display_name
