class_name SfxSynth
extends RefCounted
## Makes every sound effect in code, in several styles per sound, so the Sound Lab can play each
## option and the player's pick is built at start-up. "classic" is the original sound of each.
## Files dropped into res://audio/sfx_library/<sound id>/ are offered as options too.

const RATE := 22050
const HI_RATE := 44100 ## bells, coins and sparkles: their shine sits above what 22 kHz can hold
const COIN_VARIANTS := 8
const LIBRARY := "res://audio/sfx_library"

## Every sound in the game: what it's for, and the styles to choose from.
const SOUNDS := [
	# ---- Volt Grid: its own electric set, a different sound for every animation
	{"id": "volt_spin", "name": "Volt Grid: reels start", "when": "Pressing SPIN on Volt Grid.", "options": [
		["surge", "Power surge", "Detuned synths sweeping up as the power comes on."],
		["servo", "Servo", "A quick electric motor whine."],
		["flick", "Switch flick", "A switch clicks and a hum rises."]]},
	{"id": "volt_stop", "name": "Volt Grid: reel lands", "when": "Each Volt Grid reel landing.", "options": [
		["socket", "Socket", "A low thump with a metal contact click."],
		["plug", "Plug in", "Two short synth blips stepping down."],
		["magnet", "Magnet", "A small metallic tock."]]},
	{"id": "volt_core", "name": "Volt Grid: Volt Core lands", "when": "A Volt Core (the wild) landing.", "options": [
		["tesla", "Tesla coil", "Crackling sparks, a deep drop and a glass chime."],
		["arc", "Arc", "A buzzing electric arc over a hum."],
		["crystal", "Crystal", "A quick glass chord with a low hit."]]},
	{"id": "volt_near", "name": "Volt Grid: two Cores showing", "when": "Two Volt Cores showing while the last reels spin.", "options": [
		["capacitor", "Capacitor", "A rising whine, like a flash charging."],
		["pulse", "Pulses", "Three rising electric pulses."],
		["hum", "Hum", "A swelling power-line hum."]]},
	{"id": "volt_tease", "name": "Volt Grid: one Core away", "when": "The last reels crawling when Overload is one Core away.", "options": [
		["dynamo", "Dynamo", "A generator spinning up, crackling faster and faster."],
		["geiger", "Counter", "Clicks speeding up over a rising tone."],
		["pulse", "Power pulse", "Deep electric thumps speeding up."]]},
	{"id": "volt_link", "name": "Volt Grid: gems link", "when": "Lightning linking a winning group of gems.", "options": [
		["arc", "Lightning arc", "Crackles and a falling electric sweep."],
		["chain", "Chain", "Glassy blips running up, one per link."],
		["snap", "Snap", "One sharp electric snap with a ring."]]},
	{"id": "volt_charge", "name": "Volt Grid: cells charge", "when": "Grid cells charging up after a win.", "options": [
		["fill", "Fill up", "A soft synth chord swelling up."],
		["bloop", "Bloop", "A rising bubble with a shimmer."],
		["ping", "Ping", "Two glassy pings."]]},
	{"id": "volt_cell", "name": "Volt Grid: cell powers on", "when": "Each cell lighting up as Overload starts (plays fast, many times).", "options": [
		["blip", "Blip", "A tiny bright blip."],
		["tick", "Relay", "A dry relay tick."],
		["spark", "Spark", "A tiny spark."]]},
	{"id": "volt_overload", "name": "Volt Grid: Overload starts", "when": "The Overload bonus triggering.", "options": [
		["blackout", "Blackout", "The power drops out, then comes back in one huge surge."],
		["reactor", "Reactor", "A long synth build into a boom and a big chord."],
		["thunder", "Thunder", "A thunderclap, lightning and a big chord."]]},
	{"id": "volt_retrigger", "name": "Volt Grid: more free spins", "when": "More Overload spins won.", "options": [
		["jolt", "Jolt", "A zap into a bright synth chord."],
		["recharge", "Recharge", "A climbing synth run over a boom."],
		["chime", "Glass chime", "A glassy chord running up."]]},
	{"id": "volt_win", "name": "Volt Grid: win", "when": "A winning spin on Volt Grid.", "options": [
		["synth", "Synth pluck", "A bright plucked synth run."],
		["glass", "Glass", "Glassy bells running up."],
		["chip", "Chiptune", "A quick retro square-wave run."]]},
	{"id": "volt_bigwin", "name": "Volt Grid: Big Win", "when": "The Big Win celebration on Volt Grid.", "options": [
		["anthem", "Synth anthem", "A boom, a huge synth chord and glass bells."],
		["laser", "Laser show", "Laser sweeps into a synth chord."]]},
	{"id": "volt_megawin", "name": "Volt Grid: Mega Win", "when": "Mega and Epic Win celebrations on Volt Grid.", "options": [
		["anthem", "Synth anthem", "Three rising synth chords, crackling sparks and a glass cascade."],
		["storm", "Storm", "Thunder, a long build and a huge chord."]]},
	# ---- everything else
	{"id": "click", "name": "Button tap", "when": "Every button and card you tap.", "options": [
		["classic", "Classic", "The original short electronic tick."],
		["pop", "Soft pop", "A round, bubbly pop. Light and friendly."],
		["wood", "Wood tap", "A tiny marimba knock, like tapping a wooden key."],
		["glass", "Glass tink", "A small bright bell. Crisp, premium feel."]]},
	{"id": "tab", "name": "Page switch", "when": "Tapping a page on the bottom bar.", "options": [
		["pluck", "Pluck", "A short plucked string note."],
		["marimba", "Marimba", "A warm wooden note."],
		["bubble", "Bubble", "A rising bubble pop."]]},
	{"id": "swipe", "name": "Swipe", "when": "Swiping between the home pages.", "options": [
		["air", "Air swish", "A soft airy swish."],
		["flick", "Flick", "A quick swish with a little tick at the end."],
		["low", "Low swoosh", "A deeper, gentler swoosh."]]},
	{"id": "deny", "name": "Not allowed", "when": "Tapping something locked, or that costs more coins than you have.", "options": [
		["classic", "Classic", "The original two low beeps."],
		["bonk", "Muted bonk", "Two soft wooden knocks going down."],
		["buzz", "Soft buzz", "A short, low, muffled buzz."]]},
	{"id": "reward", "name": "Reward", "when": "Claiming rewards, equipping a new look, the game finishing loading.", "options": [
		["chest", "Treasure", "Rising bells with a sparkle on top."],
		["chime", "Chime", "A bright marimba arpeggio."],
		["sparkle", "Sparkle", "A shimmer of tiny bells over a soft chord."]]},
	{"id": "spin", "name": "Reels start", "when": "The moment you press SPIN.", "options": [
		["classic", "Classic", "The original noise whoosh."],
		["ratchet", "Ratchet", "A mechanical reel clicking up to speed."],
		["motor", "Motor", "A rising electric whirr."]]},
	{"id": "stop", "name": "Reel stop", "when": "Each reel landing.", "options": [
		["classic", "Classic", "The original thump with a tick."],
		["thunk", "Thunk", "A deep, solid wooden thunk."],
		["clack", "Clack", "A crisp wood-block clack."],
		["soft", "Soft", "A gentle low pluck."]]},
	{"id": "win", "name": "Small win", "when": "Any winning spin.", "options": [
		["classic", "Classic", "The original rising beeps."],
		["bells", "Bells", "Four shiny bells, rising."],
		["marimba", "Marimba", "A happy wooden arpeggio."],
		["sparkle", "Sparkle", "Bells with a shimmer."]]},
	{"id": "coin", "name": "Coin", "when": "Coins counting up after a win (plays many times in a row).", "options": [
		["classic", "Real coins", "Metal coins clinking (eight slightly different ones)."],
		["arcade", "Arcade", "A two-note game coin blip."],
		["chime", "Chime", "A tiny bell ping."]]},
	{"id": "coins", "name": "Coin handful", "when": "Medium wins and buying things.", "options": [
		["classic", "Real coins", "A handful of metal coins."],
		["arcade", "Arcade", "A quick run of coin blips."],
		["chime", "Chimes", "A little spill of bell pings."]]},
	{"id": "coin_pile", "name": "Coin pile", "when": "Big wins: a pile of coins pouring out.", "options": [
		["classic", "Real coins", "A big pile of metal coins."],
		["arcade", "Arcade", "A long cascade of coin blips."],
		["chime", "Chimes", "A shower of bell pings."]]},
	{"id": "bigwin", "name": "Big win", "when": "The Big Win celebration.", "options": [
		["classic", "Classic", "The original beeping arpeggio over a boom."],
		["fanfare", "Fanfare", "A brass chord hit, bells and a bass boom."],
		["bells", "Bell cascade", "Falling bells, a boom and a sparkle."]]},
	{"id": "megawin", "name": "Mega win", "when": "Mega and Epic Win celebrations.", "options": [
		["classic", "Classic", "The original double arpeggio."],
		["fanfare", "Grand fanfare", "Brass chords climbing to a big finish, with bells."],
		["epic", "Epic", "Boom, rising brass, bell cascade and shimmer."]]},
	{"id": "levelup", "name": "Level up", "when": "Reaching a new level and earning achievements.", "options": [
		["classic", "Classic", "The original rising beeps."],
		["fanfare", "Fanfare", "A short three-note brass fanfare."],
		["bells", "Bells", "A bell arpeggio with sparkle."]]},
	{"id": "charge", "name": "Charge", "when": "Magma Vaults build-ups; a mission finished.", "options": [
		["classic", "Classic", "The original rising tone."],
		["fm", "Power up", "A bright electric sweep upwards."],
		["plucks", "Rising plucks", "Quick plucked notes climbing."]]},
	{"id": "zap", "name": "Zap", "when": "Magma Vaults paylines lighting up.", "options": [
		["classic", "Classic", "The original buzzy zap."],
		["crackle", "Crackle", "Sharp electric crackles."],
		["laser", "Laser", "A falling laser zip."]]},
	{"id": "overload", "name": "Overload", "when": "A Magma Vaults feature starting.", "options": [
		["classic", "Classic", "Riser, zap and boom."],
		["power", "Power surge", "Riser into a brass hit, bells and boom."]]},
	{"id": "wild_land", "name": "Special symbol lands", "when": "A Magma Vaults wild landing.", "options": [
		["classic", "Classic", "Thump with a shimmer."],
		["bell", "Bell strike", "A deep boom with a big bell."],
		["sparkle", "Sparkle", "A thump and a burst of sparkles."]]},
	{"id": "tease", "name": "Near miss build-up", "when": "The last reels spinning on when a bonus is close.", "options": [
		["classic", "Classic", "The original buzzy riser."],
		["heartbeat", "Heartbeat", "Low thumps speeding up under a riser."],
		["strings", "Tremolo", "A shivering rising tremolo."]]},
	{"id": "retrigger", "name": "Retrigger", "when": "More free spins won inside a bonus.", "options": [
		["classic", "Classic", "Beeps over a boom."],
		["bells", "Bells", "A bell arpeggio over a boom."]]},
	{"id": "thud", "name": "Vault slam", "when": "Magma Vaults: a Vault locking in place.", "options": [
		["classic", "Classic", "A heavy iron door."],
		["deep", "Deep clang", "A deeper boom with a metal clang."]]},
	{"id": "tick", "name": "Wheel tick", "when": "The Magma Wheel's pegs flicking the pointer.", "options": [
		["classic", "Classic", "The original bright tick."],
		["wood", "Wood", "A tiny wooden tock."],
		["click", "Click", "A dry plastic click."]]},
	{"id": "lava", "name": "Lava pour", "when": "Magma Vaults: lava flowing over the reels.", "options": [
		["classic", "Classic", "A boom and a bubbling rumble."],
		["sizzle", "Sizzle", "A deep boom, rumble and hiss."]]},
]

var rate := RATE
var _rng := RandomNumberGenerator.new()


func _init(sd: int = 7) -> void:
	_rng.seed = sd


static func info(id: String) -> Dictionary:
	for s in SOUNDS:
		if s["id"] == id:
			return s
	return {}


## The default style for a sound: "classic" when there is one (the game sounds as before until
## someone picks), otherwise the first.
static func default_option(id: String) -> String:
	var opts: Array = info(id).get("options", [])
	for o in opts:
		if o[0] == "classic":
			return "classic"
	return String(opts[0][0]) if not opts.is_empty() else ""


## Files in res://audio/sfx_library/<id>/ (.wav or .ogg), as option keys "file:<path>".
static func library_files(id: String) -> Array:
	var out := []
	var dir := LIBRARY + "/" + id
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		var ext := f.get_extension().to_lower()
		if ext == "wav" or ext == "ogg" or ext == "mp3":
			out.append("file:" + dir + "/" + f)
	return out


## Loads a sound file (imported, or straight from disk if it hasn't been imported yet).
static func load_file(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		return load(path) as AudioStream
	var abs_path := ProjectSettings.globalize_path(path)
	match path.get_extension().to_lower():
		"wav":
			return AudioStreamWAV.load_from_file(abs_path)
		"ogg":
			return AudioStreamOggVorbis.load_from_file(abs_path)
		"mp3":
			return AudioStreamMP3.load_from_file(abs_path)
	return null


## The sound(s) for one style: one stream, or several variants (coins) that play at random.
func make(id: String, key: String) -> Array[AudioStream]:
	var out: Array[AudioStream] = []
	if key.begins_with("file:"):
		var s := load_file(key.substr(5))
		if s:
			out.append(s)
		return out
	if id == "coin":
		for k in COIN_VARIANTS:
			out.append(_coin_variant(key, k))
		return out
	rate = RATE
	var b := _design(id, key)
	out.append(wav(b, rate))
	return out


# ---------------------------------------------------------------- the designs

func _design(id: String, key: String) -> PackedFloat32Array:
	match id + "/" + key:
		# ---- Volt Grid (E major, bright synths, glass and electricity)
		"volt_spin/surge":
			return mix(supersaw(0.38, [110.0, 165.0], 0.5, 0.02, 0.3, 0.02, 0.12, 2.0), swish(0.3, 0.25, 0.05, 0.3), 0.0)
		"volt_spin/servo":
			return lowpass(tremolo_square(0.34, 160.0, 520.0, 0.35, 34.0), 0.25)
		"volt_spin/flick":
			rate = HI_RATE
			return mix(click_noise(0.012, 0.7, 3200.0), lowpass(fm_sweep(0.32, 180.0, 820.0, 0.3), 0.4), 0.01)
		"volt_stop/socket":
			rate = HI_RATE
			var so := mix(tone(0.12, 170.0, 75.0, 32.0, 0.8), click_noise(0.01, 0.5, 4200.0), 0.0)
			return mix(so, bell(0.08, 1318.5, 0.12, 2.76, 2.0, 45.0), 0.004)
		"volt_stop/plug":
			return lowpass(mix(square(0.045, 659.26, 0.3, 30.0), square(0.07, 493.88, 0.3, 30.0), 0.035), 0.35)
		"volt_stop/magnet":
			rate = HI_RATE
			return mix(bell(0.16, 330.0, 0.6, 2.76, 3.0, 28.0), tone(0.08, 120.0, 60.0, 40.0, 0.5), 0.0)
		"volt_core/tesla":
			rate = HI_RATE
			var te := mix(crackle(0.32, 0.35, 16), tone(0.6, 180.0, 50.0, 5.0, 0.8, 0.3), 0.0)
			return mix(te, glass_chord([1318.5, 1975.5, 2637.0], 1.0, 0.18), 0.05)
		"volt_core/arc":
			rate = HI_RATE
			var ar := mix(arc_noise(0.5, 0.6), hum(0.55, 110.0, 0.35), 0.0)
			return mix(ar, bell(0.9, 659.26, 0.25, 3.5, 2.0, 4.0), 0.03)
		"volt_core/crystal":
			rate = HI_RATE
			return mix(boom(0.35), glass_arp([1318.5, 1661.2, 1975.5, 2637.0], 0.025, 0.9, 0.22), 0.0)
		"volt_near/capacitor":
			rate = HI_RATE
			return mix(whine(0.5, 900.0, 2800.0, 0.3), hum(0.5, 98.0, 0.12), 0.0)
		"volt_near/pulse":
			rate = HI_RATE
			var pu := PackedFloat32Array()
			var notes := [659.26, 830.61, 987.77]
			for k in notes.size():
				pu = mix(pu, mix(pop(0.08, notes[k] * 0.6, notes[k], 0.5), bell(0.2, notes[k] * 2.0, 0.12, 3.5, 1.5, 14.0), 0.0), k * 0.08)
			return pu
		"volt_near/hum":
			return hum(0.55, 98.0, 0.6, 147.0)
		"volt_tease/dynamo":
			var dy := lowpass(tremolo_saw(1.1, 55.0, 220.0, 0.5, 6.0), 0.16)
			rate = RATE
			var t := 0.05
			var gap := 0.16
			while t < 1.05:
				dy = mix(dy, click_noise(0.015, 0.35 + t * 0.3, 3000.0 + _rng.randf() * 3000.0), t)
				t += gap
				gap = maxf(0.03, gap * 0.82)
			return dy
		"volt_tease/geiger":
			rate = HI_RATE
			var ge := tone(1.1, 220.0, 880.0, 0.3, 0.12, 0.2)
			var t2 := 0.0
			var gap2 := 0.13
			while t2 < 1.05:
				ge = mix(ge, click_noise(0.01, 0.7, 2500.0 + _rng.randf() * 2500.0), t2)
				t2 += gap2 * _rng.randf_range(0.7, 1.2)
				gap2 = maxf(0.022, gap2 * 0.86)
			return ge
		"volt_tease/pulse":
			var pp := lowpass(saw_glide(1.1, 80.0, 320.0, 0.12), 0.2)
			var t3 := 0.0
			var gap3 := 0.3
			while t3 < 1.05:
				pp = mix(pp, mix(tone(0.12, 95.0, 55.0, 24.0, 0.8, 0.2), fm_sweep(0.05, 900.0, 300.0, 0.12), 0.0), t3)
				t3 += gap3
				gap3 = maxf(0.1, gap3 * 0.8)
			return pp
		"volt_link/arc":
			rate = HI_RATE
			var la := mix(crackle(0.26, 0.7, 10), fm_sweep(0.3, 2600.0, 700.0, 0.3), 0.0)
			return mix(la, hum(0.3, 110.0, 0.15), 0.02)
		"volt_link/chain":
			rate = HI_RATE
			return glass_arp([987.77, 1318.5, 1661.2, 1975.5, 2637.0, 3322.4], 0.035, 0.35, 0.25)
		"volt_link/snap":
			rate = HI_RATE
			var sn := mix(click_noise(0.02, 0.45, 3000.0), noise(0.06, 0.3, 60.0), 0.0)
			sn = mix(sn, tone(0.1, 160.0, 70.0, 30.0, 0.5), 0.0)
			return mix(sn, bell(0.5, 2637.0, 0.2, 3.5, 1.6, 8.0), 0.01)
		"volt_charge/fill":
			return supersaw(0.34, [329.63, 415.3, 493.88], 0.45, 0.02, 0.22, 0.12, 0.16)
		"volt_charge/bloop":
			rate = HI_RATE
			return mix(pop(0.14, 300.0, 1300.0, 0.6), bell(0.35, 1975.5, 0.15, 3.5, 1.5, 9.0), 0.06)
		"volt_charge/ping":
			rate = HI_RATE
			return mix(bell(0.3, 1318.5, 0.4, 3.5, 1.8, 10.0), bell(0.4, 1975.5, 0.35, 3.5, 1.8, 9.0), 0.07)
		"volt_cell/blip":
			rate = HI_RATE
			return pop(0.04, 1500.0, 2200.0, 0.5)
		"volt_cell/tick":
			rate = HI_RATE
			return mix(click_noise(0.012, 0.7, 3600.0), tone(0.02, 2400.0, 2000.0, 120.0, 0.15), 0.0)
		"volt_cell/spark":
			rate = HI_RATE
			return crackle(0.06, 0.6, 3)
		"volt_overload/blackout":
			rate = HI_RATE
			var bo := mix(lowpass(saw_glide(0.38, 600.0, 45.0, 0.35), 0.3), hum(0.38, 98.0, 0.3, 40.0), 0.0)
			bo = mix(bo, crackle(0.35, 0.9, 18), 0.55)
			bo = mix(bo, boom(1.3), 0.58)
			bo = mix(bo, supersaw(1.5, [164.81, 329.63, 415.3, 493.88], 0.55, 0.05, 0.3, 0.01, 0.5), 0.58)
			return mix(bo, glass_arp([1318.5, 1661.2, 1975.5, 2637.0, 3322.4], 0.06, 1.0, 0.16), 0.7)
		"volt_overload/reactor":
			var re := supersaw(1.0, [55.0, 110.0], 0.4, 0.01, 0.35, 0.6, 0.05, 4.0)
			re = mix(re, boom(1.3), 1.0)
			re = mix(re, supersaw(1.4, [164.81, 329.63, 415.3, 493.88], 0.5, 0.06, 0.28, 0.01, 0.5), 1.0)
			return mix(re, crackle(0.5, 0.5, 14), 1.0)
		"volt_overload/thunder":
			rate = HI_RATE
			var th := mix(thunder(1.8, 0.8), crackle(0.4, 1.0, 20), 0.0)
			th = mix(th, supersaw(1.3, [164.81, 329.63, 415.3, 493.88], 0.4, 0.05, 0.25, 0.05, 0.5), 0.35)
			return mix(th, glass_arp([1975.5, 2637.0, 3322.4], 0.07, 0.9, 0.15), 0.45)
		"volt_retrigger/jolt":
			rate = HI_RATE
			var jo := mix(crackle(0.18, 0.8, 8), boom(0.5), 0.0)
			return mix(jo, supersaw(0.7, [329.63, 415.3, 493.88, 659.26], 0.5, 0.06, 0.3, 0.01, 0.3), 0.08)
		"volt_retrigger/recharge":
			var rc := boom(0.5)
			var notes2 := [329.63, 415.3, 493.88, 659.26, 830.61, 987.77]
			for k in notes2.size():
				rc = mix(rc, saw_pluck(0.25, notes2[k], 0.35), k * 0.05)
			return rc
		"volt_retrigger/chime":
			rate = HI_RATE
			return mix(boom(0.4), glass_arp([1318.5, 1661.2, 1975.5, 2637.0], 0.05, 0.8, 0.22), 0.0)
		"volt_win/synth":
			var ws := PackedFloat32Array()
			var notes3 := [659.26, 830.61, 987.77, 1318.5]
			for k in notes3.size():
				ws = mix(ws, saw_pluck(0.3, notes3[k], 0.4), k * 0.06)
			return ws
		"volt_win/glass":
			rate = HI_RATE
			return glass_arp([1318.5, 1661.2, 1975.5, 2637.0], 0.06, 0.6, 0.28)
		"volt_win/chip":
			var wc := PackedFloat32Array()
			var notes4 := [659.26, 830.61, 987.77, 1318.5]
			for k in notes4.size():
				wc = mix(wc, square(0.12, notes4[k], 0.25, 14.0), k * 0.055)
			return lowpass(wc, 0.45)
		"volt_bigwin/anthem":
			rate = HI_RATE
			var ba := mix(boom(1.0), supersaw(1.6, [164.81, 329.63, 415.3, 493.88, 659.26], 0.55, 0.04, 0.3, 0.02, 0.6), 0.0)
			ba = mix(ba, glass_arp([1318.5, 1661.2, 1975.5, 2637.0, 3322.4], 0.08, 1.0, 0.16), 0.1)
			return mix(ba, crackle(0.4, 0.4, 10), 0.0)
		"volt_bigwin/laser":
			rate = HI_RATE
			var bl := fm_sweep(0.25, 2600.0, 400.0, 0.35)
			bl = mix(bl, fm_sweep(0.25, 3000.0, 500.0, 0.3), 0.12)
			bl = mix(bl, boom(1.0), 0.24)
			return mix(bl, supersaw(1.4, [164.81, 329.63, 415.3, 493.88], 0.5, 0.05, 0.28, 0.02, 0.5), 0.24)
		"volt_megawin/anthem":
			rate = HI_RATE
			var ma := boom(1.2)
			ma = mix(ma, supersaw(0.34, [220.0, 277.18, 329.63], 0.5, 0.05, 0.25, 0.01, 0.08), 0.0)
			ma = mix(ma, supersaw(0.34, [246.94, 311.13, 369.99], 0.5, 0.05, 0.25, 0.01, 0.08), 0.32)
			ma = mix(ma, supersaw(1.8, [164.81, 329.63, 415.3, 493.88, 659.26], 0.6, 0.05, 0.32, 0.01, 0.7), 0.64)
			ma = mix(ma, boom(1.0), 0.64)
			ma = mix(ma, glass_arp([3322.4, 2637.0, 1975.5, 1661.2, 1318.5, 1661.2, 1975.5, 2637.0, 3322.4], 0.06, 1.0, 0.14), 0.7)
			return mix(ma, crackle(0.8, 0.5, 20), 0.64)
		"volt_megawin/storm":
			rate = HI_RATE
			var st := thunder(1.6, 0.7)
			st = mix(st, supersaw(0.8, [55.0, 110.0], 0.35, 0.01, 0.3, 0.5, 0.05, 4.0), 0.2)
			st = mix(st, boom(1.2), 1.0)
			st = mix(st, supersaw(1.8, [164.81, 329.63, 415.3, 493.88, 659.26], 0.6, 0.05, 0.3, 0.01, 0.7), 1.0)
			return mix(st, glass_arp([1318.5, 1661.2, 1975.5, 2637.0, 3322.4, 2637.0, 3322.4], 0.07, 1.0, 0.15), 1.05)
		# ---- taps and pages
		"click/classic":
			return tone(0.045, 1300.0, 900.0, 70.0, 0.25)
		"click/pop":
			rate = HI_RATE
			return mix(pop(0.06, 380.0, 820.0, 0.6), noise(0.004, 0.15, 900.0), 0.0)
		"click/wood":
			rate = HI_RATE
			return marimba(0.09, 1567.0, 0.6, 26.0)
		"click/glass":
			rate = HI_RATE
			return bell(0.18, 2349.0, 0.5, 2.0, 1.1, 22.0)
		"tab/pluck", "tab/classic":
			rate = HI_RATE
			return pluck(0.3, 659.3, 0.6, 0.55)
		"tab/marimba":
			rate = HI_RATE
			return marimba(0.28, 783.99, 0.6, 12.0)
		"tab/bubble":
			rate = HI_RATE
			return pop(0.09, 300.0, 1100.0, 0.55)
		"swipe/air", "swipe/classic":
			rate = HI_RATE
			return swish(0.22, 0.5, 0.05, 0.35)
		"swipe/flick":
			rate = HI_RATE
			return mix(swish(0.13, 0.5, 0.08, 0.45), marimba(0.05, 2093.0, 0.15, 40.0), 0.1)
		"swipe/low":
			rate = HI_RATE
			return swish(0.3, 0.55, 0.02, 0.14)
		"deny/classic":
			return mix(tone(0.09, 300.0, 280.0, 25.0, 0.3, 0.4), tone(0.14, 210.0, 190.0, 18.0, 0.3, 0.4), 0.09)
		"deny/bonk":
			rate = HI_RATE
			return mix(marimba(0.16, 293.7, 0.6, 18.0), marimba(0.22, 220.0, 0.6, 14.0), 0.1)
		"deny/buzz":
			return lowpass(square(0.16, 110.0, 0.4, 14.0), 0.12)
		"reward/chest", "reward/classic":
			rate = HI_RATE
			var r := bell_arp([1046.5, 1318.5, 1568.0, 2093.0], 0.07, 0.9, 0.3)
			return mix(r, sparkle(0.9, 0.12, 14), 0.22)
		"reward/chime":
			rate = HI_RATE
			return marimba_arp([783.99, 987.77, 1174.7, 1568.0], 0.06, 0.5)
		"reward/sparkle":
			rate = HI_RATE
			var ch := PackedFloat32Array()
			for f in [523.25, 659.26, 783.99]:
				ch = mix(ch, bell(1.2, f, 0.18, 1.0, 0.6, 3.0), 0.0)
			return mix(ch, sparkle(1.1, 0.16, 22), 0.0)
		# ---- reels
		"spin/classic":
			return whoosh(0.32, 0.3)
		"spin/ratchet":
			rate = HI_RATE
			var out := swish(0.36, 0.25, 0.03, 0.2)
			var t := 0.0
			var gap := 0.06
			while t < 0.32:
				out = mix(out, click_noise(0.012, 0.5, 3200.0), t)
				t += gap
				gap = maxf(0.018, gap * 0.82)
			return out
		"spin/motor":
			return mix(lowpass(saw_glide(0.4, 70.0, 260.0, 0.35), 0.18), whoosh(0.34, 0.2), 0.0)
		"stop/classic":
			var s := mix(tone(0.14, 240.0, 90.0, 28.0, 0.55, 0.3), noise(0.03, 0.22, 160.0), 0.0)
			return mix(s, tone(0.04, 2600.0, 2600.0, 120.0, 0.12), 0.0)
		"stop/thunk":
			rate = HI_RATE
			return mix(mix(marimba(0.2, 130.8, 0.9, 16.0), tone(0.12, 180.0, 70.0, 30.0, 0.6), 0.0), click_noise(0.006, 0.4, 1800.0), 0.0)
		"stop/clack":
			rate = HI_RATE
			return mix(marimba(0.08, 880.0, 0.7, 45.0), click_noise(0.008, 0.6, 2500.0), 0.0)
		"stop/soft":
			rate = HI_RATE
			return pluck(0.25, 196.0, 0.8, 0.3)
		# ---- wins
		"win/classic":
			return arp([1046.5, 1318.5, 1568.0, 2093.0], 0.06, 0.28, 13.0, 0.2)
		"win/bells":
			rate = HI_RATE
			return bell_arp([1046.5, 1318.5, 1568.0, 2093.0], 0.065, 0.7, 0.3)
		"win/marimba":
			rate = HI_RATE
			return marimba_arp([523.25, 659.26, 783.99, 1046.5], 0.06, 0.5)
		"win/sparkle":
			rate = HI_RATE
			return mix(bell_arp([1318.5, 1568.0, 2093.0], 0.06, 0.6, 0.3), sparkle(0.6, 0.12, 12), 0.1)
		"coins/classic", "coin_pile/classic":
			rate = HI_RATE
			var bank := []
			for k in COIN_VARIANTS:
				bank.append(coin_clink(lerpf(2300.0, 3700.0, float(k) / (COIN_VARIANTS - 1))))
			return coin_spill(bank, 9, 0.45) if id == "coins" else coin_spill(bank, 34, 1.5)
		"coins/arcade", "coin_pile/arcade":
			rate = HI_RATE
			var n := 6 if id == "coins" else 22
			var out := PackedFloat32Array()
			for k in n:
				out = mix(out, arcade_coin(1.0 + 0.02 * (k % 4), lerpf(1.0, 0.5, float(k) / n)), k * (0.07 if id == "coins" else 0.06))
			return out
		"coins/chime", "coin_pile/chime":
			rate = HI_RATE
			return sparkle(0.6 if id == "coins" else 1.6, 0.35, 10 if id == "coins" else 36)
		"bigwin/classic":
			var big := arp([523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0, 2093.0], 0.07, 0.4, 7.0, 0.18)
			for f in [523.3, 659.3, 784.0]:
				big = mix(big, tone(1.4, f, f, 2.2, 0.09, 0.5), 0.45)
			return mix(big, boom(0.9), 0.0)
		"bigwin/fanfare":
			rate = HI_RATE
			var f := mix(boom(1.0), brass([261.63, 329.63, 392.0, 523.25], 1.3, 0.35), 0.0)
			return mix(f, bell_arp([1046.5, 1318.5, 1568.0, 2093.0], 0.08, 1.0, 0.18), 0.12)
		"bigwin/bells":
			rate = HI_RATE
			var c := mix(boom(1.0), bell_arp([2093.0, 1568.0, 1318.5, 1046.5, 783.99, 1046.5, 1568.0, 2093.0], 0.07, 1.0, 0.22), 0.0)
			return mix(c, sparkle(1.2, 0.1, 18), 0.4)
		"megawin/classic":
			var mega := mix(boom(1.2), arp([392.0, 523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0, 2093.0, 2637.0], 0.075, 0.5, 5.0, 0.18), 0.0)
			mega = mix(mega, arp([523.3, 659.3, 784.0, 1046.5, 1318.5, 1568.0, 2093.0], 0.06, 0.6, 4.0, 0.16), 0.7)
			for f in [523.3, 659.3, 784.0, 1046.5]:
				mega = mix(mega, tone(2.2, f, f, 1.4, 0.08, 0.6, 6.0), 1.1)
			return mega
		"megawin/fanfare":
			rate = HI_RATE
			var m := boom(1.2)
			m = mix(m, brass([261.63, 329.63, 392.0], 0.32, 0.3), 0.0)
			m = mix(m, brass([349.23, 440.0, 523.25], 0.32, 0.3), 0.3)
			m = mix(m, brass([392.0, 493.88, 587.33], 0.32, 0.3), 0.6)
			m = mix(m, brass([523.25, 659.26, 783.99, 1046.5], 1.6, 0.38), 0.9)
			m = mix(m, boom(1.0), 0.9)
			return mix(m, bell_arp([1046.5, 1318.5, 1568.0, 2093.0, 2637.0], 0.07, 1.2, 0.16), 0.95)
		"megawin/epic":
			rate = HI_RATE
			var e := mix(boom(1.4), riser(0.8), 0.0)
			e = mix(e, brass([196.0, 261.63, 329.63, 392.0, 523.25], 1.8, 0.4), 0.75)
			e = mix(e, boom(1.2), 0.75)
			e = mix(e, bell_arp([2637.0, 2093.0, 1568.0, 1318.5, 1046.5, 1318.5, 1568.0, 2093.0, 2637.0], 0.06, 1.0, 0.16), 0.8)
			return mix(e, sparkle(1.6, 0.1, 30), 0.9)
		"levelup/classic":
			return arp([784.0, 1046.5, 1318.5, 1568.0, 2093.0], 0.08, 0.5, 6.0, 0.2)
		"levelup/fanfare":
			rate = HI_RATE
			var l := brass([392.0, 523.25], 0.16, 0.3)
			l = mix(l, brass([392.0, 523.25], 0.16, 0.3), 0.18)
			l = mix(l, brass([523.25, 659.26, 783.99], 0.9, 0.36), 0.36)
			return mix(l, sparkle(0.8, 0.08, 10), 0.4)
		"levelup/bells":
			rate = HI_RATE
			return mix(bell_arp([783.99, 1046.5, 1318.5, 1568.0, 2093.0], 0.08, 1.0, 0.25), sparkle(1.0, 0.1, 16), 0.35)
		# ---- features
		"charge/classic":
			return tone(0.3, 380.0, 1400.0, 5.0, 0.22, 0.35, 22.0)
		"charge/fm":
			rate = HI_RATE
			return fm_sweep(0.32, 300.0, 1500.0, 0.4)
		"charge/plucks":
			rate = HI_RATE
			var p := PackedFloat32Array()
			var notes := [523.25, 659.26, 783.99, 1046.5]
			for k in notes.size():
				p = mix(p, pluck(0.2, notes[k], 0.5, 0.7), k * 0.045)
			return p
		"zap/classic":
			return zap(0.34)
		"zap/crackle":
			rate = HI_RATE
			var z := PackedFloat32Array()
			for k in 9:
				z = mix(z, click_noise(0.02, 0.6 * (1.0 - k / 10.0), 4000.0 + _rng.randf() * 3000.0), k * 0.028 + _rng.randf() * 0.01)
			return mix(z, fm_sweep(0.25, 1800.0, 400.0, 0.25), 0.0)
		"zap/laser":
			rate = HI_RATE
			return fm_sweep(0.22, 2400.0, 300.0, 0.45)
		"overload/classic":
			return mix(mix(riser(1.0), zap(0.5), 0.95), boom(1.0), 0.95)
		"overload/power":
			rate = HI_RATE
			var o := mix(riser(1.0), fm_sweep(1.0, 200.0, 1600.0, 0.15), 0.0)
			o = mix(o, boom(1.2), 1.0)
			o = mix(o, brass([261.63, 392.0, 523.25, 659.26], 1.1, 0.35), 1.0)
			return mix(o, bell_arp([1568.0, 2093.0, 2637.0], 0.06, 0.8, 0.18), 1.05)
		"wild_land/classic":
			return mix(boom(0.35), arp([1568.0, 2093.0, 2637.0], 0.03, 0.25, 12.0, 0.12), 0.02)
		"wild_land/bell":
			rate = HI_RATE
			return mix(boom(0.5), bell(1.4, 523.25, 0.5, 1.4, 2.5, 2.2), 0.0)
		"wild_land/sparkle":
			rate = HI_RATE
			return mix(boom(0.4), sparkle(0.6, 0.16, 14), 0.02)
		"tease/classic":
			return mix(riser(1.1), tone(1.1, 220.0, 440.0, 0.8, 0.12, 0.4, 9.0), 0.0)
		"tease/heartbeat":
			var hb := riser(1.1)
			var t := 0.0
			var gap := 0.3
			while t < 1.05:
				hb = mix(hb, tone(0.12, 70.0, 45.0, 22.0, 0.7, 0.2), t)
				t += gap
				gap = maxf(0.11, gap * 0.8)
			return hb
		"tease/strings":
			return lowpass(tremolo_saw(1.1, 220.0, 440.0, 0.35, 14.0), 0.2)
		"retrigger/classic":
			return mix(arp([784.0, 1046.5, 1568.0], 0.07, 0.4, 7.0, 0.22), boom(0.5), 0.0)
		"retrigger/bells":
			rate = HI_RATE
			return mix(bell_arp([783.99, 1046.5, 1568.0, 2093.0], 0.07, 0.8, 0.25), boom(0.6), 0.0)
		"thud/classic":
			var th := mix(tone(0.45, 105.0, 38.0, 7.0, 1.0, 0.45), rumble(0.18, 0.55), 0.0)
			th = mix(th, tone(0.22, 520.0, 470.0, 18.0, 0.22, 0.9), 0.004)
			return mix(th, noise(0.06, 0.18, 60.0), 0.0)
		"thud/deep":
			rate = HI_RATE
			var d := mix(tone(0.6, 90.0, 30.0, 5.0, 1.0, 0.5), bell(0.8, 220.0, 0.25, 2.76, 3.0, 5.0), 0.0)
			return mix(d, click_noise(0.03, 0.5, 900.0), 0.0)
		"tick/classic":
			return mix(tone(0.035, 2300.0, 1600.0, 140.0, 0.35), noise(0.012, 0.3, 420.0), 0.0)
		"tick/wood":
			rate = HI_RATE
			return marimba(0.05, 1760.0, 0.5, 60.0)
		"tick/click":
			rate = HI_RATE
			return click_noise(0.01, 0.6, 2800.0)
		"lava/classic":
			return mix(boom(1.1), rumble(1.8, 0.7), 0.05)
		"lava/sizzle":
			var lv := mix(boom(1.2), rumble(1.8, 0.7), 0.05)
			return mix(lv, hiss(1.6, 0.18), 0.1)
	# anything unknown falls back to its classic version, or a tick
	if key != "classic" and info(id).size() > 0:
		return _design(id, default_option(id)) if default_option(id) != key else tone(0.045, 1300.0, 900.0, 70.0, 0.25)
	return tone(0.045, 1300.0, 900.0, 70.0, 0.25)


func _coin_variant(key: String, k: int) -> AudioStream:
	rate = HI_RATE
	match key:
		"arcade":
			return wav(arcade_coin(1.0 + 0.015 * (k - 3), 1.0), rate)
		"chime":
			return wav(bell(0.4, 2637.0 * (1.0 + 0.03 * (k - 3)), 0.6, 2.0, 1.4, 9.0), rate)
	return wav(coin_clink(lerpf(2300.0, 3700.0, float(k) / (COIN_VARIANTS - 1))), rate)


# ---------------------------------------------------------------- building blocks

func buf(dur: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(dur * rate))
	return b


func mix(a: PackedFloat32Array, b: PackedFloat32Array, offset: float, gain: float = 1.0) -> PackedFloat32Array:
	var off := int(offset * rate)
	var out := a.duplicate()
	if out.size() < off + b.size():
		out.resize(off + b.size())
	for i in b.size():
		out[off + i] += b[i] * gain
	return out


## Sine tone gliding f0->f1 with exponential decay. `harm` adds overtones, `trem` tremolo Hz.
func tone(dur: float, f0: float, f1: float, decay: float, amp: float, harm: float = 0.0, trem: float = 0.0) -> PackedFloat32Array:
	var b := buf(dur)
	var phase := 0.0
	var n := b.size()
	for i in n:
		var t := float(i) / rate
		phase += TAU * lerpf(f0, f1, float(i) / n) / rate
		var s := sin(phase) + harm * (0.5 * sin(phase * 2.0) + 0.25 * sin(phase * 3.0))
		var env := exp(-t * decay) * minf(1.0, t * 600.0) * minf(1.0, float(n - i) / 60.0)
		if trem > 0.0:
			env *= 0.75 + 0.25 * sin(TAU * trem * t)
		b[i] = s * env * amp
	return b


func noise(dur: float, amp: float, decay: float) -> PackedFloat32Array:
	var b := buf(dur)
	for i in b.size():
		b[i] = _rng.randf_range(-1.0, 1.0) * amp * exp(-float(i) / rate * decay)
	return b


## A dry click: a few milliseconds of noise ringing at `f` (a tiny resonant filter).
func click_noise(dur: float, amp: float, f: float) -> PackedFloat32Array:
	var b := buf(dur)
	var r := 0.96
	var c := 2.0 * r * cos(TAU * f / rate)
	var y1 := 0.0
	var y2 := 0.0
	for i in b.size():
		var x := _rng.randf_range(-1.0, 1.0) * exp(-float(i) / rate * 400.0)
		var y := x + c * y1 - r * r * y2
		y2 = y1
		y1 = y
		b[i] = y * amp * 0.25
	return b


func whoosh(dur: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var y := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		var k := lerpf(0.02, 0.3, p)
		y += k * (_rng.randf_range(-1.0, 1.0) - y)
		b[i] = y * sin(PI * p) * amp * 2.5
	return b


## Airy noise whose brightness sweeps from k0 to k1 (0..1), swelling and fading.
func swish(dur: float, amp: float, k0: float, k1: float) -> PackedFloat32Array:
	var b := buf(dur)
	var lo := 0.0
	var lo2 := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		var k := lerpf(k0, k1, p)
		var x := _rng.randf_range(-1.0, 1.0)
		lo += k * (x - lo)
		lo2 += k * 0.25 * (lo - lo2)
		b[i] = (lo - lo2) * pow(sin(PI * p), 1.5) * amp * 3.0
	return b


func hiss(dur: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var prev := 0.0
	var n := b.size()
	for i in n:
		var x := _rng.randf_range(-1.0, 1.0)
		var p := float(i) / n
		b[i] = (x - prev) * amp * minf(1.0, p * 8.0) * (1.0 - p) * (0.7 + 0.3 * sin(TAU * 9.0 * p + _rng.randf() * 0.3))
		prev = x
	return b


func zap(dur: float) -> PackedFloat32Array:
	var b := buf(dur)
	var phase := 0.0
	var n := b.size()
	for i in n:
		var t := float(i) / rate
		phase += (75.0 + _rng.randf_range(-25.0, 25.0)) / rate
		var saw := fposmod(phase, 1.0) * 2.0 - 1.0
		var crackle := 1.0 if sin(TAU * 38.0 * t) > -0.2 else 0.25
		var hs := _rng.randf_range(-1.0, 1.0) * 0.35
		var sweep := sin(TAU * lerpf(1900.0, 500.0, float(i) / n) * t) * 0.25
		b[i] = (saw * 0.5 + hs + sweep) * crackle * exp(-t * 7.0) * minf(1.0, t * 500.0) * 0.3
	return b


func riser(dur: float) -> PackedFloat32Array:
	var b := buf(dur)
	var phase := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		phase += lerpf(60.0, 560.0, p * p) / rate
		var saw := fposmod(phase, 1.0) * 2.0 - 1.0
		b[i] = (saw * 0.6 + _rng.randf_range(-1.0, 1.0) * 0.25 * p) * p * 0.35
	return b


## Low, bubbling rumble (filtered noise with a slow wobble).
func rumble(dur: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var y := 0.0
	var n := b.size()
	var k := 0.035 * RATE / rate
	for i in n:
		var p := float(i) / n
		var t := float(i) / rate
		y += k * (_rng.randf_range(-1.0, 1.0) - y)
		var bub := 0.65 + 0.35 * sin(TAU * 6.5 * t + sin(TAU * 1.3 * t) * 3.0)
		b[i] = y * bub * amp * 7.0 * minf(1.0, t * 25.0) * minf(1.0, (1.0 - p) * 4.0)
	return b


## Bass hit: a fast pitch drop with a little noise at the start.
func boom(dur: float) -> PackedFloat32Array:
	return mix(tone(dur, 140.0, 38.0, 4.5, 0.9, 0.3), noise(0.05, 0.25, 70.0), 0.0)


func arp(freqs: Array, gap: float, note_len: float, decay: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in freqs.size():
		out = mix(out, tone(note_len, freqs[k], freqs[k], decay, amp, 0.45), gap * k)
	return out


## A bubble or UI pop: a short sine whose pitch swoops from f0 to f1.
func pop(dur: float, f0: float, f1: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var phase := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		var t := float(i) / rate
		phase += TAU * lerpf(f0, f1, 1.0 - pow(1.0 - p, 3.0)) / rate
		b[i] = sin(phase) * amp * minf(1.0, t * 2000.0) * pow(1.0 - p, 2.2)
	return b


## A plucked string (Karplus-Strong): bright at the start, mellowing as it rings.
func pluck(dur: float, f: float, amp: float, bright: float = 0.5) -> PackedFloat32Array:
	var b := buf(dur)
	var period := maxi(2, int(rate / f))
	var ring := PackedFloat32Array()
	ring.resize(period)
	var y := 0.0
	for i in period:
		y += bright * (_rng.randf_range(-1.0, 1.0) - y)
		ring[i] = y
	var idx := 0
	var n := b.size()
	for i in n:
		var nxt := (idx + 1) % period
		var v := ring[idx]
		ring[idx] = 0.5 * (v + ring[nxt]) * 0.996
		b[i] = v * amp * 2.0 * minf(1.0, float(n - i) / 200.0)
		idx = nxt
	return b


## A marimba-like bar: the note plus its bright fourth partial, which dies away quickly.
func marimba(dur: float, f: float, amp: float, decay: float) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	for i in n:
		var t := float(i) / rate
		var s := sin(TAU * f * t) * exp(-t * decay) + 0.35 * sin(TAU * f * 3.93 * t) * exp(-t * decay * 3.5) + 0.12 * sin(TAU * f * 9.2 * t) * exp(-t * decay * 8.0)
		b[i] = s * amp * minf(1.0, t * 4000.0) * minf(1.0, float(n - i) / 100.0)
	return b


## A bell (FM synthesis): a carrier at f bent by a modulator at f * ratio whose strength fades,
## so it strikes bright and rings out pure.
func bell(dur: float, f: float, amp: float, ratio: float = 1.4, index: float = 2.0, decay: float = 4.0) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	var wc := TAU * f / rate
	var wm := TAU * f * ratio / rate
	for i in n:
		var t := float(i) / rate
		var env := exp(-t * decay)
		var mod := index * exp(-t * decay * 1.8) * sin(wm * i)
		b[i] = sin(wc * i + mod) * env * amp * minf(1.0, t * 3000.0) * minf(1.0, float(n - i) / 200.0)
	return b


func bell_arp(freqs: Array, gap: float, note_len: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in freqs.size():
		out = mix(out, bell(note_len, freqs[k], amp, 1.4, 1.8, 3.5), gap * k)
	return out


func marimba_arp(freqs: Array, gap: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in freqs.size():
		out = mix(out, marimba(0.45, freqs[k], amp, 9.0), gap * k)
	return out


## Lots of tiny high bell pings scattered over `dur`, thinning out.
func sparkle(dur: float, amp: float, count: int) -> PackedFloat32Array:
	var out := buf(dur)
	var scale := [2093.0, 2349.3, 2637.0, 3136.0, 3520.0, 4186.0]
	for k in count:
		var p := _rng.randf()
		out = mix(out, bell(0.25, scale.pick_random(), amp * lerpf(1.0, 0.4, p), 2.0, 1.0, 14.0), dur * 0.8 * p * p)
	return out


## A brass-like chord: buzzy saw waves through a filter that opens as the note swells.
func brass(freqs: Array, dur: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	var phases := []
	for f in freqs:
		phases.append(0.0)
	var lo := 0.0
	var lo2 := 0.0
	for i in n:
		var t := float(i) / rate
		var s := 0.0
		for k in freqs.size():
			var vib := 1.0 + 0.004 * sin(TAU * 5.5 * t + k)
			phases[k] = fposmod(float(phases[k]) + float(freqs[k]) * vib / rate, 1.0)
			s += float(phases[k]) * 2.0 - 1.0
		s /= sqrt(float(freqs.size()))
		var att := minf(1.0, t / 0.03)
		var env := att * (0.75 + 0.25 * exp(-t * 6.0)) * minf(1.0, (dur - t) / 0.12)
		var k_cut := clampf(0.04 + 0.22 * att * exp(-t * 2.5) + 0.05, 0.02, 0.4)
		lo += k_cut * (s - lo)
		lo2 += k_cut * (lo - lo2)
		b[i] = lo2 * env * amp * 1.6
	return b


func square(dur: float, f: float, amp: float, decay: float) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	for i in n:
		var t := float(i) / rate
		b[i] = (1.0 if fposmod(f * t, 1.0) < 0.5 else -1.0) * amp * exp(-t * decay) * minf(1.0, t * 800.0) * minf(1.0, float(n - i) / 80.0)
	return b


## The classic two-note game coin: a short square blip, then a higher one that rings on.
func arcade_coin(pitch: float, amp: float) -> PackedFloat32Array:
	var a := square(0.06, 987.77 * pitch, 0.25 * amp, 8.0)
	return lowpass(mix(a, square(0.3, 1318.5 * pitch, 0.25 * amp, 9.0), 0.055), 0.5)


func saw_glide(dur: float, f0: float, f1: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var phase := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		phase = fposmod(phase + lerpf(f0, f1, p * p) / rate, 1.0)
		b[i] = (phase * 2.0 - 1.0) * amp * minf(1.0, p * 10.0) * minf(1.0, (1.0 - p) * 6.0)
	return b


func tremolo_saw(dur: float, f0: float, f1: float, amp: float, trem: float) -> PackedFloat32Array:
	var b := buf(dur)
	var phase := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		var t := float(i) / rate
		phase = fposmod(phase + lerpf(f0, f1, p) / rate, 1.0)
		b[i] = (phase * 2.0 - 1.0) * amp * p * (0.55 + 0.45 * sin(TAU * lerpf(trem, trem * 1.8, p) * t))
	return b


## A sweep with a metallic FM edge (power-ups and lasers).
func fm_sweep(dur: float, f0: float, f1: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var pc := 0.0
	var pm := 0.0
	var n := b.size()
	for i in n:
		var p := float(i) / n
		var f := f0 * pow(f1 / f0, p)
		pc += TAU * f / rate
		pm += TAU * f * 2.01 / rate
		b[i] = sin(pc + 1.6 * sin(pm)) * amp * minf(1.0, p * 30.0) * pow(1.0 - p, 0.6)
	return b


## A gentle one-pole low-pass: k from 0 (very dull) to 1 (unchanged).
func lowpass(a: PackedFloat32Array, k: float) -> PackedFloat32Array:
	var out := a.duplicate()
	var y := 0.0
	for i in out.size():
		y += k * (out[i] - y)
		out[i] = y
	return out


# ---------------------------------------------------------------- electric (Volt Grid)

## Detuned saw voices for each note, through a two-pole low-pass sweeping k0 -> k1 (0..1).
## `glide` multiplies the pitch by the end (2.0 sweeps up an octave).
func supersaw(dur: float, freqs: Array, amp: float, k0: float, k1: float, att: float = 0.01, rel: float = 0.15, glide: float = 1.0) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	var det := [-0.011, 0.0, 0.012]
	var inc := PackedFloat32Array()
	var ph := PackedFloat32Array()
	for f in freqs:
		for d in det:
			inc.append(float(f) * (1.0 + float(d)) / rate)
			ph.append(_rng.randf())
	var voices := inc.size()
	var norm := 1.0 / sqrt(float(voices))
	var lo := 0.0
	var lo2 := 0.0
	for i in n:
		var p := float(i) / n
		var t := float(i) / rate
		var g := lerpf(1.0, glide, p * p)
		var s := 0.0
		for j in voices:
			ph[j] = fposmod(ph[j] + inc[j] * g, 1.0)
			s += ph[j] * 2.0 - 1.0
		var k := lerpf(k0, k1, minf(1.0, p * 3.0)) * (1.0 - 0.4 * p)
		lo += k * (s * norm - lo)
		lo2 += k * (lo - lo2)
		b[i] = lo2 * amp * minf(1.0, t / maxf(att, 0.001)) * minf(1.0, (dur - t) / maxf(rel, 0.001))
	return b


## A plucked synth note: two detuned saws through a filter that snaps shut.
func saw_pluck(dur: float, f: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	var pa := 0.0
	var pb := 0.5
	var lo := 0.0
	var lo2 := 0.0
	for i in n:
		var t := float(i) / rate
		pa = fposmod(pa + f / rate, 1.0)
		pb = fposmod(pb + f * 1.008 / rate, 1.0)
		var s := (pa + pb) - 1.0
		var k := 0.04 + 0.5 * exp(-t * 16.0)
		lo += k * (s - lo)
		lo2 += k * (lo - lo2)
		b[i] = lo2 * amp * exp(-t * 6.0) * minf(1.0, t * 2000.0) * minf(1.0, float(n - i) / 80.0)
	return b


## Electric crackle: `count` sharp clicks scattered over dur, thinning out.
func crackle(dur: float, amp: float, count: int) -> PackedFloat32Array:
	var out := buf(dur)
	for k in count:
		var p := _rng.randf()
		out = mix(out, click_noise(0.012, amp * lerpf(1.0, 0.35, p), _rng.randf_range(2200.0, 6500.0)), dur * 0.85 * p * p)
	return out


## A buzzing arc: noise through a wandering resonance, flickering on and off.
func arc_noise(dur: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	var y1 := 0.0
	var y2 := 0.0
	var gate := 1.0
	for i in n:
		var p := float(i) / n
		var t := float(i) / rate
		if i % int(rate * 0.012) == 0:
			gate = 1.0 if _rng.randf() < 0.75 else 0.2
		var f := 1800.0 + 1200.0 * sin(TAU * 7.0 * t) + _rng.randf_range(-200.0, 200.0)
		var r := 0.97
		var y := _rng.randf_range(-1.0, 1.0) + 2.0 * r * cos(TAU * f / rate) * y1 - r * r * y2
		y2 = y1
		y1 = y
		b[i] = y * 0.06 * gate * amp * minf(1.0, t * 300.0) * pow(1.0 - p, 1.5)
	return b


## Mains hum: a buzzy low note (gliding f -> f_end) swelling in and out.
func hum(dur: float, f: float, amp: float, f_end: float = -1.0) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	var phase := 0.0
	var lo := 0.0
	var f1 := f if f_end < 0.0 else f_end
	for i in n:
		var p := float(i) / n
		phase = fposmod(phase + lerpf(f, f1, p) / rate, 1.0)
		var s := phase * 2.0 - 1.0
		lo += 0.12 * (s - lo)
		b[i] = (lo * 1.6 + s * 0.15) * amp * sin(PI * p)
	return b


## A rising whine with a fluttering edge (a flash charging up).
func whine(dur: float, f0: float, f1: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	var phase := 0.0
	for i in n:
		var p := float(i) / n
		var t := float(i) / rate
		phase += TAU * f0 * pow(f1 / f0, p) / rate
		var flutter := 0.7 + 0.3 * sin(TAU * lerpf(12.0, 30.0, p) * t)
		b[i] = sin(phase) * amp * flutter * minf(1.0, p * 6.0) * minf(1.0, (1.0 - p) * 12.0) * (0.4 + 0.6 * p)
	return b


## A square wave gliding f0 -> f1 with a fast tremolo (an electric motor).
func tremolo_square(dur: float, f0: float, f1: float, amp: float, trem: float) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	var phase := 0.0
	for i in n:
		var p := float(i) / n
		var t := float(i) / rate
		phase = fposmod(phase + lerpf(f0, f1, p) / rate, 1.0)
		var s := 1.0 if phase < 0.5 else -1.0
		b[i] = s * amp * (0.6 + 0.4 * sin(TAU * trem * t)) * sin(PI * p)
	return b


## Glass: a bell with an inharmonic modulator, so it rings cold and crystalline.
func glass(dur: float, f: float, amp: float) -> PackedFloat32Array:
	return bell(dur, f, amp, 3.5, 2.4, 5.0)


func glass_arp(freqs: Array, gap: float, note_len: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in freqs.size():
		out = mix(out, glass(note_len, freqs[k], amp), gap * k)
	return out


func glass_chord(freqs: Array, dur: float, amp: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for f in freqs:
		out = mix(out, glass(dur, f, amp), 0.0)
	return out


## A thunderclap: a noise crack that darkens and rolls away into a rumble.
func thunder(dur: float, amp: float) -> PackedFloat32Array:
	var b := buf(dur)
	var n := b.size()
	var lo := 0.0
	var lo2 := 0.0
	for i in n:
		var p := float(i) / n
		var t := float(i) / rate
		var k := lerpf(0.6, 0.02, pow(p, 0.35)) * RATE / rate
		lo += k * (_rng.randf_range(-1.0, 1.0) - lo)
		lo2 += k * 0.5 * (lo - lo2)
		var roll := 0.75 + 0.25 * sin(TAU * 3.0 * t + sin(TAU * 0.9 * t) * 2.0)
		b[i] = (lo * 0.6 + lo2 * 2.5) * amp * roll * minf(1.0, t * 400.0) * exp(-t * 2.2)
	return mix(b, boom(0.9), 0.0)


# ---------------------------------------------------------------- real coins

## A metal coin strike: a bright ring of inharmonic partials (how a small metal disc vibrates),
## each fading at its own rate, with a sharp click at the moment of impact.
func coin_strike(f0: float, amp: float, dur: float = 0.55) -> PackedFloat32Array:
	var n := int(dur * rate)
	var b := PackedFloat32Array()
	b.resize(n)
	var ratios := [1.0, 1.52, 2.27, 2.84, 3.61, 4.43]
	var gains := [1.0, 0.75, 0.55, 0.38, 0.26, 0.16]
	var decays := [7.0, 11.0, 16.0, 22.0, 29.0, 38.0]
	for k in ratios.size():
		var f: float = f0 * ratios[k] * _rng.randf_range(0.995, 1.005)
		if f > rate * 0.45:
			continue
		var g: float = gains[k] * amp
		var d: float = decays[k] * _rng.randf_range(0.85, 1.15)
		var w := TAU * f / rate
		var k2 := 2.0 * cos(w)
		var ph := _rng.randf() * TAU
		var y1 := sin(ph - w)
		var y2 := sin(ph - 2.0 * w)
		var env := g
		var fall := exp(-d / rate)
		var stop := mini(n, int(7.0 / d * rate))
		for i in stop:
			var y := k2 * y1 - y2
			y2 = y1
			y1 = y
			b[i] += y * env
			env *= fall
	var prev := 0.0
	for i in mini(n, int(0.004 * rate)):
		var w := _rng.randf_range(-1.0, 1.0)
		b[i] += (w - prev) * amp * 0.9 * (1.0 - float(i) / (0.004 * rate))
		prev = w
	for i in mini(n, 24):
		b[i] *= float(i) / 24.0
	return b


## One coin landing on a counter: the strike, then a quieter bounce or two.
func coin_clink(f0: float) -> PackedFloat32Array:
	var c := coin_strike(f0, 1.0)
	var t := _rng.randf_range(0.035, 0.07)
	c = mix(c, coin_strike(f0 * _rng.randf_range(0.99, 1.01), 0.45, 0.35), t)
	if _rng.randf() < 0.6:
		c = mix(c, coin_strike(f0, 0.18, 0.25), t + _rng.randf_range(0.025, 0.045))
	return c


## A spill of coins over dur seconds: many clinks, thick at the start then thinning out.
func coin_spill(bank: Array, count: int, dur: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in count:
		var p := _rng.randf()
		var gain := lerpf(1.0, 0.35, float(k) / count) * _rng.randf_range(0.6, 1.0)
		out = mix(out, bank.pick_random(), dur * p * p, gain)
	return out


## Every sound is normalised to this peak; the master limiter keeps stacked sounds clean.
const PEAK := 0.95


static func wav(samples: PackedFloat32Array, p_rate: int) -> AudioStreamWAV:
	var peak := 0.0001
	for s in samples:
		peak = maxf(peak, absf(s))
	var gain := PEAK / peak
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i] * gain, -1.0, 1.0) * 32767.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = p_rate
	w.stereo = false
	w.data = bytes
	return w


## Loudness outline of a sound for drawing its waveform: `bars` peak values from 0 to 1.
## Only plain 16-bit WAV sounds can be read; anything else gets an even outline.
static func peaks(stream: AudioStream, bars: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(bars)
	var w := stream as AudioStreamWAV
	if w == null or w.format != AudioStreamWAV.FORMAT_16_BITS or w.data.size() < 4:
		out.fill(0.5)
		return out
	var ch := 2 if w.stereo else 1
	var frames := w.data.size() / (2 * ch)
	var per := maxi(1, frames / bars)
	var top := 0.0001
	for k in bars:
		var m := 0.0
		var start := k * per
		var step := maxi(1, per / 64)
		var j := 0
		while j < per and start + j < frames:
			m = maxf(m, absf(w.data.decode_s16((start + j) * 2 * ch) / 32768.0))
			j += step
		out[k] = m
		top = maxf(top, m)
	for k in bars:
		out[k] /= top
	return out
