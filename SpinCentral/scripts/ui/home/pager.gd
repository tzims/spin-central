class_name Pager
extends Control
## Side-by-side pages the player swipes between (the home screen's five tabs).
## A drag that starts sideways moves the pages; one that starts up or down is left to the page's
## own scrolling. Pages are built the first time they come into view (see `builders`).

signal page_changed(index: int)

const TAKE_OVER_PX := 22.0 ## sideways movement before a touch counts as a swipe
const SETTLE_TIME := 0.34
const FLICK_SPEED := 900.0 ## px/s: a quick flick turns the page even if it moved less than half

var index := 0
var pages: Array[Control] = []
var builders: Array[Callable] = [] ## one per page: returns the page's content when first needed
var _built: Array[bool] = []
var _offset := 0.0
var _press := false
var _drag := false
var _decided := false
var _start := Vector2.ZERO
var _start_offset := 0.0
var _last_x := 0.0
var _last_t := 0
var _vel := 0.0
var _tw: Tween


func _init() -> void:
	clip_contents = true
	mouse_filter = MOUSE_FILTER_PASS


func add_page(builder: Callable) -> void:
	var holder := Control.new()
	holder.mouse_filter = MOUSE_FILTER_PASS
	add_child(holder)
	pages.append(holder)
	builders.append(builder)
	_built.append(false)
	_layout()


## The page's content (builds it if it hasn't been yet).
func content(i: int) -> Control:
	_ensure(i)
	var h := pages[i]
	return h.get_child(0) as Control if h.get_child_count() > 0 else null


## Throws away a page's content so it's built fresh next time it shows.
func rebuild(i: int) -> void:
	if i < 0 or i >= pages.size():
		return
	for ch in pages[i].get_children():
		ch.queue_free()
	_built[i] = false
	if absf(i * size.x - _offset) < size.x:
		_ensure(i)


func _ensure(i: int) -> void:
	if i < 0 or i >= pages.size() or _built[i]:
		return
	_built[i] = true
	var c: Control = builders[i].call()
	if c:
		pages[i].add_child(c)
		c.set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func go(i: int, animate: bool = true) -> void:
	i = clampi(i, 0, pages.size() - 1)
	var changed := i != index
	index = i
	_ensure(i)
	if _tw:
		_tw.kill()
	var target := i * size.x
	if not animate or size.x <= 0.0:
		_set_offset(target)
	else:
		_tw = create_tween()
		_tw.tween_method(_set_offset, _offset, target, SETTLE_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if changed:
		page_changed.emit(i)


func _set_offset(x: float) -> void:
	_offset = x
	_layout()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_offset = index * size.x
		_layout()


func _layout() -> void:
	for i in pages.size():
		var x := i * size.x - _offset
		var near := absf(x) < size.x - 0.5
		if near:
			_ensure(i)
		pages[i].visible = near
		pages[i].position = Vector2(roundf(x), 0)
		pages[i].size = size


# ---------------------------------------------------------------- swiping

func _blocked(pos: Vector2) -> bool:
	# carousels inside a page swipe themselves; open pop-ups take every touch
	for n in get_tree().get_nodes_in_group("swipe_block"):
		var c := n as Control
		if c and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return not get_tree().get_nodes_in_group("modal_open").is_empty()


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenDrag and _drag:
		get_viewport().set_input_as_handled() # keep the page's own scroll still while swiping
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.position.x < -5000.0:
			return
		if mb.pressed:
			if not get_global_rect().has_point(mb.position) or _blocked(mb.position):
				return
			_press = true
			_drag = false
			_decided = false
			_start = mb.position
			_start_offset = _offset
			_last_x = mb.position.x
			_last_t = Time.get_ticks_usec()
			_vel = 0.0
		elif _press:
			_press = false
			if _drag:
				_drag = false
				_settle()
	elif event is InputEventMouseMotion and _press:
		var mm := event as InputEventMouseMotion
		if mm.position.x < -5000.0:
			return
		var d := mm.position - _start
		if not _decided:
			if absf(d.x) > TAKE_OVER_PX and absf(d.x) > absf(d.y) * 1.3:
				_decided = true
				_drag = true
				_start = mm.position
				_start_offset = _offset
				if _tw:
					_tw.kill()
				_cancel_press()
				d = Vector2.ZERO
			elif absf(d.y) > TAKE_OVER_PX:
				_decided = true
				_press = false # an up/down scroll: leave it to the page
				return
		if _drag:
			var now := Time.get_ticks_usec()
			var dt := maxf(0.001, (now - _last_t) / 1000000.0)
			_vel = lerpf(_vel, (mm.position.x - _last_x) / dt, 0.4)
			_last_x = mm.position.x
			_last_t = now
			var x := _start_offset - d.x
			var max_x := (pages.size() - 1) * size.x
			if x < 0.0: # past the first or last page it stretches a little, like a rubber band
				x *= 0.35
			elif x > max_x:
				x = max_x + (x - max_x) * 0.35
			_set_offset(x)
			get_viewport().set_input_as_handled()


## Once a touch becomes a swipe, whatever it pressed (a button, a card) lets go without firing:
## a pretend move far off-screen tells it the finger has left.
func _cancel_press() -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = Vector2(-10000, -10000)
	mm.global_position = mm.position
	mm.button_mask = MOUSE_BUTTON_MASK_LEFT
	get_viewport().push_input.call_deferred(mm)


func _settle() -> void:
	var w := maxf(size.x, 1.0)
	var target := index
	var moved := (_offset - index * w) / w
	if _vel < -FLICK_SPEED or moved > 0.5:
		target = index + 1
	elif _vel > FLICK_SPEED or moved < -0.5:
		target = index - 1
	target = clampi(target, 0, pages.size() - 1)
	if target != index:
		Sfx.play("swipe")
	go(target)
