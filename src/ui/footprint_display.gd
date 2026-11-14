class_name FootprintDisplay
extends MultiMeshInstance3D
## Draws the tracks in the snow: a small dark mark for each print, fainter as it ages. Display only.

const MARK := Vector2(0.34, 0.5)
const LIFT := 0.05
const COLOR := Color(0.33, 0.38, 0.48)
const MOST := 256

var _prints: Footprints
## ground.call(x, z) gives the height of the snow there.
var _ground := Callable()


func _init() -> void:
	var quad := QuadMesh.new()
	quad.size = MARK
	quad.orientation = PlaneMesh.FACE_Y
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	quad.material = material
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	multimesh.instance_count = MOST
	multimesh.visible_instance_count = 0
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The marks move about the whole map; do not cull them by where the first ones were.
	custom_aabb = AABB(Vector3(-1000, -100, -1000), Vector3(2000, 200, 2000))
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(prints: Footprints, ground: Callable) -> void:
	_prints = prints
	_ground = ground


func _process(_delta: float) -> void:
	if _prints == null or not is_instance_valid(_prints):
		multimesh.visible_instance_count = 0
		return
	var shown := mini(_prints.prints.size(), MOST)
	var first := _prints.prints.size() - shown
	for i in shown:
		var p: Dictionary = _prints.prints[first + i]
		var at: Vector3 = p["pos"]
		if _ground.is_valid():
			at.y = _ground.call(at.x, at.z)
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + Vector3.UP * LIFT))
		multimesh.set_instance_color(i, Color(COLOR, 0.75 * (1.0 - float(p["age"]) / _prints.lasts)))
	multimesh.visible_instance_count = shown
