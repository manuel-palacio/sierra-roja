extends GutTest
## The music: which track is wanted when, the fade from one to the next, and the switch.

const RUNNING := MissionRules.Result.RUNNING


func after_each() -> void:
	Music.set_enabled(true)


func test_which_track_is_wanted() -> void:
	assert_eq(Music.wanted(true, true, RUNNING, false), &"title")
	assert_eq(Music.wanted(true, true, RUNNING, true), &"title", "the briefing is not interrupted")
	assert_eq(Music.wanted(true, false, RUNNING, false), &"bed")
	assert_eq(Music.wanted(true, false, RUNNING, true), &"alarm")
	assert_eq(Music.wanted(true, false, MissionRules.Result.WON, true), &"", "the ending has its own piece")
	assert_eq(Music.wanted(false, false, RUNNING, false), &"", "turned off")


func test_the_bed_is_russias_in_russia() -> void:
	var music := Music.new()
	add_child_autofree(music)
	var mission := Mission.new()
	mission.dress = &"russia"
	add_child_autofree(mission)
	var rules := MissionRules.new()
	add_child_autofree(rules)
	rules.set_physics_process(false)
	music.setup(mission, rules)
	assert_eq((music.players[&"bed"] as AudioStreamPlayer).stream, Music.RUSSIA)


func test_one_track_fades_into_the_next_and_off_is_silence() -> void:
	var music := Music.new()
	add_child_autofree(music)
	music.set_process(false)
	var front := [true]
	music.front_up = func() -> bool: return front[0]
	var title: AudioStreamPlayer = music.players[&"title"]
	var bed: AudioStreamPlayer = music.players[&"bed"]
	music.step(0.1)
	assert_true(title.playing)
	assert_lt(title.volume_db, Music.LEVELS[&"title"], "it comes up, it does not jump")
	music.step(5.0)
	assert_eq(title.volume_db, Music.LEVELS[&"title"])
	front[0] = false
	music.step(0.5)
	assert_true(bed.playing)
	assert_true(title.playing, "still going down")
	music.step(5.0)
	assert_false(title.playing)
	assert_eq(bed.volume_db, Music.LEVELS[&"bed"])
	Music.set_enabled(false)
	music.step(5.0)
	assert_false(bed.playing)


func test_the_briefing_turns_the_music_off_and_on() -> void:
	var briefing := Briefing.new()
	add_child_autofree(briefing)
	assert_eq(briefing.music_button.text, "Music: on")
	briefing.music_button.pressed.emit()
	assert_false(Music.enabled())
	assert_eq(briefing.music_button.text, "Music: off")
