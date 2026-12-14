extends Control
## 主界面 —— HUD、90 秒倒计时时间线、结算面板、起始页、背景音乐与音效
##
## 一局 90 秒：时间到了弹结算，点「再来一局」重新开始。

const BoardScript := preload("res://scripts/board.gd")
const GAME_TITLE := "十全十美"                             # 想改成专属名字改这一行
const SAVE_PATH := "user://maketen.save"
const ROUND_TIME := 90.0

# 背景图放在 assets/ 目录，按下面的文件名自动识别（都没找到就用默认渐变）
const BG_IMAGE_CANDIDATES := [
	"res://assets/bg.png", "res://assets/bg.jpg",
	"res://assets/bg.jpeg", "res://assets/bg.webp",
]
const BG_DIM := 0.24                                  # 背景压暗强度 0~1

# 背景音乐：优先用原创的 bgm.ogg，没有就用 bgm.mp3；都没有就静音运行
const BGM_CANDIDATES := ["res://assets/bgm.ogg", "res://assets/bgm.mp3"]
const SFX_PATH := "res://assets/pop.wav"              # 消除音效
const BGM_VOLUME_DB := -13.0
const SFX_VOLUME_DB := -30.0

var board: Control
var lbl_tag: Label
var lbl_tag_best: Label
var lbl_score: Label
var lbl_best: Label
var lbl_sum: Label
var lbl_toast: Label
var bar_bg: Panel
var bar_fill: Panel
var _bar_bg_sb: StyleBoxFlat
var _bar_fill_sb: StyleBoxFlat

var _bg: TextureRect
var _bg_dim: ColorRect
var _toast_panel: Panel
var _over: Control
var _over_dim: ColorRect
var _over_title: Label
var _over_label: Label
var _over_score: Label
var _over_best: Label
var _over_tip: Label
var btn_again: Button

var _home: Control
var _home_dim: ColorRect
var _home_bg: TextureRect
var _home_card: Panel
var _home_title: Label
var _home_sub: Label
var _home_best: Label
var btn_start: Button

var _bgm: AudioStreamPlayer
var _sfx: AudioStreamPlayer

var score := 0
var best := 0
var time_left := ROUND_TIME
var playing := false
var _toast_left := 0.0
var _light_hud := false
var tag_color := Color(0.55, 0.60, 0.70)
var score_color := Color(0.96, 0.97, 0.99)
var best_color := Color(0.94, 0.71, 0.16)


func _ready() -> void:
	_setup_theme()
	_build_nodes()
	_setup_audio()
	_load_best()
	_layout()
	resized.connect(_layout)

	board.solved.connect(_on_solved)
	board.rejected.connect(_on_rejected)
	board.sum_changed.connect(_on_sum_changed)

	board.start_game()
	_show_home()


# 中文字体借系统字体，工程里不用带字体文件
func _setup_theme() -> void:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei", "PingFang SC", "Noto Sans CJK SC",
		"Noto Sans SC", "Source Han Sans SC", "SimHei", "sans-serif",
	])
	sf.allow_system_fallback = true
	var th := Theme.new()
	th.default_font = sf
	th.default_font_size = 24
	theme = th


# 竖向渐变背景（没有放背景图时使用）
func _make_bg_texture() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.42, 1.0])
	g.colors = PackedColorArray([
		Color(0.902, 0.929, 0.882),
		Color(0.859, 0.894, 0.839),
		Color(0.788, 0.835, 0.772),
	])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = Vector2(0.5, 0.0)
	t.fill_to = Vector2(0.5, 1.0)
	t.width = 16
	t.height = 512
	return t


func _load_bg_image() -> Texture2D:
	for p in BG_IMAGE_CANDIDATES:
		if ResourceLoader.exists(p):
			return load(p)
	return null


func _build_nodes() -> void:
	_bg = TextureRect.new()
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img := _load_bg_image()
	if img != null:
		_bg.texture = img
		_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	else:
		_bg.texture = _make_bg_texture()
		_bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_bg)

	_bg_dim = ColorRect.new()
	_bg_dim.color = Color(0.03, 0.04, 0.07, BG_DIM)
	_bg_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_dim.visible = img != null
	add_child(_bg_dim)

	_light_hud = true

	lbl_tag = _make_label("得分", 22, Color(0.55, 0.60, 0.70))
	lbl_score = _make_label("0", 62, Color(0.96, 0.97, 0.99))
	lbl_tag_best = _make_label("最高", 22, Color(0.55, 0.60, 0.70))
	lbl_best = _make_label("0", 36, Color(0.94, 0.71, 0.16))
	lbl_sum = _make_label("框选相邻数字，凑成 10", 24, Color(0.55, 0.60, 0.70))

	bar_bg = Panel.new()
	bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar_bg)

	bar_fill = Panel.new()
	bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bar_fill)

	board = BoardScript.new()
	add_child(board)

	_toast_panel = Panel.new()
	var psb := StyleBoxFlat.new()
	psb.bg_color = Color(0.06, 0.07, 0.10, 0.94)
	psb.set_corner_radius_all(18)
	psb.set_border_width_all(1)
	psb.border_color = Color(0.28, 0.32, 0.42)
	_toast_panel.add_theme_stylebox_override("panel", psb)
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_panel)

	lbl_toast = _make_label("", 24, Color(0.95, 0.62, 0.45), _toast_panel)
	lbl_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	if _light_hud:
		_apply_light_hud()

	_build_overlay()
	_build_home()


# 浅色背景（比如粉色壁纸）下，HUD 换成深色文字才看得清
func _apply_light_hud() -> void:
	var deep := Color(0.30, 0.16, 0.23)
	var mid := Color(0.44, 0.26, 0.34)
	tag_color = mid
	score_color = deep
	best_color = Color(0.76, 0.20, 0.38)
	lbl_tag.add_theme_color_override("font_color", mid)
	lbl_tag_best.add_theme_color_override("font_color", mid)
	lbl_score.add_theme_color_override("font_color", deep)
	lbl_best.add_theme_color_override("font_color", best_color)
	lbl_sum.add_theme_color_override("font_color", mid)
	# 壁纸花纹很密，文字加描边才看得清
	for lb in [lbl_tag, lbl_tag_best, lbl_score, lbl_best, lbl_sum]:
		lb.add_theme_color_override("font_outline_color", Color(1.0, 0.99, 1.0, 0.95))
		lb.add_theme_constant_override("outline_size", 6)


func _neutral_color() -> Color:
	return tag_color if _light_hud else Color(0.55, 0.60, 0.70)


func _ok_color() -> Color:
	return Color(0.10, 0.47, 0.28) if _light_hud else Color(0.40, 0.85, 0.55)


func _over_color() -> Color:
	return Color(0.68, 0.13, 0.15) if _light_hud else Color(0.88, 0.33, 0.33)


func _warn_color() -> Color:
	return Color(0.66, 0.40, 0.02) if _light_hud else Color(0.94, 0.71, 0.16)


func _make_label(txt: String, fs: int, col: Color, parent: Control = null) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if parent == null:
		add_child(l)
	else:
		parent.add_child(l)
	return l


func _make_button(txt: String, parent: Control) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 26)
	b.add_theme_color_override("font_color", Color(0.86, 0.89, 0.95))
	b.add_theme_color_override("font_pressed_color", Color(0.10, 0.11, 0.14))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())

	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.16, 0.19, 0.26)
	sb.set_corner_radius_all(20)
	sb.border_color = Color(1, 1, 1, 0.10)
	sb.border_width_top = 1
	sb.shadow_color = Color(0, 0, 0, 0.30)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	b.add_theme_stylebox_override("normal", sb)

	var sh: StyleBoxFlat = sb.duplicate()
	sh.bg_color = Color(0.22, 0.26, 0.35)
	b.add_theme_stylebox_override("hover", sh)

	var pr: StyleBoxFlat = sb.duplicate()
	pr.bg_color = Color(0.94, 0.71, 0.16)
	b.add_theme_stylebox_override("pressed", pr)

	parent.add_child(b)
	return b


func _build_home() -> void:
	_home = Control.new()
	_home.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_home)

	# 起始页背景图
	_home_bg = TextureRect.new()
	for hp in ["res://assets/home.jpg", "res://assets/home.png"]:
		if ResourceLoader.exists(hp):
			_home_bg.texture = load(hp)
			break
	_home_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_home_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_home_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_home.add_child(_home_bg)

	_home_dim = ColorRect.new()
	_home_dim.color = Color(0.055, 0.035, 0.055, 0.90)
	_home_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_home.add_child(_home_dim)

	# 半透明白卡片，让文字在照片上更干净
	_home_card = Panel.new()
	_home_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var csb := StyleBoxFlat.new()
	csb.bg_color = Color(1.0, 0.995, 0.985, 0.90)
	csb.set_corner_radius_all(34)
	csb.border_color = Color(1, 1, 1, 0.55)
	csb.set_border_width_all(2)
	csb.shadow_color = Color(0.1, 0.05, 0.08, 0.22)
	csb.shadow_size = 12
	_home_card.add_theme_stylebox_override("panel", csb)
	_home.add_child(_home_card)

	_home_title = _make_label(GAME_TITLE, 46, Color(0.99, 0.78, 0.87), _home)
	_home_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_home_sub = _make_label("%d 秒 · 框选数字凑成 10" % int(ROUND_TIME), 24, Color(0.86, 0.63, 0.73), _home)
	_home_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_home_best = _make_label("", 26, Color(0.95, 0.72, 0.24), _home)
	_home_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	btn_start = _make_button("开始游戏", _home)


# 回到起始界面（启动时、结算页点「再来一局」时）
# 起始页时把棋盘和 HUD 藏起来
func _set_game_layer(on: bool) -> void:
	for n in [lbl_tag, lbl_tag_best, lbl_score, lbl_best, lbl_sum, bar_bg, bar_fill]:
		n.visible = on
	board.visible = on


func _show_home() -> void:
	playing = false
	board.active = false
	_over.visible = false
	_home.visible = true
	_set_game_layer(false)
	_home_best.text = "最高分 %d" % best
	time_left = ROUND_TIME
	_update_time_ui()
	_update_hud()
	_hide_toast()
	# 浅色壁纸背景下用浅色遮罩 + 深色文字，看起来像粉色标题页
	if _light_hud:
		_home_dim.color = Color(1.0, 0.972, 0.982, 0.12)
		for lb in [_home_title, _home_sub, _home_best]:
			lb.add_theme_color_override("font_outline_color", Color(1.0, 0.99, 1.0, 0.92))
			lb.add_theme_constant_override("outline_size", 7)
		_home_title.add_theme_color_override("font_color", Color(0.52, 0.13, 0.26))
		_home_sub.add_theme_color_override("font_color", Color(0.44, 0.26, 0.34))
		_home_best.add_theme_color_override("font_color", Color(0.76, 0.20, 0.38))


# 起始界面点「开始游戏」
func _on_start() -> void:
	_home.visible = false
	_set_game_layer(true)
	_start_round()


func _build_overlay() -> void:
	_over = Control.new()
	_over.mouse_filter = Control.MOUSE_FILTER_STOP
	_over.visible = false
	add_child(_over)

	_over_dim = ColorRect.new()
	_over_dim.color = Color(0.04, 0.05, 0.08, 0.975)
	_over_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_over.add_child(_over_dim)

	_over_title = _make_label("时 间 到", 44, Color(0.96, 0.97, 0.99), _over)
	_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_over_label = _make_label("本局得分", 24, Color(0.55, 0.60, 0.70), _over)
	_over_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_over_score = _make_label("0", 88, Color(0.94, 0.71, 0.16), _over)
	_over_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_over_best = _make_label("", 26, Color(0.60, 0.66, 0.76), _over)
	_over_best.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_over_tip = _make_label("", 24, Color(0.55, 0.60, 0.70), _over)
	_over_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	btn_again = _make_button("再来一局", _over)


# ---------------------------- 布局 ----------------------------

func _layout() -> void:
	var w := size.x
	var h := size.y
	var u := w / 720.0
	var m := w * 0.06
	var top := h * 0.028

	_bg.position = Vector2.ZERO
	_bg.size = size
	_bg_dim.position = Vector2.ZERO
	_bg_dim.size = size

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
	bar_bg.position = Vector2(m, bar_y)
	bar_bg.size = Vector2(w - m * 2.0, bar_h)
	bar_fill.position = bar_bg.position
	bar_fill.size = bar_bg.size

	var bar_r := int(bar_h * 0.5)
	_bar_bg_sb = StyleBoxFlat.new()
	_bar_bg_sb.bg_color = Color(0.125, 0.145, 0.205, 0.75)
	_bar_bg_sb.set_corner_radius_all(bar_r)
	bar_bg.add_theme_stylebox_override("panel", _bar_bg_sb)
	_bar_fill_sb = StyleBoxFlat.new()
	_bar_fill_sb.bg_color = Color(0.36, 0.86, 0.56)
	_bar_fill_sb.set_corner_radius_all(bar_r)
	bar_fill.add_theme_stylebox_override("panel", _bar_fill_sb)

	# 底部不再有按钮，棋盘一直延伸到底
	var hud_h := top + 166 * u
	var bottom_h := h * 0.022
	board.position = Vector2(0, hud_h)
	board.size = Vector2(w, maxf(120.0, h - hud_h - bottom_h))

	_toast_panel.position = Vector2(w * 0.12, h * 0.42)
	_toast_panel.size = Vector2(w * 0.76, 62 * u)
	lbl_toast.position = Vector2(0, 0)
	lbl_toast.size = _toast_panel.size
	lbl_toast.add_theme_font_size_override("font_size", int(24 * u))

	_over.position = Vector2.ZERO
	_over.size = size
	_over_dim.position = Vector2.ZERO
	_over_dim.size = size
	_over_title.position = Vector2(0, h * 0.185)
	_over_title.size = Vector2(w, 56 * u)
	_over_title.add_theme_font_size_override("font_size", int(44 * u))
	_over_label.position = Vector2(0, h * 0.265)
	_over_label.size = Vector2(w, 32 * u)
	_over_label.add_theme_font_size_override("font_size", int(24 * u))
	_over_score.position = Vector2(0, h * 0.265 + 30 * u)
	_over_score.size = Vector2(w, 112 * u)
	_over_score.add_theme_font_size_override("font_size", int(88 * u))
	_over_best.position = Vector2(0, h * 0.265 + 146 * u)
	_over_best.size = Vector2(w, 36 * u)
	_over_best.add_theme_font_size_override("font_size", int(26 * u))
	_over_tip.position = Vector2(0, h * 0.265 + 186 * u)
	_over_tip.size = Vector2(w, 32 * u)
	_over_tip.add_theme_font_size_override("font_size", int(24 * u))
	btn_again.position = Vector2((w - 280 * u) * 0.5, h * 0.62)
	btn_again.size = Vector2(280 * u, 84 * u)
	btn_again.add_theme_font_size_override("font_size", int(30 * u))

	# 起始界面
	_home.position = Vector2.ZERO
	_home.size = size
	_home_dim.position = Vector2.ZERO
	_home_bg.position = Vector2.ZERO
	_home_bg.size = size
	_home_card.position = Vector2(w * 0.08, h * 0.185)
	_home_card.size = Vector2(w * 0.84, h * 0.40)
	_home_dim.size = size
	_home_title.position = Vector2(0, h * 0.24)
	_home_title.size = Vector2(w, 64 * u)
	_home_title.add_theme_font_size_override("font_size", int(46 * u))
	_home_sub.position = Vector2(0, h * 0.24 + 72 * u)
	_home_sub.size = Vector2(w, 32 * u)
	_home_sub.add_theme_font_size_override("font_size", int(24 * u))
	_home_best.position = Vector2(0, h * 0.24 + 118 * u)
	_home_best.size = Vector2(w, 36 * u)
	_home_best.add_theme_font_size_override("font_size", int(26 * u))
	btn_start.position = Vector2((w - 300 * u) * 0.5, h * 0.475)
	btn_start.size = Vector2(300 * u, 96 * u)
	btn_start.add_theme_font_size_override("font_size", int(32 * u))


# ---------------------------- 音频 ----------------------------

func _setup_audio() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.volume_db = BGM_VOLUME_DB
	add_child(_bgm)

	for p in BGM_CANDIDATES:
		if not ResourceLoader.exists(p):
			continue
		var st = load(p)
		if st is AudioStreamMP3 or st is AudioStreamOggVorbis:
			st.loop = true
		elif st is AudioStreamWAV:
			st.loop_mode = AudioStreamWAV.LOOP_FORWARD
			st.loop_end = st.get_length() * st.mix_rate
		_bgm.stream = st
		_bgm.play()
		break

	_sfx = AudioStreamPlayer.new()
	_sfx.volume_db = SFX_VOLUME_DB
	add_child(_sfx)
	if ResourceLoader.exists(SFX_PATH):
		_sfx.stream = load(SFX_PATH)


func _play_pop() -> void:
	if _sfx == null or _sfx.stream == null:
		return
	_sfx.pitch_scale = randf_range(0.94, 1.14)
	_sfx.play()


# ---------------------------- 一局流程 ----------------------------

func _start_round() -> void:
	score = 0
	time_left = ROUND_TIME
	playing = true
	_over.visible = false
	board.start_game()
	_update_hud()
	_update_time_ui()
	_hide_toast()


func _finish() -> void:
	playing = false
	board.active = false
	if score > best:
		best = score
		_save_best()
	_over_score.text = str(score)
	if score > 0 and score >= best:
		_over_best.text = "新纪录！"
		_over_tip.text = ""
	else:
		_over_best.text = "最高分 " + str(best)
		_over_tip.text = ""
	_over.visible = true
	Input.vibrate_handheld(120)
	_update_hud()


# ---------------------------- 按钮点击（触摸可靠版） ----------------------------
# 不依赖 Button 的鼠标模拟：直接拿触摸/鼠标坐标判断落在哪个按钮上
var _action_lock := 0

func _input(event: InputEvent) -> void:
	var tapped := false
	var pos := Vector2.ZERO
	if event is InputEventScreenTouch and event.pressed:
		tapped = true
		pos = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tapped = true
		pos = event.position
	if not tapped:
		return
	if _over != null and _over.visible and btn_again.get_global_rect().has_point(pos):
		_run_once(_on_restart)
	elif _home != null and _home.visible and btn_start.get_global_rect().has_point(pos):
		_run_once(_on_start)


func _run_once(action: Callable) -> void:
	var now := Time.get_ticks_msec()
	if now - _action_lock < 400:
		return
	_action_lock = now
	action.call()


func _process(delta: float) -> void:
	if playing:
		time_left = maxf(0.0, time_left - delta)
		_update_time_ui()
		if time_left <= 0.0:
			_finish()

	if _toast_left > 0.0:
		_toast_left -= delta
		_toast_panel.modulate.a = clampf(_toast_left / 0.4, 0.0, 1.0)


func _update_time_ui() -> void:
	var ratio: float = clampf(time_left / ROUND_TIME, 0.0, 1.0)
	bar_fill.size.x = bar_bg.size.x * ratio
	if _bar_fill_sb == null:
		return
	if ratio > 0.33:
		_bar_fill_sb.bg_color = Color(0.36, 0.86, 0.56)
	elif ratio > 0.16:
		_bar_fill_sb.bg_color = Color(0.96, 0.72, 0.18)
	else:
		_bar_fill_sb.bg_color = Color(0.90, 0.34, 0.34)


func _update_hud() -> void:
	lbl_score.text = str(score)
	lbl_best.text = str(best)


# ---------------------------- 信号回调 ----------------------------

func _on_solved(count: int, _at: Vector2) -> void:
	if not playing:
		return
	score += count
	_play_pop()
	Input.vibrate_handheld(18)
	if score > best:
		best = score
		_save_best()
	_update_hud()


func _on_rejected(_msg: String) -> void:
	Input.vibrate_handheld(45)


func _on_sum_changed(total: int, count: int, ok: bool) -> void:
	if count <= 1:
		lbl_sum.text = "框选相邻数字，凑成 10"
		lbl_sum.add_theme_color_override("font_color", _neutral_color())
		return
	if ok:
		lbl_sum.text = "%d 个数字 = 10   松手消除" % count
		lbl_sum.add_theme_color_override("font_color", _ok_color())
	elif total > 10:
		lbl_sum.text = "当前 %d / 10   超过太多了" % total
		lbl_sum.add_theme_color_override("font_color", _over_color())
	else:
		lbl_sum.text = "当前 %d / 10" % total
		lbl_sum.add_theme_color_override("font_color", _warn_color())


func _on_restart() -> void:
	_show_home()


# ---------------------------- 提示与存档 ----------------------------

func _show_toast(msg: String) -> void:
	lbl_toast.text = msg
	_toast_panel.modulate.a = 1.0
	_toast_left = 1.4


func _hide_toast() -> void:
	_toast_left = 0.0
	_toast_panel.modulate.a = 0.0


func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best = int(cfg.get_value("score", "best", 0))


func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", best)
	cfg.save(SAVE_PATH)
