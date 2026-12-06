class_name SquadView
extends VBoxContainer
## THE SQUAD COLUMN down the left of the match screen: players under ON THE PITCH, management
## under DUGOUT. Builds the tiles, keeps their chips up to date, and makes them react
## (card boosts, "SAVED!", "LUCKY!", Stoke's spin). Part of the match screen, in its own file
## to keep match_screen.gd short. The match is passed in as m.

const SQUAD_GAP := 8                                 ## space between the tiles and headings
const PLAYERS_COLOUR := Color("f2b233")              ## "ON THE PITCH" heading
const COACHES_COLOUR := Color("7fb2f0")              ## "DUGOUT" heading
const HEADING_NOTE := Color("8fa190")
const DROPPED_COLOUR := Color("ff5a4a")
const SPIN_LAPS := 2                ## times the spotlight goes all the way round before slowing
const SWITCHED_OFF_TINT := Color(0.45, 0.45, 0.45)

var tiles: Array = []                    ## the SquadTileViews (not the headings)
var _dugout_heading: Control = null      ## players always go above this

## The matchday squad: players under ON THE PITCH, management under DUGOUT.
func build(m: MatchRules) -> void:
	add_theme_constant_override("separation", SQUAD_GAP)
	var players := RunState.match_players()
	add_child(_heading("ON THE PITCH",
			"%d / %d" % [players.size(), RunState.matchday_players()], PLAYERS_COLOUR))
	var compact := players.size() > RunState.MATCHDAY_PLAYERS   ## 4 or 5 players: smaller tiles so all fit
	for p in players:
		_add_tile(m, p, compact)
	if not RunState.coaches().is_empty():
		_dugout_heading = _heading("DUGOUT", "coaches always play", COACHES_COLOUR)
		add_child(_dugout_heading)
		for c in RunState.coaches():
			_add_tile(m, c)

## Every tile's ability chip: ON / FROM 75' / WHEN LOSING.
func show_state(m: MatchRules) -> void:
	for tile in tiles:
		tile.show_state(m)

## The squad's pops for a card: everyone who boosts it, once for every time the card counts,
## with an "Again!" from whoever repeats it between rounds. [[tile, text, pause], ...]
func boost_pops(m: MatchRules, card: ActionCard) -> Array:
	var triggers := 1 + StackingRules.card_repeats(m, card)
	var again_uis := []
	for ui in tiles:
		for i in StackingRules.card_repeats_from(m, ui.player, card):
			again_uis.append(ui)
	var pops := []
	for t in triggers:
		for ui in tiles:
			var label := StackingRules.boost_label(m, ui.player, card)
			if label != "":
				pops.append([ui, label, 0.25])
		if t < triggers - 1 and t < again_uis.size():   ## (a boss's repeat has no tile to shout)
			pops.append([again_uis[t], "Again!", 0.35])
	return pops

## The staff in helpers pop with text ("SAVED!", "LUCKY!"), one after another.
## Returns who popped, in the order they did (for the commentary).
func react_helpers(helpers: Array, text: String) -> Array:
	var popped := []
	var delay := 0.0
	for ui in tiles:
		if ui.player in helpers:
			ui.react(text, delay)
			popped.append(ui.player)
			delay += SettingsState.t(0.25)
	return popped

## Your keeper saved their penalty: the staff who helped pop, like The Wall's "+10".
## A keeper who sets the save % shouts "SAVED!"; a helper who adds to it shows his "+5%".
func react_penalty_helpers(m: MatchRules) -> void:
	var helpers: Array = m.penalty_helpers()
	var delay := 0.0
	for ui in tiles:
		if ui.player in helpers:
			var sets_it := false
			var bonus := 0
			for a in ui.player.active_abilities(m):
				sets_it = sets_it or a.penalty_save_percent(m) > PenaltyRules.PEN_SAVE
				bonus += a.penalty_save_bonus(m)
			ui.react("SAVED!" if sets_it else "+%d%%" % bonus, delay)
			delay += SettingsState.t(0.25)

## Stoke: a spotlight runs down your players, slowing down, and stops on each one the rules
## dropped. That tile pops "DROPPED!" and greys out. Before the hand is dealt.
## say = the match screen's commentary function.
func drop_roulette(m: MatchRules, say: Callable) -> void:
	if m.dropped.is_empty():
		return
	await get_tree().process_frame       ## let the tiles get their size first (for the pop)
	say.call("Who misses out?")
	## In the spin: player tiles that weren't already switched off for another reason.
	var spin := tiles.filter(func(t): return t.player.is_player() \
			and (not RunState.switched_off.has(t.player) or m.dropped.has(t.player)))
	for loser in m.dropped:
		var target := -1
		for j in spin.size():
			if spin[j].player == loser:
				target = j
		var n := spin.size()
		var steps := n * SPIN_LAPS + target
		for i in steps + 1:
			for t in spin:
				t.spotlight(false)
			spin[i % n].spotlight(true)
			var gap := lerpf(0.06, 0.35, pow(float(i) / steps, 2))   ## fast, then slowing
			await get_tree().create_timer(SettingsState.t(gap)).timeout
		var hit = spin[target]
		hit.react("DROPPED!", 0.0, DROPPED_COLOUR)
		await get_tree().create_timer(SettingsState.t(0.6)).timeout
		hit.spotlight(false)
		hit.modulate = SWITCHED_OFF_TINT
		say.call("%s misses out." % loser.display_name)
		spin.remove_at(target)          ## (a second drop can't land on him again)
	for t in spin:
		t.spotlight(false)
		t.modulate = Color.WHITE         ## everyone still playing back to normal

func _add_tile(m: MatchRules, staff: StaffCard, compact: bool = false) -> void:
	var tile := SquadTileView.new()
	tile.setup(staff, compact)
	if RunState.switched_off.has(staff) and not m.dropped.has(staff):
		tile.modulate = SWITCHED_OFF_TINT   ## switched off by the boss this match
	add_child(tile)
	if staff.is_player() and _dugout_heading != null:
		move_child(tile, _dugout_heading.get_index())   ## players stay above the dugout
	tiles.append(tile)

## A heading row: title on the left, a small note on the right.
func _heading(title: String, note: String, colour: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	var title_label := Label.new()
	title_label.text = title
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.add_theme_font_size_override("font_size", 18)
	title_label.add_theme_color_override("font_color", colour)
	row.add_child(title_label)
	var note_label := Label.new()
	note_label.text = note
	note_label.add_theme_font_size_override("font_size", 15)
	note_label.add_theme_color_override("font_color", HEADING_NOTE)
	row.add_child(note_label)
	return row
