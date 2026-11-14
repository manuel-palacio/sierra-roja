class_name Footprints
extends Node
## Tracks in the snow. Whoever of the pair walks or runs leaves a print every stride, and each
## lasts a while (less while snow is falling). Crawling and lying hidden leave none. A guard on
## his beat who comes across one follows the prints towards the freshest (see Guard). Rules only:
## FootprintDisplay draws them. They are not kept in a save: a load starts with clean snow.

const GROUP := "footprints"
## Metres between one print and the next.
const STRIDE := 1.2
const LASTS := 25.0
const LASTS_IN_SNOWFALL := 14.0

## Seconds a print lasts.
var lasts := LASTS
## Each { "pos": Vector3, "age": float, "serial": int }, oldest first. A higher serial is fresher.
var prints: Array[Dictionary] = []

var _walkers: Array[Specialist] = []
var _last_at: Dictionary = {}
var _serial := 0


func _init() -> void:
	add_to_group(GROUP)


func setup(walkers: Array[Specialist], seconds: float) -> void:
	_walkers = walkers
	lasts = seconds


func _physics_process(delta: float) -> void:
	step(delta)


## One step: old prints go, and whoever has walked a stride leaves a new one.
func step(delta: float) -> void:
	for p in prints:
		p["age"] += delta
	while not prints.is_empty() and prints[0]["age"] >= lasts:
		prints.pop_front()
	for walker in _walkers:
		if not is_instance_valid(walker) or not walker.alive:
			continue
		var at := walker.global_position
		if walker.hidden or walker.stance == Unit.Stance.CRAWLING or not _last_at.has(walker):
			_last_at[walker] = at
			continue
		var last: Vector3 = _last_at[walker]
		if Vector2(at.x - last.x, at.z - last.z).length() >= STRIDE:
			_last_at[walker] = at
			_serial += 1
			prints.append({ "pos": at, "age": 0.0, "serial": _serial })


## The freshest print within reach of a place that is fresher than `than`; {} when there is none.
func freshest_near(at: Vector3, reach: float, than := -1) -> Dictionary:
	for i in range(prints.size() - 1, -1, -1):
		var p := prints[i]
		if p["serial"] <= than:
			break
		var pos: Vector3 = p["pos"]
		if Vector2(pos.x - at.x, pos.z - at.z).length() <= reach:
			return p
	return {}


## Clean snow, as after a load. The count goes on, so no guard takes a new print for an old one.
func clear() -> void:
	prints.clear()
	_last_at.clear()
