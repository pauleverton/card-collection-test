## One thing a card does when it's played. A card has a LIST of these (ActionCard.effects), added
## in the Inspector: Add Element, then pick one (GainEnergy, DrawCards, WinBall...). Each one
## only shows its own settings. The card's tag still does its main job (a pass builds, a tackle
## holds); effects are everything extra. A new behaviour = a new small effect file here.
@tool
class_name CardEffect
extends Resource

## When it happens. SAME_POSSESSION (most): only if the ball hasn't changed hands during the card
## (a new possession starts with fresh energy and its own draw anyway). AFTER: once the card is
## done, whoever has the ball (winning the ball, boosts that last until you lose it, time).
enum Stage { SAME_POSSESSION, AFTER }

func stage() -> Stage:
	return Stage.SAME_POSSESSION

## Order within a play, lowest first. Fixed per kind of effect, so the order you add them on a
## card never matters: swap 10, go back 20, (Keep ball's return 30), energy 40, from the discard
## pile 50, draws 60, win the ball 70, until-lost boosts 80, time 90.
func order() -> int:
	return 50

## Do it. `play` is shared by every effect of this card: {"picked": [...], "had_ball": bool},
## and effects leave notes in it for the combined energy / draw line ("boost_event", "drew"...).
func apply(_m: MatchRules, _card: ActionCard, _play: Dictionary, _events: Array) -> void:
	pass

## Something that stops the card being played at all right now ("" = nothing).
## e.g. Check back in your own box: "you're already back in your own box."
func blocker(_m: MatchRules, _card: ActionCard) -> String:
	return ""

## Does this effect only help if you can play another card after it, while you keep the ball?
## (Energy, Keep ball's return, a boost until you lose it.) A retain card made only of these is
## greyed out when attacking with nothing to follow it, so you keep it instead of wasting it.
func needs_next_card() -> bool:
	return false

## Energy it gives when played (counted when checking what you could play after the card).
func energy_given() -> int:
	return 0

## Would this effect do nothing right now? A retain card (one that's only its effects) is greyed
## out when ALL its effects would do nothing: Tactical Foul with an empty discard pile.
func pointless(_m: MatchRules, _card: ActionCard) -> bool:
	return false

## Why it would do nothing, when that's worth saying ("" = just "can't be played here").
func why_pointless(_m: MatchRules, _card: ActionCard) -> String:
	return ""

## What it adds up to, for training's "what an upgrade changes" ({"Draws": 2}). Same key on two
## effects = added together.
func summary() -> Dictionary:
	return {}
