## Throws away Count RANDOM cards from your hand to the discard pile, picked from the cards whose
## Usable When matches (Last ditch tackle: 3 "attacking" cards). You don't choose, like the Lunge.
## The card can't be played without enough of them in your hand (not counting itself).
## Happens whoever ends up with the ball, before the ball is won (order 65).
@tool
class_name ThrowAwayCards
extends CardEffect

## How many cards are thrown away.
@export_range(1, 5) var count: int = 3
## Which of the OTHER cards in your hand can be thrown away, by their own Usable When setting
## ("attacking" = cards you play going forward, whatever their Card Type; "any" = every card).
## Not when this card itself can be played: that's this card's own Usable When.
@export_enum("attacking", "defending", "any") var throw_away_cards_used_when: String = "attacking"

func stage() -> Stage:
	return Stage.AFTER

func order() -> int:
	return 65

## The cards it could throw away (never the card itself).
func candidates(card: ActionCard) -> Array:
	return DeckState.hand.filter(func(c): return c != card \
			and (throw_away_cards_used_when == "any" or c.usable_when == throw_away_cards_used_when))

func apply(_m: MatchRules, card: ActionCard, _play: Dictionary, events: Array) -> void:
	var pool := candidates(card)
	pool.shuffle()
	var gone: Array = pool.slice(0, count)
	DeckState.discard_cards(gone)
	events.append({"type": "thrown_away", "card": card.display_name,
			"cards": gone.map(func(c): return c.display_name)})

func blocker(_m: MatchRules, card: ActionCard) -> String:
	if candidates(card).size() >= count:
		return ""
	return "%s needs %d other %s cards in your hand to throw away." % [card.display_name, count, throw_away_cards_used_when]

func summary() -> Dictionary:
	return {"Throws away": count}
