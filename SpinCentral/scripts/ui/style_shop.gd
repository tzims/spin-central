class_name StyleShop
extends RefCounted
## Machine styles: buy a colour scheme with coins (new ones unlock as you level up), then use it
## on any machine. Prices are set so a regular player can earn each one by playing.


static func open(host: Node, machine_id: String, on_change: Callable) -> void:
	var m := Modal.open(host, "Machine styles", 660)
	m.add_text("Change how %s looks. Styles are bought once with coins and unlock as you level up." % LeaderboardView.machine_name(machine_id), 22)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(600, 900)
	m.content.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	_fill(list, machine_id, on_change)


static func _fill(list: VBoxContainer, machine_id: String, on_change: Callable) -> void:
	for ch in list.get_children():
		ch.queue_free()
	for c in Economy.COSMETICS:
		list.add_child(_row(c, list, machine_id, on_change))


static func _row(c: Dictionary, list: VBoxContainer, machine_id: String, on_change: Callable) -> Control:
	var id := String(c["id"])
	var owned := GameState.owns(id)
	var using := GameState.equipped(machine_id) == id
	var club_rank := int(c.get("club_rank", 0))
	var club_locked := club_rank > int(GameState.club()["best_rank"])
	var locked := GameState.level < int(c["level"]) or club_locked
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIKit.box(Color(1, 1, 1, 0.07 if using else 0.04), 20, Color(UIKit.CYAN, 0.7) if using else Color(1, 1, 1, 0.08), 2 if using else 1, Color.TRANSPARENT, 0, 12.0))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 16)
	p.add_child(h)
	var sw := MachineThemes.swatch(id, 92)
	if locked:
		sw.modulate = Color(1, 1, 1, 0.35)
	h.add_child(sw)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var name := String(c["name"])
	if id == "teal" and machine_id == MagmaMath.MACHINE_ID:
		name = "Molten (original)"
	v.add_child(UIKit.label(name, 28, UIKit.TEXT if not locked else UIKit.TEXT_DIM, 900))
	var sub := ""
	if using:
		sub = "In use"
	elif owned:
		sub = "Owned"
	elif club_locked:
		sub = "Club exclusive · reach %s club rank" % ClubRules.rank_name(club_rank)
	elif locked:
		sub = "Unlocks at level %d" % int(c["level"])
	elif club_rank > 0:
		sub = "Club exclusive · free"
	else:
		sub = "%s coins" % UIKit.fmt(int(c["price"]))
	v.add_child(UIKit.label(sub, 20, UIKit.GOLD if (not owned and not locked) else UIKit.TEXT_DIM, 700))
	var b: Button
	if using:
		b = UIKit.button("IN USE", 22, false, UIKit.CYAN)
		b.disabled = true
	elif owned:
		b = UIKit.button("USE", 22, true, UIKit.CYAN)
		b.pressed.connect(func() -> void:
			b.disabled = true
			var r := await GameState.equip_cosmetic(machine_id, id)
			if r.get("ok", false):
				on_change.call(id)
			_fill(list, machine_id, on_change))
	elif locked:
		b = UIKit.button(ClubRules.rank_name(club_rank).to_upper() if club_locked else "LV %d" % int(c["level"]), 22, false, UIKit.TEXT_DIM)
		b.disabled = true
	else:
		b = UIKit.button("GET" if int(c["price"]) == 0 else "BUY", 22, true, UIKit.GOLD)
		b.disabled = not GameState.can_afford(int(c["price"]))
		b.pressed.connect(func() -> void:
			b.disabled = true
			var r := await GameState.buy_cosmetic(id)
			if r.get("ok", false):
				Sfx.play("coins")
				var e := await GameState.equip_cosmetic(machine_id, id)
				if e.get("ok", false):
					on_change.call(id)
			_fill(list, machine_id, on_change))
	b.custom_minimum_size = Vector2(130, 64)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	return p
