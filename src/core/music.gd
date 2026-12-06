class_name Music
extends Node
## Display only: the music. The title theme while the title or the briefing is up; in a mission a
## quiet bed (one for Spain, one for Russia) that gives way to the alarm theme while any guard is
## in alarm and for a little after; and a short piece when the mission is won or lost. One fades
## into the next. It reads the rules and never changes them. It can be turned off on the
## briefing, and the choice is kept in the browser.

const TITLE: AudioStream = preload("res://assets/audio/music_title.ogg")
const SPAIN: AudioStream = preload("res://assets/audio/music_spain.ogg")
const RUSSIA: AudioStream = preload("res://assets/audio/music_russia.ogg")
const ALARM: AudioStream = preload("res://assets/audio/music_alarm.ogg")
const WIN: AudioStream = preload("res://assets/audio/music_win.ogg")
const LOSE: AudioStream = preload("res://assets/audio/music_lose.ogg")
## How loud each is at full, in dB.
const LEVELS := { &"title": -7.0, &"bed": -13.0, &"alarm": -9.0 }
const STING_DB := -6.0
const SILENT_DB := -50.0
## dB a second a track rises or falls at.
const FADE := 30.0
## Seconds the alarm theme goes on after the last guard has stood down.
const ALARM_HOLD := 6.0
const STORAGE_KEY := "sierra-roja-music"

static var _on := true
static var _read := false

## &"title", &"bed", &"alarm" -> its player.
var players: Dictionary = {}
var sting: AudioStreamPlayer
## Whether the title or the briefing is up. The game sets it.
var front_up := func() -> bool: return false

var _rules: MissionRules
var _alarm_left := 0.0


static func enabled() -> bool:
	if not _read:
		_read = true
		if OS.has_feature("web"):
			_on = str(JavaScriptBridge.eval(
					"(function(){try{return localStorage.getItem('%s')||''}catch(e){return ''}})()" % STORAGE_KEY, true)) != "off"
	return _on


static func set_enabled(value: bool) -> void:
	_read = true
	_on = value
	if OS.has_feature("web"):
		JavaScriptBridge.eval("(function(){try{localStorage.setItem('%s','%s')}catch(e){}})()"
				% [STORAGE_KEY, "on" if value else "off"], true)


## Which track should be heard: &"title", &"bed", &"alarm", or &"" for none.
static func wanted(on: bool, front: bool, result: MissionRules.Result, alarm: bool) -> StringName:
	if not on or result != MissionRules.Result.RUNNING:
		return &""
	if front:
		return &"title"
	return &"alarm" if alarm else &"bed"


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for stream in [TITLE, SPAIN, RUSSIA, ALARM]:
		(stream as AudioStreamOggVorbis).loop = true
	for stream in [WIN, LOSE]:
		(stream as AudioStreamOggVorbis).loop = false
	for id in LEVELS:
		var player := AudioStreamPlayer.new()
		player.name = String(id).capitalize()
		player.volume_db = SILENT_DB
		add_child(player)
		players[id] = player
	(players[&"title"] as AudioStreamPlayer).stream = TITLE
	(players[&"alarm"] as AudioStreamPlayer).stream = ALARM
	(players[&"bed"] as AudioStreamPlayer).stream = SPAIN
	sting = AudioStreamPlayer.new()
	sting.name = "Sting"
	sting.volume_db = STING_DB
	add_child(sting)


## The mission's own bed, and its rules to listen to.
func setup(mission: Mission, rules: MissionRules) -> void:
	_rules = rules
	(players[&"bed"] as AudioStreamPlayer).stream = RUSSIA if mission.dress == &"russia" else SPAIN
	rules.result_changed.connect(_on_result)


func _process(delta: float) -> void:
	step(delta)


## One step: who should be heard, and every track a little nearer to where it should be.
func step(delta: float) -> void:
	var result := _rules.result if _rules != null else MissionRules.Result.RUNNING
	if _rules != null and _rules.alarm_level > 0:
		_alarm_left = ALARM_HOLD
	else:
		_alarm_left = maxf(0.0, _alarm_left - delta)
	var want := wanted(enabled(), front_up.call(), result, _alarm_left > 0.0)
	for id in players:
		var player: AudioStreamPlayer = players[id]
		if id == want:
			if not player.playing:
				player.volume_db = SILENT_DB
				player.play()
			player.volume_db = minf(float(LEVELS[id]), player.volume_db + FADE * delta)
		elif player.playing:
			player.volume_db -= FADE * delta
			if player.volume_db <= SILENT_DB:
				player.stop()
	if not enabled() and sting.playing:
		sting.stop()


func _on_result(result: MissionRules.Result) -> void:
	if result == MissionRules.Result.RUNNING:
		sting.stop()
	elif enabled():
		sting.stream = WIN if result == MissionRules.Result.WON else LOSE
		sting.play()
