extends GutTest
## Night and snow change the rules: guards see less far in the dark except into lamp light, white
## smocks hide a crawler in the snow, and tracks in the snow are followed.

var stage: Mission


func _stage(night: bool, season := &"summer", dress := &"") -> void:
	stage = Mission.new()
	stage.night = night
	stage.season = season
	stage.dress = dress
	add_child_autofree(stage)


func _guard(pos: Vector3) -> Guard:
	var g := load("res://scenes/units/guard.tscn").instantiate() as Guard
	stage.add_child(g)
	g.global_position = pos
	g.set_physics_process(false)
	g.look_at(pos + Vector3(0, 0, -1), Vector3.UP)
	return g


func _specialist(pos: Vector3) -> Specialist:
	var s := load("res://scenes/units/specialist.tscn").instantiate() as Specialist
	stage.add_child(s)
	s.global_position = pos
	s.set_physics_process(false)
	return s


func test_at_night_a_guard_sees_less_far_and_the_cones_shown_are_the_nights() -> void:
	_stage(true)
	var guard := _guard(Vector3.ZERO)
	var day := guard.day_far_range()
	assert_almost_eq(guard.current_far_range(), day * guard.vision.night_far_factor, 0.001)
	_specialist(Vector3(0, 0, -(day - 1.0)))
	assert_eq(guard._strongest_target()["zone"], Vision.Zone.NONE, "out past the night's range")
	var overlay := VisionOverlay.new()
	add_child_autofree(overlay)
	overlay.show_for(guard)
	var furthest := 0.0
	for p in overlay.far_polygon:
		furthest = maxf(furthest, p.distance_to(guard.global_position))
	assert_almost_eq(furthest, guard.current_far_range(), 0.2)


func test_by_day_nothing_changes() -> void:
	_stage(false)
	var guard := _guard(Vector3.ZERO)
	assert_eq(guard.current_far_range(), guard.day_far_range())
	_specialist(Vector3(0, 0, -(guard.day_far_range() - 1.0)))
	assert_eq(guard._strongest_target()["zone"], Vision.Zone.FAR)


func test_lamp_light_shows_someone_as_far_as_by_day() -> void:
	_stage(true)
	var guard := _guard(Vector3.ZERO)
	var at := Vector3(0, 0, -(guard.day_far_range() - 1.0))
	var lamp := OmniLight3D.new()
	lamp.name = "Lamp1"
	stage.add_child(lamp)
	lamp.global_position = at + Vector3(2, 3, 0)
	assert_true(stage.lit_at(at))
	assert_false(stage.lit_at(at + Vector3(20, 0, 0)))
	_specialist(at)
	assert_eq(guard._strongest_target()["zone"], Vision.Zone.FAR)


func test_white_smocks_on_snow_hide_a_crawler_until_very_close() -> void:
	_stage(false, &"snow", &"russia")
	var guard := _guard(Vector3.ZERO)
	var near := guard.vision.near_range
	assert_almost_eq(guard.crawl_seen_range(), near * guard.vision.smock_crawl_factor, 0.001)
	var crawler := _specialist(Vector3(0, 0, -(near - 0.5)))
	crawler.set_stance(Unit.Stance.CRAWLING)
	assert_eq(guard._strongest_target()["zone"], Vision.Zone.NONE, "inside the near range, and unseen")
	crawler.global_position = Vector3(0, 0, -(guard.crawl_seen_range() - 0.5))
	assert_eq(guard._strongest_target()["zone"], Vision.Zone.NEAR)
	crawler.global_position = Vector3(0, 0, -(near - 0.5))
	crawler.set_stance(Unit.Stance.STANDING)
	assert_eq(guard._strongest_target()["zone"], Vision.Zone.NEAR, "standing, the smock is no help")


func test_winter_dress_without_smocks_hides_nobody() -> void:
	_stage(false, &"snow", &"spain_winter")
	var guard := _guard(Vector3.ZERO)
	assert_eq(guard.crawl_seen_range(), guard.vision.near_range)


func test_walking_leaves_prints_that_fade_and_crawling_leaves_none() -> void:
	_stage(false, &"snow")
	var walker := _specialist(Vector3.ZERO)
	var prints := Footprints.new()
	add_child_autofree(prints)
	prints.set_physics_process(false)
	prints.setup([walker] as Array[Specialist], 10.0)
	prints.step(0.1)
	for i in 5:
		walker.global_position += Vector3(0, 0, -(Footprints.STRIDE + 0.01))
		prints.step(0.5)
	assert_eq(prints.prints.size(), 5)
	walker.set_stance(Unit.Stance.CRAWLING)
	for i in 5:
		walker.global_position += Vector3(0, 0, -(Footprints.STRIDE + 0.01))
		prints.step(0.5)
	assert_eq(prints.prints.size(), 5, "nothing from crawling")
	prints.step(10.0)
	assert_eq(prints.prints.size(), 0, "and they do not last")


func test_a_guard_who_comes_across_tracks_follows_them_to_the_freshest() -> void:
	_stage(false, &"snow")
	var walker := _specialist(Vector3(0, 0, 0))
	var prints := Footprints.new()
	add_child_autofree(prints)
	prints.set_physics_process(false)
	prints.setup([walker] as Array[Specialist], 60.0)
	prints.step(0.1)
	for i in 6:
		walker.global_position += Vector3(Footprints.STRIDE, 0, 0)
		prints.step(0.5)
	var last: Vector3 = prints.prints[-1]["pos"]
	# Far from the walker, facing away, he steps onto the first print.
	walker.global_position = Vector3(50, 0, 50)
	var guard := _guard((prints.prints[0]["pos"] as Vector3) + Vector3(0, 0, 1.0))
	guard._follow_trail()
	assert_eq(guard.brain.state, GuardBrain.State.INVESTIGATE)
	var hops := 0
	while hops < 10 and guard.brain.goal_pos.distance_to(last) > 0.01:
		guard.global_position = guard.brain.goal_pos
		guard.brain.notify_arrived()
		guard._follow_trail()
		hops += 1
	assert_almost_eq(guard.brain.goal_pos.x, last.x, 0.01, "print by print to where they end")
	guard.global_position = last
	guard.brain.notify_arrived()
	guard._follow_trail()
	guard.brain.tick(guard.tuning.investigate_wait * 3.0, Vision.Zone.NONE, Vector3.ZERO, false)
	assert_eq(guard.brain.state, GuardBrain.State.PATROL, "nothing there: back to his beat")
	guard._follow_trail()
	assert_eq(guard.brain.state, GuardBrain.State.PATROL, "and the same old tracks do not bring him out again")


func test_the_briefing_is_told_what_night_and_snow_change() -> void:
	for entry in Missions.LIST:
		var mission: Mission = (load(entry["path"]) as PackedScene).instantiate()
		var lines := mission.condition_lines()
		assert_eq(lines.has(Mission.NIGHT_LINE), mission.night, entry["id"])
		assert_eq(lines.has(Mission.SNOW_LINE), mission.season == &"snow", entry["id"])
		assert_eq(lines.has(Mission.SMOCK_LINE), mission.smocks(), entry["id"])
		mission.free()
	var before := TranslationServer.get_locale()
	TranslationServer.set_locale("es")
	for line in [Mission.NIGHT_LINE, Mission.SNOW_LINE, Mission.SMOCK_LINE]:
		assert_ne(tr(line), line)
	TranslationServer.set_locale(before)


func test_the_tracks_are_drawn_on_the_snow_one_mark_for_each_print() -> void:
	_stage(false, &"snow")
	var walker := _specialist(Vector3.ZERO)
	var prints := Footprints.new()
	add_child_autofree(prints)
	prints.set_physics_process(false)
	prints.setup([walker] as Array[Specialist], 10.0)
	prints.step(0.1)
	for i in 3:
		walker.global_position += Vector3(Footprints.STRIDE + 0.01, 0, 0)
		prints.step(0.5)
	var display := FootprintDisplay.new()
	add_child_autofree(display)
	display.setup(prints, func(_x: float, _z: float) -> float: return 2.0)
	display._process(0.0)
	assert_eq(display.multimesh.visible_instance_count, 3)
	prints.clear()
	display._process(0.0)
	assert_eq(display.multimesh.visible_instance_count, 0, "clean snow after a load")
