extends SceneTree
## Builds every style of every sound and prints its length and how long it took to make.
## godot --headless --path SpinCentral --script res://tools/sound_check.gd [-- --save=<folder>]
## --save writes each one as a .wav to listen to outside the game.

func _initialize() -> void:
	var save := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--save="):
			save = a.substr(7)
	var synth := SfxSynth.new(3)
	var total := 0
	var bad := 0
	for s in SfxSynth.SOUNDS:
		for o in s["options"]:
			var t0 := Time.get_ticks_msec()
			var st := synth.make(String(s["id"]), String(o[0]))
			var ms := Time.get_ticks_msec() - t0
			total += ms
			if st.is_empty() or st[0].get_length() <= 0.0:
				bad += 1
				print("EMPTY %s/%s" % [s["id"], o[0]])
				continue
			print("%-10s %-9s %5.2fs  %4d ms" % [s["id"], o[0], st[0].get_length(), ms])
			if save != "" and st[0] is AudioStreamWAV:
				(st[0] as AudioStreamWAV).save_to_wav("%s/%s__%s.wav" % [save, s["id"], o[0]])
	print("all styles built in %d ms, %d empty" % [total, bad])
	quit(1 if bad > 0 else 0)
