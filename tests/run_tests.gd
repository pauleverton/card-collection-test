## THE TESTS. Open tests/run_tests.tscn and press F6 (Run Current Scene). It runs every check in
## tests/checks/, prints each failure to the Output panel and shows the summary on screen.
## From a terminal (what Claude runs): godot --headless --path . res://tests/run_tests.tscn
## (exit code 1 if anything failed). Only these checks: add  -- matches  (any part of a file name).
## Nothing here touches your saves or settings (saves go to a test profile, settings are put back). Leave tests/ out of exported builds (export
## preset > Resources > exclude filter: tests/*).
extends Control

const CHECKS_FOLDER := "res://tests/checks"
const TEST_PROFILE := 9                  ## user://profile_9: the tests' own save folder

var passed := 0
var failed: Array = []
var warnings: Array = []

func _ready() -> void:
	var only := Array(OS.get_cmdline_user_args())
	var summary := Label.new()
	summary.position = Vector2(40, 40)
	summary.add_theme_font_size_override("font_size", 28)
	summary.text = "Running tests..."
	add_child(summary)
	var started := Time.get_ticks_msec()
	var speed := SettingsState.anim_time
	var sort := SettingsState.hand_sort
	var profile := SaveState.profile
	SaveState.profile = TEST_PROFILE         ## anything that saves goes to a test folder, never yours
	for file in _check_files():
		if not only.is_empty() and not only.any(func(o): return file.get_file().contains(o)):
			continue
		var script: GDScript = load(CHECKS_FOLDER.path_join(file))
		if script == null or not script.can_instantiate():
			record(false, "%s can't run: a script it uses has an error (the first SCRIPT ERROR above says where)" % file)
			continue
		var check: Node = script.new()
		check.runner = self
		add_child(check)
		for method in check.get_method_list():
			var name: String = method["name"]
			if not name.begins_with("test_"):
				continue
			check.current = "%s %s" % [file.get_basename(), name.trim_prefix("test_")]
			print("… ", check.current)
			await check.call(name)
		check.queue_free()
	SettingsState.anim_time = speed          ## the screen checks change these: put them back
	SettingsState.hand_sort = sort
	SaveState.profile = profile
	var seconds := (Time.get_ticks_msec() - started) / 1000.0
	var lines := []
	for w in warnings:
		lines.append("WARN  " + w)
	for f in failed:
		lines.append("FAIL  " + f)
	if failed.is_empty():
		lines.append("ALL PASSED: %d checks, %d warnings (%.0fs)" % [passed, warnings.size(), seconds])
	else:
		lines.append("FAILED: %d of %d checks (%.0fs)" % [failed.size(), passed + failed.size(), seconds])
	for line in lines:
		print(line)
	summary.text = "\n".join(lines.slice(maxi(lines.size() - 22, 0)))   ## the last lines fit the window
	summary.add_theme_color_override("font_color", Color("6fd08c") if failed.is_empty() else Color("ff7a6b"))
	if DisplayServer.get_name() == "headless":
		get_tree().quit(0 if failed.is_empty() else 1)

func record(condition: bool, what: String) -> void:
	if condition:
		passed += 1
	else:
		failed.append(what)
		print("FAIL  ", what)

func warning(what: String) -> void:
	warnings.append(what)

func _check_files() -> Array:
	var files := Array(DirAccess.get_files_at(CHECKS_FOLDER)).filter(func(f): return f.ends_with(".gd"))
	files.sort()
	return files
