class_name DevEditor
extends Control
## TEST ONLY (shown in test builds, never in a finished game): change your run to test things.
##   open_run_editor(screen)   from the hub: your deck (+ / − any card in the game), your squad
##                             (add / remove any player or management, the usual limits apply,
##                             and refill everyone's games), this week's training (the activity,
##                             and which cards a new-card week offers) and the league (jump to any).
##   open_hand_editor(screen, on_close)   in a match: put any card straight into your hand.
## Changes are saved by the screen when it reloads (the hub saves on arrival).

const CARD_UI := preload("res://Scenes/action_card_view.tscn")
const CARD_SCRIPT := preload("res://Scripts/cards/action_card_view.gd")
## Every card in the game, upgrades included.
const CARD_FOLDERS := ["res://Resources/cards/starting_cards/", "res://Resources/cards/cards_to_buy/",
		"res://Resources/cards/starting_card_upgrades/", "res://Resources/cards/cards_to_buy_upgrades/",
		"res://Resources/cards/2nd upgrades/"]
const PANEL_RECT := Rect2(60, 40, 1800, 1000)
const CARD_FACTOR := 0.5
const GREY := Color("9fb09f")
const WHITE := Color("edefe9")
const GOLD := Color("f2c14e")
const TRAINING_NAMES := {"new_card": "New card", "upgrade": "Upgrade", "cut": "Cut", "duplicate": "Duplicate"}

var _mode := ""                ## "run" (hub) or "hand" (match)
var _tab := "deck"
var _body: VBoxContainer
var _title: Label
var _on_close: Callable

## Is the test editor allowed here? (Test builds only, like the other DEV buttons.)
static func available() -> bool:
	return OS.is_debug_build()

## A faded "DEV: …" button, so it's obviously not part of the game.
static func dev_button(words: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = words
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, 44)
	button.modulate = Color(1, 1, 1, 0.6)
	button.pressed.connect(action)
	return button

## From the hub: your deck and squad. Closing reloads the screen, so it shows (and saves) the changes.
static func open_run_editor(screen: Node) -> DevEditor:
	var editor := DevEditor.new()
	editor._mode = "run"
	editor._on_close = func(): screen.get_tree().reload_current_scene()
	screen.add_child(editor)
	editor._build()
	return editor

## In a match: any card into your hand. on_close redraws the match screen.
static func open_hand_editor(screen: Node, on_close: Callable) -> DevEditor:
	var editor := DevEditor.new()
	editor._mode = "hand"
	editor._on_close = on_close
	screen.add_child(editor)
	editor._build()
	return editor

func _build() -> void:
	z_index = 120
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.75)
	add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("1a1f24")
	style.border_color = Color("6a7580")
	style.set_border_width_all(3)
	style.set_corner_radius_all(10)
	style.set_content_margin_all(24)
	panel.add_theme_stylebox_override("panel", style)
	panel.position = PANEL_RECT.position
	panel.size = PANEL_RECT.size
	add_child(panel)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 14)
	panel.add_child(page)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	page.add_child(top)
	_title = _label("", 30, WHITE)
	top.add_child(_title)
	if _mode == "run":
		top.add_child(_tab_button("Deck", "deck"))
		top.add_child(_tab_button("Squad", "squad"))
		top.add_child(_tab_button("Training", "training"))
		top.add_child(_tab_button("League", "league"))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	var close := Button.new()
	close.text = "Done"
	close.custom_minimum_size = Vector2(160, 48)
	close.focus_mode = Control.FOCUS_NONE
	close.pressed.connect(_close)
	UiStyle.primary(close)
	top.add_child(close)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_body)
	_tab = "hand" if _mode == "hand" else "deck"
	_refresh()

func _tab_button(words: String, tab: String) -> Button:
	var b := Button.new()
	b.text = words
	b.custom_minimum_size = Vector2(160, 48)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func():
		_tab = tab
		_refresh())
	UiStyle.secondary(b)
	return b

func _refresh() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	match _tab:
		"deck":
			_title.text = "DEV · YOUR DECK  %d" % RunState.deck.size()
			_card_grid(func(card): return RunState.deck.count(card), _deck_buttons)
		"hand":
			_title.text = "DEV · ADD TO YOUR HAND  %d / %d" % [DeckState.hand.size(), DeckState.MAX_HAND_SIZE]
			_card_grid(func(card): return DeckState.hand.count(card), _hand_buttons)
		"squad":
			_title.text = "DEV · YOUR SQUAD  %d / %d players, %d / %d management" % [RunState.players().size(),
					RunState.MAX_PLAYERS, RunState.coaches().size(), RunState.MAX_COACHES]
			_squad_list()
		"training":
			_title.text = "DEV · THIS WEEK'S TRAINING"
			_training_page()
		"league":
			_title.text = "DEV · JUMP TO A LEAGUE"
			_league_list()

## Every card, grouped by type; under each, its count and the buttons for this tab.
func _card_grid(count_of: Callable, buttons_for: Callable) -> void:
	var cards := []
	for folder in CARD_FOLDERS:
		cards.append_array(RunState._load_folder(folder))
	for type in CardTags.TYPES:
		var of_type := cards.filter(func(c): return c.card_type == type)
		if of_type.is_empty():
			continue
		of_type.sort_custom(func(a, b): return a.display_name < b.display_name)
		_body.add_child(_label(type.to_upper(), 20, GREY))
		var row := HFlowContainer.new()
		row.add_theme_constant_override("h_separation", 16)
		row.add_theme_constant_override("v_separation", 12)
		_body.add_child(row)
		for card in of_type:
			var tile := VBoxContainer.new()
			tile.add_theme_constant_override("separation", 4)
			var ui = CARD_UI.instantiate()
			ui.setup(card, CARD_FACTOR)
			ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tile.add_child(ui)
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 4)
			tile.add_child(line)
			var n: int = count_of.call(card)
			line.add_child(_label("×%d" % n, 18, GOLD if n > 0 else GREY))
			for b in buttons_for.call(card):
				line.add_child(b)
			row.add_child(tile)

func _deck_buttons(card: ActionCard) -> Array:
	var minus := _small("−", func():
		RunState.deck.erase(card)
		_refresh())
	minus.disabled = not RunState.deck.has(card)
	var plus := _small("+", func():
		RunState.deck.append(card)      ## one copy (a test tool: Nutmeg's set of 4 doesn't apply)
		_refresh())
	return [minus, plus]

func _hand_buttons(card: ActionCard) -> Array:
	var add := _small("To hand", func():
		DeckState.hand.append(card)
		DeckState.drawn_since_shown += 1    ## so it flies in from the draw pile
		_refresh())
	add.disabled = DeckState.hand.size() >= DeckState.MAX_HAND_SIZE
	return [add]

## Every player and member of management: in your squad or not, with Add / Remove.
func _squad_list() -> void:
	var refill := _small("Refill everyone's games", func():
		LeagueState.appearances_used.clear()
		_refresh())
	refill.custom_minimum_size = Vector2(300, 40)
	_body.add_child(refill)
	for group in [["PLAYERS", RunState.PLAYER_FOLDER], ["MANAGEMENT", RunState.COACH_FOLDER]]:
		_body.add_child(_label(group[0], 20, GREY))
		var staff := RunState._load_folder(group[1])
		staff.sort_custom(func(a, b): return a.display_name < b.display_name)
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 24)
		grid.add_theme_constant_override("v_separation", 6)
		_body.add_child(grid)
		for s in staff:
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.custom_minimum_size.x = 560
			var owned := RunState.squad.has(s)
			var name_label := _label("%s  ·  %s  ·  games %d / %d" % [s.display_name, s.rarity,
					LeagueState.appearances_left(s), s.max_appearances()], 18, WHITE if owned else GREY)
			name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			name_label.clip_text = true
			row.add_child(name_label)
			var b: Button
			if owned:
				b = _small("Remove", func():
					RunState.remove_player(s)
					_refresh())
			else:
				b = _small("Add", func():
					RunState.add_player(s)
					_refresh())
				b.disabled = RunState.squad_full_for(s)    ## the usual limits (Paul)
			row.add_child(b)
			grid.add_child(row)

## This week's training: pick the activity (picking one also lets you train again this week), and
## in a new-card week, which cards are offered (up to the usual number).
func _training_page() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_label("Activity", 22, WHITE))
	for activity in RunState.TRAINING_WEIGHTS:
		var here: bool = activity == RunState.training_activity
		var b := _small(("● " if here else "") + TRAINING_NAMES.get(activity, activity), _set_training.bind(activity))
		b.custom_minimum_size.x = 180
		row.add_child(b)
	_body.add_child(row)
	if RunState.week_choice == "train":
		_body.add_child(_label("You've trained this week. Pick an activity to train again.", 18, GREY))
	if RunState.training_activity != "new_card":
		_body.add_child(_label("Pick New card to choose which cards are offered.", 18, GREY))
		return
	var offers := HBoxContainer.new()
	offers.add_theme_constant_override("separation", 12)
	offers.add_child(_label("Offered %d / %d:  %s" % [RunState.training_offers.size(), RunState.TRAINING_NEW_CARDS,
			", ".join(RunState.training_offers.map(func(c): return c.display_name))], 22, GOLD))
	offers.add_child(_small("Re-roll", func():
		RunState.training_offers = RunState.reward_options(RunState.TRAINING_NEW_CARDS)
		_refresh()))
	offers.add_child(_small("Clear", func():
		RunState.training_offers = []
		_refresh()))
	_body.add_child(offers)
	_card_grid(func(card): return RunState.training_offers.count(card), _offer_buttons)

func _set_training(activity: String) -> void:
	RunState.training_activity = activity
	RunState.week_choice = ""                 ## not trained yet this week, so you can (again)
	RunState.training_offers = RunState.reward_options(RunState.TRAINING_NEW_CARDS) \
			if activity == "new_card" else []
	_refresh()

func _offer_buttons(card: ActionCard) -> Array:
	var minus := _small("−", func():
		RunState.training_offers.erase(card)
		_refresh())
	minus.disabled = not RunState.training_offers.has(card)
	var plus := _small("Offer", func():
		RunState.training_offers.append(card)
		_refresh())
	plus.disabled = RunState.training_offers.size() >= RunState.TRAINING_NEW_CARDS
	return [minus, plus]

## Every league and cup: jump to the start of its season, as if you'd just been promoted into it
## (new table and fixtures, games refilled, the transfer window next). Your deck, squad, coins
## and club upgrades stay as they are. Strength = their first match there, before favourites.
func _league_list() -> void:
	var growth: float = LeagueState.GROWTH_PER_STAKE[CareerState.current_stake_index]
	var matches_before := 0
	for i in LeagueState.TOURNAMENTS.size():
		var t: Dictionary = LeagueState.TOURNAMENTS[i]
		var strength := roundi(LeagueState.BASE_STRENGTH * pow(1.0 + growth, matches_before) * t.get("strength", 1.0))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		var here := i == LeagueState.current_tournament_index
		var name_label := _label("%d. %s%s" % [i + 1, t["name"], "  (now)" if here else ""], 22, GOLD if here else WHITE)
		name_label.custom_minimum_size.x = 420
		row.add_child(name_label)
		row.add_child(_label("strength from %d" % strength, 18, GREY))
		var jump := _small("Jump here", _jump_to_league.bind(i))
		jump.custom_minimum_size.x = 160
		row.add_child(jump)
		_body.add_child(row)
		matches_before += t.get("matches", LeagueState.DEFAULT_MATCHES_PER_SEASON)

func _jump_to_league(i: int) -> void:
	LeagueState.current_tournament_index = i
	LeagueState.start_season()            ## new opponents, fixtures and table; games refilled
	RunState.clear_subs()
	RunState.roll_training()              ## a fresh week
	RunState.start_preseason()            ## the transfer window opens first, like after a promotion
	queue_free()
	get_tree().change_scene_to_file(RunState.next_break_screen())

func _small(words: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = words
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(44, 34)
	b.pressed.connect(action)
	return b

func _close() -> void:
	queue_free()
	if _on_close.is_valid():
		_on_close.call()

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):     ## Esc closes this, not the pause menu
		get_viewport().set_input_as_handled()
		_close()

func _label(text: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
