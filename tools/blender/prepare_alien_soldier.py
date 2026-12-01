"""Combine the Mixamo alien (Ch44) and its animations into one game GLB.

Mixamo downloads, all FBX Binary at 30 fps, in one folder:
  Rifle Idle.fbx  (With Skin)       -> animation "idle"
  Rifle Run.fbx   (In Place)        -> animation "run"
  Firing Rifle.fbx                  -> animation "fire"
  Hit Reaction.fbx                  -> animation "hit"
  Rifle Death.fbx                   -> animation "death"

Run (FBX files carry no scripts):
  blender --background --factory-startup --disable-autoexec \
      --python tools/blender/prepare_alien_soldier.py -- <mixamo_folder> <output.glb>

It keeps the skinned mesh and the Mixamo skeleton, reduces the mesh from
~46k to ~15k triangles (skin weights survive the reduction), and stores each
clip as its own named animation.
"""

import os
import sys

import bpy

args = sys.argv[sys.argv.index("--") + 1:]
SOURCE_DIR = os.path.abspath(args[0])
OUTPUT = os.path.abspath(args[1])
TARGET_TRIS = 15000

CLIPS = {
    "Rifle Idle": "idle",
    "Rifle Run": "run",
    "Firing Rifle": "fire",
    "Hit Reaction": "hit",
    "Rifle Death": "death",
}

bpy.ops.wm.read_factory_settings(use_empty=True)


def import_fbx(name):
    before_objects = set(bpy.data.objects)
    before_actions = set(bpy.data.actions)
    bpy.ops.import_scene.fbx(filepath=os.path.join(SOURCE_DIR, name + ".fbx"))
    objects = [o for o in bpy.data.objects if o not in before_objects]
    actions = [a for a in bpy.data.actions if a not in before_actions]
    return objects, actions


# The skinned character comes with the idle clip.
objects, actions = import_fbx("Rifle Idle")
armature = next(o for o in objects if o.type == "ARMATURE")
mesh = next(o for o in objects if o.type == "MESH")
armature.name = "AlienSoldier"
mesh.name = "AlienBody"
clip_actions = {"idle": actions[0]}

# The other clips: keep their actions, drop their duplicate skeletons.
for source_name, clip in CLIPS.items():
    if clip == "idle":
        continue
    objects, actions = import_fbx(source_name)
    clip_actions[clip] = actions[0]
    for obj in objects:
        bpy.data.objects.remove(obj, do_unlink=True)

# One NLA track per clip; the exporter writes each track as an animation.
armature.animation_data_create()
armature.animation_data.action = None
for clip, action in clip_actions.items():
    action.name = clip
    action.use_fake_user = True
    track = armature.animation_data.nla_tracks.new()
    track.name = clip
    start = int(action.frame_range[0])
    track.strips.new(clip, start, action)
    print(f"clip {clip}: frames {tuple(action.frame_range)}")

# Reduce the body. The decimate goes first in the stack so the armature
# deformation is not baked in; vertex groups are interpolated.
before = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
decimate = mesh.modifiers.new("Reduce", "DECIMATE")
decimate.ratio = TARGET_TRIS / before
decimate.use_collapse_triangulate = True
while mesh.modifiers[0] != decimate:
    with bpy.context.temp_override(object=mesh, active_object=mesh):
        bpy.ops.object.modifier_move_up(modifier=decimate.name)
with bpy.context.temp_override(object=mesh, active_object=mesh):
    bpy.ops.object.modifier_apply(modifier=decimate.name)
after = sum(len(p.vertices) - 2 for p in mesh.data.polygons)
print(f"body: {before} -> {after} tris")

# Textures: Mixamo embeds 4K maps (~100 MB). Keep colour, normal and glow at
# 1024 px as freshly encoded images (Godot cannot decode some of Blender's
# pass-through images) and drop the specular and glossiness maps.
TEXTURE_SIZE = 1024


def feeds_kept_input(node) -> bool:
    # Mixamo names its maps "file2", "file4"..., so judge them by what they
    # plug into: base colour, glow, or a normal-map node.
    for output in node.outputs:
        for link in output.links:
            target = link.to_node
            if target.type == "NORMAL_MAP":
                return True
            if target.type == "BSDF_PRINCIPLED" and link.to_socket.name in ("Base Color", "Emission Color"):
                return True
    return False


def game_image(source):
    if source.size[0] > TEXTURE_SIZE:
        source.scale(TEXTURE_SIZE, TEXTURE_SIZE)
    width, height = source.size
    pixels = [0.0] * (width * height * 4)
    source.pixels.foreach_get(pixels)
    image = bpy.data.images.new(source.name.rsplit(".", 1)[0], width, height, alpha=False)
    image.colorspace_settings.name = source.colorspace_settings.name
    image.pixels.foreach_set(pixels)
    image.update()
    return image


for material in mesh.data.materials:
    tree = material.node_tree
    for node in list(tree.nodes):
        if node.type != "TEX_IMAGE" or node.image is None:
            continue
        if not feeds_kept_input(node):
            tree.nodes.remove(node)
            continue
        node.image = game_image(node.image)
    bsdf = tree.nodes.get("Principled BSDF")
    if bsdf is not None:
        bsdf.inputs["Roughness"].default_value = 0.6
    print("material", material.name, [n.image.name for n in tree.nodes if n.type == "TEX_IMAGE"])

for obj in bpy.context.view_layer.objects:
    obj.select_set(False)
armature.select_set(True)
mesh.select_set(True)
bpy.context.view_layer.objects.active = armature

os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
bpy.ops.export_scene.gltf(
    filepath=OUTPUT,
    export_format="GLB",
    use_selection=True,
    export_animations=True,
    export_animation_mode="NLA_TRACKS",
    export_yup=True,
)
print("exported", OUTPUT)
