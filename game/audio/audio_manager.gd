class_name AudioManager
extends Node
## Plays synthesized effects (pooled, attenuated by distance from the camera,
## rate-limited per sound) and the music: the title theme on the menus, a
## rotation of calm pieces in a match, and a battle piece that fades in while
## fighting is on screen. The music is composed by tools/compose_music.py.
##
## Call sites use the static helpers (Sfx-style): AudioManager.play("musket", pos).

static var inst: AudioManager = null

const VOICES := 14
const CACHE_DIR := "user://audio_cache_v2"
const CALM := ["morning", "road", "campfire"]
const BATTLE := ["muskets", "charge"]

var listener := Vector3.ZERO ## camera focus, for distance attenuation
var sfx_volume := 0.8
var music_volume := 0.55
var muted := false
var haptics := true
var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _last_played: Dictionary = {}
var _calm: AudioStreamPlayer
var _battle: AudioStreamPlayer
var _intensity := 0.0
var _ready_streams := false
var _task := -1
var _gen: Dictionary = {}
var _music: Dictionary = {} ## name -> AudioStream
var _mode := "match" ## "menu" (title theme) or "match"
var _calm_i := 0
var _battle_i := 0
var _was_quiet := true


static func play(name: String, pos: Variant = null, volume_db: float = 0.0, min_gap_ms: int = 40) -> void:
	if inst != null:
		inst._play(name, pos, volume_db, min_gap_ms)


static func buzz(ms: int = 18) -> void:
	if inst != null and inst.haptics and OS.has_feature("mobile"):
		Input.vibrate_handheld(ms)


## Raises music intensity (battle) for a while.
static func combat(amount: float = 0.15) -> void:
	if inst != null:
		inst._intensity = minf(inst._intensity + amount, 1.0)


func _ready() -> void:
	inst = self
	_ensure_bus("SFX")
	_ensure_bus("Music")
	for i in VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_calm = AudioStreamPlayer.new()
	_calm.bus = "Music"
	add_child(_calm)
	_battle = AudioStreamPlayer.new()
	_battle.bus = "Music"
	_battle.volume_db = -80.0
	add_child(_battle)
	apply_volumes()
	for n in CALM + BATTLE + ["title"]:
		var path := "res://audio/music/%s.ogg" % n
		if ResourceLoader.exists(path):
			var st: AudioStream = load(path)
			if st is AudioStreamOggVorbis:
				(st as AudioStreamOggVorbis).loop = n in BATTLE or n == "title"
			_music[n] = st
	_calm_i = randi() % CALM.size()
	_calm.finished.connect(_next_calm)
	if not _load_cache():
		# Synthesizing takes a moment; do it off the main thread.
		_task = WorkerThreadPool.add_task(_generate, false, "synth_audio")


func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
	if inst == self:
		inst = null


func _ensure_bus(name: String) -> void:
	if AudioServer.get_bus_index(name) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, name)
		AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")


func apply_volumes() -> void:
	var sfx_bus := AudioServer.get_bus_index("SFX")
	var music_bus := AudioServer.get_bus_index("Music")
	AudioServer.set_bus_volume_db(sfx_bus, linear_to_db(maxf(sfx_volume, 0.001)))
	AudioServer.set_bus_volume_db(music_bus, linear_to_db(maxf(music_volume, 0.001)))
	AudioServer.set_bus_mute(sfx_bus, muted or sfx_volume <= 0.001)
	AudioServer.set_bus_mute(music_bus, muted or music_volume <= 0.001)


func _generate() -> void:
	_gen = Synth.effects()


func _load_cache() -> bool:
	if not DirAccess.dir_exists_absolute(CACHE_DIR):
		return false
	var dir := DirAccess.open(CACHE_DIR)
	if dir == null:
		return false
	for f in dir.get_files():
		if f.ends_with(".res"):
			var s: Resource = ResourceLoader.load(CACHE_DIR + "/" + f)
			if s is AudioStreamWAV:
				_streams[f.get_basename()] = s
	if not _streams.has("musket"):
		_streams.clear()
		return false
	_finish_setup()
	return true


func _finish_setup() -> void:
	_ready_streams = true
	_start_music()


## "menu": the title theme. "match": calm pieces in turn, battle on top.
static func set_mode(mode: String) -> void:
	if inst != null and inst._mode != mode:
		inst._mode = mode
		inst._start_music()


func _start_music() -> void:
	if not _ready_streams:
		return
	if _mode == "menu":
		_battle.stop()
		_calm.stream = _music.get("title", null)
		if _calm.stream != null:
			_calm.play()
		return
	_calm.stream = _music.get(CALM[_calm_i % CALM.size()], null)
	if _calm.stream != null:
		_calm.play()
	_battle.stream = _music.get(BATTLE[_battle_i % BATTLE.size()], null)
	if _battle.stream != null:
		_battle.play()


## The next calm piece, after a short breath.
func _next_calm() -> void:
	if _mode != "match":
		return
	_calm_i += 1
	await get_tree().create_timer(3.0).timeout
	if _mode == "match" and not _calm.playing:
		_calm.stream = _music.get(CALM[_calm_i % CALM.size()], null)
		if _calm.stream != null:
			_calm.play()


func _process(delta: float) -> void:
	if not _ready_streams and _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		DirAccess.make_dir_recursive_absolute(CACHE_DIR)
		for k in _gen:
			var s := Synth.to_stream(_gen[k], k.begins_with("music"))
			_streams[k] = s
			ResourceSaver.save(s, CACHE_DIR + "/" + k + ".res")
		_gen.clear()
		_finish_setup()
	# Crossfade to the battle track while fighting is on screen.
	_intensity = maxf(_intensity - delta * 0.06, 0.0)
	var target := clampf((_intensity - 0.15) * 2.0, 0.0, 1.0)
	if _mode == "menu":
		target = 0.0
	if _ready_streams and _mode == "match":
		# A new fight after a quiet spell gets the other battle piece.
		if target <= 0.001 and not _was_quiet:
			_was_quiet = true
		elif target > 0.05 and _was_quiet:
			_was_quiet = false
			_battle_i += 1
			_battle.stream = _music.get(BATTLE[_battle_i % BATTLE.size()], null)
			if _battle.stream != null:
				_battle.play()
	if _ready_streams:
		_battle.volume_db = linear_to_db(maxf(target, 0.0001))
		_calm.volume_db = linear_to_db(maxf(1.0 - target * 0.85, 0.0001))


func _play(name: String, pos: Variant, volume_db: float, min_gap_ms: int) -> void:
	if not _ready_streams or not _streams.has(name):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(name, -100000)) < min_gap_ms:
		return
	var vol := volume_db
	if pos is Vector3:
		var d := Vector2((pos as Vector3).x - listener.x, (pos as Vector3).z - listener.z).length()
		if d > 42.0:
			return
		vol -= d * 0.55
	_last_played[name] = now
	var p := _players[_next]
	_next = (_next + 1) % VOICES
	p.stream = _streams[name]
	p.volume_db = vol
	p.pitch_scale = randf_range(0.94, 1.06) if name in ["musket", "steel", "chop", "hammer", "thud"] else 1.0
	p.play()
