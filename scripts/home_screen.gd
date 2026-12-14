class_name HomeScreen
extends Control

signal start_pressed

var _title_text := "十全十美"
var _seconds := 90.0
var _bg: TextureRect
var _dim: ColorRect
var _card: Panel
var _title: Label
var _sub: Label
var _best: Label
var _btn: Button
var _tap_ms := 0


func setup(title: String, seconds: float) -> void:
	_title_text = title
	_seconds = seconds


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(_layout)

	_bg = TextureRect.new()
	for p in ["res://assets/home.jpg", "res://assets/home.png"]:
		if ResourceLoader.exists(p):
			_bg.texture = load(p)
			break
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)

	_dim = ColorRect.new()
	_dim.color = Color(1.0, 0.972, 0.982, 0.12)
	_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_dim)

	_card = Panel.new()
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := UiStyle.flat_box(Color(1.0, 0.995, 0.985, 0.90), 34)
	sb.set_border_width_all(2)
	sb.border_color = Color(1, 1, 1, 0.55)
	sb.shadow_color = Color(0.1, 0.05, 0.08, 0.22)
	sb.shadow_size = 12
	_card.add_theme_stylebox_override("panel", sb)
	add_child(_card)

	_title = _add_label(_title_text, 46, Color(0.52, 0.13, 0.26))
	_sub = _add_label("%d 秒 · 框选数字凑成 10" % int(_seconds), 24, Color(0.44, 0.26, 0.34))
	_best = _add_label("最高分 0", 26, Color(0.76, 0.20, 0.38))
	_btn = UiStyle.button("开始游戏")
	add_child(_btn)

	_layout()


func _add_label(txt: String, fs: int, col: Color) -> Label:
	var lb := UiStyle.label(txt, fs, col)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.add_theme_color_override("font_outline_color", Color(1.0, 0.99, 1.0, 0.92))
	lb.add_theme_constant_override("outline_size", 7)
	add_child(lb)
	return lb


func set_best(v: int) -> void:
	_best.text = "最高分 %d" % v


func _layout() -> void:
	var w := size.x
	var h := size.y
	var u := w / 720.0
	_bg.position = Vector2.ZERO
	_bg.size = size
	_dim.position = Vector2.ZERO
	_dim.size = size
	_card.position = Vector2(w * 0.08, h * 0.185)
	_card.size = Vector2(w * 0.84, h * 0.40)
	_title.position = Vector2(0, h * 0.24)
	_title.size = Vector2(w, 64 * u)
	_title.add_theme_font_size_override("font_size", int(46 * u))
	_sub.position = Vector2(0, h * 0.24 + 72 * u)
	_sub.size = Vector2(w, 32 * u)
	_sub.add_theme_font_size_override("font_size", int(24 * u))
	_best.position = Vector2(0, h * 0.24 + 118 * u)
	_best.size = Vector2(w, 36 * u)
	_best.add_theme_font_size_override("font_size", int(26 * u))
	_btn.position = Vector2((w - 300 * u) * 0.5, h * 0.475)
	_btn.size = Vector2(300 * u, 96 * u)
	_btn.add_theme_font_size_override("font_size", int(32 * u))


# 触摸和鼠标都收，手指按下抬起之间给个冷却，免得一碰算两次
func _gui_input(event: InputEvent) -> void:
	var tapped := false
	if event is InputEventScreenTouch and event.pressed:
		tapped = true
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped = true
	if not tapped:
		return
	if not _rect_of(_btn).has_point(event.position):
		return
	accept_event()
	var now := Time.get_ticks_msec()
	if now - _tap_ms < 400:
		return
	_tap_ms = now
	start_pressed.emit()


func _rect_of(c: Control) -> Rect2:
	return Rect2(c.position, c.size)
