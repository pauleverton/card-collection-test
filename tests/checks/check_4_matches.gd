## The same seeded matches as last time, compared with the saved baseline (tests/baseline/).
## Each match is played by a simple test player (first playable card; Square ball swaps one card)
## and boiled down to its score and a fingerprint of every event in it. Identical = no change in
## how the game plays. Different = something changed: fine if you meant it (a rule or a card's
## numbers), then save the new baseline (tests/update_baselines.tscn, F6). Two decks: the
## starting deck, and the starting deck + one of every other card (so new cards are covered).
## The full log of this run goes to user://test_logs/ for comparing.
extends "res://tests/test_case.gd"

const MATCHES := 300
const BASELINE := "res://tests/baseline/matches_%s.txt"

func test_starting_deck() -> void:
	_compare("starting_deck", play("starting_deck"))

func test_every_card() -> void:
	_compare("every_card", play("every_card"))

## Play the matches; returns one line per match: "seed goals-against fingerprint".
func play(deck: String) -> PackedStringArray:
	var extra := []
	if deck == "every_card":
		for path: String in all_card_paths():
			if not path.contains("/starting_cards/"):
				extra.append(load(path))
	var lines := PackedStringArray()
	var log := FileAccess.open("user://test_logs/matches_%s.txt" % deck, FileAccess.WRITE) if _log_folder() else null
	for s in MATCHES:
		seed(s)
		RunState.new_run()
		LeagueState.start_season()
		RunState.deck += extra
		RunState.picked = RunState.squad.slice(0, 3)
		RunState.start_match_day()
		DeckState.start_match(RunState.deck)
		var m := MatchRules.new()
		m.start()
		var events := [str(m.check_kick_off())]
		var steps := 0
		while not m.match_over and steps < 600:
			steps += 1
			var ev: Array = []
			var played := false
			if not m.penalty:
				for c in DeckState.hand.duplicate():
					if m.can_afford(c) and m.can_play_here(c):
						var picks: Array = DeckState.hand.filter(func(x): return x != c).slice(0, 1) if c.swap_limit() > 0 else []
						ev = m.play(c, picks)
						played = true
						break
			if not played:
				if m.penalty:
					ev = m.take_penalty()
				elif m.has_ball and m.in_their_box():
					ev = m.take_shot()
				else:
					ev = m.let_them_through()
			events.append(str(ev))
		var text := "\n".join(events)
		if log:
			log.store_line("=== match %d: %d-%d" % [s, m.goals, m.conceded])
			log.store_line(text)
		lines.append("%d %d-%d %s" % [s, m.goals, m.conceded, text.md5_text().substr(0, 10)])
	return lines

func _compare(deck: String, now: PackedStringArray) -> void:
	var path := BASELINE % deck
	if not FileAccess.file_exists(path):
		ok(false, "%s: no baseline yet: run tests/update_baselines.tscn once" % deck)
		return
	var before := FileAccess.get_file_as_string(path).strip_edges().split("\n")
	var changed := []
	for i in mini(before.size(), now.size()):
		if before[i] != now[i]:
			changed.append(i)
	var same := changed.is_empty() and before.size() == now.size()
	var detail := ""
	if not same:
		var shown := changed.slice(0, 3).map(func(i): return _change(i, before[i], now[i]))
		detail = ". %d of %d matches changed (%s). Total %s → %s. Meant it? Run tests/update_baselines.tscn" % [
				changed.size(), now.size(), ", ".join(shown), _total(before), _total(now)]
	ok(same, "%s: %d matches identical to the baseline%s" % [deck, now.size(), detail])

## "match 4: 1-1 → 2-1", or "match 4: same score, different events".
func _change(i: int, was: String, now: String) -> String:
	var a := was.split(" ")[1]
	var b := now.split(" ")[1]
	return "match %d: %s" % [i, "same score, different events" if a == b else "%s → %s" % [a, b]]

func _total(lines) -> String:
	var gf := 0
	var ga := 0
	for line in lines:
		var score: PackedStringArray = line.split(" ")[1].split("-")
		gf += int(score[0])
		ga += int(score[1])
	return "%d-%d" % [gf, ga]

func _log_folder() -> bool:
	return DirAccess.make_dir_recursive_absolute("user://test_logs") == OK
