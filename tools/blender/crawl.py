"""Makes the soldier's crawl: flat on the belly, pulling forward on alternate elbows with the
opposite knee drawn up, as a soldier crawls under fire.

    blender -b -P tools/blender/crawl.py -- assets/characters/soldier/soldier.glb crawl.glb [preview.png]

The body lies as it does in the library's swimming clip (so the game sets it on the ground the
same way); the arms and legs are posed here, each bone aimed along a direction given in the
body's own terms: forward, to its left, up. The result is a file holding the one clip,
"Crawl_Fwd_Loop", which tools/add_clip.py puts into the game's model.
"""
import math, sys
import bpy
from mathutils import Vector

args = sys.argv[sys.argv.index("--") + 1:]
src, out = args[0], args[1]
preview = args[2] if len(args) > 2 else None
NAME = "Crawl_Fwd_Loop"
HALF = 24          # frames from one reach to the other, at 24 a second

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=src)
rig = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
bones = rig.pose.bones
layer = bpy.context.view_layer
scene = bpy.context.scene

# The swimming body, face down, is where the crawl starts from.
swim = bpy.data.actions["Swim_Fwd_Loop"]
rig.animation_data.action = swim
if hasattr(rig.animation_data, "action_slot") and swim.slots:
    rig.animation_data.action_slot = swim.slots[0]
scene.frame_set(0)
layer.update()
base = {b.name: b.matrix_basis.copy() for b in bones}
flat = lambda v: Vector((v.x, v.y, 0.0)).normalized()
F = flat(bones["DEF-head"].matrix.translation - bones["DEF-hips"].matrix.translation)
L = flat(bones["DEF-upper_arm.L"].matrix.translation - bones["DEF-upper_arm.R"].matrix.translation)
U = Vector((0, 0, 1))
print("forward", tuple(round(c, 2) for c in F), "left", tuple(round(c, 2) for c in L))

crawl = bpy.data.actions.new(NAME)
rig.animation_data.action = crawl
if hasattr(rig.animation_data, "action_slot"):
    slot = crawl.slots.new(id_type='OBJECT', name=rig.name) if not crawl.slots else crawl.slots[0]
    rig.animation_data.action_slot = slot


def aim(name, direction):
    """Turns a bone, by the shortest way, to point along a direction in the rig's space."""
    layer.update()
    bone = bones[name]
    was = bone.matrix.copy()
    turn = (was.to_3x3() @ Vector((0, 1, 0))).rotation_difference(direction.normalized())
    now = (turn.to_matrix() @ was.to_3x3()).to_4x4()
    now.translation = was.translation
    bone.matrix = now
    layer.update()


def pose(reaching):
    """One end of the stride: `reaching` is the side ("L" or "R") whose arm is out in front."""
    for b in bones:
        b.matrix_basis = base[b.name]
    layer.update()
    for side in ("L", "R"):
        out_ = L if side == "L" else -L          # away from the body on this side
        if side == reaching:
            # The elbow well forward, the forearm laid along the ground ahead of it.
            aim(f"DEF-upper_arm.{side}", F * 0.80 + out_ * 0.58 - U * 0.12)
            aim(f"DEF-forearm.{side}", F * 0.92 - out_ * 0.30 - U * 0.10)
            # The leg on this side lies straight behind.
            aim(f"DEF-thigh.{side}", -F * 0.97 + out_ * 0.16 - U * 0.04)
            aim(f"DEF-shin.{side}", -F * 0.98 + out_ * 0.10 + U * 0.02)
        else:
            # The elbow back beside the ribs, the forearm under the chest: the pull is done.
            aim(f"DEF-upper_arm.{side}", -F * 0.30 + out_ * 0.92 - U * 0.18)
            aim(f"DEF-forearm.{side}", F * 0.80 - out_ * 0.52 - U * 0.06)
            # The knee on this side is drawn up and out, ready to push.
            aim(f"DEF-thigh.{side}", F * 0.42 + out_ * 0.88 - U * 0.08)
            aim(f"DEF-shin.{side}", -F * 0.90 + out_ * 0.05 + U * 0.04)


def key(frame):
    for b in bones:
        b.keyframe_insert("rotation_quaternion", frame=frame)
    for name in ("root", "DEF-hips"):
        bones[name].keyframe_insert("location", frame=frame)


for frame, side in ((0, "L"), (HALF, "R"), (HALF * 2, "L")):
    pose(side)
    key(frame)

if preview:
    # From above and a little behind, the two ends of the stride side by side.
    import bpy_extras  # noqa: F401
    scene.render.engine = 'BLENDER_WORKBENCH'
    scene.render.resolution_x, scene.render.resolution_y = 700, 500
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = 'ORTHO'
    cam_data.ortho_scale = 3.2
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    centre = bones["DEF-spine.002"].matrix.translation
    cam.location = Vector((centre.x + 2.2, centre.y + 2.2, centre.z + 3.2))
    look = (Vector((centre.x, centre.y, centre.z)) - cam.location).to_track_quat('-Z', 'Y')
    cam.rotation_euler = look.to_euler()
    scene.camera = cam
    for frame in (0, HALF // 2, HALF):
        scene.frame_set(frame)
        scene.render.filepath = preview.replace(".png", f"-{frame:02d}.png")
        bpy.ops.render.render(write_still=True)

for action in list(bpy.data.actions):
    if action != crawl:
        bpy.data.actions.remove(action)
scene.frame_start, scene.frame_end = 0, HALF * 2
bpy.ops.export_scene.gltf(filepath=out, export_format='GLB', export_yup=True, export_animations=True,
        export_animation_mode='ACTIONS', export_skins=True, export_force_sampling=True,
        export_optimize_animation_size=False)
print("wrote", out)
