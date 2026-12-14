extends Control
## The hub: "the week" between matches. The league table and your fixtures on the left;
## on the right, this week's choice as two big buttons:
##   TRAIN (pay, then do this week's one activity at the training ground, then back here)
##   REST & GO TO MATCH (free: a random player who has played gets +1 game this season)
## Under them, a slim FORFEIT bar: lose this match 0-3 and take this week's reward instead
## (once a season, never against the favourites); a second click confirms.
## After training, the bottom button just says "Go to match". The team sheet has no way back.
## Everything is built in code; the scene is just this root node.

const LEAGUE_TABLE := preload("res://Scenes/league_table_view.tscn")
const FIXTURES_VIEW := preload("res://Scenes/fixtures_view.tscn")
const TEAM_NAME_SIZE := 56       ## your team name in the header...
const TEAM_NAME_MIN_SIZE := 34   ## ...shrinks to fit, down to this
const TRAINING_SCENE := "res://Scenes/training_ground_screen.tscn"
const TEAM_SHEET_SCENE := "res://Scenes/team_sheet_screen.tscn"
const BACKGROUND := Color("0f1a14")
const GOLD := Color("f2c14e")
const GREY := Color("9fb09f")
const WHITE := Color("edefe9")
const WARN := Color("e8a05e")
const PANEL := Color("16261b")
const PANEL_EDGE := Color("2b4232")
const TRAIN_FILL := Color("1b3524")
const TRAIN_EDGE := Color("3e6b4a")
const REST_FILL := Color("142338")
const REST_EDGE := Color("7fb3ff")
const REST_TEXT := Color("a9c3e8")
const DISABLED := Color(1, 1, 1, 0.5)
const FORFEIT_FILL := Color("2a1a14")
const FORFEIT_EDGE := Color("8a5a3c")
const RED := Color("8b1e1e")
const MAIN_MENU_SCENE := "res://Scenes/main_menu.tscn"
var _forfeit_armed := false               ## first click done: the next one forfeits
var _forfeit_words: Label
const ACTIVITIES := {
	"new_card": ["New card", "Pick one of %d new cards for your deck." % RunState.TRAINING_NEW_CARDS],
	"upgrade": ["Upgrade a card", "Pick one card in your deck and improve it."],
	"cut": ["Remove a card", "Take one card out of your deck for good."],
	"duplicate": ["Duplicate a card", "Pick one card in your deck and add a copy."]}

func _ready() -> void:
	SaveState.save_run(scene_file_path)   ## arriving here is a safe point: Continue comes back to this screen
	var background := ColorRect.new()
	background.color = BACKGROUND
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 56)
	margin.add_theme_constant_override("margin_right", 56)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 24)
	margin.add_child(page)

	## Header: league and week, your team, the next opponent, coins.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 24)
	page.add_child(header)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var top_line := HBoxContainer.new()
	top_line.add_theme_constant_override("separation", 24)
	top_line.add_child(_label("%s  ·  WEEK %d OF %d" % [LeagueState.current_tournament_name().to_upper(),
			LeagueState.matches_played + 1, LeagueState.matches_per_season()], 20, GREY))
	if DevEditor.available():                ## test builds only, on the small line so it takes no room
		var dev := DevEditor.dev_button("DEV: Test editor", func(): DevEditor.open_run_editor(self))
		dev.custom_minimum_size.y = 0
		top_line.add_child(dev)
	titles.add_child(top_line)
	var team := _label(LeagueState.your_name().to_upper(), TEAM_NAME_SIZE, GOLD)
	titles.add_child(team)
	header.add_child(titles)
	var next := _label("NEXT:  " + LeagueState.next_opponent_label(), 24, WHITE)
	next.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(next)
	var coins := _panel(Color("1e2a22"), GOLD, 2, 10)
	coins.size_flags_vertical = Control.SIZE_SHRINK_END
	coins.add_child(_label("%d coins" % CoinState.coins, 32, GOLD))
	header.add_child(coins)
	## A long team name shrinks to fit, so it can never push the coins (and the page) off the screen.
	var room := get_viewport_rect().size.x - 56 * 2 - 24 * 2 \
			- next.get_combined_minimum_size().x - coins.get_combined_minimum_size().x
	_fit(team, room)

	var main := HBoxContainer.new()
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 40)
	page.add_child(main)

	## Left: the league table and your fixtures.
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 760
	left.add_theme_constant_override("separation", 22)
	main.add_child(left)
	var table_panel := _panel(PANEL, PANEL_EDGE, 1, 18)
	table_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var table_box := VBoxContainer.new()
	table_box.add_theme_constant_override("separation", 10)
	table_box.add_child(_label("LEAGUE TABLE", 20, GREY))
	table_box.add_child(LEAGUE_TABLE.instantiate())
	table_panel.add_child(table_box)
	left.add_child(table_panel)
	var fixtures_panel := _panel(PANEL, PANEL_EDGE, 1, 18)
	fixtures_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	fixtures_panel.add_child(FIXTURES_VIEW.instantiate())    ## has its own "YOUR FIXTURES" title
	left.add_child(fixtures_panel)

	## Right: this week, as two big buttons sharing the height.
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 20)
	main.add_child(right)
	right.add_child(_train_button())
	right.add_child(_match_button())
	right.add_child(_forfeit_button())
	DeckTab.add_to(self)

## Top: go to training (activity, what it does, cost) — or "trained" once done.
func _train_button() -> Button:
	var info: Array = ACTIVITIES.get(RunState.training_activity, ["Training", ""])
	var trained := RunState.week_choice == "train"
	var button := _big_button(TRAIN_FILL, TRAIN_EDGE)
	var box := _inner(button)
	if trained:
		box.add_child(_label("TRAINED THIS WEEK", 20, GREY))
		box.add_child(_label(info[0].to_upper() + "  ✓", 52, WHITE))
		button.disabled = true
	else:
		box.add_child(_label("GO TO TRAINING", 20, GREY))
		box.add_child(_label(info[0].to_upper(), 56, WHITE))
		box.add_child(_label(info[1], 20, Color("b9c4b8")))
		box.add_child(_spacer())
		box.add_child(_label("%d coins" % RunState.TRAINING_COST, 40, GOLD))
		var reason := RunState.training_blocked_reason()
		if reason == "" and not CoinState.can_afford(RunState.TRAINING_COST):
			reason = "Not enough coins to train."
		if reason != "":
			box.add_child(_label(reason, 20, WARN))
			button.disabled = true
		button.pressed.connect(_train)
	if button.disabled:
		button.modulate = DISABLED
	_ignore_mouse(button)
	return button

## Bottom: rest and go to the match — or just "Go to match" after training.
func _match_button() -> Button:
	var button := _big_button(REST_FILL, REST_EDGE)
	var box := _inner(button)
	if RunState.week_choice == "train":
		box.add_child(_label("NEXT: TEAM SHEET", 20, REST_TEXT))
		box.add_child(_label("GO TO MATCH", 56, WHITE))
		box.add_child(_label("vs " + LeagueState.next_opponent_label(), 22, REST_TEXT))
	else:
		box.add_child(_label("SKIP TRAINING", 20, REST_TEXT))
		box.add_child(_label("REST & GO TO MATCH", 56, WHITE))
		box.add_child(_label("Rest day: a random player who's played this season gets +1 game.", 20, REST_TEXT))
	button.pressed.connect(_to_team_sheet)
	_ignore_mouse(button)
	return button

## Bottom, slim: forfeit this week's match for a reward you can see before deciding.
func _forfeit_button() -> Button:
	var button := _big_button(FORFEIT_FILL, FORFEIT_EDGE)
	button.size_flags_vertical = Control.SIZE_FILL
	button.custom_minimum_size.y = 130
	var box := _inner(button)
	box.add_theme_constant_override("separation", 4)
	var opponent := LeagueState.next_opponent()
	box.add_child(_label("FORFEIT  ·  LOSE %d-%d%s" % [RunState.FORFEIT_SCORE.x, RunState.FORFEIT_SCORE.y,
			"" if opponent == null else " TO " + opponent.team_name.to_upper()], 20, WARN))
	var reason := RunState.forfeit_blocker()
	_forfeit_words = _label(reason if reason != "" else \
			RunState.forfeit_reward_text(RunState.current_forfeit_reward()), 26, WHITE)
	box.add_child(_forfeit_words)
	if reason != "":
		button.disabled = true
		button.modulate = DISABLED
	button.pressed.connect(_forfeit)
	_ignore_mouse(button)
	return button

## First click: ask to be sure (it can't be undone). Second click: forfeit.
func _forfeit() -> void:
	if not _forfeit_armed:
		_forfeit_armed = true
		_forfeit_words.text = "Click again to forfeit (can't be undone)"
		_forfeit_words.add_theme_color_override("font_color", WARN)
		return
	var opponent := LeagueState.next_opponent()
	var opponent_name := opponent.team_name if opponent != null else "Them"
	var got := RunState.give_forfeit_reward()
	var was_final := LeagueState.is_final_tournament()
	var tournament := LeagueState.current_tournament_name()
	var score := RunState.FORFEIT_SCORE
	var outcome := LeagueState.record_match_result(score.x, score.y, "loss")
	var run_over := RunState.run_over_after(outcome, was_final)
	var next_screen := ""
	if not run_over:
		next_screen = RunState.after_match(outcome, false, score.x, score.y, opponent_name)
	_show_forfeit_result(opponent_name, got, outcome, tournament, run_over, next_screen)

## Like the match's full-time panel: the score, what you got, the round's results and the table.
func _show_forfeit_result(opponent_name: String, got: String, outcome: Dictionary, tournament: String,
		run_over: bool, next_screen: String) -> void:
	var overlay := ColorRect.new()
	overlay.color = RED if run_over else Color(0.1, 0.1, 0.1)
	add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   ## also blocks clicks underneath
	var centre := CenterContainer.new()
	overlay.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	column.custom_minimum_size.x = 1000
	centre.add_child(column)
	var score := RunState.FORFEIT_SCORE
	column.add_child(_centred(_label("FORFEITED: %s %d - %d %s" % [LeagueState.your_name(), score.x,
			score.y, opponent_name], 40, WHITE)))
	column.add_child(_centred(_label(got, 28, GOLD)))
	var place := _ordinal(outcome["position"])
	if outcome["out_of_reach"]:
		column.add_child(_centred(_label("You can't finish top any more (%s with %d pts). RUN OVER." \
				% [place, outcome["final_points"]], 28, WHITE)))
	elif outcome["season_ended"] and not outcome["promoted"]:
		column.add_child(_centred(_label("Season over: finished %s with %d pts. Only 1st goes up. RUN OVER." \
				% [place, outcome["final_points"]], 28, WHITE)))
	elif outcome["season_ended"]:
		column.add_child(_centred(_label("CHAMPIONS! Promoted from %s with %d pts!" \
				% [tournament, outcome["final_points"]], 28, GOLD)))
	for r in outcome["results"]:
		if not r["yours"]:
			column.add_child(_centred(_label("%s %d - %d %s" % [r["home"], r["home_goals"],
					r["away_goals"], r["away"]], 24, GREY)))
	var table_view = LEAGUE_TABLE.instantiate()
	column.add_child(table_view)
	table_view.refresh(outcome["standings"])
	var go := Button.new()
	go.text = "Start a new run" if run_over else "Continue"
	go.custom_minimum_size.y = 64
	go.add_theme_font_size_override("font_size", 28)
	go.focus_mode = Control.FOCUS_NONE
	UiStyle.primary(go)
	column.add_child(go)
	go.pressed.connect(func():
		if run_over:
			RunState.start_with_team_name = true     ## the menu opens the name box straight away
			get_tree().change_scene_to_file(MAIN_MENU_SCENE)
		else:
			get_tree().change_scene_to_file(next_screen))

func _centred(label: Label) -> Label:
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return label

func _ordinal(n: int) -> String:
	match n:
		1: return "1st"
		2: return "2nd"
		3: return "3rd"
	return "%dth" % n

func _train() -> void:
	CoinState.deduct_coins(RunState.TRAINING_COST)
	RunState.week_choice = "train"
	get_tree().change_scene_to_file(TRAINING_SCENE)

## Off to the team sheet (no way back). If you didn't train this week, it's a rest day.
func _to_team_sheet() -> void:
	if RunState.week_choice == "":
		RunState.week_choice = "rest"
		var p := RunState.rest_day()
		if p != null:
			RunState.rest_message = "Rest day: %s +1 game" % p.display_name
		else:
			RunState.rest_message = "Rest day: everyone's fresh"
	get_tree().change_scene_to_file(TEAM_SHEET_SCENE)

# ---------- Helpers ----------

## A big button that shares the column's height with the other one.
func _big_button(fill: Color, edge: Color) -> Button:
	var button := Button.new()
	button.size_flags_vertical = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = fill.lightened(0.08) if state == "hover" else fill
		style.border_color = GOLD if state == "hover" else edge
		style.set_border_width_all(3 if state == "hover" else 2)
		style.set_corner_radius_all(14)
		button.add_theme_stylebox_override(state, style)
	return button

## A padded column inside a big button.
func _inner(button: Button) -> VBoxContainer:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 28)
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	margin.add_child(box)
	return box

func _spacer() -> Control:
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return spacer

func _panel(fill: Color, edge: Color, edge_width: int, padding: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(edge_width)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel", style)
	return panel

## Shrink a label's font until it fits the width (down to TEAM_NAME_MIN_SIZE, then "…").
func _fit(label: Label, width: float) -> void:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	while font_size > TEAM_NAME_MIN_SIZE \
			and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 2
	label.add_theme_font_size_override("font_size", font_size)
	label.clip_text = true                                  ## still too long: cut with "…"
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

func _label(text: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	return label

## Clicks go to the button, not the pieces inside it.
func _ignore_mouse(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(child)
