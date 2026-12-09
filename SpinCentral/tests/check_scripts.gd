extends SceneTree
## Loads every script under res://scripts so parse errors show up in one run.

func _init() -> void:
	var bad := 0
	var files := _collect("res://scripts")
	for f in files:
		var s: Script = load(f)
		if s == null or not s.can_instantiate():
			printerr("BROKEN: " + f)
			bad += 1
	print("checked %d scripts, %d broken" % [files.size(), bad])
	quit(1 if bad > 0 else 0)


func _collect(dir: String) -> Array:
	var out := []
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		out += _collect(dir.path_join(d))
	return out
