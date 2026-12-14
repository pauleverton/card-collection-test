## DeckState: the draw pile, hand and discard pile DURING ONE MATCH.
## Rebuilt at every kick-off from RunState.deck (the cards you own for the whole run).
extends Node
	
var draw_pile: Array = []
var hand: Array = []
var discard_pile: Array = []

const MAX_HAND_SIZE := 10

## For the screen: how many cards were drawn since the hand was last shown,
## and whether the discard pile got shuffled back into the draw pile.
## The match screen reads these with take_new_draws() / take_reshuffled(), which reset them.
var drawn_since_shown := 0
var reshuffled := false
## Cards in your hand that cost 0 until you play them (drawn by One-Two). A card here once =
## one free play of it (with two copies in hand, whichever you play first is the free one).
var free_cards: Array = []

func start_match(deck: Array) -> void:
	draw_pile = deck.duplicate()
	draw_pile.shuffle()
	hand.clear()
	discard_pile.clear()
	free_cards.clear()
	drawn_since_shown = 0
	reshuffled = false

func draw(count: int) -> void:
	for i in count:
		if hand.size() >= MAX_HAND_SIZE:
			return
		if draw_pile.is_empty():
			if not discard_pile.is_empty():
				reshuffled = true
			draw_pile = discard_pile.duplicate()
			discard_pile.clear()
			draw_pile.shuffle()
		if draw_pile.is_empty():
			return
		hand.append(draw_pile.pop_back())
		drawn_since_shown += 1     ## always added to the END of the hand

func play(card: ActionCard) -> void:
	hand.erase(card)
	free_cards.erase(card)     ## a free card is free once
	discard_pile.append(card)

## The energy this card costs now: 0 if One-Two made it free, otherwise its own cost.
func cost_of(card: ActionCard) -> int:
	return 0 if free_cards.has(card) else card.energy_cost

## Draw one card that costs 0 until it's played (One-Two). Returns it (null if nothing to draw).
func draw_free() -> ActionCard:
	var before := hand.size()
	draw(1)
	if hand.size() == before:
		return null
	free_cards.append(hand.back())
	return hand.back()

## The whole hand to the discard pile (Switch it up).
func discard_hand() -> void:
	discard_pile.append_array(hand)
	hand.clear()
	free_cards.clear()

## Not used yet: kept for a planned "recall" card or player (last discarded card back to hand).
func recall_last_discarded() -> ActionCard:
	if discard_pile.is_empty():
		push_warning("recall: discard pile is empty")
		return null
	var card = discard_pile.pop_back()
	hand.append(card)
	return card

## How many new cards are waiting to be animated in, and reset the count.
func take_new_draws() -> int:
	var n := drawn_since_shown
	drawn_since_shown = 0
	return n

## True once after the discard pile was shuffled back in.
func take_reshuffled() -> bool:
	var r := reshuffled
	reshuffled = false
	return r

## Kick-off redeal: the whole hand goes back into the draw pile, shuffle, deal again.
func redeal(count: int) -> void:
	draw_pile.append_array(hand)
	hand.clear()
	draw_pile.shuffle()
	drawn_since_shown = 0
	draw(count)
