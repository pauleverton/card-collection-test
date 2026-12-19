## Base for every check file in tests/checks/. Each function whose name starts with test_ is one
## test; tests/run_tests.gd runs them all. Helpers: ok() / warn(), fresh() for a known match
## state, card() to load a card by its path under Resources/cards.
extends Node

var runner: Node          ## set by run_tests.gd: it counts passes, failures and warnings
var current := ""         ## the test running now (for the report)

## A check that must hold. Failing it fails the run.
func ok(condition: bool, what: String) -> bool:
	runner.record(condition, "%s: %s" % [current, what])
	return condition

## Something worth knowing that doesn't fail the run (e.g. an upgrade still named like its base).
func warn(what: String) -> void:
	runner.warning("%s: %s" % [current, what])

## A card by its path under Resources/cards, without ".tres": card("starting_cards/tackle").
func card(path: String) -> ActionCard:
	return load("res://Resources/cards/%s.tres" % path)

## A known match to test in: same opponent every time (seeded), empty hand and piles, the ball
## where you say. strong = their press so high no card breaks through (the ball stays in this zone).
func fresh(zone: int, has_ball: bool, energy := 5, strong := false) -> MatchRules:
	seed(1234)
	RunState.new_run()
	LeagueState.start_season()
	RunState.picked = RunState.squad.slice(0, 3)
	RunState.start_match_day()
	var m := MatchRules.new()
	m.start()
	m.has_ball = has_ball
	m.zone = zone
	m.energy = energy
	m.stoppage = false
	m.penalty = false
	m.match_over = false
	m.just_lost_ball = false
	if strong:
		m.strength = 1000000
	if has_ball:
		m._flip_press()
	else:
		m._flip_attack()
	DeckState.hand.clear()
	DeckState.discard_pile.clear()
	DeckState.draw_pile.clear()
	DeckState.free_cards.clear()
	DeckState.drawn_since_shown = 0
	DeckState.recalled_since_shown = 0
	return m

## Card names, for readable messages.
func names(cards: Array) -> Array:
	return cards.map(func(c): return c.display_name)

## Every card file in the card folders.
func all_card_paths() -> Array:
	var found := []
	_walk("res://Resources/cards", found)
	found.sort()
	return found

func _walk(folder: String, found: Array) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".tres"):
			found.append(folder.path_join(f))
	for sub in dir.get_directories():
		_walk(folder.path_join(sub), found)
