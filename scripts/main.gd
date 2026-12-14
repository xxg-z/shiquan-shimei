extends Control

const GAME_TITLE := "十全十美"    # 想换成专属名字改这里
const ROUND_TIME := 90.0
const HINT_LIMIT := 3
const SHUFFLE_LIMIT := 2
const SAVE_PATH := "user://maketen.save"

const BG_IMAGES := [
	"res://assets/bg.png", "res://assets/bg.jpg",
	"res://assets/bg.jpeg", "res://assets/bg.webp",
]
const BG_DIM := 0.24

var board: BoardView
var hud: Hud
var home: HomeScreen
var over: OverScreen
var audio: GameAudio
var _bg: TextureRect
var _bg_dim: ColorRect
var _btn_hint: Button
var _btn_shuffle: Button

var score := 0
var best := 0
var time_left := ROUND_TIME
var playing := false
var hints_left := HINT_LIMIT
var shuffles_left := SHUFFLE_LIMIT
var _tap_ms := 0


func _ready() -> void:
	theme = UiStyle.make_theme()
	_build_bg()

	board = BoardView.new()
	add_child(board)
	hud = Hud.new()
	add_child(hud)

	_btn_hint = UiStyle.button("提示 %d" % HINT_LIMIT)
	add_child(_btn_hint)
	_btn_shuffle = UiStyle.button("洗牌 %d" % SHUFFLE_LIMIT)
	add_child(_btn_shuffle)

	home = HomeScreen.new()
	home.setup(GAME_TITLE, ROUND_TIME)
	add_child(home)
	over = OverScreen.new()
	add_child(over)

	audio = GameAudio.new()
	add_child(audio)

	_load_best()
	resized.connect(_layout)
	_layout()

	board.solved.connect(_on_solved)
	board.rejected.connect(_on_rejected)
	board.sum_changed.connect(_on_sum_changed)
	home.start_pressed.connect(_on_start)
	over.again_pressed.connect(_on_again)

	_show_home()


func _build_bg() -> void:
	_bg = TextureRect.new()
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var img: Texture2D = null
	for p in BG_IMAGES:
		if ResourceLoader.exists(p):
			img = load(p)
			break
	if img != null:
		_bg.texture = img
		_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	else:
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
		_bg.texture = t
		_bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_bg)

	_bg_dim = ColorRect.new()
	_bg_dim.color = Color(0.03, 0.04, 0.07, BG_DIM)
	_bg_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_dim.visible = img != null
	add_child(_bg_dim)


func _layout() -> void:
	var w := size.x
	var h := size.y
	var u := w / 720.0
	var m := w * 0.06

	_bg.position = Vector2.ZERO
	_bg.size = size
	_bg_dim.position = Vector2.ZERO
	_bg_dim.size = size

	hud.position = Vector2.ZERO
	hud.size = size
	home.position = Vector2.ZERO
	home.size = size
	over.position = Vector2.ZERO
	over.size = size

	var bottom_pad := h * 0.022
	var btn_h := 78 * u
	var btn_gap := 24 * u
	var btn_w := (w - m * 2.0 - btn_gap) * 0.5
	_btn_hint.position = Vector2(m, h - bottom_pad - btn_h)
	_btn_hint.size = Vector2(btn_w, btn_h)
	_btn_hint.add_theme_font_size_override("font_size", int(28 * u))
	_btn_shuffle.position = Vector2(m + btn_w + btn_gap, h - bottom_pad - btn_h)
	_btn_shuffle.size = Vector2(btn_w, btn_h)
	_btn_shuffle.add_theme_font_size_override("font_size", int(28 * u))

	# HUD 占掉上面 0.028h + 166u 的高度，棋盘往下排，按钮贴底
	var board_top := h * 0.028 + 166 * u
	board.position = Vector2(0, board_top)
	board.size = Vector2(w, maxf(120.0, h - board_top - btn_h - bottom_pad - 8 * u))


func _set_play_ui(on: bool) -> void:
	hud.visible = on
	board.visible = on
	_btn_hint.visible = on
	_btn_shuffle.visible = on


func _show_home() -> void:
	playing = false
	board.active = false
	over.visible = false
	home.visible = true
	_set_play_ui(false)
	home.set_best(best)


func _on_start() -> void:
	home.visible = false
	_set_play_ui(true)
	_start_round()


func _on_again() -> void:
	_show_home()


func _start_round() -> void:
	score = 0
	time_left = ROUND_TIME
	playing = true
	hints_left = HINT_LIMIT
	shuffles_left = SHUFFLE_LIMIT
	over.visible = false
	board.new_game()
	hud.set_score(0)
	hud.set_best(best)
	hud.set_time(1.0)
	hud.reset_sum()
	hud.hide_toast()
	_update_tool_buttons()


func _finish() -> void:
	playing = false
	board.active = false
	_btn_hint.visible = false
	_btn_shuffle.visible = false
	var new_record := false
	if score > best:
		best = score
		_save_best()
		new_record = score > 0
	hud.set_best(best)
	over.show_result(score, "新纪录！" if new_record else "最高分 " + str(best))
	over.visible = true
	Input.vibrate_handheld(120)


func _process(delta: float) -> void:
	if not playing:
		return
	time_left = maxf(0.0, time_left - delta)
	hud.set_time(time_left / ROUND_TIME)
	if time_left <= 0.0:
		_finish()


func _input(event: InputEvent) -> void:
	if not playing:
		return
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
	# 手机上触摸和模拟出来的鼠标事件可能同时到，锁一下防止一次点击触发两次
	var now := Time.get_ticks_msec()
	if now - _tap_ms < 300:
		return
	if Rect2(_btn_hint.position, _btn_hint.size).has_point(pos):
		_tap_ms = now
		_on_hint()
	elif Rect2(_btn_shuffle.position, _btn_shuffle.size).has_point(pos):
		_tap_ms = now
		_on_shuffle()


func _on_hint() -> void:
	if not playing or hints_left <= 0:
		return
	if not board.show_hint():
		hud.show_toast("没有能凑十的框了，点洗牌试试")
		return
	hints_left -= 1
	_update_tool_buttons()


func _on_shuffle() -> void:
	if not playing or shuffles_left <= 0:
		return
	board.shuffle()
	shuffles_left -= 1
	_update_tool_buttons()
	hud.show_toast("剩下的数字已经重新排好了")


func _update_tool_buttons() -> void:
	_btn_hint.text = "提示 %d" % hints_left
	_btn_hint.modulate.a = 1.0 if hints_left > 0 else 0.45
	_btn_shuffle.text = "洗牌 %d" % shuffles_left
	_btn_shuffle.modulate.a = 1.0 if shuffles_left > 0 else 0.45


func _on_solved(count: int, _at: Vector2) -> void:
	if not playing:
		return
	score += count
	audio.play_pop()
	Input.vibrate_handheld(18)
	if score > best:
		best = score
		_save_best()
	hud.set_score(score)
	hud.set_best(best)


func _on_rejected() -> void:
	Input.vibrate_handheld(45)


func _on_sum_changed(total: int, count: int, ok: bool) -> void:
	hud.set_sum(total, count, ok)


func _load_best() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best = int(cfg.get_value("score", "best", 0))


func _save_best() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("score", "best", best)
	cfg.save(SAVE_PATH)
