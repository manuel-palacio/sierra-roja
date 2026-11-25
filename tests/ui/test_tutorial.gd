extends GutTest
## The tutorial: one thing at a time, on to the next when it is done, and gone for good once
## finished or skipped.

var tutorial: Tutorial
var input: PlayerInput
var cam: IsoCamera
var specs: Array[Specialist] = []


func before_each() -> void:
	Tutorial.set_enabled(true)
	cam = IsoCamera.new()
	add_child_autofree(cam)
	specs = []
	for scene in ["res://scenes/units/specialist.tscn", "res://scenes/units/marksman.tscn"]:
		var s := load(scene).instantiate() as Specialist
		add_child_autofree(s)
		s.set_physics_process(false)
		specs.append(s)
	input = PlayerInput.new()
	add_child_autofree(input)
	input.setup(cam, specs)
	tutorial = Tutorial.new()
	add_child(tutorial)
	tutorial.setup(input, cam, specs)


func after_each() -> void:
	get_tree().paused = false
	if is_instance_valid(tutorial):
		tutorial.free()
	Tutorial.set_enabled(true)


func _now() -> StringName:
	return Tutorial.STEPS[tutorial.step][0]


func test_each_thing_done_brings_the_next_and_nothing_else_does() -> void:
	assert_eq(_now(), &"move")
	assert_eq(tutorial.count_label.text, "1/8")
	input.guard_clicked.emit(null)
	assert_eq(_now(), &"move", "not what was asked for")
	input.move_ordered.emit(Vector3.ZERO, false)
	assert_eq(_now(), &"run")
	input.move_ordered.emit(Vector3.ZERO, true)
	assert_eq(_now(), &"crawl")
	specs[0].set_stance(Unit.Stance.CRAWLING)
	tutorial._process(0.1)
	assert_eq(_now(), &"select")
	input.select(specs[1])
	assert_eq(_now(), &"map")
	cam.toggle_map_view()
	tutorial._process(0.1)
	assert_eq(_now(), &"guard")
	input.guard_clicked.emit(null)
	assert_eq(_now(), &"stone")
	specs[1].acted.emit(&"pistol", Vector3.ZERO)
	assert_eq(_now(), &"stone", "a shot is not a stone")
	specs[1].acted.emit(&"stone", Vector3.ZERO)
	assert_eq(_now(), &"pause")
	input.set_paused(true)
	assert_eq(_now(), &"done")
	assert_eq(tutorial.skip_button.text, Tutorial.DONE_TEXT)
	assert_true(Tutorial.enabled(), "until it is taken down")
	tutorial._process(Tutorial.DONE_SECONDS + 0.1)
	assert_false(Tutorial.enabled(), "gone through: not shown again")


func test_skip_takes_it_down_for_good() -> void:
	watch_signals(tutorial)
	tutorial.skip_button.pressed.emit()
	assert_signal_emitted(tutorial, "finished")
	assert_false(Tutorial.enabled())


func test_fingers_are_told_of_taps() -> void:
	Touch.set_active(true)
	var touch := Tutorial.new()
	add_child_autofree(touch)
	assert_eq(touch.text_label.text, Tutorial.STEPS[0][2])
	Touch.set_active(false)


func test_every_step_has_spanish_and_the_briefing_can_bring_it_back() -> void:
	var before := TranslationServer.get_locale()
	TranslationServer.set_locale("es")
	for row in Tutorial.STEPS:
		assert_ne(tr(row[1]), row[1])
		assert_ne(tr(row[2]), row[2])
	TranslationServer.set_locale(before)
	Tutorial.set_enabled(false)
	var briefing := Briefing.new()
	add_child_autofree(briefing)
	assert_eq(briefing.tutorial_button.text, "Tutorial: off")
	briefing.tutorial_button.pressed.emit()
	assert_true(Tutorial.enabled())
	assert_eq(briefing.tutorial_button.text, "Tutorial: on")
