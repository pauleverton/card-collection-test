## Saves what the game does NOW as the baseline the match checks compare with. Run it (open
## tests/update_baselines.tscn, F6) only after a change you MEANT (a new rule, a new card, a card's
## numbers), once tests/run_tests.tscn has shown nothing else changed. Commit the baseline files
## with the change, so the next chat compares against it.
extends Control

func _ready() -> void:
	var label := Label.new()
	label.position = Vector2(40, 40)
	label.add_theme_font_size_override("font_size", 28)
	add_child(label)
	var matches: Node = load("res://tests/checks/check_4_matches.gd").new()
	add_child(matches)
	var lines := []
	for deck in ["starting_deck", "every_card"]:
		var result: PackedStringArray = matches.play(deck)
		var f := FileAccess.open(matches.BASELINE % deck, FileAccess.WRITE)
		f.store_string("\n".join(result) + "\n")
		f.close()
		lines.append("Saved %s: %d matches, total %s" % [deck, result.size(), matches._total(result)])
		print(lines.back())
	label.text = "\n".join(lines)
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
