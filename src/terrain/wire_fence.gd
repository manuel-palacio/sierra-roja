class_name WireFence
extends StaticBody3D
## Barbed wire on posts between two points. Nobody walks through it, but it is seen through and
## shot through: it is on its own collision layer, which sight never asks about. At one marked
## place it can be cut by whoever carries a wire cutter (F there, and a few seconds standing
## still, as for a telephone line); the span there then comes down, and the way is open. Goes
## under Nav/ so the navmesh bake cuts it out. The node stays at the origin; `from` and `to` are
## world positions on the ground plane.

const HEIGHT := 1.3
const THICKNESS := 0.5
## The span that comes down, and about how far apart the posts stand.
const GAP := 2.6
const SPAN := 2.4
const HINT_RANGE := 6.0
const HINT_TEXT := "Wire: the Partisan cuts it (F)"
const CUTTING_TEXT := "Cutting the wire: stand still"
const POST_COLOR := Color(0.36, 0.30, 0.24)
const WIRE_COLOR := Color(0.20, 0.20, 0.21)

@export var from := Vector2.ZERO
@export var to := Vector2(6, 0)
## Where along it the wire can be cut, from 0 at `from` to 1 at `to`.
@export var cut_at := 0.5

## The span at cut_at is down.
var cut := false
var cut_point: CutPoint

var _gap_shape: CollisionShape3D
var _gap_wires: Node3D
var _hint: Label3D


## ground.call(x, z) gives the ground height. Mission calls this before the navmesh bake.
func stand(ground: Callable) -> void:
	collision_layer = Unit.LAYER_FENCE
	collision_mask = 0
	for child in get_children():
		remove_child(child)
		child.free()
	var length := from.distance_to(to)
	var along := (to - from).normalized()
	var middle := from.lerp(to, clampf(cut_at, 0.0, 1.0))
	var half := minf(GAP, length) / 2.0
	var gap_from := middle - along * half
	var gap_to := middle + along * half
	if from.distance_to(gap_from) > 0.1:
		_solid(from, gap_from, ground)
		_wires(from, gap_from, ground, self)
	if gap_to.distance_to(to) > 0.1:
		_solid(gap_to, to, ground)
		_wires(gap_to, to, ground, self)
	_gap_shape = _solid(gap_from, gap_to, ground)
	_gap_wires = Node3D.new()
	_gap_wires.name = "GapWires"
	add_child(_gap_wires)
	_wires(gap_from, gap_to, ground, _gap_wires)
	cut_point = CutPoint.new()
	cut_point.name = "CutPoint"
	cut_point.needs_ability = "wirecutter"
	cut_point.prompt = CUTTING_TEXT
	cut_point.reach = 2.2
	add_child(cut_point)
	cut_point.global_position = Vector3(middle.x, ground.call(middle.x, middle.y), middle.y)
	cut_point.rotation.y = -along.angle()
	cut_point.was_cut.connect(func() -> void: set_cut(true))
	_hint = Label3D.new()
	_hint.font = UiStyle.FONT
	_hint.font_size = 56
	_hint.pixel_size = 0.012
	_hint.outline_size = 14
	_hint.modulate = UiStyle.BRASS_BRIGHT
	_hint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hint.no_depth_test = true
	_hint.shaded = false
	_hint.visible = false
	add_child(_hint)
	_hint.global_position = cut_point.global_position + Vector3.UP * 2.6
	set_cut(cut)


func _process(_delta: float) -> void:
	if _hint == null or cut_point == null:
		return
	var near := false
	if not cut:
		for node in get_tree().get_nodes_in_group(Specialist.GROUP):
			var s := node as Specialist
			if s.alive and s.global_position.distance_to(cut_point.global_position) <= HINT_RANGE:
				near = true
	_hint.visible = near
	if near:
		_hint.text = tr(HINT_TEXT)


## Down or standing, as the cutter or a load leaves it. The navmesh is baked again to match.
func set_cut(value: bool) -> void:
	var changed := value != cut
	cut = value
	if _gap_shape == null:
		return
	if value and _gap_shape.get_parent() == self:
		remove_child(_gap_shape)
	elif not value and _gap_shape.get_parent() == null:
		add_child(_gap_shape)
	_gap_wires.visible = not value
	if cut_point.cut != value:
		cut_point.set_cut(value)
	if changed:
		var above := get_parent()
		while above != null and not above is Mission:
			above = above.get_parent()
		if above != null:
			(above as Mission).rebake_nav_soon()


func _notification(what: int) -> void:
	# The span that is down is out of the tree, and so is not freed with it.
	if what == NOTIFICATION_PREDELETE and _gap_shape != null and is_instance_valid(_gap_shape) \
			and _gap_shape.get_parent() == null:
		_gap_shape.free()


func _solid(a: Vector2, b: Vector2, ground: Callable) -> CollisionShape3D:
	var mid := (a + b) / 2.0
	var base: float = minf(ground.call(a.x, a.y), ground.call(b.x, b.y)) - 0.4
	var top: float = maxf(ground.call(a.x, a.y), ground.call(b.x, b.y)) + HEIGHT
	var shape := BoxShape3D.new()
	shape.size = Vector3(a.distance_to(b), top - base, THICKNESS)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.transform = Transform3D(Basis(Vector3.UP, -(b - a).angle()), Vector3(mid.x, (top + base) / 2.0, mid.y))
	add_child(collision)
	return collision


## Posts along a stretch, with three strands and a crossed pair between each two.
func _wires(a: Vector2, b: Vector2, ground: Callable, holder: Node3D) -> void:
	var spans := maxi(int(roundf(a.distance_to(b) / SPAN)), 1)
	for i in spans + 1:
		var p := a.lerp(b, float(i) / spans)
		var foot := Vector3(p.x, ground.call(p.x, p.y), p.y)
		_stick(foot + Vector3(0, -0.3, 0), foot + Vector3(0, HEIGHT, 0), 0.09, POST_COLOR, holder)
		if i == spans:
			break
		var q := a.lerp(b, float(i + 1) / spans)
		var next := Vector3(q.x, ground.call(q.x, q.y), q.y)
		for h in [0.35, 0.75, 1.15]:
			_stick(foot + Vector3(0, h, 0), next + Vector3(0, h, 0), 0.025, WIRE_COLOR, holder)
		_stick(foot + Vector3(0, 0.2, 0), next + Vector3(0, 1.2, 0), 0.02, WIRE_COLOR, holder)
		_stick(foot + Vector3(0, 1.2, 0), next + Vector3(0, 0.2, 0), 0.02, WIRE_COLOR, holder)


func _stick(a: Vector3, b: Vector3, thick: float, color: Color, holder: Node3D) -> void:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thick, thick, a.distance_to(b))
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	holder.add_child(instance)
	var up := Vector3.UP if absf((b - a).normalized().y) < 0.99 else Vector3.RIGHT
	instance.global_transform = Transform3D(Basis.looking_at(b - a, up), (a + b) / 2.0)
