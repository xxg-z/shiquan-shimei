class_name OverScreen
extends Control

signal again_pressed

var _dim: ColorRect
var _title: Label
var _label: Label
var _score: Label
var _best: Label
var _btn: Button
var _tap_ms := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_layout)

	_dim = ColorRect.new()
	_dim.color = Color(0.04, 0.05, 0.08, 0.975)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_title = _add_label("时 间 到", 44, Color(0.96, 0.97, 0.99))
	_label = _add_label("本局得分", 24, Color(0.55, 0.60, 0.70))
	_score = _add_label("0", 88, Color(0.94, 0.71, 0.16))
	_best = _add_label("", 26, Color(0.60, 0.66, 0.76))
	_btn = UiStyle.button("再来一局")
	add_child(_btn)

	_layout()


func _add_label(txt: String, fs: int, col: Color) -> Label:
	var lb := UiStyle.label(txt, fs, col)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(lb)
	return lb


func show_result(score: int, best_text: String) -> void:
	_score.text = str(score)
	_best.text = best_text


func _layout() -> void:
	var w := size.x
	var h := size.y
	var u := w / 720.0
	_dim.position = Vector2.ZERO
	_dim.size = size
	_title.position = Vector2(0, h * 0.185)
	_title.size = Vector2(w, 56 * u)
	_title.add_theme_font_size_override("font_size", int(44 * u))
	_label.position = Vector2(0, h * 0.265)
	_label.size = Vector2(w, 32 * u)
	_label.add_theme_font_size_override("font_size", int(24 * u))
	_score.position = Vector2(0, h * 0.265 + 30 * u)
	_score.size = Vector2(w, 112 * u)
	_score.add_theme_font_size_override("font_size", int(88 * u))
	_best.position = Vector2(0, h * 0.265 + 146 * u)
	_best.size = Vector2(w, 36 * u)
	_best.add_theme_font_size_override("font_size", int(26 * u))
	_btn.position = Vector2((w - 280 * u) * 0.5, h * 0.62)
	_btn.size = Vector2(280 * u, 84 * u)
	_btn.add_theme_font_size_override("font_size", int(30 * u))


func _gui_input(event: InputEvent) -> void:
	var tapped := false
	if event is InputEventScreenTouch and event.pressed:
		tapped = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped = true
	if not tapped:
		return
	if not Rect2(_btn.position, _btn.size).has_point(event.position):
		return
	accept_event()
	var now := Time.get_ticks_msec()
	if now - _tap_ms < 400:
		return
	_tap_ms = now
	again_pressed.emit()
