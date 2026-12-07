class_name SubPanelView
extends Control
## THE SUBS PANEL over the pitch: the bench, to pick who comes on (who comes off is picked in the
## squad column, see SquadView). Then the fourth official's board goes up for a moment.
## Part of the match screen, in its own file to keep match_screen.gd short.

signal cancelled
signal confirmed

const MARKER_FONT := "res://Images+themes/Themes/permanent_marker.ttf"
const BACKGROUND := Color("0e1812", 0.97)
const EDGE := Color("4f6b58")
const TITLE_COLOUR := Color("f2b233")
const NOTE_COLOUR := Color("8fa190")
const ON_COLOUR := Color("5fbf77")           ## coming on: green
const OFF_COLOUR := Color("e0574a")          ## coming off: red
const BLOCKED_FILL := Color("8b1e1e")
const BLOCKED_TINT := Color(0.45, 0.45, 0.45)
const TILE_WIDTH := 368
const BENCH_COLUMNS := 3
const BOARD_SIZE := Vector2(400, 170)
const BOARD_FILL := Color("111111")
const BOARD_EDGE := Color("3a3a3a")
const BOARD_HOLD := 1.4                      ## seconds the board stays up

var picked_on: StaffCard = null              ## who's coming on (null = nobody picked yet)
var _off: StaffCard = null                   ## who's coming off (picked in the squad column)
var _background := Panel.new()
var _picker := Control.new()                 ## everything but the board
var _note: Label
var _bench := GridContainer.new()
var _go := Button.new()
var _outline_of := {}                        ## bench player → his outline
var _board := Panel.new()
var _board_off: Label
var _board_on: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP     ## nothing underneath can be clicked while it's open
	_background.add_theme_stylebox_override("panel", _box(BACKGROUND, EDGE, 2, 14))
	_background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_background)
	_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_picker)
	var title := _label("SUBSTITUTION", 40, TITLE_COLOUR)
	title.add_theme_font_override("font", load(MARKER_FONT))
	title.position = Vector2(32, 18)
	_picker.add_child(title)
	_note = _label("", 20, NOTE_COLOUR)
	_note.position = Vector2(36, 76)
	_picker.add_child(_note)
	var heading := _label("COMING ON", 18, ON_COLOUR)
	heading.position = Vector2(32, 124)
	_picker.add_child(heading)
	_bench.columns = BENCH_COLUMNS
	_bench.position = Vector2(32, 154)
	_bench.add_theme_constant_override("h_separation", 12)
	_bench.add_theme_constant_override("v_separation", 10)
	_picker.add_child(_bench)
	var cancel := Button.new()
	cancel.text = "Cancel"
	UiStyle.secondary(cancel)
	cancel.position = Vector2(820, 500)
	cancel.size = Vector2(130, 60)
	cancel.pressed.connect(func(): cancelled.emit())
	_picker.add_child(cancel)
	_go.text = "Make the sub"
	UiStyle.primary(_go)
	_go.add_theme_font_size_override("font_size", 24)
	_go.position = Vector2(966, 500)
	_go.size = Vector2(210, 60)
	_go.pressed.connect(func(): confirmed.emit())
	_picker.add_child(_go)
	## The fourth official's board, in the middle (hidden until a sub is made).
	_board.add_theme_stylebox_override("panel", _box(BOARD_FILL, BOARD_EDGE, 6, 10))
	_board.size = BOARD_SIZE
	_board.visible = false
	add_child(_board)
	_board_off = _label("", 34, OFF_COLOUR)
	_board_off.position = Vector2(30, 34)
	_board.add_child(_board_off)
	_board_on = _label("", 34, ON_COLOUR)
	_board_on.position = Vector2(30, 100)
	_board.add_child(_board_on)

## Open it: the bench as tiles (anyone who can't come on is greyed, with the reason).
func open(m: MatchRules) -> void:
	picked_on = null
	_outline_of.clear()
	for child in _bench.get_children():
		_bench.remove_child(child)
		child.queue_free()
	for p in RunState.bench():
		_bench.add_child(_bench_tile(m, p))
	_note.text = "%d of %d sub%s left  ·  pick who comes off on the left" % [
			m.subs_left(), RunState.subs_allowed(), "" if RunState.subs_allowed() == 1 else "s"]
	_background.visible = true
	_picker.visible = true
	_board.visible = false
	visible = true
	set_off(null)

## Who's coming off (picked in the squad column): shown in the note; the button needs both.
func set_off(off: StaffCard) -> void:
	_off = off
	if off != null:
		var left := _note.text.split("  ·  ")[0]
		_note.text = "%s  ·  %s coming off" % [left, off.display_name]
	_update_go()

## The board goes up over the pitch (red off, green on), stays a moment, then everything closes.
func board_moment(off_name: String, on_name: String) -> void:
	_picker.visible = false
	_background.visible = false
	_board_off.text = "◀  " + off_name.to_upper()
	_board_on.text = "▶  " + on_name.to_upper()
	_board.position = (size - BOARD_SIZE) / 2
	_board.visible = true
	await get_tree().create_timer(SettingsState.t(BOARD_HOLD)).timeout
	visible = false

func _pick_on(p: StaffCard) -> void:
	picked_on = p
	for player in _outline_of:
		_outline_of[player].add_theme_stylebox_override("panel", _outline(player == p))
	_update_go()

func _update_go() -> void:
	_go.disabled = _off == null or picked_on == null

## A bench player's tile in a holder that draws his outline when picked; click to pick him.
func _bench_tile(m: MatchRules, p: StaffCard) -> Control:
	var holder := PanelContainer.new()
	holder.custom_minimum_size.x = TILE_WIDTH
	holder.add_theme_stylebox_override("panel", _outline(false))
	var tile := SquadTileView.new()
	tile.setup(p)
	holder.add_child(tile)
	tile.show_state(m)
	var blocker := m.come_on_blocker(p)
	if blocker != "":
		tile.modulate = BLOCKED_TINT
		var tag := PanelContainer.new()
		tag.add_theme_stylebox_override("panel", _box(BLOCKED_FILL, Color.TRANSPARENT, 0, 4, 8, 3))
		tag.add_child(_label(blocker.to_upper(), 14, Color.WHITE))
		tag.position = Vector2(TILE_WIDTH - 190, 6)
		tile.add_child(tag)
		return holder
	var button := Button.new()
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(_pick_on.bind(p))
	holder.add_child(button)                 ## on top of the tile, the same size
	_outline_of[p] = holder
	return holder

func _outline(picked: bool) -> StyleBoxFlat:
	return _box(Color.TRANSPARENT, ON_COLOUR if picked else Color.TRANSPARENT, 5, 13, 4, 4)

func _box(fill: Color, edge: Color, width: int, radius: int, margin_x: int = 16, margin_y: int = 12) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = margin_x
	style.content_margin_right = margin_x
	style.content_margin_top = margin_y
	style.content_margin_bottom = margin_y
	return style

func _label(text: String, font_size: int, colour: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", colour)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label
