extends Node
## Coin packs (App Store) and rewarded ads (AdMob) behind one small interface, so screens
## never talk to a plugin directly.
##
## On iPhone this will use two native plugins, added when we first build with Codemagic
## (see STAGE3_CHECKLIST.md): a StoreKit 2 plugin and the Poing Studios AdMob plugin.
## Until then, test builds use the built-in TEST store and TEST ad below, so the whole flow
## (including the server checks) can be tried on the PC. Release builds never use them.

## Test builds: close the test ad by itself when it finishes (used by the automated screenshots).
var debug_auto_close := false

var _test_mode := false


func _ready() -> void:
	_test_mode = OS.is_debug_build() and not _has_native_store()


func is_test_mode() -> bool:
	return _test_mode


func store_available() -> bool:
	return _test_mode or _has_native_store()


func ads_available() -> bool:
	return _test_mode or _has_native_ads()


# ---------------------------------------------------------------- coin packs

## Packs to show, with prices. Real prices come from the App Store (local currency and tax).
## The starter pack is left out: it's only offered when the player first runs out of coins.
func products() -> Array:
	var out := []
	for p in Economy.PRODUCTS:
		if not p.get("starter", false):
			out.append(_item(p))
	return out


## The one-time starter pack, or {} once bought.
func starter_product() -> Dictionary:
	if bool(GameState.profile.get("purchases", {}).get("starter", false)):
		return {}
	for p in Economy.PRODUCTS:
		if p.get("starter", false):
			return _item(p)
	return {}


func _item(p: Dictionary) -> Dictionary:
	var item: Dictionary = p.duplicate()
	item["price"] = p["ref_price"] if _test_mode else _native_price(p["id"])
	item["coins"] = Economy.pack_coins(GameState.level, p)
	return item


## Starts a purchase. Returns {"ok": true, "jws": signed transaction} or {"ok": false, "error": ...}.
## Coins are only added when the server accepts the jws (GameState.purchase), then call finish().
func buy(product_id: String) -> Dictionary:
	if Economy.product(product_id).is_empty():
		return {"ok": false, "error": "unknown_product"}
	if _test_mode:
		await get_tree().create_timer(0.5).timeout
		return {"ok": true, "jws": "mock:%s:%s" % [product_id, _random_id()]}
	return {"ok": false, "error": "store_unavailable"}


## Tells the App Store the coins were delivered. Until this is called, iOS keeps re-sending
## the transaction at every launch, so a purchase is never lost if the server was unreachable.
func finish(_purchase: Dictionary) -> void:
	pass


## The UUID to attach to each purchase (StoreKit appAccountToken): see Economy.account_token().
func account_token() -> String:
	return Economy.account_token(GameState.uid)


# ---------------------------------------------------------------- rewarded ads

## Shows a rewarded ad. Returns {"completed": bool}. Only ever started by the player tapping.
func show_rewarded_ad() -> Dictionary:
	if _test_mode:
		return await _show_test_ad()
	return {"completed": false}


func _show_test_ad() -> Dictionary:
	var root := get_tree().get_first_node_in_group("ui_root")
	var layer := ColorRect.new()
	layer.color = Color(0.0, 0.0, 0.0, 0.94)
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(layer)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
	layer.add_child(box)
	box.add_child(UIKit.label("TEST AD", 54, UIKit.CYAN, 900, HORIZONTAL_ALIGNMENT_CENTER))
	box.add_child(UIKit.label("A real ad from AdMob plays here on iPhone.", 24, UIKit.TEXT_DIM, 600, HORIZONTAL_ALIGNMENT_CENTER))
	var count := UIKit.label("", 30, UIKit.TEXT, 800, HORIZONTAL_ALIGNMENT_CENTER)
	box.add_child(count)
	var close := UIKit.button("Close", 26, false, UIKit.TEXT_DIM)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(close)
	var state := {"done": false, "completed": false}
	close.pressed.connect(func() -> void: state["done"] = true)
	for s in range(5, 0, -1):
		if state["done"]:
			break
		count.text = "Reward in %d…" % s
		await get_tree().create_timer(1.0).timeout
	if not state["done"]:
		state["completed"] = true
		count.text = "Reward earned ✓"
		close.text = "Close and collect"
		if debug_auto_close:
			await get_tree().create_timer(0.6).timeout
			state["done"] = true
		while not state["done"]:
			await get_tree().process_frame
	layer.queue_free()
	return {"completed": state["completed"]}


# ---------------------------------------------------------------- native plugins
# Filled in when the plugins are added to the iOS build (STAGE3_CHECKLIST.md, step 4).

func _has_native_store() -> bool:
	return false


func _has_native_ads() -> bool:
	return false


func _native_price(_id: String) -> String:
	return ""


func _random_id() -> String:
	var c := Crypto.new()
	return c.generate_random_bytes(8).hex_encode()
