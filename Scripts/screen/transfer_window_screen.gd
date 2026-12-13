extends Control
## The transfer window: once a season, before round 1 (start of a run, and after promotion).
## It shows your scouting operation: a map of the area your scouts cover, the transfer list
## (paid: players and coaches) and the free agents (free: players only). Every name has a pin on
## the map, numbered 1-5 for the transfer list and lettered A-C for free agents, matching its row,
## so you can see where each player was found (free agents are always close to your ground).
## Each player has his own patch of the map for this run (from his file name and the run's
## number), so pins never move within a run but every run is different.
## The look grows with Scouting. The clubhouse (no Scouting, Scouting 1): a hand-drawn town map and
## index cards pinned to cork. The office (Scouting 2): a framed map of the country on a painted
## wall and printed reports clipped up. The scouting network (Scouting 3): everything on a computer
## screen, a world map with lines out from home to each target, the lists as software rows.
## "Scout again": the old list's map pins and cards come down, then new ones go up one by one.
## Signing someone pulls his card off: it tugs on its pin, tears free (a scrap stays under the
## pin), lifts and swings loose, then flies into his slot in your squad, which flashes gold; his
## pin comes off the map. Nothing else moves, and the whole scene is one fixed size.
## Your squad along the bottom: 7 player slots and 2 coach slots; click one to sell.
## "Board meeting" opens the club upgrades (one a season). "Start the season" goes to the hub.
## Everything is built in code; the scene is just this root node.
## Each card sits in a plain holder (not a container), so it can tilt, move and scale.

const BACKGROUND := Color("241c16")
const CORK := Color("b98a5a")
const CORK_FRAME := Color("6b4a2e")
const STRIP := Color("1a1510")
const STRIP_EDGE := Color("3a2e22")
const SLOT_FILL := Color("120e0a")       ## an empty squad slot
const SLOT_LABEL := Color("5a4a3a")
const PAPER := Color("fbf8ef")
const COACH_PAPER := Color("e9f0fa")     ## coaches are on pale blue index cards...
const COACH_BLUE := Color("2b5bc4")      ## ...with a blue pin and header
const RULED_LINE := Color(0.17, 0.36, 0.77, 0.16)
const TIMED_GREEN := Color("1f7a3e")     ## "FROM 75'" on paper
const INK := Color("232323")
const SOFT := Color("4a4f4b")
const TAPE := Color(0.94, 0.9, 0.75, 0.92)
const GOLD := Color("f2c14e")
const BLUE := Color("7fb3ff")
const FREE_GREEN := Color("2f7a3a")
const PIN_RED := Color("d3302f")
const HEADING := Color("b8a48c")
const NOTE_YELLOW := Color("fff59a")
const NOTE_BLUE := Color("2b5bc4")
const MARK := Color(0, 0, 0, 0.12)       ## the faint mark a pulled-off report leaves on the cork
const SCRAP_SHADOW := Color(0, 0, 0, 0.25)
const SCRAP_WIDTH := 48.0        ## the torn scrap left under the pin
const SCRAP_DEPTH := Vector2(6, 20)   ## how far its torn edge reaches below the card's top (min, max)
const RARITY_COLOURS := {"common": Color("5a635c"), "uncommon": Color("2b5bc4"),
		"rare": Color("c9302c"), "special": Color("c99a2e")}
## The scouting scene: one fixed area, laid out by hand (nothing moves as you scout, sign or buy).
const AREA := Vector2(1824, 570)
const MAP_RECT := Rect2(30, 26, 580, 516)     ## the town map, pinned up on the left
const TOWN_MAP := "res://Resources/scouting/town.tres"
const NATIONAL_MAP := "res://Resources/scouting/national.tres"
const MAP_ART_AT := Vector2(30, 22)           ## where the town drawing sits on its paper
const MAP_PAPER := Color("f6f0de")
## The office (Scouting 2 and up): a painted wall, a framed map, printed reports clipped up.
const WALL_PAINT := Color("dfe3dc")
const SKIRTING := Color("c9cfc6")
const FRAME_DARK := Color("2b2f33")
const SEA := Color("c6dbe8")
const FRAME_RECT := Rect2(28, 24, 584, 522)   ## the framed national map
const NATIONAL_ART_AT := Vector2(62, 8)       ## where the map sits inside its frame
const OFFICE_BLUE := Color("1f5fbf")
const OFFICE_INK := Color("1f2933")
const OFFICE_SOFT := Color("3e4c59")
const CLIP_GREY := Color("9aa1a8")
const SHEET_EDGE := Color("c8ccd0")
const PLATE_INK := Color("f0e6c8")
## The scouting network (Scouting 3): a computer screen.
const WORLD_MAP := "res://Resources/scouting/world.tres"
const BEZEL := Color("1b1f24")
const SCREEN := Color("0b1220")
const SCREEN_BAR := Color("111a2b")
const ROW_FILL := Color("121c2e")
const ROW_EDGE := Color("1f2c44")
const SCREEN_INK := Color("e6edf5")
const SCREEN_DIM := Color("7f8ea3")
const SCREEN_SOFT := Color("9fb0c6")
const TEAL := Color("2ee6c5")
const SCREEN_GREEN := Color("6be36b")
const WORLD_TINT := Color(0.35, 0.47, 0.62, 0.55)   ## the map's dots
const WORLD_AT := Vector2(24, 150)            ## where the world map sits on the screen
const SCREEN_RARITY := {"common": Color("7f8ea3"), "uncommon": Color("5aa2ff"),
		"rare": Color("ff5a6e"), "special": Color("f2c14e")}
const MAP_PIN := 13.0                         ## radius of a lettered or numbered pin on the map
const LIST_X := 664.0                         ## the transfer list column
const FREE_X := 1308.0                        ## the free agents column
const ROWS_TOP := 80.0
const ROW_GAP := 8
const LIST_CARD := Vector2(600, 88)           ## an index card on the transfer list
const FREE_CARD := Vector2(480, 88)           ## an index card for a free agent
const NOTE_SIZE := Vector2(300, 130)
const MARKS := "ABCDEFG"                       ## free agents' letters (the transfer list is numbered)
const STAMP_RED := Color("b03030")
const BADGE_SIZE := 56           ## the card-type badge on a report
## 182 wide = 7 player slots + 2 coach slots fit on one row.
const OWNED_SIZE := Vector2(182, 160)
const TILE_BADGE_SIZE := 24      ## the badge on a squad tile
const REST_TILT := 1.5           ## reports rest at a random tilt up to this (degrees)
## Pulling a report off the board (seconds, scaled by the game speed setting).
const TUG_TIME := 0.05           ## each wiggle on the pin (4 of them)
const LIFT_TIME := 0.16          ## tearing free and lifting towards you
const FLY_TIME := 0.42           ## carried down into his squad slot
const FLY_SCALE := 0.45          ## how small the report is when it lands
const ARRIVE_FLASH := Color(1.7, 1.45, 0.7)   ## his new squad slot flashes gold
## Scout again: the old list comes down...
const PIN_POP_TIME := 0.12       ## a pin popping out
const FALL_TIME := 0.6           ## a report dropping to the floor
const FALL_GAP := 0.1            ## between one report and the next
const FALL_DISTANCE := 1000.0    ## how far it drops (px): well past the bottom of the screen
const FALL_SPIN := 30.0          ## up to this much spin as it falls (degrees)
const FALL_DRIFT := 60.0         ## up to this much sideways drift (px)
## ...then the new reports are pinned up.
const PIN_UP_TIME := 0.28        ## a report settling onto the board
const PIN_UP_GAP := 0.12         ## between one report and the next
## The board meeting (club upgrades).
## One card per track, side by side: 320 wide = 5 tracks still fit across the screen.
const UPGRADE_CARD_SIZE := Vector2(320, 300)
## Each level has its own colour, so you can tell how far a track has gone at a glance.
const LEVEL_COLOURS := [Color("b0703a"), Color("8a97a3"), Color("d4a017")]   ## 1 bronze, 2 silver, 3 gold
const BOUGHT_GREEN := Color("2f7a3a")
const MARKER_FONT := "res://Images+themes/Themes/permanent_marker.ttf"
const HAND_FONT := "res://Images+themes/Themes/kalam_bold.ttf"

var _marker: Font
var _hand: Font
var coins_label: Label
var message_label: Label
var players_heading: Label
var coaches_heading: Label
var board_row: Control          ## the scouting scene (everything placed by hand inside AREA)
var _board_holder: Control       ## keeps the scene's place in the page
var _board_scale := 1.0          ## the scene is never scaled (kept for the card animations)
var _map_pins := {}              ## "t0".."t4" / "f0".."f2" -> that name's pin on the map
var _office := false             ## Scouting 2: the office look
var _network := false            ## Scouting 3: the scouting network screen (neither = the clubhouse)
var _map_arcs := {}              ## (the network) same keys as _map_pins: the line out from home
var _scout_map: ScoutingMap      ## the map your scouts cover (town, or the whole country)
var players_row: HBoxContainer   ## 7 player slots
var coaches_row: HBoxContainer   ## 2 coach slots
var _paid_holders: Array = []    ## the transfer list's reports (in their holders)
var _paid_slots: Array = []      ## the transfer list's empty pins (signed players)
var busy := false                ## true while a report is moving on or off the board
var _meeting: Control = null     ## the board meeting panel while it's open
var _banner: Control = null      ## "No scouting network set up", while there's no Scouting

func _ready() -> void:
	SaveState.save_run(scene_file_path)   ## arriving here is a safe point: Continue comes back to this screen
	_marker = load(MARKER_FONT) if ResourceLoader.exists(MARKER_FONT) else null
	_hand = load(HAND_FONT) if ResourceLoader.exists(HAND_FONT) else null

	var background := ColorRect.new()
	background.color = BACKGROUND
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 28)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 20)
	margin.add_child(page)

	## Header: where you are, the title, a message line, your coins.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 30)
	page.add_child(header)
	var titles := VBoxContainer.new()
	titles.add_child(_text("CLUBHOUSE  ·  PRE-SEASON  ·  %s  ·  ONCE A SEASON" %
			LeagueState.current_tournament_name().to_upper(), null, 20, HEADING))
	titles.add_child(_text("TRANSFER WINDOW", null, 52, Color.WHITE))
	header.add_child(titles)
	message_label = _text("", null, 24, GOLD)
	message_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	message_label.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(message_label)
	var coins_box := _panel(Color("3a2e22"), GOLD, 2, 10, 12)
	coins_box.size_flags_vertical = Control.SIZE_SHRINK_END
	coins_label = _text("", null, 34, GOLD)
	coins_box.add_child(coins_label)
	header.add_child(coins_box)

	## The scouting scene: the map of where your scouts look, the transfer list, the free agents.
	_board_holder = Control.new()
	_board_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board_holder.custom_minimum_size = AREA
	page.add_child(_board_holder)
	board_row = Control.new()
	board_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_row.size = AREA
	_board_holder.add_child(board_row)

	## Your squad: 7 player slots | 2 coach slots. Click one to sell.
	var strip := _panel(STRIP, STRIP_EDGE, 1, 12, 16)
	page.add_child(strip)
	var strip_row := HBoxContainer.new()
	strip_row.add_theme_constant_override("separation", 20)
	strip.add_child(strip_row)
	var players_box := VBoxContainer.new()
	players_box.add_theme_constant_override("separation", 10)
	players_heading = _text("", null, 20, HEADING)
	players_box.add_child(players_heading)
	players_row = HBoxContainer.new()
	players_row.add_theme_constant_override("separation", 10)
	players_box.add_child(players_row)
	strip_row.add_child(players_box)
	var divider := ColorRect.new()
	divider.color = STRIP_EDGE
	divider.custom_minimum_size.x = 2
	strip_row.add_child(divider)
	var coaches_box := VBoxContainer.new()
	coaches_box.add_theme_constant_override("separation", 10)
	coaches_heading = _text("", null, 20, HEADING)
	coaches_box.add_child(coaches_heading)
	coaches_row = HBoxContainer.new()
	coaches_row.add_theme_constant_override("separation", 10)
	coaches_box.add_child(coaches_row)
	strip_row.add_child(coaches_box)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(spacer)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_END
	buttons.add_theme_constant_override("separation", 20)
	page.add_child(buttons)
	if OS.is_debug_build():                  ## only when run from the editor, never in the real game
		_add_dev_buttons(buttons)
	var meeting := Button.new()
	meeting.text = "Board meeting"
	meeting.custom_minimum_size = Vector2(300, 64)
	meeting.pressed.connect(_open_board_meeting)
	UiStyle.secondary(meeting)
	buttons.add_child(meeting)
	var start := Button.new()
	start.text = "Start the season"
	start.custom_minimum_size = Vector2(300, 64)
	start.pressed.connect(_start_season)
	UiStyle.primary(start)
	buttons.add_child(start)

	_build_board()
	_refresh_squad()
	DeckTab.add_to(self)

## The scene, from RunState. A signed player's place is null: his card's spot shows a torn scrap
## on a pin, and his map pin has gone. Rebuilt on open, after Scout again and when Scouting is
## bought, so signing never moves anything. Without Scouting the transfer list is a banner.
func _build_board() -> void:
	for child in board_row.get_children():
		board_row.remove_child(child)       ## out now, not at the end of the frame
		child.queue_free()
	_paid_holders.clear()
	_paid_slots.clear()
	_banner = null
	_map_pins.clear()
	_map_arcs.clear()
	var level := _scouting_level()
	_network = level >= 3
	_office = level == 2
	_scout_map = load(WORLD_MAP if _network else (NATIONAL_MAP if _office else TOWN_MAP))
	if _network:
		var bezel := _panel(BEZEL, BEZEL, 0, 18, 0)
		bezel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board_row.add_child(bezel)
		bezel.size = AREA
		var screen := _panel(SCREEN, SCREEN, 0, 8, 0)
		screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board_row.add_child(screen)
		screen.position = Vector2(14, 14)
		screen.size = AREA - Vector2(28, 28)
		board_row.add_child(_network_map())
		board_row.add_child(_screen_heading("TARGETS", TEAL, Vector2(LIST_X, 34)))
		board_row.add_child(_screen_heading("OUT OF CONTRACT", SCREEN_GREEN, Vector2(FREE_X, 34)))
	elif _office:
		var wall := _panel(WALL_PAINT, WALL_PAINT, 0, 10, 0)
		wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board_row.add_child(wall)
		wall.size = AREA
		var skirting := ColorRect.new()
		skirting.color = SKIRTING
		skirting.mouse_filter = Control.MOUSE_FILTER_IGNORE
		skirting.position = Vector2(0, AREA.y - 64)
		skirting.size = Vector2(AREA.x, 64)
		board_row.add_child(skirting)
		board_row.add_child(_office_map())
		board_row.add_child(_printed_label("SCOUTING REPORTS", OFFICE_BLUE, Vector2(LIST_X, 24)))
		board_row.add_child(_printed_label("OUT OF CONTRACT", FREE_GREEN, Vector2(FREE_X, 24)))
	else:
		var wall := _panel(CORK, CORK_FRAME, 14, 8, 0)
		wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board_row.add_child(wall)
		wall.size = AREA
		board_row.add_child(_town_map())
		board_row.add_child(_tape_at("Transfer list", Vector2(LIST_X, 22)))
		board_row.add_child(_tape_at("Free agents", Vector2(FREE_X, 22)))
	var paid := _column(LIST_X)
	if RunState.transfer_list_size() == 0:   ## no Scouting: a banner across the empty cork
		paid.add_child(_no_scouting_banner())
	for i in RunState.transfer_list.size():
		var s: StaffCard = RunState.transfer_list[i]
		if s == null:
			var slot := _empty_slot(PIN_RED, true, LIST_CARD)
			_paid_slots.append(slot)
			paid.add_child(slot)
		else:
			var holder := _hold(_report(s, false, str(i + 1)))
			_paid_holders.append(holder)
			paid.add_child(holder)
	var free := _column(FREE_X)
	for i in RunState.free_agents.size():
		var s: StaffCard = RunState.free_agents[i]
		free.add_child(_hold(_report(s, true, MARKS[i])) if s != null else _empty_slot(FREE_GREEN, true, FREE_CARD))
	var note := _search_button() if _network else (_scouts_button() if _office else _scout_note())
	board_row.add_child(note)
	note.position = Vector2(FREE_X, ROWS_TOP + 3 * (FREE_CARD.y + ROW_GAP) + 18)
	if not _office and not _network:
		note.pivot_offset = NOTE_SIZE / 2.0
		note.rotation_degrees = 1.5

## A column of cards on the cork, from the top of the rows down.
func _column(x: float) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", ROW_GAP)
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.position = Vector2(x, ROWS_TOP)
	board_row.add_child(column)
	return column

## How many Scouting levels the club has bought (0-3): it decides the look.
func _scouting_level() -> int:
	return RunState.upgrades.filter(func(u): return u.track == "Scouting").size()

## The network's headings: plain coloured type.
func _screen_heading(title: String, colour: Color, at: Vector2) -> Label:
	var label := _text(title, null, 22, colour)
	label.position = at
	return label

## The office's headings: a printed label in a colour.
func _printed_label(title: String, colour: Color, at: Vector2) -> PanelContainer:
	var label := _panel(colour, colour, 0, 3, 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_child(_text(title, null, 22, Color.WHITE))
	label.position = at
	return label

## A strip of masking tape with a heading written on it.
func _tape_at(title: String, at: Vector2) -> PanelContainer:
	var tape := _panel(TAPE, TAPE, 0, 2, 6)
	tape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tape.add_child(_text(title, _marker, 28, INK))
	tape.position = at
	return tape

# ---------- The map ----------

## The town map pinned up on the left: our ground, a numbered pin for each name on the transfer
## list, a lettered pin for each free agent (always close to home), and a stamp saying how far
## your scouts reach.
func _town_map() -> Panel:
	var paper := Panel.new()
	var style := _box_style(MAP_PAPER, 2)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	paper.add_theme_stylebox_override("panel", style)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.position = MAP_RECT.position
	paper.size = MAP_RECT.size
	paper.pivot_offset = MAP_RECT.size / 2.0
	paper.rotation_degrees = -1.2
	var art := TextureRect.new()
	art.texture = _scout_map.art
	art.position = MAP_ART_AT
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(art)
	## Our ground.
	var ground := _panel(FREE_GREEN, Color("1d4d25"), 2, 2, 0)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(ground)
	ground.size = Vector2(44, 28)
	ground.position = MAP_ART_AT + _scout_map.home - ground.size / 2.0
	var ground_label := _text("our ground", _hand, 18, Color("1d4d25"))
	ground_label.position = MAP_ART_AT + _scout_map.home + Vector2(-38, 14)
	paper.add_child(ground_label)
	## How far your scouts reach (under the pins, so a pin is never hidden by it).
	var scouting := RunState.transfer_list_size() > 0
	var stamp := _panel(Color(0, 0, 0, 0), STAMP_RED if scouting else SOFT, 3, 4, 8)
	stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stamp.add_child(_text("COVERED: " + _scout_map.covered if scouting else "NO SCOUTS YET", _marker, 26,
			STAMP_RED if scouting else SOFT))
	paper.add_child(stamp)
	stamp.position = Vector2(320, 436)
	stamp.rotation_degrees = -4
	_place_all_pins(paper, MAP_ART_AT, PIN_RED)
	_pin_dot(paper, Vector2(MAP_RECT.size.x / 2.0, -2), PIN_RED)
	return paper

## A numbered pin for each name on the transfer list (in `list_colour`) and a lettered green pin
## for each free agent, on the map picture drawn at `origin` inside `parent`.
## On the network screen the pins are rings, each target has a line arcing out from home, and the
## free agents' pins are smaller (they crowd close to home on a world map).
func _place_all_pins(parent: Control, origin: Vector2, list_colour: Color) -> void:
	var taken: Array = [_scout_map.home]
	for i in RunState.transfer_list.size():
		var s: StaffCard = RunState.transfer_list[i]
		if s != null:
			var at: Vector2 = origin + _spot(s, false, taken, MAP_PIN * 2.6)
			if _network:
				_arc(parent, "t%d" % i, origin + _scout_map.home, at)
			_place_pin(parent, "t%d" % i, at, list_colour, str(i + 1))
	for i in RunState.free_agents.size():
		var s: StaffCard = RunState.free_agents[i]
		if s != null:
			var gap := 20.0 if _network else MAP_PIN * 2.6
			_place_pin(parent, "f%d" % i, origin + _spot(s, true, taken, gap),
					SCREEN_GREEN if _network else FREE_GREEN, MARKS[i])

## (The network) a line from home out to where a target was found, bowing upwards.
func _arc(parent: Control, key: String, from: Vector2, to: Vector2) -> void:
	var line := Line2D.new()
	var bend := (from + to) / 2.0 + Vector2(0, -from.distance_to(to) * 0.25)
	for k in 25:
		var w := k / 24.0
		line.add_point(from.lerp(bend, w).lerp(bend.lerp(to, w), w))
	line.width = 2.0
	line.default_color = Color(TEAL, 0.6)
	parent.add_child(line)
	_map_arcs[key] = line

## A pin on the map (a coloured disc with his number or letter), remembered by key so it can
## come off when he's signed or the list is scouted again.
func _place_pin(parent: Control, key: String, at: Vector2, colour: Color, mark: String) -> void:
	var small := _network and key.begins_with("f")
	var pin := _disc(SCREEN if _network else colour, mark, 9.0 if small else MAP_PIN, 11 if small else 15,
			colour if _network else Color.TRANSPARENT)
	parent.add_child(pin)
	pin.position = at - pin.size / 2.0
	_map_pins[key] = pin

## The network's left side: a title bar, the world as dots, a line out from home to each target,
## the free agents' small pins close to home, and a note saying so.
func _network_map() -> Control:
	var side := Control.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.size = Vector2(640, AREA.y)
	var title := _text("SCOUTING NETWORK", null, 26, SCREEN_INK)
	side.add_child(title)
	title.position = Vector2(38, 32)
	var chip := _panel(Color(0.18, 0.9, 0.77, 0.14), Color(0.18, 0.9, 0.77, 0.14), 0, 4, 6)
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip.add_child(_text("COVERED: " + _scout_map.covered, null, 17, TEAL))
	side.add_child(chip)
	chip.position = Vector2(38, 76)
	var searches := _text("Searches this window: %d" % RunState.scouts_used, null, 16, SCREEN_DIM)
	side.add_child(searches)
	searches.position = Vector2(250, 80)
	var art := TextureRect.new()
	art.texture = _scout_map.art
	art.modulate = WORLD_TINT
	art.position = WORLD_AT
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(art)
	var home := _disc(GOLD, "", 8, 10)
	side.add_child(home)
	home.position = WORLD_AT + _scout_map.home - home.size / 2.0
	var home_label := _text("HOME", null, 13, GOLD)
	side.add_child(home_label)
	home_label.position = WORLD_AT + _scout_map.home + Vector2(-50, -10)   ## to the left: free agents crowd round home
	_place_all_pins(side, WORLD_AT, TEAL)
	var note := _text("Out of contract players are found close to home.", null, 15, SCREEN_DIM)
	side.add_child(note)
	note.position = Vector2(38, 500)
	return side

## The office's map: the whole country in a dark frame, our ground marked, the pins, and a plate
## saying how far your scouts reach.
func _office_map() -> Panel:
	var frame := Panel.new()
	var style := _box_style(SEA, 2)
	style.border_color = FRAME_DARK
	style.set_border_width_all(10)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 6
	style.shadow_offset = Vector2(0, 3)
	frame.add_theme_stylebox_override("panel", style)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.position = FRAME_RECT.position
	frame.size = FRAME_RECT.size
	var art := TextureRect.new()
	art.texture = _scout_map.art
	art.position = NATIONAL_ART_AT
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(art)
	var ground := _panel(FREE_GREEN, Color.WHITE, 2, 3, 0)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(ground)
	ground.size = Vector2(18, 18)
	ground.position = NATIONAL_ART_AT + _scout_map.home - ground.size / 2.0
	var plate := _panel(FRAME_DARK, FRAME_DARK, 0, 3, 10)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plate.add_child(_text("COVERED: " + _scout_map.covered, null, 20, PLATE_INK))
	frame.add_child(plate)
	plate.position = Vector2(14, 450)
	_place_all_pins(frame, NATIONAL_ART_AT, OFFICE_BLUE)   ## (on top of the plate)
	return frame

## Where on the map a scout found him: his own patch for this run (from his file name and the
## run's number, so it never moves within a run but changes from run to run), nudged along until
## it isn't on top of another pin. Free agents are found close to home.
func _spot(s: StaffCard, near_home: bool, taken: Array, gap: float) -> Vector2:
	var home := _scout_map.home
	var pool: Array = []
	for p in _scout_map.spots:
		var away := p.distance_to(home)
		if near_home and away >= _scout_map.near_home.x and away <= _scout_map.near_home.y:
			pool.append(p)
		elif not near_home and away >= _scout_map.far_from:
			pool.append(p)
	if pool.is_empty():
		return home
	var start := absi(hash(str(RunState.run_seed) + s.resource_path)) % pool.size()
	for k in pool.size():
		var p: Vector2 = pool[(start + k * 37) % pool.size()]
		if taken.all(func(q): return q.distance_to(p) >= gap):
			taken.append(p)
			return p
	return pool[start]

## His pin comes off the map (he's signed, or the list is being scouted again).
func _pop_map_pin(key: String, delay: float = 0.0) -> void:
	if not _map_pins.has(key):
		return
	var pin: Control = _map_pins[key]
	_map_pins.erase(key)
	pin.pivot_offset = pin.size / 2.0
	var t := create_tween()
	t.tween_interval(delay)
	if _map_arcs.has(key):                   ## (the network) its line goes with it
		var line: Line2D = _map_arcs[key]
		_map_arcs.erase(key)
		t.tween_property(line, "modulate:a", 0.0, SettingsState.t(PIN_POP_TIME))
		t.tween_callback(line.queue_free)
	t.tween_property(pin, "scale", Vector2(1.6, 1.6), SettingsState.t(PIN_POP_TIME))
	t.parallel().tween_property(pin, "modulate:a", 0.0, SettingsState.t(PIN_POP_TIME))
	t.tween_callback(pin.queue_free)

## New pins push into the map one by one (the transfer list's, from index `first` on), in step
## with their cards being pinned up.
func _drop_in_map_pins(first: int) -> void:
	for i in range(first, RunState.transfer_list.size()):
		var key := "t%d" % i
		if not _map_pins.has(key):
			continue
		var pin: Control = _map_pins[key]
		pin.pivot_offset = pin.size / 2.0
		pin.scale = Vector2.ZERO
		var t := create_tween()
		t.tween_interval(SettingsState.t((i - first) * PIN_UP_GAP + PIN_UP_TIME * 0.5))
		if _map_arcs.has(key):               ## (the network) its line fades in first
			var line: Line2D = _map_arcs[key]
			line.modulate.a = 0.0
			t.tween_property(line, "modulate:a", 1.0, SettingsState.t(0.12))
		t.tween_property(pin, "scale", Vector2(1.4, 1.4), SettingsState.t(0.08))
		t.tween_property(pin, "scale", Vector2.ONE, SettingsState.t(0.16)) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## A round disc with a letter or number dead centre: map pins, and the matching mark on each card.
## With a `ring` colour it's a ring instead (dark fill, coloured edge and mark), for the network.
func _disc(colour: Color, mark: String, radius: float, font_size: int, ring: Color = Color.TRANSPARENT) -> Panel:
	var disc := Panel.new()
	var style := _box_style(colour, int(radius))
	style.border_color = ring if ring.a > 0.0 else colour.darkened(0.35)
	style.set_border_width_all(2)
	style.shadow_color = Color(0, 0, 0, 0.35)
	style.shadow_size = 2
	disc.add_theme_stylebox_override("panel", style)
	disc.size = Vector2(radius, radius) * 2.0
	disc.custom_minimum_size = disc.size
	disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var centred := CentredMark.new()
	centred.mark = mark
	centred.font_size = font_size
	centred.colour = ring if ring.a > 0.0 else Color.WHITE
	centred.size = disc.size
	centred.mouse_filter = Control.MOUSE_FILTER_IGNORE
	disc.add_child(centred)
	return disc

## Draws one letter or number in the exact middle of its box. (A Label centres its whole line,
## which sits a little low for capitals and digits, so pins looked off-centre.)
class CentredMark extends Control:
	var mark := ""
	var font_size := 15
	var colour := Color.WHITE

	func _draw() -> void:
		var font := get_theme_default_font()
		var width := font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
		var cap_height := font.get_ascent(font_size) * 0.7    ## about how tall a capital is
		draw_string(font, Vector2((size.x - width) / 2.0, (size.y + cap_height) / 2.0), mark,
				HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, colour)

## A plain drawing pin, just decoration (holding the map up).
func _pin_dot(parent: Control, centre: Vector2, colour: Color) -> void:
	var dot := Panel.new()
	var style := _box_style(colour, 9)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 3
	dot.add_theme_stylebox_override("panel", style)
	dot.size = Vector2(18, 18)
	dot.position = centre - dot.size / 2.0
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(dot)

## Before Scouting is bought: bare cork the size of a 3-name list, with a banner pinned across.
func _no_scouting_banner() -> Control:
	var area := Control.new()
	area.custom_minimum_size = Vector2(LIST_CARD.x, LIST_CARD.y * 3 + ROW_GAP * 2)
	area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var banner := _panel(TAPE, PIN_RED, 3, 4, 16)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.size = Vector2(area.custom_minimum_size.x - 80, 120)
	banner.position = (area.custom_minimum_size - banner.size) / 2.0
	banner.pivot_offset = banner.size / 2.0
	banner.rotation_degrees = -3.0
	var words := _text("No scouting network set up", _marker, 40, PIN_RED)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	banner.add_child(words)
	area.add_child(banner)
	_banner = banner
	return area

## The squad: players fill the 7 player slots, coaches the 2 coach slots; the rest show as empty.
func _refresh_squad() -> void:
	_fill_row(players_row, StaffCard.by_position(RunState.players()), RunState.MAX_PLAYERS, "PLAYER", GOLD)
	_fill_row(coaches_row, RunState.coaches(), RunState.MAX_COACHES, "COACH", BLUE)
	players_heading.text = "PLAYERS  %d / %d  ·  CLICK TO SELL FOR HALF" % [
			RunState.players().size(), RunState.MAX_PLAYERS]
	coaches_heading.text = "COACHES  %d / %d" % [RunState.coaches().size(), RunState.MAX_COACHES]
	coins_label.text = "%d coins" % CoinState.coins

func _fill_row(row: HBoxContainer, staff: Array, places: int, label: String, edge: Color) -> void:
	for child in row.get_children():
		row.remove_child(child)             ## out now, so slot positions are right straight away
		child.queue_free()
	for s in staff:
		row.add_child(_owned_tile(s, edge))
	for i in places - staff.size():
		row.add_child(_empty_tile(label))

## The row and slot a member of staff sits in (null if there's no slot for him).
func _slot_of(s: StaffCard) -> Control:
	var row := coaches_row if s.is_management() else players_row
	var list := RunState.coaches() if s.is_management() else StaffCard.by_position(RunState.players())
	var index := list.find(s)
	if index < 0 or index >= row.get_child_count():
		return null
	return row.get_child(index)

# ---------- Buying and selling ----------

func _buy(s: StaffCard, free: bool, report: Button) -> void:
	if busy:
		return
	if RunState.squad_full_for(s):
		message_label.text = "No %s slot free: sell someone first" % ("coach" if s.is_management() else "player")
		return
	var cost := 0 if free else RunState.staff_price(s)
	if not CoinState.can_afford(cost):
		message_label.text = "Not enough coins"
		return
	CoinState.deduct_coins(cost)
	RunState.add_player(s)
	## Keep his place in the list (null = signed), so the board doesn't shuffle.
	var list: Array = RunState.free_agents if free else RunState.transfer_list
	var index := list.find(s)
	list[index] = null
	SaveState.save_run(scene_file_path)      ## signed: saved straight away, so leaving can't undo it
	message_label.text = "Signed: %s" % s.display_name
	coins_label.text = "%d coins" % CoinState.coins
	busy = true
	_pop_map_pin(("f%d" if free else "t%d") % index, SettingsState.t(TUG_TIME * 4))   ## as the card tears free
	await _pull_off(report, FREE_GREEN if free else (COACH_BLUE if s.is_management() else PIN_RED), _slot_of(s))
	busy = false
	_refresh_squad()
	_flash_new_tile(s)

## Pull a report off the board: it tugs on its pin, tears free (the scrap and mark appear under
## the pin, which bounces), lifts towards you and swings loose, then flies into `landing`
## (his empty squad slot), shrinking onto it.
func _pull_off(report: Button, pin_colour: Color, landing: Control) -> void:
	var holder := report.get_parent()
	var row := holder.get_parent()
	var slot := _empty_slot(pin_colour, false, report.custom_minimum_size)   ## just the pin for now: it tears in a moment
	row.add_child(slot)
	row.move_child(slot, holder.get_index())     ## in his exact place
	_paid_holders.erase(holder)
	if pin_colour != FREE_GREEN:
		_paid_slots.append(slot)                 ## a transfer-list slot: Scout again clears it
	_lift_out(report)
	row.remove_child(holder)
	holder.queue_free()
	## Where to land: the middle of his squad slot, shrunk to fit it (the card turns about its
	## top-middle pin, so aim that point half a shrunken card above the slot's centre).
	var card := report.custom_minimum_size
	var target := players_row.global_position
	var land_scale := FLY_SCALE
	if landing != null:
		land_scale = minf(FLY_SCALE, landing.size.x / card.x)
		var centre := landing.global_position + landing.size / 2.0
		target = centre - Vector2(card.x / 2.0, card.y * land_scale / 2.0)
	var t := create_tween()
	## 1. Tug: it wiggles on its pin.
	if _network:                                        ## a screen row flashes as it's picked
		t.tween_property(report, "modulate", Color(1.6, 1.8, 1.7), SettingsState.t(TUG_TIME * 2))
		t.tween_property(report, "modulate", Color.WHITE, SettingsState.t(TUG_TIME * 2))
	elif _office:                                       ## a clipped report slides down out of its clip
		var rest := report.position.y
		for dy in [6.0, 2.0, 10.0, 14.0]:
			t.tween_property(report, "position:y", rest + dy, SettingsState.t(TUG_TIME))
	else:
		for angle in [-4.0, 4.0, -3.0, 0.0]:            ## (a wide card wiggles less)
			t.tween_property(report, "rotation_degrees", angle * 270.0 / card.x, SettingsState.t(TUG_TIME))
	## 2. It tears free: the report's own pin goes, the scrap appears under the board's pin.
	t.tween_callback(report.get_node("Pin").hide)
	t.tween_callback(_tear.bind(slot))
	t.tween_property(report, "scale", Vector2(1.08, 1.08) * _board_scale, SettingsState.t(LIFT_TIME)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(report, "rotation_degrees", 14.0 * 270.0 / card.x, SettingsState.t(LIFT_TIME))
	t.parallel().tween_property(report, "position:y", report.position.y - 24, SettingsState.t(LIFT_TIME))
	## 3. Into his squad slot, shrinking and straightening, fading as it lands.
	t.tween_property(report, "global_position", target, SettingsState.t(FLY_TIME)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(report, "rotation_degrees", 0.0, SettingsState.t(FLY_TIME))
	t.parallel().tween_property(report, "scale", Vector2(land_scale, land_scale), SettingsState.t(FLY_TIME))
	t.parallel().tween_property(report, "modulate:a", 0.0, SettingsState.t(FLY_TIME * 0.4)) \
			.set_delay(SettingsState.t(FLY_TIME * 0.6))
	await t.finished
	report.queue_free()

## The moment it tears: the faint mark and the torn scrap appear under the pin, and the pin bounces.
func _tear(slot: Control) -> void:
	_add_mark(slot)
	_add_scrap(slot)
	var pin: Control = slot.get_node("Pin")
	slot.move_child(pin, -1)                     ## the pin stays on top of the scrap
	pin.pivot_offset = pin.size / 2.0
	pin.scale = Vector2(1.6, 1.6)
	create_tween().tween_property(pin, "scale", Vector2.ONE, SettingsState.t(0.2)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## The newly signed player's slot flashes gold as his report lands in it.
func _flash_new_tile(s: StaffCard) -> void:
	var tile := _slot_of(s)
	if tile == null:
		return
	tile.modulate = ARRIVE_FLASH
	create_tween().tween_property(tile, "modulate", Color.WHITE, SettingsState.t(0.5))

func _sell(s: StaffCard) -> void:
	if busy:
		return
	CoinState.add_coins(RunState.sell_price(s))
	RunState.remove_player(s)
	SaveState.save_run(scene_file_path)      ## sold: saved straight away
	message_label.text = "Sold: %s (+%d)" % [s.display_name, RunState.sell_price(s)]
	_refresh_squad()

# ---------- Scout again ----------

func _scout() -> void:
	if busy or RunState.transfer_list_size() == 0:
		return
	var cost := RunState.scout_cost()
	if not CoinState.can_afford(cost):
		message_label.text = "Not enough coins to scout again"
		return
	CoinState.deduct_coins(cost)
	coins_label.text = "%d coins" % CoinState.coins
	RunState.scout_again()
	SaveState.save_run(scene_file_path)      ## the new list is saved: leaving can't re-roll it
	message_label.text = "New names on the transfer list"
	busy = true
	await _clear_transfer_list()
	_build_board()
	_refresh_squad()
	for i in _paid_holders.size():
		_pin_up(_paid_holders[i], i * PIN_UP_GAP)
	_drop_in_map_pins(0)
	busy = false

## The old transfer list comes down, left to right: each pin pops out, then its report (or the
## torn scrap an earlier signing left) drops to the floor, spinning and drifting a little.
func _clear_transfer_list() -> void:
	for i in RunState.transfer_list.size():  ## their pins come off the map first
		_pop_map_pin("t%d" % i, SettingsState.t(i * FALL_GAP * 0.5))
	if _paid_holders.is_empty() and _paid_slots.is_empty():
		return
	var falling: Array = []
	var t := create_tween().set_parallel(true)
	var i := 0
	## Reports: lift each out of its holder so it can fall past the board.
	for holder in _paid_holders:
		var report: Control = holder.get_child(0)
		_lift_out(report)
		falling.append(report)
		var fall := _pop_pin(t, report.get_node("Pin"), i)
		_drop(t, report, fall)
		i += 1
	## Empty slots: the pin pops, the scrap (and its shadow) drops, the faint mark fades.
	for slot in _paid_slots:
		var fall := _pop_pin(t, slot.get_node("Pin"), i)
		for piece in slot.get_children():
			if piece is Polygon2D:
				piece.reparent(self)               ## keeps its place on screen, so it can fall past the board
				falling.append(piece)
				_drop(t, piece, fall)
			elif piece is ColorRect:
				t.tween_property(piece, "modulate:a", 0.0, SettingsState.t(FALL_TIME * 0.5)).set_delay(fall)
		i += 1
	await t.finished
	for piece in falling:
		piece.queue_free()

## A pin pops out (grows a little, then fades). Returns when, in the tween, the paper should fall.
func _pop_pin(t: Tween, pin: Control, order: int) -> float:
	var delay := SettingsState.t(order * FALL_GAP)
	pin.pivot_offset = pin.size / 2.0
	t.tween_property(pin, "scale", Vector2(1.5, 1.5), SettingsState.t(PIN_POP_TIME * 0.5)).set_delay(delay)
	t.tween_property(pin, "modulate:a", 0.0, SettingsState.t(PIN_POP_TIME * 0.5)) \
			.set_delay(delay + SettingsState.t(PIN_POP_TIME * 0.5))
	return delay + SettingsState.t(PIN_POP_TIME)

## Something drops to the floor: speeds up like gravity, spins and drifts a little.
## (On the network screen rows don't fall: they slide off to the left and fade.)
func _drop(t: Tween, thing: CanvasItem, delay: float) -> void:
	if _network:
		t.tween_property(thing, "position:x", thing.position.x - 80, SettingsState.t(FALL_TIME * 0.6)) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(delay)
		t.tween_property(thing, "modulate:a", 0.0, SettingsState.t(FALL_TIME * 0.6)).set_delay(delay)
		return
	t.tween_property(thing, "position:y", thing.position.y + FALL_DISTANCE, SettingsState.t(FALL_TIME)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN).set_delay(delay)
	t.tween_property(thing, "position:x", thing.position.x + randf_range(-FALL_DRIFT, FALL_DRIFT),
			SettingsState.t(FALL_TIME)).set_delay(delay)
	t.tween_property(thing, "rotation_degrees", randf_range(-FALL_SPIN, FALL_SPIN),
			SettingsState.t(FALL_TIME)).set_delay(delay)

## A new report is pinned up: it drops onto the board from slightly above, settles,
## then its pin pushes in with a little bounce.
func _pin_up(holder: Control, delay: float) -> void:
	var report: Control = holder.get_child(0)
	if _network:                             ## a screen row slides in from the right
		report.modulate.a = 0.0
		report.position = Vector2(60, 0)
		var slide := create_tween()
		slide.tween_interval(SettingsState.t(delay))
		slide.tween_property(report, "modulate:a", 1.0, SettingsState.t(PIN_UP_TIME))
		slide.parallel().tween_property(report, "position", Vector2.ZERO, SettingsState.t(PIN_UP_TIME)) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		return
	var pin: Control = report.get_node("Pin")
	var rest_tilt := report.rotation_degrees
	report.modulate.a = 0.0
	report.position = Vector2(0, -40)
	report.scale = Vector2(1.1, 1.1)
	report.rotation_degrees = rest_tilt + randf_range(-6.0, 6.0)
	pin.pivot_offset = pin.size / 2.0
	pin.scale = Vector2.ZERO
	var t := create_tween()
	t.tween_interval(SettingsState.t(delay))
	t.tween_property(report, "modulate:a", 1.0, SettingsState.t(PIN_UP_TIME * 0.5))
	t.parallel().tween_property(report, "position", Vector2.ZERO, SettingsState.t(PIN_UP_TIME)) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(report, "scale", Vector2.ONE, SettingsState.t(PIN_UP_TIME))
	t.parallel().tween_property(report, "rotation_degrees", rest_tilt, SettingsState.t(PIN_UP_TIME))
	t.tween_property(pin, "scale", Vector2(1.5, 1.5), SettingsState.t(0.06))
	t.tween_property(pin, "scale", Vector2.ONE, SettingsState.t(0.14)) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Take a report out of its holder and put it on top of the whole screen, in the same spot,
## so it can move anywhere (fly to the squad, fall to the floor) without being clipped or laid out.
func _lift_out(report: Control) -> void:
	var xform := report.get_global_transform()   ## where it is, how tilted, how big (the board may be scaled)
	report.get_parent().remove_child(report)
	add_child(report)
	report.rotation = xform.get_rotation()
	report.scale = xform.get_scale()
	## A Control turns and scales about its pivot, so place it where its corner ends up in the same spot.
	report.position = xform.origin - report.pivot_offset \
			+ Transform2D(report.rotation, report.scale, 0.0, Vector2.ZERO) * report.pivot_offset

# ---------- Board meeting (club upgrades) ----------

## The board meeting: one card per track, side by side, showing only that track's next level
## (later levels stay hidden until you get there). The board approves one a season. Opened over
## the transfer window; buying rebuilds it so the new state shows.
func _open_board_meeting() -> void:
	if busy:
		return
	_close_board_meeting()
	_meeting = Control.new()
	add_child(_meeting)
	_meeting.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)          ## also stops clicks reaching the board underneath
	_meeting.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	_meeting.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sheet := _panel(PAPER, CORK_FRAME, 4, 12, 32)
	centre.add_child(sheet)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	sheet.add_child(column)
	column.add_child(_text("BOARD MEETING", _marker, 44, INK))
	var allowed := RunState.upgrades_allowed()
	var bought := RunState.upgrades_bought_this_season
	var line := "The board approves %d upgrade%s a season." % [allowed, "" if allowed == 1 else "s"]
	if RunState.upgrades_unlimited():
		line = "The board backs you: buy whatever you can afford."
	elif bought > 0:
		var names: Array = RunState.upgrades.slice(-bought).map(func(u): return u.display_name)
		line = "Approved this season: %s." % ", ".join(PackedStringArray(names))
		if RunState.upgrades_left() > 0:
			line += " %d more allowed." % RunState.upgrades_left()
		else:
			line += " Come back next season."
	if RunState.discount_percent() > 0:
		line += " %d%% off upgrades and transfer fees." % RunState.discount_percent()
	if RunState.board_favour:
		line += " Board favour: your next upgrade is half price."
	column.add_child(_text(line, _hand, 24, SOFT))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	var tracks := RunState.upgrade_tracks()
	for track in tracks:
		row.add_child(_upgrade_card(track, tracks[track]))
	column.add_child(row)
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(200, 56)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(_close_board_meeting)
	UiStyle.secondary(close)
	column.add_child(close)

func _close_board_meeting() -> void:
	if _meeting != null:
		remove_child(_meeting)
		_meeting.queue_free()
		_meeting = null

## One track's card: a band in the level's colour (bronze, silver, gold) with the track and level,
## then the next upgrade's name, what it does, and a Buy button or why it can't be bought yet.
## Once every level is bought, the card stays, in green, marked as complete.
func _upgrade_card(track: String, levels: Array) -> PanelContainer:
	var next: ClubUpgrade = null
	for u in levels:
		if not RunState.upgrades.has(u):
			next = u
			break
	var shown: ClubUpgrade = next if next != null else levels.back()
	var colour: Color = BOUGHT_GREEN if next == null \
			else LEVEL_COLOURS[clampi(shown.level, 1, LEVEL_COLOURS.size()) - 1]
	var card := _panel(Color.WHITE, colour, 4, 10, 0)
	card.custom_minimum_size = UPGRADE_CARD_SIZE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	var band := _panel(colour, colour, 0, 6, 12)
	column.add_child(band)
	var stage := "COMPLETE" if next == null else "LEVEL %d" % shown.level
	band.add_child(_text("%s · %s" % [track.to_upper(), stage], null, 20, Color.WHITE))
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var pad := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 16)
	pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pad.add_child(body)
	column.add_child(pad)
	body.add_child(_text(shown.display_name, _marker, 28, INK))
	var words := _text(shown.description, _hand, 20, SOFT)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = UPGRADE_CARD_SIZE.x - 40
	words.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(words)
	if next == null:
		body.add_child(_text("✓ ALL BOUGHT", null, 22, BOUGHT_GREEN))
		return card
	var blocker := RunState.upgrade_blocker(next)
	if blocker == "":
		var buy := Button.new()
		buy.text = "Buy · %d coins" % RunState.upgrade_price(next)
		buy.custom_minimum_size.y = 48
		buy.pressed.connect(_buy_upgrade.bind(next))
		UiStyle.primary(buy)
		body.add_child(buy)
	else:
		body.add_child(_text("%d coins · %s" % [RunState.upgrade_price(next), blocker], null, 18, SOFT))
	return card

func _buy_upgrade(u: ClubUpgrade) -> void:
	if RunState.upgrade_blocker(u) != "":
		return
	RunState.buy_upgrade(u)
	SaveState.save_run(scene_file_path)      ## bought: saved straight away, so leaving can't undo it
	message_label.text = "The board approved: %s" % u.display_name
	coins_label.text = "%d coins" % CoinState.coins
	if u.track == "Scouting":                ## more scouting: the board changes now
		await _scouts_arrive()
		return
	_open_board_meeting()                    ## show it as bought

## Scouting just bought: the meeting closes so you can watch the board. The "No scouting
## network" banner comes down (first level only), then the new names are pinned up the same
## way Scout again pins them; names already on the list stay where they are. Moving up to a new
## look (the office, the network), the whole scene fades over first.
func _scouts_arrive() -> void:
	var before := RunState.transfer_list.size()
	RunState.top_up_transfer_list()
	SaveState.save_run(scene_file_path)
	_close_board_meeting()
	busy = true
	await _take_down_banner()
	var level := _scouting_level()
	var moving := (level == 2) != _office or (level >= 3) != _network
	if moving:                               ## a new look: fade out, rebuild, fade in
		var out := create_tween()
		out.tween_property(board_row, "modulate:a", 0.0, SettingsState.t(0.3))
		await out.finished
	_build_board()
	_refresh_squad()
	if moving:
		var back := create_tween()
		back.tween_property(board_row, "modulate:a", 1.0, SettingsState.t(0.4))
		await back.finished
	var new_names := RunState.transfer_list.size() - before
	var first := _paid_holders.size() - new_names     ## the new names are at the end of the list
	for i in range(first, _paid_holders.size()):
		_pin_up(_paid_holders[i], (i - first) * PIN_UP_GAP)
	_drop_in_map_pins(before)
	busy = false

## The banner comes off the board and drops to the floor, like an old report.
func _take_down_banner() -> void:
	if _banner == null or not is_instance_valid(_banner):
		return
	var banner := _banner
	_banner = null
	_lift_out(banner)
	var t := create_tween().set_parallel(true)
	_drop(t, banner, 0.0)
	await t.finished
	banner.queue_free()

# ---------- Dev buttons (testing only) ----------

## Shortcuts for testing club upgrades without playing whole seasons. They only appear when the
## game is run from the Godot editor (a debug build); an exported game never shows them.
func _add_dev_buttons(row: HBoxContainer) -> void:
	var actions := {
		"DEV: +1000 coins": _dev_coins,
		"DEV: Next season": _dev_next_season,
		"DEV: Clear upgrades": _dev_clear_upgrades,
	}
	for words in actions:
		var button := Button.new()
		button.text = words
		button.custom_minimum_size = Vector2(0, 48)
		button.modulate = Color(1, 1, 1, 0.6)    ## faded, so it's obviously not part of the game
		var action: Callable = actions[words]
		button.pressed.connect(func(): if not busy: action.call())   ## not while a report is moving
		row.add_child(button)
	var gap := Control.new()                 ## pushes the real buttons back to the right
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)

func _dev_coins() -> void:
	CoinState.add_coins(1000)
	_dev_refresh("DEV: +1000 coins")

## As if a season has passed: the board meets again, new free agents and a new transfer list.
func _dev_next_season() -> void:
	RunState.open_transfer_window()
	_dev_refresh("DEV: next season, the board will meet again")

## Back to no upgrades at all (coins spent on them aren't given back).
func _dev_clear_upgrades() -> void:
	RunState.upgrades.clear()
	RunState.upgrades_bought_this_season = 0
	RunState._roll_transfer_list()           ## no Scouting now, so this empties the list
	_dev_refresh("DEV: upgrades cleared")

func _dev_refresh(words: String) -> void:
	SaveState.save_run(scene_file_path)
	_close_board_meeting()
	_build_board()
	_refresh_squad()
	coins_label.text = "%d coins" % CoinState.coins
	message_label.text = words

func _start_season() -> void:
	RunState.transfer_window_due = false
	get_tree().change_scene_to_file(RunState.HUB_SCENE)

# ---------- The board ----------

## A plain holder for a card: it keeps the card's place in its column, while the card inside
## can tilt, move and scale (containers would reset those). Rests at a slight tilt (less for
## wider cards, so their ends don't drop too far).
func _hold(report: Button) -> Control:
	var card := report.custom_minimum_size
	var holder := Control.new()
	holder.custom_minimum_size = card
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(report)
	report.pivot_offset = Vector2(card.x / 2.0, 0)   ## turns about its pin
	report.rotation_degrees = randf_range(-REST_TILT, REST_TILT) * 270.0 / card.x
	return holder

## Where a signed player's card was: his pin, and (once torn) a faint mark and a torn scrap.
func _empty_slot(pin_colour: Color, torn: bool, card: Vector2) -> Control:
	var slot := Control.new()
	slot.custom_minimum_size = card
	slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.set_meta("paper", COACH_PAPER if pin_colour == COACH_BLUE else PAPER)   ## the scrap's colour
	if torn:
		_add_mark(slot)
		_add_scrap(slot)
	_pin(slot, pin_colour)
	return slot

## The faint mark a report leaves on the cork (always behind everything else in the slot).
func _add_mark(slot: Control) -> void:
	var mark := ColorRect.new()
	mark.color = Color(1, 1, 1, 0.04) if _network else MARK
	mark.size = slot.custom_minimum_size
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(mark)
	slot.move_child(mark, 0)

## A small torn scrap of the report's top edge, left under the pin: straight along the card's
## top, ragged along the bottom, never the same twice.
func _add_scrap(slot: Control) -> void:
	if _office or _network:
		return                                   ## a clipped report slides out whole; a screen row just goes
	var half := SCRAP_WIDTH / 2.0
	var points := PackedVector2Array([Vector2(-half, 0), Vector2(half, 0)])
	var x := half
	while x > -half:                             ## walk back along a ragged bottom edge
		points.append(Vector2(x, randf_range(SCRAP_DEPTH.x, SCRAP_DEPTH.y)))
		x -= randf_range(4.0, 8.0)
	points.append(Vector2(-half, randf_range(SCRAP_DEPTH.x, SCRAP_DEPTH.y)))
	var centre := Vector2(slot.custom_minimum_size.x / 2.0, 0)   ## the card's top edge, under the pin
	var shadow := Polygon2D.new()
	shadow.polygon = points
	shadow.color = SCRAP_SHADOW
	shadow.position = centre + Vector2(1, 3)
	slot.add_child(shadow)
	var scrap := Polygon2D.new()
	scrap.polygon = points
	scrap.color = slot.get_meta("paper", PAPER)
	scrap.position = centre
	slot.add_child(scrap)

## An index card for one name: on the left his number (or letter, for a free agent) matching his
## pin on the map, with his card-type badge under it; his name, (when he switches on) and what
## he does in handwriting; rarity and games a season top right, and the price tag (or FREE).
## Players on cream (red pin, green for free agents); coaches on blue lined cards.
## In the office it's a printed report instead: white, a coloured stripe down the left (blue, or
## green for free agents), clipped up, typed rather than handwritten, the price printed.
func _report(s: StaffCard, free: bool, mark: String) -> Button:
	if _network:
		return _data_row(s, free, mark)
	var coach := s.is_management()
	var card := FREE_CARD if free else LIST_CARD
	var accent := FREE_GREEN if free else (COACH_BLUE if coach else PIN_RED)
	if _office:
		accent = FREE_GREEN if free else OFFICE_BLUE
	var button := _paper_button(card, Color.WHITE if _office else (COACH_PAPER if coach else PAPER))
	var left := 0.0
	if _office:
		var stripe := ColorRect.new()
		stripe.color = accent
		stripe.size = Vector2(8, card.y)
		button.add_child(stripe)
		left = 8.0
	elif coach:
		var lines := RuledLines.new()
		button.add_child(lines)
		lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var disc := _disc(accent, mark, 19, 18)
	button.add_child(disc)
	disc.position = Vector2(14 + left, 8)
	if s.shown_type() != "":
		var badge := TypeIcon.make(s.shown_type(), 26, true)
		button.add_child(badge)
		badge.position = Vector2(20 + left, 54)
	var text_x := 66.0 + left
	var text_width := card.x - text_x - 140.0
	var name_label := _text(s.display_name.to_upper(), null, 22, OFFICE_INK if _office else INK)
	_fit_one_line(name_label, text_width, 14)
	name_label.custom_minimum_size.x = text_width   ## (it clips, so it needs a width)
	button.add_child(name_label)
	name_label.position = Vector2(text_x, 4)
	var y := 34.0
	if s.timed_text() != "":
		var timed := _timed_line(s, TypeIcon.CLOCK_GREEN, TIMED_GREEN, SOFT, 14, 16)
		button.add_child(timed)
		timed.position = Vector2(text_x, y)
		y += 22.0
	var desc := _text(s.description, null, 16, OFFICE_SOFT) if _office \
			else _text(s.description, _hand, 17, COACH_BLUE if coach else NOTE_BLUE)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = text_width
	desc.max_lines_visible = 2 if y < 40.0 else 1
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_child(desc)
	desc.position = Vector2(text_x, y - 4.0)
	var facts := s.rarity.to_upper()
	if s.is_player():
		facts = "%s  %s" % ["●".repeat(s.max_appearances()), facts]
	var fact_label := _text(facts, null, 13, RARITY_COLOURS.get(s.rarity, SOFT))
	button.add_child(fact_label)
	fact_label.position = Vector2(card.x - 128, 8)
	_pin(button, accent)
	var price := "FREE" if free else "%d coins" % RunState.staff_price(s)
	if _office:
		var printed := _text(price, null, 22, FREE_GREEN if free else OFFICE_INK)
		button.add_child(printed)
		printed.position = Vector2(card.x - 128, 40)
	else:
		var tag := _tag(button, price, free)
		tag.position = Vector2(card.x - 126, 36)
		tag.rotation_degrees = -3
	_ignore_mouse(button)
	button.pressed.connect(func(): _buy(s, free, button))
	return button

## The clock line for someone who switches on later: (clock) FROM 75' · any score.
## On a squad tile it's shorter: (clock) 75' · LOSING.
func _timed_line(s: StaffCard, clock: Color, ink: Color, soft: Color, font_size: int,
		icon_size: int, short: bool = false) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.add_child(TypeIcon.make("clock", icon_size, false, clock))
	if short:
		var when := s.when_text().replace("when ", "").to_upper()
		row.add_child(_text("%d' · %s" % [s.timed_ability().active_from_minute, when], null, font_size, ink))
	else:
		row.add_child(_text(s.timed_text(), null, font_size, ink))
		row.add_child(_text("·  " + s.when_text(), null, font_size, soft))
	return row

## The network's version of a name: a row in the scouting software. A ring with his number or
## letter (matching his pin), name and position, what he does, rarity and the price.
func _data_row(s: StaffCard, free: bool, mark: String) -> Button:
	var card := FREE_CARD if free else LIST_CARD
	var accent := SCREEN_GREEN if free else TEAL
	var button := Button.new()
	button.custom_minimum_size = card
	button.size = card
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var style := _box_style(ROW_FILL if state == "normal" else Color("182740"), 6)
		style.border_color = accent if state == "hover" else ROW_EDGE
		style.set_border_width_all(2 if state == "hover" else 1)
		button.add_theme_stylebox_override(state, style)
	var ring := _disc(SCREEN, mark, 19, 17, accent)
	button.add_child(ring)
	ring.position = Vector2(14, card.y / 2.0 - 19)
	var text_x := 66.0
	var text_width := card.x - text_x - 140.0
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	button.add_child(top)
	top.position = Vector2(text_x, 6)
	var name_label := _text(s.display_name.to_upper(), null, 20, SCREEN_INK)
	top.add_child(name_label)
	var chip := _panel(ROW_EDGE, ROW_EDGE, 0, 4, 3)
	chip.add_child(_text(_position_short(s), null, 14, Color("b9c6d8")))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(chip)
	if s.shown_type() != "":
		var badge := TypeIcon.make(s.shown_type(), 22, true)
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(badge)
	var y := 36.0
	if s.timed_text() != "":
		var timed := _timed_line(s, TypeIcon.CLOCK_GREEN_LIGHT, TypeIcon.CLOCK_GREEN_LIGHT, SCREEN_DIM, 13, 15)
		button.add_child(timed)
		timed.position = Vector2(text_x, y)
		y += 20.0
	var desc := _text(s.description, null, 14, SCREEN_SOFT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = text_width
	desc.max_lines_visible = 2 if y < 40.0 else 1
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	button.add_child(desc)
	desc.position = Vector2(text_x, y)
	var rarity := _text(s.rarity.to_upper(), null, 13, SCREEN_RARITY.get(s.rarity, SCREEN_DIM))
	button.add_child(rarity)
	rarity.position = Vector2(card.x - 126, 12)
	var price := _text("FREE" if free else "%d coins" % RunState.staff_price(s), null, 22,
			SCREEN_GREEN if free else GOLD)
	button.add_child(price)
	price.position = Vector2(card.x - 126, 38)
	_pin(button, accent)                     ## (an invisible "pin": the animations expect one)
	_ignore_mouse(button)
	button.pressed.connect(func(): _buy(s, free, button))
	return button

## GK / DEF / MID / ATT, or STAFF for management.
func _position_short(s: StaffCard) -> String:
	if s.is_management():
		return "STAFF"
	return {"goalkeeper": "GK", "defence": "DEF", "midfield": "MID", "attack": "ATT"}.get(s.line(), "MID")

## The network's "Run new search": a new transfer list, a little dearer each time.
func _search_button() -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(FREE_CARD.x, 76)
	button.size = button.custom_minimum_size
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var style := _box_style(Color(0.18, 0.9, 0.77, 0.12 if state == "normal" else 0.22), 6)
		style.border_color = TEAL
		style.set_border_width_all(2)
		button.add_theme_stylebox_override(state, style)
	var title := _text("RUN NEW SEARCH", null, 24, TEAL)
	button.add_child(title)
	title.position = Vector2(20, 8)
	var cost := _text("%d coins" % RunState.scout_cost(), null, 17, SCREEN_DIM)
	button.add_child(cost)
	cost.position = Vector2(20, 42)
	_ignore_mouse(button)
	button.pressed.connect(_scout)
	return button

## The office's "Send the scouts out": a new transfer list, a little dearer each time.
func _scouts_button() -> Button:
	var button := _paper_button(Vector2(FREE_CARD.x, 96), FRAME_DARK)
	var title := _text("Send the scouts out", null, 26, Color.WHITE)
	button.add_child(title)
	title.position = Vector2(22, 12)
	var words := _text("new reports on your desk  ·  %d coins" % RunState.scout_cost(), null, 18, Color("b9c2cc"))
	button.add_child(words)
	words.position = Vector2(22, 54)
	_ignore_mouse(button)
	button.pressed.connect(_scout)
	return button

## The yellow "Scout again" note: a new transfer list, a little dearer each time.
func _scout_note() -> Button:
	var scouting := RunState.transfer_list_size() > 0
	var button := _paper_button(NOTE_SIZE, NOTE_YELLOW)
	var box := _inner_box(button, 18)
	box.add_child(_text("Scout again", _marker, 30, INK))
	var words := "New names on the transfer list." if scouting \
			else "Needs Scouting: ask the board."
	var note := _text(words, _hand, 20, NOTE_BLUE)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = NOTE_SIZE.x - 36
	box.add_child(note)
	_pin(button, FREE_GREEN)
	_ignore_mouse(button)
	if scouting:
		_tag(button, "%d coins" % RunState.scout_cost(), false)
		button.pressed.connect(_scout)
	else:
		button.disabled = true               ## greyed out until Scouting is bought
		button.modulate = Color(0.6, 0.6, 0.6)
	return button

# ---------- The squad strip ----------

## A filled slot: his name, his badge (and clock if he switches on later), what he does,
## games a season and the sell price, with a solid gold (player) or blue (coach) edge.
func _owned_tile(s: StaffCard, edge: Color) -> Button:
	var button := Button.new()
	button.custom_minimum_size = OWNED_SIZE
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var style := _box_style(Color("1e2a22") if state != "hover" else Color("2a3a2e"), 10)
		style.border_color = edge
		style.set_border_width_all(3)
		button.add_theme_stylebox_override(state, style)
	var box := _inner_box(button, 10)
	box.add_theme_constant_override("separation", 5)
	var name_label := _text(s.display_name.to_upper(), null, 18, Color.WHITE)
	_fit_one_line(name_label, OWNED_SIZE.x - 20, 13)
	box.add_child(name_label)
	var marks := HBoxContainer.new()
	marks.add_theme_constant_override("separation", 7)
	marks.custom_minimum_size.y = TILE_BADGE_SIZE
	box.add_child(marks)
	if s.shown_type() != "":
		marks.add_child(TypeIcon.make(s.shown_type(), TILE_BADGE_SIZE, true))
	if s.timed_text() != "":
		marks.add_child(_timed_line(s, TypeIcon.CLOCK_GREEN_LIGHT, TypeIcon.CLOCK_GREEN_LIGHT,
				TypeIcon.CLOCK_GREEN_LIGHT, 12, 14, true))
	var desc := _text(s.description, null, 12, Color("b9c4b8"))
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = OWNED_SIZE.x - 20
	desc.max_lines_visible = 2
	box.add_child(desc)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)
	var bottom := HBoxContainer.new()
	box.add_child(bottom)
	var games := _text("", null, 12, Color("8fa190"))
	if s.is_player():
		games.text = "●".repeat(s.max_appearances())
	games.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(games)
	bottom.add_child(_text("Sell · %d coins" % RunState.sell_price(s), null, 14, GOLD))
	_ignore_mouse(button)
	button.pressed.connect(_sell.bind(s))
	return button

## An empty slot: a dark inset box with a faint "PLAYER" or "COACH".
func _empty_tile(label: String) -> PanelContainer:
	var tile := PanelContainer.new()
	tile.custom_minimum_size = OWNED_SIZE
	var style := _box_style(SLOT_FILL, 10)
	style.border_color = STRIP_EDGE
	style.set_border_width_all(2)
	tile.add_theme_stylebox_override("panel", style)
	var word := _text(label, null, 18, SLOT_LABEL)
	word.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	word.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tile.add_child(word)
	return tile

# ---------- Helpers ----------

## A flat paper-coloured button (hover: a thin gold edge).
func _paper_button(button_size: Vector2, colour: Color) -> Button:
	var button := Button.new()
	button.custom_minimum_size = button_size
	button.size = button_size
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed"]:
		var style := _box_style(colour, 2)
		style.shadow_color = Color(0, 0, 0, 0.4)
		style.shadow_size = 8
		style.shadow_offset = Vector2(0, 4)
		if state == "hover":
			style.border_color = GOLD
			style.set_border_width_all(3)
		button.add_theme_stylebox_override(state, style)
	return button

## A column inside a button, with `padding` all round.
func _inner_box(button: Button, padding: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, padding)
	button.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	return box

## A drawing pin at the top middle (named "Pin" so a report coming off can leave it behind).
## In the office it's a metal clip instead (still named "Pin", so everything else works the same).
func _pin(parent: Control, colour: Color) -> void:
	var pin := Panel.new()
	pin.name = "Pin"
	pin.size = Vector2(48, 16) if _office else Vector2(18, 18)
	if _network:
		pin.modulate.a = 0.0                     ## a screen row has nothing holding it up
	pin.position = Vector2(parent.custom_minimum_size.x / 2.0 - pin.size.x / 2.0, -8)
	pin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := _box_style(CLIP_GREY, 3) if _office else _box_style(colour, 9)
	style.shadow_color = Color(0, 0, 0, 0.5)
	style.shadow_size = 3
	pin.add_theme_stylebox_override("panel", style)
	parent.add_child(pin)

## A price tag hanging off the bottom-right corner (gold, or green for FREE).
func _tag(button: Button, words: String, free: bool) -> PanelContainer:
	var tag := _panel(FREE_GREEN if free else GOLD, FREE_GREEN if free else GOLD, 0, 6, 6)
	tag.add_child(_text(words, null, 20, Color.WHITE if free else Color("141a15")))
	button.add_child(tag)
	tag.position = button.custom_minimum_size - Vector2(100, 22)
	tag.rotation_degrees = 5
	return tag

func _line(colour: Color, thickness: int) -> ColorRect:
	var line := ColorRect.new()
	line.color = colour
	line.custom_minimum_size.y = thickness
	return line

func _box_style(fill: Color, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	return style

## A rounded panel: fill, edge colour and width, corner radius, padding.
func _panel(fill: Color, edge: Color, edge_width: int, radius: int, padding: int) -> PanelContainer:
	var panel := PanelContainer.new()
	var style := _box_style(fill, radius)
	style.border_color = edge
	style.set_border_width_all(edge_width)
	style.set_content_margin_all(padding)
	panel.add_theme_stylebox_override("panel", style)
	return panel

func _text(words: String, font: Font, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = words
	if font != null:
		label.add_theme_font_override("font", font)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	return label

## Shrink a label's font until its text fits `width` on one line (down to min_size).
## If it still doesn't fit, the end is trimmed with "…" rather than spilling over the edge.
func _fit_one_line(label: Label, width: float, min_size: int) -> void:
	var font := label.get_theme_font("font")
	var font_size := label.get_theme_font_size("font_size")
	while font_size > min_size and font.get_string_size(label.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	label.add_theme_font_size_override("font_size", font_size)
	label.clip_text = true
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS

## Clicks go to the button, not the pieces inside it.
func _ignore_mouse(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(child)

## Faint ruled lines across a coach's index card (drawn behind everything on it).
class RuledLines extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := 27.0
		while y < size.y:
			draw_line(Vector2(0, y), Vector2(size.x, y), RULED_LINE, 1.0)
			y += 28.0
