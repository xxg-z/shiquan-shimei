class_name BoardView
extends Control

signal sum_changed(sum: int, count: int, ok: bool)
signal solved(count: int, at: Vector2)
signal rejected

const C_SEL := Color(0.96, 0.72, 0.18)
const C_SEL_OK := Color(0.36, 0.86, 0.56)
const C_SEL_BAD := Color(0.90, 0.34, 0.34)
const C_HINT := Color(0.40, 0.90, 0.60)
const C_NUM := Color(0.23, 0.07, 0.13)
const C_NUM_SEL := Color(0.08, 0.02, 0.05)
const C_NUM_OUTLINE := Color(1.0, 0.99, 1.0, 0.9)

const CELL_ROUND := 0.24
const CELL_TEX_PATH := "res://assets/cell.png"
const CELL_TEX_SCALE := 1.0

var model := BoardModel.new()
var active := false

var cell_side := 40.0
var gap := 3.0
var origin := Vector2.ZERO

var dragging := false
var anchor := Vector2i(-1, -1)
var cursor := Vector2i(-1, -1)
var sel := Rect2i(0, 0, 0, 0)
var sel_sum := 0
var sel_count := 0
var sel_real := 0
var sel_ok := false

var _appear := {}
var _particles: Array = []
var _shake := 0.0
var _offset := Vector2.ZERO
var _hint := Rect2i(0, 0, 0, 0)
var _hint_left := 0.0

var _sb_ovl: StyleBoxFlat
var _sb_outline: StyleBoxFlat
var _sb_hint: StyleBoxFlat
var _cell_tex: Texture2D


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_update_geometry)
	set_process(true)
	if ResourceLoader.exists(CELL_TEX_PATH):
		_cell_tex = load(CELL_TEX_PATH)


func new_game() -> void:
	model.new_game()
	_appear.clear()
	_particles.clear()
	_clear_selection()
	_hint = Rect2i(0, 0, 0, 0)
	_hint_left = 0.0
	for y in BoardModel.ROWS:
		for x in BoardModel.COLS:
			# 从左上往右下错开一点出现，像铺开的
			_appear[Vector2i(x, y)] = -0.01 * float((y / 2) + (x / 2))
	active = true
	queue_redraw()


func shuffle() -> void:
	model.shuffle_remaining()
	_clear_selection()
	_hint = Rect2i(0, 0, 0, 0)
	queue_redraw()


func show_hint() -> bool:
	var r := model.find_solution()
	if r.size.x == 0:
		return false
	_hint = r
	_hint_left = 1.8
	queue_redraw()
	return true


func _clear_selection() -> void:
	dragging = false
	anchor = Vector2i(-1, -1)
	cursor = Vector2i(-1, -1)
	sel = Rect2i(0, 0, 0, 0)
	sel_sum = 0
	sel_count = 0
	sel_real = 0
	sel_ok = false
	sum_changed.emit(0, 0, false)


func _update_sel() -> void:
	if anchor.x < 0 or cursor.x < 0:
		return
	var x0 := mini(anchor.x, cursor.x)
	var y0 := mini(anchor.y, cursor.y)
	sel = Rect2i(x0, y0, absi(anchor.x - cursor.x) + 1, absi(anchor.y - cursor.y) + 1)
	sel_count = sel.size.x * sel.size.y
	var info := model.rect_info(sel)
	sel_sum = info["sum"]
	sel_real = info["real"]
	sel_ok = info["ok"]
	sum_changed.emit(sel_sum, sel_real, sel_ok)
	queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if not active:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			_begin(event.position)
		else:
			_release()
		accept_event()
	elif event is InputEventScreenDrag:
		_drag_to(event.position)
		accept_event()


func _begin(p: Vector2) -> void:
	var c := _cell_at(p)
	if c.x < 0:
		return
	anchor = c
	cursor = c
	dragging = true
	_hint = Rect2i(0, 0, 0, 0)
	_update_sel()


func _drag_to(p: Vector2) -> void:
	if not dragging:
		return
	cursor = _cell_at_clamped(p)
	_update_sel()


func _release() -> void:
	if not dragging:
		return
	dragging = false
	if sel.size.x == 0:
		return
	if sel_ok:
		_apply_clear()
		return
	if sel_count > 1 or sel_sum > 0:
		rejected.emit()
		_shake = 0.26
	_clear_selection()
	queue_redraw()


func _apply_clear() -> void:
	var n := 0
	var center := Vector2.ZERO
	for y in range(sel.position.y, sel.end.y):
		for x in range(sel.position.x, sel.end.x):
			var v := model.value_at(x, y)
			if v <= 0:
				continue
			var r := _cell_rect(x, y)
			center += r.get_center()
			_spawn_particles(r.get_center(), v)
			n += 1
	if n > 0:
		model.clear_rect(sel)
		center /= float(n)
	_clear_selection()
	if n > 0:
		solved.emit(n, center)
	queue_redraw()


func _cell_at(p: Vector2) -> Vector2i:
	var local := p - origin
	var step := cell_side + gap
	if local.x < 0 or local.y < 0:
		return Vector2i(-1, -1)
	var x := int(local.x / step)
	var y := int(local.y / step)
	if x >= BoardModel.COLS or y >= BoardModel.ROWS:
		return Vector2i(-1, -1)
	return Vector2i(x, y)


func _cell_at_clamped(p: Vector2) -> Vector2i:
	var local := p - origin
	var step := cell_side + gap
	var x := clampi(int(floor(local.x / step)), 0, BoardModel.COLS - 1)
	var y := clampi(int(floor(local.y / step)), 0, BoardModel.ROWS - 1)
	return Vector2i(x, y)


func _cell_rect(x: int, y: int) -> Rect2:
	var step := cell_side + gap
	return Rect2(origin + _offset + Vector2(x * step, y * step), Vector2(cell_side, cell_side))


func _update_geometry() -> void:
	var pad := 6.0
	var s1 := (size.x - pad * 2.0 - gap * (BoardModel.COLS - 1)) / BoardModel.COLS
	var s2 := (size.y - pad * 2.0 - gap * (BoardModel.ROWS - 1)) / BoardModel.ROWS
	cell_side = maxf(10.0, minf(s1, s2))
	var gw := cell_side * BoardModel.COLS + gap * (BoardModel.COLS - 1)
	var gh := cell_side * BoardModel.ROWS + gap * (BoardModel.ROWS - 1)
	origin = Vector2((size.x - gw) * 0.5, (size.y - gh) * 0.5)

	var radius := maxi(2, int(round(cell_side * CELL_ROUND)))
	_sb_ovl = UiStyle.flat_box(Color(C_SEL.r, C_SEL.g, C_SEL.b, 0.5), radius)
	_sb_outline = UiStyle.outline_box(C_SEL, radius, maxi(2, int(cell_side * 0.05)))
	_sb_hint = UiStyle.outline_box(C_HINT, radius, maxi(2, int(cell_side * 0.06)))
	queue_redraw()


func _process(delta: float) -> void:
	var need := false

	if not _appear.is_empty():
		for k in _appear.keys():
			var v: float = float(_appear[k]) + delta * 6.0
			if v >= 1.0:
				_appear.erase(k)
			else:
				_appear[k] = v
		need = true

	if _shake > 0.0:
		_shake = maxf(0.0, _shake - delta)
		var k: float = _shake / 0.26
		_offset = Vector2(sin(_shake * 90.0) * 6.0 * k, 0.0)
		if _shake == 0.0:
			_offset = Vector2.ZERO
		need = true

	if _hint_left > 0.0:
		_hint_left -= delta
		if _hint_left <= 0.0:
			_hint = Rect2i(0, 0, 0, 0)
		need = true

	for i in range(_particles.size() - 1, -1, -1):
		var pt: Dictionary = _particles[i]
		pt["age"] = float(pt["age"]) + delta
		if float(pt["age"]) >= float(pt["life"]):
			_particles.remove_at(i)
		else:
			pt["p"] = Vector2(pt["p"]) + Vector2(pt["v"]) * delta
			pt["v"] = Vector2(pt["v"]) * 0.9
		need = true

	if need:
		queue_redraw()


func _spawn_particles(center: Vector2, value: int) -> void:
	var hue := 0.10 + float(value) / 9.0 * 0.04
	for i in 7:
		var a := randf() * TAU
		var sp := randf_range(60.0, 240.0)
		_particles.append({
			"p": center,
			"v": Vector2(cos(a), sin(a)) * sp,
			"age": 0.0,
			"life": randf_range(0.28, 0.55),
			"r": randf_range(1.5, 4.0),
			"c": Color.from_hsv(hue, 0.5, 1.0, 0.9),
		})


func _draw() -> void:
	var f := get_theme_default_font()
	var fs := int(cell_side * 0.58)

	for y in BoardModel.ROWS:
		for x in BoardModel.COLS:
			var v := model.value_at(x, y)
			var cell := Vector2i(x, y)
			var r := _cell_rect(x, y)
			var t: float = clampf(float(_appear.get(cell, 1.0)), 0.0, 1.0)
			if t < 1.0:
				var c := r.get_center()
				var sz := r.size * (0.5 + 0.5 * _ease_out(t))
				r = Rect2(c - sz * 0.5, sz)

			var in_sel: bool = sel.size.x > 0 and sel.has_point(cell)
			var tint := C_SEL
			if in_sel:
				if sel_ok:
					tint = C_SEL_OK
				elif sel_sum > BoardModel.TARGET:
					tint = C_SEL_BAD

			if v > 0 and _cell_tex != null:
				var tw := float(_cell_tex.get_width())
				var th := float(_cell_tex.get_height())
				var k: float = minf(r.size.x / tw, r.size.y / th) * CELL_TEX_SCALE
				var dst := Rect2(r.get_center() - Vector2(tw, th) * k * 0.5, Vector2(tw, th) * k)
				draw_texture_rect(_cell_tex, dst, false)
				if in_sel:
					_sb_ovl.bg_color = Color(tint.r, tint.g, tint.b, 0.50)
					draw_style_box(_sb_ovl, dst)

			if _hint.size.x > 0 and _hint.has_point(cell):
				draw_style_box(_sb_hint, r)

			if v <= 0:
				continue
			var txt := str(v)
			var ts := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
			var pos := r.position + Vector2(
				(r.size.x - ts.x) * 0.5,
				(r.size.y - ts.y) * 0.5 + f.get_ascent(fs)
			)
			draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, int(fs * 0.16)), C_NUM_OUTLINE)
			draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_NUM_SEL if in_sel else C_NUM)

	for pt in _particles:
		var life := float(pt["life"])
		var age := float(pt["age"])
		var a: float = 1.0 - age / life
		var col: Color = pt["c"]
		col.a = a * 0.9
		draw_circle(Vector2(pt["p"]), float(pt["r"]) * (0.5 + a * 0.5), col)

	if sel.size.x > 0:
		var r0 := _cell_rect(sel.position.x, sel.position.y)
		var r1 := _cell_rect(sel.end.x - 1, sel.end.y - 1)
		var half := Vector2(gap, gap) * 0.5
		var box := Rect2(r0.position - half, (r1.end - r0.position) + half * 2.0)
		if sel_ok:
			_sb_outline.border_color = C_SEL_OK
		elif sel_sum > BoardModel.TARGET:
			_sb_outline.border_color = C_SEL_BAD
		else:
			_sb_outline.border_color = C_SEL
		draw_style_box(_sb_outline, box)


func _ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)
