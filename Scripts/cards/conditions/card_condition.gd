## Something that must be true for a card to be played (ActionCard.conditions). Unmet = the card
## is greyed out, and why() says why in the commentary. e.g. NeedsPlayers (Swarm, Double up),
## JustLostBall (Gegenpress).
@tool
class_name CardCondition
extends Resource

func met(_m: MatchRules, _card: ActionCard) -> bool:
	return true

## Why it isn't met, when that's worth saying ("" = just "can't be played here").
func why(_m: MatchRules, _card: ActionCard) -> String:
	return ""
