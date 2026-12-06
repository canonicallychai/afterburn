"""Extract the rifle from "Aliens with Guns" (Sketchfab, hawksnipe6,
CC-BY-4.0) for the Gunner to hold.

Run (the GLB carries no scripts):
  blender --background --factory-startup --disable-autoexec \
      --python tools/blender/prepare_alien_rifle.py -- <source.glb> <output.glb>

The source alien is the same Ch44 body Mixamo rigs, scaled up. The rifle is
scaled by the same factor that brings that body to Mixamo's 1.871 m, so it
fits the rigged alien's hands. It is reduced from ~317k to 5k triangles,
faces Godot's forward (-Z) and pivots at its middle. Godot attaches it to the
right hand (scripts/enemies/alien_avatar.gd).
"""

import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:]
SOURCE = os.path.abspath(args[0])
OUTPUT = os.path.abspath(args[1])

BODY_HEIGHT = 1.871
RIFLE_TRIS = 5000

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SOURCE)
bpy.context.view_layer.update()

meshes = [o for o in bpy.data.objects if o.type == "MESH"]


def is_body(obj) -> bool:
    return any(m and m.name.startswith("Ch44") for m in obj.data.materials)


# Body height in source units sets the scale.
body_points = [o.matrix_world @ Vector(c) for o in meshes if is_body(o) for c in o.bound_box]
scale = BODY_HEIGHT / (max(p.z for p in body_points) - min(p.z for p in body_points))

rifle_parts = [o for o in meshes if not is_body(o)]
for obj in meshes:
    if is_body(obj):
        bpy.data.objects.remove(obj, do_unlink=True)

for obj in rifle_parts:
    world = obj.matrix_world.copy()
    obj.parent = None
    obj.data.transform(world)
    obj.matrix_world = Matrix.Identity(4)
for obj in [o for o in bpy.data.objects if o.type == "EMPTY"]:
    bpy.data.objects.remove(obj)

rifle = rifle_parts[0]
with bpy.context.temp_override(
    active_object=rifle,
    object=rifle,
    selected_objects=rifle_parts,
    selected_editable_objects=rifle_parts,
):
    bpy.ops.object.join()
rifle.name = "Rifle"
rifle.data.name = "RifleMesh"


def tri_count(obj) -> int:
    return sum(len(p.vertices) - 2 for p in obj.data.polygons)


def bake_modifiers(obj):
    depsgraph = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(depsgraph))
    old = obj.data
    obj.modifiers.clear()
    obj.data = mesh
    bpy.data.meshes.remove(old)


before = tri_count(rifle)
planar = rifle.modifiers.new("Planar", "DECIMATE")
planar.decimate_type = "DISSOLVE"
planar.angle_limit = math.radians(4.0)
bake_modifiers(rifle)
if tri_count(rifle) > RIFLE_TRIS:
    collapse = rifle.modifiers.new("Collapse", "DECIMATE")
    collapse.ratio = RIFLE_TRIS / tri_count(rifle)
    collapse.use_collapse_triangulate = True
    bake_modifiers(rifle)
print(f"rifle: {before} -> {tri_count(rifle)} tris")

# Centre on its middle, scale, and turn from -Y to +Y (glTF -Z, Godot forward).
corners = [Vector(c) for c in rifle.bound_box]
middle = sum(corners, Vector()) / 8.0
rifle.data.transform(Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(scale, 4) @ Matrix.Translation(-middle))
length = max(c[1] for c in rifle.bound_box) - min(c[1] for c in rifle.bound_box)
print(f"scale {scale:.4f}, rifle length {length:.2f} m")

for obj in bpy.context.view_layer.objects:
    obj.select_set(False)
rifle.select_set(True)
bpy.context.view_layer.objects.active = rifle

os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
bpy.ops.export_scene.gltf(
    filepath=OUTPUT,
    export_format="GLB",
    use_selection=True,
    export_animations=False,
    export_yup=True,
)
print("exported", OUTPUT)
