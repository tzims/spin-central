extends SceneTree
## Loads every script so parse and type errors show up in one run.
## godot --headless --path SpinCentral --script res://tools/check_scripts.gd

func _initialize() -> void:
	await process_frame
	var bad := 0
	var stack := ["res://scripts", "res://tools", "res://tests"]
	while not stack.is_empty():
		var dir: String = stack.pop_back()
		for d in DirAccess.get_directories_at(dir):
			stack.append(dir + "/" + d)
		for f in DirAccess.get_files_at(dir):
			if f.ends_with(".gd"):
				var s: Script = load(dir + "/" + f)
				if s == null or not s.can_instantiate():
					print("FAILED: ", dir + "/" + f)
					bad += 1
	print("checked scripts, %d failed" % bad)
	quit(1 if bad > 0 else 0)
