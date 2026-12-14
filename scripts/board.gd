extends Control
## 棋盘 —— 10 列 × 16 行，框选「矩形」凑十
##
## 规则：
##   · 手指按住某个数字，拖到另一个格子，框出一个矩形/正方形
##   · 矩形里所有非空数字的和刚好等于 10（空格相当于 0，可以跨过）
##   · 满足就全部消掉；消掉的位置留空，其它数字原地不动（不下落、不补新）
##   · 每消掉一个数字得 1 分（空格不计分）

signal sum_changed(sum: int, count: int, ok: bool)   # 拖拽过程中实时报告
signal solved(count: int, at: Vector2)               # 成功消除
signal rejected(message: String)                     # 不合法

const COLS := 10
const ROWS := 16
const TARGET := 10

const C_CELL := Color(0.160, 0.190, 0.275)
const C_EMPTY := Color(0.072, 0.086, 0.130)
const C_SEL := Color(0.96, 0.72, 0.18)
const C_SEL_OK := Color(0.36, 0.86, 0.56)
const C_SEL_BAD := Color(0.90, 0.34, 0.34)
const C_NUM := Color(0.97, 0.98, 1.0)
const C_NUM_SEL := Color(0.07, 0.08, 0.11)
const C_HINT := Color(0.40, 0.90, 0.60)

# 数字背后方块的圆角比例：0.0 = 硬正方形 / 0.24 = 圆角方 / 0.5 = 圆形（胶囊）
const CELL_ROUND := 0.24

# 把格子图片放到 assets/ 目录，改这里指向它（没找到就自动用纯色圆角格）
const CELL_TEX_PATH := "res://assets/cell.png"
# 格子图片的缩放系数：1.0 = 完整装进格子；想让它更大填满一点就调大于 1
const CELL_TEX_SCALE := 1.0

# 是否画数字背后的底板：false = 数字直接浮在背景上（当前风格）
const DRAW_CELLS := false

# 无底板时数字颜色：深梅色字 + 浅色柔边，粉色背景上最清楚
const C_NUM_ON_BG := Color(0.23, 0.07, 0.13)
const C_NUM_ON_BG_SEL := Color(0.08, 0.02, 0.05)
const C_OUTLINE := Color(1.0, 0.99, 1.0, 0.72)

var grid: Array = []                 # grid[y][x] = 数字，0 表示空格
var active := false                  # 是否接受操作（倒计时结束就关掉）

var cell_side := 40.0
var gap := 3.0
var origin := Vector2.ZERO

var dragging := false
var anchor := Vector2i(-1, -1)
var cursor := Vector2i(-1, -1)
var sel := Rect2i(0, 0, 0, 0)
var sel_sum := 0
var sel_count := 0
var sel_real := 0                  # 框内实际有数字的格子数（空格不计）
var sel_ok := false
var sel_has_empty := false

var _ps: Array = []                  # 二维前缀和（数字）
var _pe: Array = []                  # 二维前缀和（空格个数）
var _appear := {}
var _particles: Array = []
var _shake := 0.0
var _offset := Vector2.ZERO
var _hint := Rect2i(0, 0, 0, 0)
var _hint_left := 0.0

var _sb_cell: StyleBoxFlat
var _sb_empty: StyleBoxFlat
var _sb_sel: StyleBoxFlat
var _sb_selok: StyleBoxFlat
var _sb_selbad: StyleBoxFlat
var _sb_hint: StyleBoxFlat
var _sb_outline: StyleBoxFlat
var _sb_ovl: StyleBoxFlat

var _cell_tex: Texture2D = null     # 格子背景图片（可选）


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_on_resized)
	set_process(true)
	if ResourceLoader.exists(CELL_TEX_PATH):
		_cell_tex = load(CELL_TEX_PATH)


# ---------------------------- 对外接口 ----------------------------

# 开一局：铺满数字
func start_game() -> void:
	grid.clear()
	for y in ROWS:
		var row: Array = []
		for x in COLS:
			row.append(_rand_num())
		grid.append(row)
	_appear.clear()
	_particles.clear()
	_clear_selection()
	_hint = Rect2i(0, 0, 0, 0)
	_hint_left = 0.0
	_rebuild_prefix()
	for y in ROWS:
		for x in COLS:
			_appear[Vector2i(x, y)] = -0.01 * float((y / 2) + (x / 2))
	active = true
	queue_redraw()


# 把剩下的非空数字重新随机（空格还是空）
func reshuffle_remaining() -> void:
	for y in ROWS:
		for x in COLS:
			if int(grid[y][x]) > 0:
				grid[y][x] = _rand_num()
	_rebuild_prefix()
	_clear_selection()
	queue_redraw()


# 高亮一个可行答案
func show_hint() -> bool:
	var r := find_solution()
	if r.size.x == 0:
		return false
	_hint = r
	_hint_left = 1.8
	queue_redraw()
	return true


# 是否还有解
func has_solution() -> bool:
	return find_solution().size.x > 0


# 找面积最小的一个可行矩形；没有返回 Rect2i(0,0,0,0)
func find_solution() -> Rect2i:
	var max_area := COLS * ROWS
	for area in range(2, max_area + 1):
		for w in range(1, COLS + 1):
			if area % w != 0:
				continue
			var h := area / w
			if h < 1 or h > ROWS:
				continue
			for y in range(0, ROWS - h + 1):
				for x in range(0, COLS - w + 1):
					if _rect_sum(x, y, w, h) == TARGET:
						return Rect2i(x, y, w, h)
	return Rect2i(0, 0, 0, 0)


# ---------------------------- 数据与计算 ----------------------------

func _rand_num() -> int:
	return randi_range(1, 9)


func _rebuild_prefix() -> void:
	_ps = []
	_pe = []
	for y in ROWS + 1:
		var r1: Array = []
		var r2: Array = []
		for x in COLS + 1:
			r1.append(0)
			r2.append(0)
		_ps.append(r1)
		_pe.append(r2)
	for y in ROWS:
		for x in COLS:
			var v: int = int(grid[y][x])
			var e: int = 1 if v <= 0 else 0
			_ps[y + 1][x + 1] = int(_ps[y][x + 1]) + int(_ps[y + 1][x]) - int(_ps[y][x]) + v
			_pe[y + 1][x + 1] = int(_pe[y][x + 1]) + int(_pe[y + 1][x]) - int(_pe[y][x]) + e


func _rect_sum(x: int, y: int, w: int, h: int) -> int:
	return int(_ps[y + h][x + w]) - int(_ps[y][x + w]) - int(_ps[y + h][x]) + int(_ps[y][x])


func _rect_empties(x: int, y: int, w: int, h: int) -> int:
	return int(_pe[y + h][x + w]) - int(_pe[y][x + w]) - int(_pe[y + h][x]) + int(_pe[y][x])


func _clear_selection() -> void:
	dragging = false
	anchor = Vector2i(-1, -1)
	cursor = Vector2i(-1, -1)
	sel = Rect2i(0, 0, 0, 0)
	sel_sum = 0
	sel_count = 0
	sel_real = 0
	sel_ok = false
	sel_has_empty = false
	emit_signal("sum_changed", 0, 0, false)


# 根据 anchor / cursor 更新选框
func _update_sel() -> void:
	if anchor.x < 0 or cursor.x < 0:
		return
	var x0 := mini(anchor.x, cursor.x)
	var y0 := mini(anchor.y, cursor.y)
	var x1 := maxi(anchor.x, cursor.x)
	var y1 := maxi(anchor.y, cursor.y)
	sel = Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)
	sel_count = sel.size.x * sel.size.y
	sel_sum = _rect_sum(x0, y0, sel.size.x, sel.size.y)
	sel_has_empty = _rect_empties(x0, y0, sel.size.x, sel.size.y) > 0
	sel_real = sel_count - _rect_empties(x0, y0, sel.size.x, sel.size.y)
	# 空格相当于 0，不影响求和；只要非空数字的和等于 10 就能消
	sel_ok = (sel_sum == TARGET) and (sel_real > 0)
	emit_signal("sum_changed", sel_sum, sel_real, sel_ok)
	queue_redraw()


# ---------------------------- 输入 ----------------------------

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
	var c := _cell_at_clamped(p)
	cursor = c
	_update_sel()


func _release() -> void:
	if not dragging:
		return
	dragging = false
	if sel.size.x == 0:
		return

	if sel_ok:
		_apply_clear()
	else:
		if sel_count > 1 or sel_sum > 0:
			emit_signal("rejected", "")
			_shake = 0.26
		_clear_selection()
		queue_redraw()


# 消掉选中的矩形：只清有数字的格子，空格保持为空格
func _apply_clear() -> void:
	var n := 0
	var center := Vector2.ZERO
	for y in range(sel.position.y, sel.end.y):
		for x in range(sel.position.x, sel.end.x):
			if int(grid[y][x]) <= 0:
				continue
			var r := _cell_rect(x, y)
			center += r.get_center()
			_spawn_particles(r.get_center(), int(grid[y][x]))
			grid[y][x] = 0
			n += 1
	if n == 0:
		_clear_selection()
		return
	center /= float(n)
	_clear_selection()
	_rebuild_prefix()
	emit_signal("solved", n, center)
	queue_redraw()


# ---------------------------- 坐标与样式 ----------------------------

func _cell_at(p: Vector2) -> Vector2i:
	var local := p - origin
	var step := cell_side + gap
	if local.x < 0 or local.y < 0:
		return Vector2i(-1, -1)
	var x := int(local.x / step)
	var y := int(local.y / step)
	if x >= COLS or y >= ROWS:
		return Vector2i(-1, -1)
	return Vector2i(x, y)


func _cell_at_clamped(p: Vector2) -> Vector2i:
	var local := p - origin
	var step := cell_side + gap
	var x := clampi(int(floor(local.x / step)), 0, COLS - 1)
	var y := clampi(int(floor(local.y / step)), 0, ROWS - 1)
	return Vector2i(x, y)


func _cell_rect(x: int, y: int) -> Rect2:
	var step := cell_side + gap
	return Rect2(origin + _offset + Vector2(x * step, y * step), Vector2(cell_side, cell_side))


func _on_resized() -> void:
	_update_geometry()


func _update_geometry() -> void:
	var pad := 6.0
	var s1 := (size.x - pad * 2.0 - gap * (COLS - 1)) / COLS
	var s2 := (size.y - pad * 2.0 - gap * (ROWS - 1)) / ROWS
	cell_side = maxf(10.0, minf(s1, s2))
	var gw := cell_side * COLS + gap * (COLS - 1)
	var gh := cell_side * ROWS + gap * (ROWS - 1)
	origin = Vector2((size.x - gw) * 0.5, (size.y - gh) * 0.5)
	_build_styles()
	queue_redraw()


func _build_styles() -> void:
	var radius := maxi(2, int(round(cell_side * CELL_ROUND)))
	_sb_cell = _chip(C_CELL, radius, 0)
	_sb_empty = _chip(C_EMPTY, radius, 1)
	_sb_sel = _chip(C_SEL, radius, 2)
	_sb_selok = _chip(C_SEL_OK, radius, 2)
	_sb_selbad = _chip(C_SEL_BAD, radius, 2)
	_sb_hint = _outline(C_HINT, radius, maxi(2, int(cell_side * 0.06)))
	_sb_outline = _outline(C_SEL, radius, maxi(2, int(cell_side * 0.05)))
	# 使用自己的格子图片时，选中态靠叠一层半透明色
	_sb_ovl = StyleBoxFlat.new()
	_sb_ovl.set_corner_radius_all(radius)
	_sb_ovl.bg_color = Color(C_SEL.r, C_SEL.g, C_SEL.b, 0.62)


# 数字背后的“筹码”：顶部一层细高光 + 底部一道投影，看起来有厚度
func _chip(bg: Color, radius: int, kind: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(0)
	sb.border_color = Color(1.0, 1.0, 1.0, 0.20 if kind == 2 else 0.10)
	sb.border_width_top = maxi(1, int(cell_side * 0.035))
	if kind == 1:
		# 空位：不画高光，也不投影，只留一个很暗的凹槽
		sb.border_width_top = 0
	elif kind == 2:
		# 选中的格子：同色回光，像发光
		sb.shadow_color = Color(bg.r, bg.g, bg.b, 0.45)
		sb.shadow_size = maxi(2, int(cell_side * 0.16))
		sb.shadow_offset = Vector2.ZERO
	else:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
		sb.shadow_size = maxi(1, int(cell_side * 0.05))
		sb.shadow_offset = Vector2(0, maxf(1.0, cell_side * 0.04))
	return sb


func _outline(col: Color, radius: int, w: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.border_color = col
	sb.set_border_width_all(w)
	return sb


func _flat_unused() -> void:
	pass


# ---------------------------- 每帧更新 ----------------------------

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


# ---------------------------- 绘制 ----------------------------

func _draw() -> void:
	var f := get_theme_default_font()
	var fs := int(cell_side * 0.58)

	for y in ROWS:
		for x in COLS:
			var v: int = int(grid[y][x])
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
				elif sel_sum > TARGET:
					tint = C_SEL_BAD

			if _cell_tex != null:
				# 用你自己的格子图片（保持原比例居中，不拉伸变形）
				if v > 0:
					var tw := float(_cell_tex.get_width())
					var th := float(_cell_tex.get_height())
					if tw > 0.0 and th > 0.0:
						var k: float = minf(r.size.x / tw, r.size.y / th) * CELL_TEX_SCALE
						var sz := Vector2(tw * k, th * k)
						var dst := Rect2(r.get_center() - sz * 0.5, sz)
						draw_texture_rect(_cell_tex, dst, false)
						if in_sel:
							_sb_ovl.bg_color = Color(tint.r, tint.g, tint.b, 0.50)
							draw_style_box(_sb_ovl, dst)
			elif DRAW_CELLS:
				if in_sel and v > 0:
					if sel_ok:
						draw_style_box(_sb_selok, r)
					elif sel_sum > TARGET:
						draw_style_box(_sb_selbad, r)
					else:
						draw_style_box(_sb_sel, r)
				elif v <= 0:
					draw_style_box(_sb_empty, r)
				else:
					draw_style_box(_sb_cell, r)
			else:
				# 无底板：只画选中高亮，空位什么都不画，直接露出背景
				if in_sel and v > 0:
					_sb_ovl.bg_color = Color(tint.r, tint.g, tint.b, 0.30)
					draw_style_box(_sb_ovl, r)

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
			# 用图片当格子背景时，给数字加一道深色描边，保证在花背景上也看得清
			if _cell_tex == null and not DRAW_CELLS:
				var ow := maxi(3, int(fs * 0.22))
				draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ow, C_OUTLINE)
				draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_NUM_ON_BG_SEL if in_sel else C_NUM_ON_BG)
			elif _cell_tex != null:
				# 用了格子贴图：数字用深色 + 浅描边，保证对比度
				draw_string_outline(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(3, int(fs * 0.16)), Color(1.0, 0.99, 1.0, 0.9))
				draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_NUM_ON_BG_SEL if in_sel else C_NUM_ON_BG)
			else:
				draw_string(f, pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C_NUM_SEL if in_sel else C_NUM)

	for pt in _particles:
		var life := float(pt["life"])
		var age := float(pt["age"])
		var a: float = 1.0 - age / life
		var col: Color = pt["c"]
		col.a = a * 0.9
		draw_circle(Vector2(pt["p"]), float(pt["r"]) * (0.5 + a * 0.5), col)

	# 整个选框的描边，方便看出框住的范围（含空格）
	if sel.size.x > 0:
		var r0 := _cell_rect(sel.position.x, sel.position.y)
		var r1 := _cell_rect(sel.end.x - 1, sel.end.y - 1)
		var half := Vector2(gap, gap) * 0.5
		var box := Rect2(r0.position - half, (r1.end - r0.position) + half * 2.0)
		if sel_ok:
			_sb_outline.border_color = C_SEL_OK
		elif sel_sum > TARGET:
			_sb_outline.border_color = C_SEL_BAD
		else:
			_sb_outline.border_color = C_SEL
		draw_style_box(_sb_outline, box)


func _ease_out(t: float) -> float:
	return 1.0 - pow(1.0 - t, 3.0)
