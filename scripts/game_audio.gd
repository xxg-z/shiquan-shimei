class_name GameAudio
extends Node

const BGM_PATHS := ["res://assets/bgm.ogg", "res://assets/bgm.mp3"]
const SFX_PATH := "res://assets/pop.wav"
const BGM_DB := -13.0
const SFX_DB := -30.0

var _bgm: AudioStreamPlayer
var _sfx: AudioStreamPlayer


func _ready() -> void:
	_bgm = AudioStreamPlayer.new()
	_bgm.volume_db = BGM_DB
	add_child(_bgm)
	for p in BGM_PATHS:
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
	_sfx.volume_db = SFX_DB
	add_child(_sfx)
	if ResourceLoader.exists(SFX_PATH):
		_sfx.stream = load(SFX_PATH)


func play_pop() -> void:
	if _sfx == null or _sfx.stream == null:
		return
	# 每次随机一点音高，连消的时候听着不那么机械
	_sfx.pitch_scale = randf_range(0.94, 1.14)
	_sfx.play()
