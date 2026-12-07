class_name GroundView
extends Control
## Your ground, round the pitch on the match screen, drawn in code and seen from above. It grows
## with the Ground club upgrade (RunState.ground_level()):
##   0 the park: trees, a footpath, a bench, a handful of people and a man with his dog.
##   1 two stands: a rail, a small covered stand, a terrace, floodlights, local adverts, a tea bar.
##   2 four stands: four separate stands (two roofed), floodlight pylons, an away end.
##   3 the same, plus executive boxes along the main stand and glowing advert boards.
## The pitch itself is the PitchView, placed on top at pitch_rect(). celebrate() makes your fans
## jump (at the park, the dog runs about); celebrate(false) is their goal: only the away fans jump.
## Display only.
## The seated fans (up to ~2,400) are NOT drawn in _draw: redrawing them every frame of a goal
## celebration made the match stutter. They're built once per level as CrowdBlocks (one block of
## seats between two stairways each), drawn once, and a celebration just moves the blocks.
## Layers, bottom to top: the ground (_draw), the fans, the phone flashes, the TopLayer (roofs,
## boards, dugouts, floodlights). Each level function draws its bottom or top part (`top`).

## Where the pitch sits inside the ground (the ground fills the rest).
const PITCH_INSET := Rect2(96, 62, 1016, 398)
const CHEER_TIME := 3.5          ## how long the crowd celebrates a goal (game-speed scaled)
const HOME := Color("f2b233")    ## your colours (until the team colour is picked: backlog)
const HOME_DARK := Color("161616")
const AWAY := Color("c8282d")
const SEATS := Color("2a3442")
const ROOF := Color("b9c0c7")
const HAIR := [Color("2b1d14"), Color("3b2a1c"), Color("1a1410"), Color("6b4a2a"), Color("c9a061"), Color("8a8a8a")]

var level := 0:
	set(value):
		level = value
		_build_crowd()
		queue_redraw()
## 0 = still, 1 = the height of a goal celebration.
var cheer := 0.0:
	set(value):
		cheer = value
		_move_crowd()
## Whose goal it is: true = yours (your fans jump), false = theirs (only the away fans jump).
var _cheer_home := true
var _rng := RandomNumberGenerator.new()
## Phone flashes get their own dice, so they never shift where the crowd is drawn.
var _flash_rng := RandomNumberGenerator.new()
var _bold: FontVariation
var _cheer_tween: Tween
var _blocks: Array = []                  ## the CrowdBlocks of seated fans
var _flashes: Node2D                     ## phone flashes, over the fans (redrawn while celebrating)
var _top: Node2D                         ## roofs, boards, dugouts, floodlights: over the fans
var _c: CanvasItem = self                ## what the drawing helpers draw on (this, or the top layer)
const SEAT_GAP := 5.2                    ## seat spacing in the stands
const BLOCK_SEATS := 14                  ## a stairway every 14 seats: one CrowdBlock between two

## One block of seated fans, drawn once. A celebration moves the whole block up and down.
class CrowdBlock extends Node2D:
	var spots := PackedVector2Array()
	var shirts := PackedColorArray()
	var hair := PackedColorArray()
	var away := false                    ## their fans (jump for their goals)
	var phase := 0.0                     ## its own beat, so the stand bounces in a ripple
	func _draw() -> void:
		for i in spots.size():
			draw_circle(spots[i], 2.7, shirts[i])
			draw_circle(spots[i] + Vector2(0.2, -0.3), 1.3, hair[i])

## The phone flashes when you score, drawn over the fans.
class FlashLayer extends Node2D:
	var ground: GroundView
	func _draw() -> void:
		ground._draw_flashes(self)

## Everything that sits over the fans (roofs, boxes, boards, dugouts, floodlights), drawn once.
class TopLayer extends Node2D:
	var ground: GroundView
	func _draw() -> void:
		ground._c = self
		ground._draw_level(true)
		ground._c = ground

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_bold = FontVariation.new()
	_bold.base_font = ThemeDB.fallback_font
	_bold.variation_embolden = 0.9

## The pitch's place inside this view (match_screen puts the PitchView there).
func pitch_rect() -> Rect2:
	return PITCH_INSET

## A goal: that side's fans go up, then settle. `ours` = false for their goal.
func celebrate(ours := true) -> void:
	_cheer_home = ours
	if _cheer_tween:
		_cheer_tween.kill()
	_cheer_tween = create_tween()
	_cheer_tween.tween_property(self, "cheer", 1.0, SettingsState.t(0.15))
	_cheer_tween.tween_property(self, "cheer", 0.0, SettingsState.t(CHEER_TIME)) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)

## A celebration frame: move the blocks of fans, redraw the flashes. Only the park and the
## terrace (people drawn in _draw) need the whole ground redrawn, and they're cheap.
func _move_crowd() -> void:
	for block in _blocks:
		block.position.y = -_jump(block.phase, block.away)
	if _flashes != null:
		_flashes.queue_redraw()
	if level <= 1:
		queue_redraw()

func _draw() -> void:
	_c = self
	_draw_level(false)

## The ground under the fans (top = false), or what sits over them (top = true, the TopLayer).
func _draw_level(top: bool) -> void:
	_rng.seed = 7 + level                    ## the same people every time it's drawn
	match level:
		0:
			if not top:
				_park()
		1: _two_stands(top)
		_: _four_stands(top, level >= 3)

# ---------- Little drawing helpers ----------

## How high someone is off the ground right now, each on their own beat: your fans jump for
## your goals, the away fans (`away`) for theirs.
func _jump(phase: float, away := false) -> float:
	if cheer <= 0.0 or away == _cheer_home:
		return 0.0
	var t := Time.get_ticks_msec() / 1000.0
	return absf(sin(t * 9.0 + phase)) * 3.0 * cheer

## Someone standing about (park, terraces): a coat and a head.
func _person(at: Vector2, coat: Color, s := 1.0, away := false) -> void:
	at.y -= _jump(at.x * 0.7, away)
	_c.draw_circle(at + Vector2(0, 3) * s, 5.0 * s, coat)
	_c.draw_circle(at - Vector2(0, 3) * s, 3.2 * s, Color("e8c3a0"))

## A shirt: mostly your colours, some others; `home` = the home end (almost all yours).
func _shirt(home: bool, rng: RandomNumberGenerator = _rng) -> Color:
	var r := rng.randf()
	if home:
		return HOME if r < 0.7 else (HOME_DARK if r < 0.92 else Color("efefef"))
	if r < 0.38:
		return HOME
	if r < 0.6:
		return Color("1c1c1c")
	if r < 0.7:
		return Color("efefef")
	return [Color("3a5a8a"), Color("7a2a2a"), Color("5a5a5a"), Color("2f5a3a"), Color("8a6a4a")][rng.randi() % 5]

## Rows of seats in a stand (rows run along the pitch side). The fans in them are CrowdBlocks
## (see _build_crowd()).
func _stand(r: Rect2, along_x: bool) -> void:
	_c.draw_rect(r, SEATS)
	var rows := int((r.size.y if along_x else r.size.x) / SEAT_GAP)
	for row in rows:
		var a := Vector2(r.position.x, r.position.y + row * SEAT_GAP) if along_x else Vector2(r.position.x + row * SEAT_GAP, r.position.y)
		var b := Vector2(r.end.x, r.position.y + row * SEAT_GAP) if along_x else Vector2(r.position.x + row * SEAT_GAP, r.end.y)
		_c.draw_line(a, b, Color(0, 0, 0, 0.18), 1.0)

## Each level's stands: [seats, rows run along x, how full, home end, away section from (0-1, -1 = none)].
## (Their seats are drawn by _two_stands() / _four_stands(); keep the rectangles the same.)
func _stands() -> Array:
	match level:
		1:
			return [[Rect2(360, 4, 488, 48), true, 0.4, false, -1.0]]
		2, 3:
			return [[Rect2(240, 2, 728, 48), true, 0.72, false, -1.0],      ## main stand (far side)
					[Rect2(290, 474, 628, 46), true, 0.62, false, -1.0],     ## opposite
					[Rect2(6, 100, 82, 322), false, 0.78, true, -1.0],       ## the home end
					[Rect2(1120, 130, 82, 262), false, 0.48, false, 0.6]]    ## the away end, their fans in a block
	return []

## Build the seated fans for this level, once: who sits where, in what colours. Each block of
## seats between two stairways becomes a CrowdBlock (the away section is its own blocks).
func _build_crowd() -> void:
	for block in _blocks:
		block.queue_free()
	_blocks.clear()
	for layer in [_flashes, _top]:
		if layer != null:
			layer.queue_free()
	_flashes = null
	_top = null
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 + level                     ## the same crowd every match
	for stand in _stands():
		var r: Rect2 = stand[0]
		var along_x: bool = stand[1]
		var density: float = stand[2]
		var home: bool = stand[3]
		var away_from: float = stand[4]
		var rows := int((r.size.y if along_x else r.size.x) / SEAT_GAP)
		var seats := int((r.size.x if along_x else r.size.y) / SEAT_GAP)
		for row in rows:
			var block: CrowdBlock = null
			for s in seats:
				if s % BLOCK_SEATS == 0 or block == null:
					block = null
				if s % BLOCK_SEATS == BLOCK_SEATS - 1 or rng.randf() > density:
					continue
				var section := away_from >= 0.0 and float(s) / seats > away_from
				if away_from >= 0.0 and not section and float(s + 2) / seats > away_from:
					continue                      ## the empty seats keeping the fans apart
				var at := Vector2(r.position.x + s * SEAT_GAP + SEAT_GAP / 2, r.position.y + row * SEAT_GAP + SEAT_GAP / 2) if along_x \
						else Vector2(r.position.x + row * SEAT_GAP + SEAT_GAP / 2, r.position.y + s * SEAT_GAP + SEAT_GAP / 2)
				at += Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))
				var shirt: Color
				if section:                       ## their fans: mostly in their red, some in black or white
					var k := rng.randf()
					shirt = AWAY if k < 0.8 else (Color("1c1c1c") if k < 0.9 else Color("efefef"))
				else:
					shirt = _shirt(home, rng)
				var hair: Color = HAIR[rng.randi() % HAIR.size()]
				if block == null or block.away != section:
					block = CrowdBlock.new()
					block.away = section
					block.phase = at.x * 0.37 + at.y
					add_child(block)
					_blocks.append(block)
				block.spots.append(at)
				block.shirts.append(shirt)
				block.hair.append(hair)
	_flashes = FlashLayer.new()               ## over the fans...
	_flashes.ground = self
	add_child(_flashes)
	_top = TopLayer.new()                     ## ...and the roofs and boards over everything
	_top.ground = self
	add_child(_top)

## Phone flashes over your fans when you score (a new set ~8 times a second). Not in the away section.
func _draw_flashes(layer: Node2D) -> void:
	if cheer <= 0.3 or not _cheer_home:
		return
	for stand in _stands():
		var ours: Rect2 = stand[0]
		var away_from: float = stand[4]
		if away_from >= 0.0:
			if stand[1]:
				ours.size.x *= away_from
			else:
				ours.size.y *= away_from
		_flash_rng.seed = int(Time.get_ticks_msec() / 120.0) * 31 + int(ours.position.x)
		for k in int(cheer * ours.get_area() / 900.0):
			layer.draw_circle(Vector2(_flash_rng.randf_range(ours.position.x, ours.end.x), _flash_rng.randf_range(ours.position.y, ours.end.y)),
					1.6, Color(1, 1, 1, 0.8 * cheer))

func _roof(r: Rect2) -> void:
	_c.draw_rect(r, ROOF)
	var k := 0.0
	while k < r.size.x:
		_c.draw_line(Vector2(r.position.x + k, r.position.y), Vector2(r.position.x + k, r.end.y), Color(0, 0, 0, 0.12), 1.0)
		k += 8.0
	_c.draw_rect(r, Color(0, 0, 0, 0.3), false, 1.0)

func _tree(at: Vector2, r: float) -> void:
	_c.draw_circle(at + Vector2(4, 5), r, Color(0, 0, 0, 0.25))
	_c.draw_circle(at, r, Color("1f3d22"))
	_c.draw_circle(at + Vector2(-r * 0.3, -r * 0.3), r * 0.6, Color("2a5030"))

## An advert board: a coloured strip with a name on it. `glow` = an LED board (level 3).
func _board(r: Rect2, fill: Color, words: String, ink: Color, glow := false) -> void:
	if glow:
		_c.draw_rect(r.grow(2), Color(fill, 0.35))
	_c.draw_rect(r, fill)
	_c.draw_rect(r, Color(0, 0, 0, 0.35), false, 1.0)
	var size_px := int(r.size.y * 0.72)
	_c.draw_string(_bold, Vector2(r.position.x, r.position.y + r.size.y / 2 + size_px * 0.36), words,
			HORIZONTAL_ALIGNMENT_CENTER, r.size.x, size_px, ink)

func _floodlight(at: Vector2, tall: bool) -> void:
	for rr in ([46.0, 30.0, 16.0] if tall else [16.0]):
		_c.draw_circle(at, rr, Color(1, 1, 0.85, 0.06 if tall else 0.18))
	if tall:
		_c.draw_rect(Rect2(at - Vector2(9, 6), Vector2(18, 12)), Color("dfe3e6"))
		for k in 3:
			_c.draw_rect(Rect2(at + Vector2(-7 + k * 5, -4), Vector2(4, 8)), Color(1, 1, 0.8))
	else:
		_c.draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color("cfd3d6"))

# ---------- The park ----------

func _park() -> void:
	_c.draw_rect(Rect2(Vector2.ZERO, size), Color("2a4a2e"))
	for i in 60:
		_c.draw_circle(Vector2(_rng.randf_range(0, size.x), _rng.randf_range(0, size.y)), _rng.randf_range(10, 40),
				Color(0.1, 0.2, 0.1, 0.18))
	var path := PackedVector2Array()             ## a footpath across the bottom and up the right
	for k in 41:
		var t := k / 40.0
		path.append(Vector2(-20 + t * 1250, 515 - 60 * sin(t * PI) - t * t * 470))
	_c.draw_polyline(path, Color("7d7258"), 18.0)
	for at in [Vector2(40, 40), Vector2(78, 18), Vector2(30, 110), Vector2(1170, 40), Vector2(1132, 16),
			Vector2(1180, 120), Vector2(300, 22), Vector2(360, 28), Vector2(860, 22), Vector2(40, 480), Vector2(1170, 470)]:
		_tree(at, _rng.randf_range(18, 28))
	_c.draw_rect(Rect2(520, 482, 60, 14), Color("6b4a2e"))   ## a bench
	_c.draw_rect(Rect2(522, 496, 4, 8), Color("3f2a1a"))
	_c.draw_rect(Rect2(574, 496, 4, 8), Color("3f2a1a"))
	_c.draw_circle(Vector2(600, 490), 7, Color("1f3a24"))    ## a bin
	for at in [Vector2(150, 44), Vector2(170, 46), Vector2(1040, 44)]:   ## bags dumped on the touchline
		_c.draw_rect(Rect2(at, Vector2(16, 9)), Color("26407a"))
	## the man and his dog (the dog runs about when you score)
	_person(Vector2(700, 490), Color("6b4b2a"), 1.2)
	var dog := Vector2(728, 502)
	if cheer > 0.0:
		var t := Time.get_ticks_msec() / 1000.0
		dog += Vector2(sin(t * 5.0) * 40.0, -absf(cos(t * 5.0)) * 22.0) * cheer
	_c.draw_line(Vector2(704, 492), dog, Color(0.15, 0.15, 0.15), 1.0)
	_c.draw_circle(dog, 6, Color("8a5a2b"))
	_c.draw_circle(dog + Vector2(6, -3), 3.5, Color("8a5a2b"))
	for at in [Vector2(410, 484), Vector2(424, 488), Vector2(880, 482), Vector2(900, 484), Vector2(960, 40),
			Vector2(240, 40), Vector2(1140, 260)]:
		_person(at, [Color("b33a3a"), Color("2c4f8a"), Color("444444"), Color("6a8f3a")][_rng.randi() % 4])

# ---------- Two stands ----------

func _two_stands(top: bool) -> void:
	var stand := Rect2(360, 4, 488, 48)                            ## covered stand, far side
	if top:                                                        ## over the fans
		_c.draw_rect(Rect2(stand.position.x - 6, 0, stand.size.x + 12, 8), Color("2c5a3a"))   ## its roof edge
		_c.draw_rect(PITCH_INSET.grow(14), Color(1, 1, 1, 0.85), false, 2.0)   ## the rail
		var boards := [["DAVE'S TYRES", Color("d23b2f"), Color.WHITE], ["THE RED LION", Color("1f3d6b"), Color("f2d27a")],
				["KEBAB KING", Color("f2c14e"), Color("2a1d00")], ["A1 PLUMBING", Color.WHITE, Color("1f3d6b")],
				["MAJESTIC CARS", Color("232323"), Color("f2b233")]]
		for i in boards.size():
			_board(Rect2(140 + i * 190, 464, 170, 16), boards[i][1], boards[i][0], boards[i][2])
		_c.draw_rect(Rect2(520, 44, 60, 14), Color("2d3a4a"))         ## dugouts
		_c.draw_rect(Rect2(628, 44, 60, 14), Color("2d3a4a"))
		_c.draw_rect(Rect2(1000, 488, 70, 28), Color("e0d6c2"))       ## the tea bar
		_c.draw_string(_bold, Vector2(1000, 507), "TEA BAR", HORIZONTAL_ALIGNMENT_CENTER, 70, 11, Color("6b4b2a"))
		for at in [Vector2(56, 26), Vector2(1152, 26), Vector2(56, 496), Vector2(1152, 496)]:
			_floodlight(at, false)
		return
	_c.draw_rect(Rect2(Vector2.ZERO, size), Color("3a4a38"))
	_c.draw_rect(Rect2(70, 40, 1068, 442), Color("70756c"))          ## hard standing round the pitch
	_stand(stand, true)
	var terrace := Rect2(8, 110, 80, 300)                          ## open terrace behind your goal
	for k in 9:
		_c.draw_rect(Rect2(terrace.position.x + k * 9, terrace.position.y, 9, terrace.size.y),
				Color(0.5, 0.5, 0.5) if k % 2 == 0 else Color(0.55, 0.55, 0.55))
	for k in 70:
		_person(Vector2(_rng.randf_range(terrace.position.x + 6, terrace.end.x - 6),
				_rng.randf_range(terrace.position.y + 6, terrace.end.y - 6)), _shirt(true), 0.6)
	_c.draw_rect(Rect2(1124, 110, 76, 300), Color("3f5a34"))          ## a grass bank behind theirs
	for at in [Vector2(1142, 200), Vector2(1172, 260), Vector2(1152, 320)]:
		_person(at, Color("444444"), 0.6)          ## same size as the terrace crowd
	for at in [Vector2(1140, 140), Vector2(1158, 148), Vector2(1176, 138), Vector2(1150, 166), Vector2(1170, 170)]:
		_person(at, AWAY, 0.6, true)                               ## a few who've travelled

# ---------- Four stands ----------

func _four_stands(top: bool, boxes: bool) -> void:
	if top:                                                        ## over the fans
		_roof(Rect2(234, 0, 740, 16))                              ## main stand (far side), roofed
		if boxes:                                                  ## executive boxes along its back
			_c.draw_rect(Rect2(250, 16, 708, 10), Color("1a2230"))
			for k in 30:
				_c.draw_rect(Rect2(254 + k * 23.4, 18, 19, 6), Color(1, 0.86, 0.55, 0.85))
		_roof(Rect2(284, 506, 640, 16))                            ## opposite, roofed
		_c.draw_rect(Rect2(520, 46, 60, 12), Color("1f2a38"))         ## dugouts
		_c.draw_rect(Rect2(628, 46, 60, 12), Color("1f2a38"))
		var names := ["CITY MOTORS", "NORTH BANK BREWERY", "YOUR TEAM", "PIE SHOP", "GREENFIELD BUILDERS"]
		var fills := [Color("1f3d6b"), Color("d23b2f"), Color("232323"), Color("f2c14e"), Color("1f6b4a")]
		var inks := [Color.WHITE, Color.WHITE, HOME, Color("2a1d00"), Color.WHITE]
		for i in 5:
			_board(Rect2(140 + i * 190, 464, 170, 12), fills[i], names[i], inks[i], boxes)
			if boxes and i != 2:                                   ## LED boards on the far side too (not over the dugouts)
				_board(Rect2(140 + i * 190, 46, 170, 10), fills[(i + 2) % 5], names[(i + 2) % 5], inks[(i + 2) % 5], true)
		for at in [Vector2(40, 30), Vector2(1168, 30), Vector2(40, 492), Vector2(1168, 492)]:
			_floodlight(at, true)
		return
	_c.draw_rect(Rect2(Vector2.ZERO, size), Color("2f3a2e"))
	_c.draw_rect(Rect2(78, 44, 1052, 434), Color("6b7068"))
	_stand(Rect2(240, 2, 728, 48), true)                           ## main stand (far side)
	_stand(Rect2(290, 474, 628, 46), true)                         ## opposite
	_stand(Rect2(6, 100, 82, 322), false)                          ## the home end (behind your goal)
	_stand(Rect2(1120, 130, 82, 262), false)                       ## the away end, their fans in a block
