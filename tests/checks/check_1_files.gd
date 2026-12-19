## Every script, scene and resource in the project loads (catches a typo that breaks a script,
## a scene pointing at a moved file, a card file Godot can't read).
extends "res://tests/test_case.gd"

const SKIP := ["res://.godot", "res://addons"]

func test_everything_loads() -> void:
	var files := []
	_collect("res://", files)
	var broken := []
	for path in files:
		var res := load(path)
		if res == null or (res is GDScript and not res.can_instantiate()):
			broken.append(path)
	ok(broken.is_empty(), "%d files load%s" % [files.size(), "" if broken.is_empty() else "; broken: " + ", ".join(broken)])

func _collect(folder: String, files: Array) -> void:
	if SKIP.has(folder.trim_suffix("/")):
		return
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for f in dir.get_files():
		if f.get_extension() in ["gd", "tscn", "tres"]:
			files.append(folder.path_join(f))
	for sub in dir.get_directories():
		_collect(folder.path_join(sub), files)
