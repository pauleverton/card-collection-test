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
## Cards taken back from the discard pile since the hand was last shown (they fly in from there).
var recalled_since_shown := 0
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
	recalled_since_shown = 0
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

## These cards from your hand to the discard pile (Square ball's picks). Returns how many went.
func discard_cards(cards: Array) -> int:
	var gone := 0
	for card in cards:
		if hand.has(card):
			hand.erase(card)
			free_cards.erase(card)
			discard_pile.append(card)
			gone += 1
	return gone

## The whole hand to the discard pile (Switch it up).
func discard_hand() -> void:
	discard_pile.append_array(hand)
	hand.clear()
	free_cards.clear()

## Take up to `count` cards back from the discard pile into your hand, newest first (Tactical Foul).
## card_type "any" = any card, otherwise only that type. `played` = the card doing it: it's just
## gone onto the discard pile itself, so it's skipped (its newest copy only). Returns how many came back.
func draw_from_discard(count: int, card_type: String, played: ActionCard = null) -> int:
	var skip := discard_pile.rfind(played) if played != null else -1
	var taken := 0
	var i := discard_pile.size() - 1
	while i >= 0 and taken < count and hand.size() < MAX_HAND_SIZE:
		var card: ActionCard = discard_pile[i]
		if i != skip and (card_type == "any" or card.card_type == card_type):
			discard_pile.remove_at(i)     ## going newest first, so `skip` (higher up) is still right
			hand.append(card)
			taken += 1
			recalled_since_shown += 1
		i -= 1
	return taken

## The card just played comes straight back from the discard pile into your hand (Keep ball).
## It goes in before any cards drawn during the same play, so the hand shows it flying in from
## the discard pile (hand_view: the first new cards are the recalled ones).
func return_played(card: ActionCard) -> bool:
	var i := discard_pile.rfind(card)
	if i < 0 or hand.size() >= MAX_HAND_SIZE:
		return false
	discard_pile.remove_at(i)
	hand.insert(hand.size() - mini(drawn_since_shown, hand.size()), card)
	recalled_since_shown += 1
	return true

## How many cards in the discard pile could be taken back ("any" or one card type).
func count_in_discard(card_type: String) -> int:
	if card_type == "any":
		return discard_pile.size()
	return discard_pile.filter(func(c): return c.card_type == card_type).size()

## How many cards came back from the discard pile since the hand was last shown, and reset it.
func take_recalled() -> int:
	var n := recalled_since_shown
	recalled_since_shown = 0
	return n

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
	recalled_since_shown = 0
	draw(count)
