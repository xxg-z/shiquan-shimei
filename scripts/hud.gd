class_name Hud
extends Control

const COL_TAG := Color(0.44, 0.26, 0.34)
const COL_SCORE := Color(0.30, 0.16, 0.23)
const COL_BEST := Color(0.76, 0.20, 0.38)
const COL_SUM_IDLE := Color(0.44, 0.26, 0.34)
const COL_SUM_OK := Color(0.10, 0.47, 0.28)
const COL_SUM_OVER := Color(0.68, 0.13, 0.15)
const COL_SUM_WARN := Color(0.66, 0.40, 0.02)

var lbl_tag: Label
var lbl_score: Label
var lbl_tag_best: Label
var lbl_best: Label
var lbl_sum: Label
var _bar_bg: Panel
var _bar_fill: Panel
var _bar_fill_sb: StyleBoxFlat
var _toast: Panel
var _lbl_toast: Label
var _toast_left := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_process(true)
	resized.connect(_layout)

	lbl_tag = UiStyle.label("得分", 22, COL_TAG)
	add_child(lbl_tag)
	lbl_score = UiStyle.label("0", 62, COL_SCORE)
	add_child(lbl_score)
	lbl_tag_best = UiStyle.label("最高", 22, COL_TAG)
	add_child(lbl_tag_best)
	lbl_best = UiStyle.label("0", 36, COL_BEST)
	add_child(lbl_best)
	lbl_sum = UiStyle.label("框选相邻数字，凑成 10", 24, COL_SUM_IDLE)
	add_child(lbl_sum)

	# 背景是浅色渐变，字得加白描边才压得住
	for lb in [lbl_tag, lbl_tag_best, lbl_score, lbl_best, lbl_sum]:
		lb.add_theme_color_override("font_outline_color", Color(1.0, 0.99, 1.0, 0.95))
		lb.add_theme_constant_override("outline_size", 6)

	_bar_bg = Panel.new()
	_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_bg)
	_bar_fill = Panel.new()
	_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bar_fill)

	_toast = Panel.new()
	var sb := UiStyle.flat_box(Color(0.06, 0.07, 0.10, 0.94), 18)
	sb.set_border_width_all(1)
	sb.border_color = Color(0.28, 0.32, 0.42)
	_toast.add_theme_stylebox_override("panel", sb)
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.modulate.a = 0.0
	add_child(_toast)
	_lbl_toast = UiStyle.label("", 24, Color(0.95, 0.62, 0.45))
	_lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_child(_lbl_toast)

	_layout()


func _layout() -> void:
	var w := size.x
	var h := size.y
	var u := w / 720.0
	var m := w * 0.06
	var top := h * 0.028

	lbl_tag.position = Vector2(m, top)
	lbl_tag.size = Vector2(w * 0.4, 26 * u)
	lbl_tag.add_theme_font_size_override("font_size", int(22 * u))
	lbl_score.position = Vector2(m - 4 * u, top + 22 * u)
	lbl_score.size = Vector2(w * 0.45, 76 * u)
	lbl_score.add_theme_font_size_override("font_size", int(62 * u))
	lbl_tag_best.position = Vector2(w * 0.5, top)
	lbl_tag_best.size = Vector2(w * 0.5 - m, 26 * u)
	lbl_tag_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_tag_best.add_theme_font_size_override("font_size", int(22 * u))
	lbl_best.position = Vector2(w * 0.5, top + 20 * u)
	lbl_best.size = Vector2(w * 0.5 - m, 48 * u)
	lbl_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	lbl_best.add_theme_font_size_override("font_size", int(36 * u))

	lbl_sum.position = Vector2(0, top + 100 * u)
	lbl_sum.size = Vector2(w, 32 * u)
	lbl_sum.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_sum.add_theme_font_size_override("font_size", int(24 * u))

	var bar_y := top + 136 * u
	var bar_h := maxf(7.0, 13 * u)
	_bar_bg.position = Vector2(m, bar_y)
	_bar_bg.size = Vector2(w - m * 2.0, bar_h)
	_bar_fill.position = _bar_bg.position
	_bar_fill.size = _bar_bg.size

	var r := int(bar_h * 0.5)
	var bg_sb := UiStyle.flat_box(Color(0.125, 0.145, 0.205, 0.75), r)
	_bar_bg.add_theme_stylebox_override("panel", bg_sb)
	_bar_fill_sb = UiStyle.flat_box(Color(0.36, 0.86, 0.56), r)
	_bar_fill.add_theme_stylebox_override("panel", _bar_fill_sb)

	_toast.position = Vector2(w * 0.12, h * 0.42)
	_toast.size = Vector2(w * 0.76, 62 * u)
	_lbl_toast.position = Vector2.ZERO
	_lbl_toast.size = _toast.size
	_lbl_toast.add_theme_font_size_override("font_size", int(24 * u))


func set_score(v: int) -> void:
	lbl_score.text = str(v)


func set_best(v: int) -> void:
	lbl_best.text = str(v)


func reset_sum() -> void:
	lbl_sum.text = "框选相邻数字，凑成 10"
	lbl_sum.add_theme_color_override("font_color", COL_SUM_IDLE)


func set_sum(total: int, count: int, ok: bool) -> void:
	if count <= 1:
		reset_sum()
		return
	if ok:
		lbl_sum.text = "%d 个数字 = 10   松手消除" % count
		lbl_sum.add_theme_color_override("font_color", COL_SUM_OK)
	elif total > BoardModel.TARGET:
		lbl_sum.text = "当前 %d / 10   超过太多了" % total
		lbl_sum.add_theme_color_override("font_color", COL_SUM_OVER)
	else:
		lbl_sum.text = "当前 %d / 10" % total
		lbl_sum.add_theme_color_override("font_color", COL_SUM_WARN)


func set_time(ratio: float) -> void:
	_bar_fill.size.x = _bar_bg.size.x * clampf(ratio, 0.0, 1.0)
	if _bar_fill_sb == null:
		return
	if ratio > 0.33:
		_bar_fill_sb.bg_color = Color(0.36, 0.86, 0.56)
	elif ratio > 0.16:
		_bar_fill_sb.bg_color = Color(0.96, 0.72, 0.18)
	else:
		_bar_fill_sb.bg_color = Color(0.90, 0.34, 0.34)


func show_toast(msg: String) -> void:
	_lbl_toast.text = msg
	_toast.modulate.a = 1.0
	_toast_left = 1.4


func hide_toast() -> void:
	_toast_left = 0.0
	_toast.modulate.a = 0.0


func _process(delta: float) -> void:
	if _toast_left > 0.0:
		_toast_left -= delta
		_toast.modulate.a = clampf(_toast_left / 0.4, 0.0, 1.0)
