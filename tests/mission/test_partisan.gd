extends GutTest
## The third of them: the Partisan in the two Russian missions, the wire only he can cut, and the
## keys that choose among three.

var stage: Mission
var fence: WireFence


func _stage() -> void:
	stage = Mission.new()
	add_child_autofree(stage)
	fence = WireFence.new()
	fence.name = "Wire1"
	fence.from = Vector2(-5, 0)
	fence.to = Vector2(5, 0)
	stage.add_child(fence)
	fence.stand(func(_x: float, _z: float) -> float: return 0.0)


func _unit(scene: String, pos: Vector3) -> Specialist:
	var s := load(scene).instantiate() as Specialist
	stage.add_child(s)
	s.global_position = pos
	s.set_physics_process(false)
	return s


func test_the_russian_missions_spawn_three_and_the_others_two() -> void:
	for entry in Missions.LIST:
		var mission: Mission = (load(entry["path"]) as PackedScene).instantiate()
		var three: bool = entry["id"] in ["volkhov", "krasny_bor"]
		assert_eq(mission.specialist_spawns().size(), 3 if three else 2, entry["id"])
		assert_eq(mission.fences().size(), 1 if three else 0, entry["id"])
		mission.free()


func test_the_partisan_has_the_cutters_a_knife_and_stones_and_no_gun() -> void:
	_stage()
	var partisan := _unit("res://scenes/units/partisan.tscn", Vector3.ZERO)
	assert_eq(Array(partisan.abilities.keys()), ["wirecutter", "knife", "stone"])


func test_wire_stops_feet_and_not_eyes_or_bullets() -> void:
	_stage()
	assert_eq(fence.collision_layer, Unit.LAYER_FENCE)
	var walker := _unit("res://scenes/units/specialist.tscn", Vector3(0, 0, 3))
	assert_ne(walker.collision_mask & Unit.LAYER_FENCE, 0, "nobody walks through it")
	await wait_physics_frames(2)
	var guard := load("res://scenes/units/guard.tscn").instantiate() as Guard
	stage.add_child(guard)
	guard.global_position = Vector3(0, 0, -4)
	guard.set_physics_process(false)
	guard.look_at(Vector3(0, 0, 3), Vector3.UP)
	assert_ne(guard._strongest_target()["zone"], Vision.Zone.NONE, "seen through the wire")
	assert_true((walker.abilities["pistol"] as Ability).can_use(walker, guard), "and shot through it")


func test_only_the_one_with_cutters_cuts_and_it_takes_standing_still() -> void:
	_stage()
	var dynamiter := _unit("res://scenes/units/specialist.tscn", Vector3(0.5, 0, 1.2))
	var partisan := _unit("res://scenes/units/partisan.tscn", Vector3(-0.5, 0, 1.2))
	assert_false(fence.cut_point.can_interact(dynamiter))
	assert_true(fence.cut_point.can_interact(partisan))
	assert_true((partisan.abilities["wirecutter"] as Ability).can_use(partisan, null))
	assert_eq(fence.find_children("*", "CollisionShape3D", false, false).size(), 3, "two stretches and the span between")
	fence.cut_point.interact(partisan)
	fence.cut_point._physics_process(CutPoint.CUT_SECONDS - 0.5)
	assert_false(fence.cut)
	fence.cut_point._physics_process(1.0)
	assert_true(fence.cut)
	assert_eq(fence.find_children("*", "CollisionShape3D", false, false).size(), 2, "the span is down")
	assert_false(fence.cut_point.can_interact(partisan), "once is enough")


func test_cut_wire_is_kept_in_a_save() -> void:
	_stage()
	fence.set_cut(true)
	assert_eq(stage.save_state()["fences_cut"], ["Wire1"])
	fence.set_cut(false)
	assert_eq(stage.save_state()["fences_cut"], [])
	assert_eq(fence.find_children("*", "CollisionShape3D", false, false).size(), 3, "and the span stands again")


func test_the_way_through_the_volkhov_wire_opens_when_it_is_cut() -> void:
	var mission: Mission = load("res://scenes/missions/volkhov.tscn").instantiate()
	mission.get_node("Guards").process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(mission)
	await get_tree().process_frame
	await get_tree().physics_frame
	mission.build_nav()
	await wait_physics_frames(2)
	var wire := mission.fences()[0]
	var west := Vector3(8.0, mission.ground_height(8.0, -18.5), -18.5)
	var east := Vector3(12.0, mission.ground_height(12.0, -18.5), -18.5)
	var round_it := _way(mission, west, east)
	assert_gt(round_it, 12.0, "uncut, it is a walk round the end")
	wire.set_cut(true)
	await wait_physics_frames(4)
	assert_lt(_way(mission, west, east), 6.0, "cut, it is straight through")


func _way(mission: Mission, from: Vector3, to: Vector3) -> float:
	var path := NavigationServer3D.map_get_path(mission.nav_map(), from, to, true)
	var total := 0.0
	for i in range(1, path.size()):
		total += Vector2(path[i].x - path[i - 1].x, path[i].z - path[i - 1].z).length()
	return total


func test_three_is_the_third_of_them_and_four_is_all() -> void:
	_stage()
	var cam := IsoCamera.new()
	add_child_autofree(cam)
	var units: Array[Specialist] = [_unit("res://scenes/units/specialist.tscn", Vector3(0, 0, 5)),
			_unit("res://scenes/units/marksman.tscn", Vector3(2, 0, 5)), _unit("res://scenes/units/partisan.tscn", Vector3(4, 0, 5))]
	var input := PlayerInput.new()
	add_child_autofree(input)
	input.setup(cam, units)
	var key := func(code: Key) -> InputEventKey:
		var e := InputEventKey.new()
		e.keycode = code
		e.pressed = true
		return e
	input.handle_event(key.call(KEY_3))
	assert_eq(input.selected, units[2])
	assert_false(input.both_selected)
	input.handle_event(key.call(KEY_4))
	assert_true(input.both_selected)
	assert_eq(input.selected_units().size(), 3)
	input.handle_event(key.call(KEY_3))
	input.handle_event(key.call(KEY_E))
	assert_eq(input.selected, units[2], "E is the Partisan's cutters: nothing to cut here, and nothing breaks")
