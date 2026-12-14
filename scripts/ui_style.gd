class_name UiStyle
extends RefCounted

# 中文字体借系统的，省得往包里塞字体文件
static func make_theme() -> Theme:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC",
		"Noto Sans SC", "Source Han Sans SC", "SimHei", "sans-serif",
	])
	sf.allow_system_fallback = true
	var th := Theme.new()
	th.default_font = sf
	th.default_font_size = 24
	return th


static func label(txt: String, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


static func button(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", Color(0.86, 0.89, 0.95))
	b.add_theme_color_override("font_pressed_color", Color(0.10, 0.11, 0.14))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var sb := flat_box(Color(0.16, 0.19, 0.26), 20)
	sb.border_color = Color(1, 1, 1, 0.10)
	sb.border_width_top = 1
	sb.shadow_color = Color(0, 0, 0, 0.30)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	b.add_theme_stylebox_override("normal", sb)

	var hover := sb.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.22, 0.26, 0.35)
	b.add_theme_stylebox_override("hover", hover)

	var pressed := sb.duplicate() as StyleBoxFlat
	pressed.bg_color = Color(0.94, 0.71, 0.16)
	b.add_theme_stylebox_override("pressed", pressed)

	# 按钮的点击由各处自己按坐标判断，Button 只负责画
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


static func flat_box(bg: Color, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	return sb


static func outline_box(col: Color, radius: int, width: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0, 0, 0, 0)
	sb.set_corner_radius_all(radius)
	sb.border_color = col
	sb.set_border_width_all(width)
	return sb
