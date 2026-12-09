class_name SocialView
extends RefCounted
## Friend referrals, phone linking and the offers opt-in.
## "Give 50K, get 50K": a player shares their code; a new friend enters it; both get the bonus.
## Codes need a linked phone (one number per player) so bonuses can't be farmed with fake accounts.

const ERRORS := {
	"bad_phone": "That number doesn't look right. Include the area code, e.g. 07700 900123.",
	"phone_in_use": "That number is already linked to another player.",
	"already_verified": "Your phone is already linked.",
	"too_many_codes": "Too many codes sent today. Please try again tomorrow.",
	"no_code_sent": "Please request a code first.",
	"wrong_code": "That code isn't right. Check the text and try again.",
	"bad_code": "We couldn't find that code. Check it and try again.",
	"too_many_tries": "Too many tries. Request a new code tomorrow.",
	"sms_failed": "We couldn't send a text right now. Please try again later.",
	"sms_unavailable": "Phone linking isn't available yet. Check back soon!",
	"phone_required": "Link your phone first.",
	"already_redeemed": "A friend code has already been used for this phone.",
	"too_late": "Friend codes can only be used in your first 7 days.",
	"own_code": "That's your own code. Share it with a friend instead!",
	"referrer_full": "That friend has already invited the maximum of 10 players.",
	"online_only": "Friend invites need an internet connection.",
}


static func error_text(res: Dictionary) -> String:
	return ERRORS.get(String(res.get("error", "")), "Something went wrong. Please try again.")


static func _toast(host: Node, text: String) -> void:
	host.get_tree().call_group("ui_root", "show_toast", text)


# ---------------------------------------------------------------- lobby card

static func lobby_card(host: Control) -> Control:
	var card := UIKit.panel(UIKit.PANEL, 28, UIKit.CYAN, 22.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	card.add_child(v)
	var head := HBoxContainer.new()
	head.add_child(UIKit.label("INVITE FRIENDS", 28, UIKit.TEXT, 900))
	head.add_child(UIKit.spacer())
	head.add_child(UIKit.label("GIVE 50K · GET 50K", 20, UIKit.GOLD, 900))
	v.add_child(head)
	var s := GameState.social()
	var line := "You and every friend who joins with your code get %s coins." % UIKit.fmt(Economy.REFERRAL_BONUS)
	if int(s["invites"]) > 0:
		line = "%d of %d friends joined · you've earned %s coins." % [int(s["invites"]), Economy.REFERRAL_CAP, UIKit.fmt(int(s["ref_coins"]))]
	var l := UIKit.label(line, 23, UIKit.TEXT_DIM, 600)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var invite := UIKit.button("INVITE", 26, true, UIKit.CYAN)
	invite.add_theme_color_override("font_color", UIKit.BG_DEEP)
	invite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	invite.custom_minimum_size.y = 68
	invite.pressed.connect(func() -> void: open_invite(_root(host)))
	row.add_child(invite)
	if GameState.can_redeem_referral():
		var enter := UIKit.button("I HAVE A CODE", 24, false, UIKit.CYAN)
		enter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		enter.custom_minimum_size.y = 68
		enter.pressed.connect(func() -> void: open_redeem(_root(host)))
		row.add_child(enter)
	v.add_child(row)
	UIKit.lift(card)
	return card


static func _root(n: Node) -> Node:
	return n.get_tree().get_first_node_in_group("ui_root")


# ---------------------------------------------------------------- invite (your code)

static func open_invite(host: Node) -> void:
	if not GameState.social()["phone_verified"]:
		open_phone(host, func() -> void: open_invite(host), "Link your phone to get your invite code.")
		return
	var m := Modal.open(host, "Invite friends", 640)
	m.add_text("Share your code. When a new player enters it in their first 7 days, you both get %s coins. Up to %d friends." % [UIKit.fmt(Economy.REFERRAL_BONUS), Economy.REFERRAL_CAP], 24)
	var code_box := PanelContainer.new()
	code_box.add_theme_stylebox_override("panel", UIKit.box(Color(UIKit.PINK, 0.14), 22, Color(UIKit.CYAN, 0.6), 2, Color.TRANSPARENT, 0, 18.0))
	var code := UIKit.glow(UIKit.label("······", 72, UIKit.TEXT, 800, HORIZONTAL_ALIGNMENT_CENTER), UIKit.CYAN, 14)
	code_box.add_child(code)
	m.content.add_child(code_box)
	var stats := m.add_text("", 22, UIKit.TEXT_DIM)
	var copy := UIKit.button("COPY INVITE MESSAGE", 28, true, UIKit.PINK)
	copy.custom_minimum_size.y = 80
	copy.disabled = true
	m.content.add_child(copy)
	m.add_text("Paste it into a message to your friends. Coins are virtual and have no cash value.", 19, Color(UIKit.TEXT_DIM, 0.75))
	var res := await GameState.referral_info()
	if not is_instance_valid(code):
		return
	if not res.get("ok", false):
		code.text = "—"
		stats.text = error_text(res)
		return
	code.text = String(res["code"])
	stats.text = "%d of %d friends joined · you've earned %s coins" % [int(res["invites"]), int(res["cap"]), UIKit.fmt(int(GameState.social()["ref_coins"]))]
	copy.disabled = false
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(invite_message(String(res["code"])))
		Sfx.play("click")
		copy.text = "COPIED ✓"
		_toast(host, "Invite copied. Paste it into a message!"))


static func invite_message(code: String) -> String:
	var url := String(ProjectSettings.get_setting("application/config/store_url", ""))
	var msg := "Play Spin Central with me! Enter my code %s in your first 7 days and we both get %s free coins." % [code, UIKit.fmt(Economy.REFERRAL_BONUS)]
	return msg + (" " + url if url != "" else "")


# ---------------------------------------------------------------- redeem (a friend's code)

static func open_redeem(host: Node) -> void:
	if not GameState.social()["phone_verified"]:
		open_phone(host, func() -> void: open_redeem(host), "Link your phone to use a friend's code.")
		return
	var m := Modal.open(host, "Friend's code", 620)
	m.add_text("Enter the 6-character code your friend sent you. You'll both get %s coins." % UIKit.fmt(Economy.REFERRAL_BONUS), 24)
	var edit := LineEdit.new()
	edit.placeholder_text = "ABC234"
	edit.max_length = Economy.REF_CODE_LEN
	edit.alignment = HORIZONTAL_ALIGNMENT_CENTER
	edit.custom_minimum_size.y = 90
	edit.add_theme_font_size_override("font_size", 50)
	m.content.add_child(edit)
	var err := m.add_text("", 22, Color("ff8a8a"))
	var go := UIKit.button("GET %s COINS" % UIKit.fmt_short(Economy.REFERRAL_BONUS), 30, true, UIKit.PINK)
	go.custom_minimum_size.y = 80
	m.content.add_child(go)
	edit.text_changed.connect(func(t: String) -> void:
		var up := t.to_upper()
		if up != t:
			edit.text = up
			edit.caret_column = up.length()
		err.text = "")
	var submit := func() -> void:
		if edit.text.length() != Economy.REF_CODE_LEN:
			err.text = "Codes are %d characters." % Economy.REF_CODE_LEN
			return
		go.disabled = true
		var center := go.get_global_rect().get_center()
		var res := await GameState.redeem_referral(edit.text)
		if not is_instance_valid(go):
			return
		go.disabled = false
		if res.get("ok", false):
			Sfx.play("bigwin")
			host.get_tree().call_group("ui_root", "burst_at", center)
			_toast(host, "Friend bonus! +%s coins" % UIKit.fmt(int(res["reward"])))
			m.close()
		else:
			Sfx.play("deny")
			err.text = error_text(res)
	go.pressed.connect(submit)
	edit.text_submitted.connect(func(_t: String) -> void: submit.call())


# ---------------------------------------------------------------- phone link + offers opt-in

## Two steps: number -> 6-digit code. The offers box starts unticked (UK GDPR / PECR).
static func open_phone(host: Node, on_done: Callable = Callable(), why: String = "", first_launch: bool = false) -> Modal:
	var m := Modal.open(host, "Link your phone", 640)
	if why != "":
		m.add_text(why, 25, UIKit.TEXT)
	m.add_text("You and each friend you invite get %s coins. One number per player, so everyone gets a fair bonus. We'll text you a 6-digit code." % UIKit.fmt(Economy.REFERRAL_BONUS), 23)
	var phone := LineEdit.new()
	phone.placeholder_text = "Mobile number"
	phone.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_PHONE
	phone.max_length = 20
	phone.custom_minimum_size.y = 84
	m.content.add_child(phone)
	var code := LineEdit.new()
	code.placeholder_text = "6-digit code"
	code.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	code.max_length = 8
	code.alignment = HORIZONTAL_ALIGNMENT_CENTER
	code.custom_minimum_size.y = 84
	code.visible = false
	m.content.add_child(code)
	var offers := _checkbox("Text me occasional offers and free-coin events. I can stop any time by replying STOP or in Settings.")
	m.content.add_child(offers)
	var err := m.add_text("", 22, Color("ff8a8a"))
	var go := UIKit.button("SEND CODE", 30, true, UIKit.PINK)
	go.custom_minimum_size.y = 80
	m.content.add_child(go)
	if first_launch:
		var skip := UIKit.button("Skip for now", 24, false, UIKit.TEXT_DIM)
		skip.pressed.connect(m.close)
		m.content.add_child(skip)
	m.add_text("We keep your number to stop duplicate accounts and, only if you tick the box, to send offers. It's deleted with your account. See the Privacy Policy.", 18, Color(UIKit.TEXT_DIM, 0.75))

	var stage := {"sent": false}
	go.pressed.connect(func() -> void:
		err.text = ""
		go.disabled = true
		if not stage["sent"]:
			var res := await GameState.phone_start(phone.text)
			if not is_instance_valid(go):
				return
			go.disabled = false
			if res.get("ok", false):
				stage["sent"] = true
				phone.editable = false
				code.visible = true
				go.text = "LINK PHONE"
				_toast(host, "Code sent by text")
			else:
				err.text = error_text(res)
		else:
			var res := await GameState.phone_verify(phone.text, code.text.strip_edges(), offers.button_pressed)
			if not is_instance_valid(go):
				return
			go.disabled = false
			if res.get("ok", false):
				Sfx.play("levelup")
				_toast(host, "Phone linked")
				m.close()
				if on_done.is_valid():
					on_done.call()
			else:
				err.text = error_text(res))
	return m


## An unticked tick-box with wrapping text (the built-in CheckBox can't wrap long text).
static func _checkbox(text: String) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.flat = true
	b.custom_minimum_size.y = 86
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 16)
	var box := Panel.new()
	box.custom_minimum_size = Vector2(44, 44)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tick := UIKit.label("✓", 32, UIKit.BG_DEEP, 900, HORIZONTAL_ALIGNMENT_CENTER)
	tick.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tick.visible = false
	box.add_child(tick)
	var paint := func(on: bool) -> void:
		box.add_theme_stylebox_override("panel", UIKit.box(UIKit.CYAN if on else Color(1, 1, 1, 0.04), 10, UIKit.CYAN if on else Color(1, 1, 1, 0.35), 2))
		tick.visible = on
	paint.call(false)
	b.toggled.connect(paint)
	row.add_child(box)
	var l := UIKit.label(text, 21, UIKit.TEXT, 500)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	b.add_child(row)
	return b
