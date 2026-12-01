"""Prepare the SAP-1 Sapper Bot for Afterburn's Pursuer.

Run with the original BlendSwap file (scripts in it are not run):
  blender --background --factory-startup --disable-autoexec Quandtum_SAP-1_v2_0.blend \
      --python tools/blender/prepare_sapper_bot.py -- <output.glb> [preview_dir]

What it does:
- Splits the single skinned mesh into its six rigid parts (head, base can,
  four blade legs). Each part's origin sits on its joint, so Godot can
  animate it by rotating the node.
- Turns it to face Godot's forward (-Z) and scales it to 1.05 m tall, about
  hip-to-belly height on the player.
- Rebuilds the material from the packed diffuse, normal and emission maps
  (the 2013 Blender Internal material does not survive conversion) at 1024 px.
- Exports a GLB with node hierarchy SapperBot > Body > parts.
"""

import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
OUTPUT = os.path.abspath(args[0]) if args else os.path.abspath("sapper_bot.glb")
PREVIEW_DIR = os.path.abspath(args[1]) if len(args) > 1 else ""

TARGET_HEIGHT = 1.05
TEXTURE_SIZE = 1024

# Vertex group / bone name -> exported node name.
PARTS = {
    "Head": "Head",
    "Base": "Base",
    "Leg.FK.Front.L": "LegFrontL",
    "Leg.FK.Front.R": "LegFrontR",
    "Leg.FK.Rear.L": "LegRearL",
    "Leg.FK.Rear.R": "LegRearR",
}

robot = bpy.data.objects["Robot"]
armature = bpy.data.objects["Robot.Armature"]
armature.data.pose_position = "REST"
bpy.context.view_layer.update()

top = max((robot.matrix_world @ v.co).z for v in robot.data.vertices)
scale = TARGET_HEIGHT / top
# Blender characters face -Y; turning 180 degrees makes them face +Y, which
# the glTF exporter maps to -Z (Godot's forward).
fix = Matrix.Scale(scale, 4) @ Matrix.Rotation(math.pi, 4, "Z")
print(f"source height {top:.3f} m -> scale {scale:.4f}")


def joint(bone_name: str) -> Vector:
    return fix @ armature.data.bones[bone_name].head_local


body_pivot = joint("Root")

# --- Material -------------------------------------------------------------
def prepared_image(name: str, non_color: bool = False):
    # Copy the pixels into a brand-new image. Exporting the original packed
    # 2013 JPEGs passes their bytes through unchanged, and Godot cannot decode
    # them; a generated image is encoded fresh by Blender.
    source = bpy.data.images[name]
    if source.size[0] > TEXTURE_SIZE:
        source.scale(TEXTURE_SIZE, TEXTURE_SIZE)
    width, height = source.size
    pixels = [0.0] * (width * height * 4)
    source.pixels.foreach_get(pixels)

    image = bpy.data.images.new(name.rsplit(".", 1)[0], width, height, alpha=False)
    if non_color:
        image.colorspace_settings.name = "Non-Color"
    image.pixels.foreach_set(pixels)
    image.update()
    return image


material = bpy.data.materials.new("SapperBot")
material.use_nodes = True
nodes = material.node_tree.nodes
links = material.node_tree.links
bsdf = nodes.get("Principled BSDF")
bsdf.inputs["Roughness"].default_value = 0.55
bsdf.inputs["Metallic"].default_value = 0.35

diffuse = nodes.new("ShaderNodeTexImage")
diffuse.image = prepared_image("Bot_Diffuse.jpg")
links.new(diffuse.outputs["Color"], bsdf.inputs["Base Color"])

normal_tex = nodes.new("ShaderNodeTexImage")
normal_tex.image = prepared_image("Bot_Normal.jpg", non_color=True)
normal_map = nodes.new("ShaderNodeNormalMap")
links.new(normal_tex.outputs["Color"], normal_map.inputs["Color"])
links.new(normal_map.outputs["Normal"], bsdf.inputs["Normal"])

emission = nodes.new("ShaderNodeTexImage")
emission.image = prepared_image("Bot_Emission.jpg")
links.new(emission.outputs["Color"], bsdf.inputs["Emission Color"])
bsdf.inputs["Emission Strength"].default_value = 1.0

# --- Parts ----------------------------------------------------------------
collection = bpy.data.collections.new("SapperExport")
bpy.context.scene.collection.children.link(collection)

root = bpy.data.objects.new("SapperBot", None)
collection.objects.link(root)

body = bpy.data.objects.new("Body", None)
collection.objects.link(body)
body.parent = root
body.location = body_pivot

depsgraph = bpy.context.evaluated_depsgraph_get()
exported = [root, body]

for group_name, node_name in PARTS.items():
    group = robot.vertex_groups[group_name]

    # Copy the robot, keep only this part's vertices, and let the edge-split
    # modifier bake its hard edges into the copy.
    copy = robot.copy()
    copy.data = robot.data.copy()
    bpy.context.scene.collection.objects.link(copy)
    for modifier in list(copy.modifiers):
        if modifier.type == "ARMATURE":
            copy.modifiers.remove(modifier)

    mesh = bmesh.new()
    mesh.from_mesh(copy.data)
    deform = mesh.verts.layers.deform.active
    remove = [v for v in mesh.verts if v[deform].get(group.index, 0.0) < 0.5]
    bmesh.ops.delete(mesh, geom=remove, context="VERTS")
    mesh.to_mesh(copy.data)
    mesh.free()

    depsgraph = bpy.context.evaluated_depsgraph_get()
    part_mesh = bpy.data.meshes.new_from_object(copy.evaluated_get(depsgraph))
    bpy.data.objects.remove(copy)

    pivot = joint(group_name)
    part_mesh.transform(Matrix.Translation(-pivot) @ fix)
    part_mesh.materials.clear()
    part_mesh.materials.append(material)
    part_mesh.name = node_name + "Mesh"

    part = bpy.data.objects.new(node_name, part_mesh)
    collection.objects.link(part)
    part.parent = body
    part.location = pivot - body_pivot
    exported.append(part)

    print(f"part {node_name}: {len(part_mesh.vertices)} verts, joint {tuple(round(c, 3) for c in pivot)}")

# --- Export ---------------------------------------------------------------
for obj in bpy.context.view_layer.objects:
    obj.select_set(False)
for obj in exported:
    obj.select_set(True)
bpy.context.view_layer.objects.active = root

os.makedirs(os.path.dirname(OUTPUT), exist_ok=True)
bpy.ops.export_scene.gltf(
    filepath=OUTPUT,
    export_format="GLB",
    use_selection=True,
    export_apply=False,
    export_animations=False,
    export_yup=True,
    # Generated images export as PNG. Godot's JPEG decoder rejects both the
    # original 2013 JPEGs and Blender 5's colour-managed JPEGs.
    export_image_format="AUTO",
)
print("exported", OUTPUT)

# --- Optional preview of the prepared model -------------------------------
if PREVIEW_DIR:
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    for obj in bpy.data.objects:
        if obj.name not in collection.objects:
            obj.hide_render = True

    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 700
    scene.render.resolution_y = 700
    world = bpy.data.worlds.new("PreviewWorld")
    world.color = (0.05, 0.07, 0.11)
    scene.world = world

    sun_data = bpy.data.lights.new("PreviewSun", "SUN")
    sun_data.energy = 3.0
    sun = bpy.data.objects.new("PreviewSun", sun_data)
    sun.rotation_euler = (math.radians(50), 0, math.radians(30))
    scene.collection.objects.link(sun)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    target = Vector((0, 0, TARGET_HEIGHT * 0.5))

    # The model now faces +Y in Blender.
    for name, direction in {
        "prepared_front.png": (0, 1, 0.25),
        "prepared_three_quarter.png": (0.8, 1, 0.45),
    }.items():
        cam.location = target + Vector(direction).normalized() * TARGET_HEIGHT * 3.0
        cam.rotation_euler = (target - cam.location).to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(PREVIEW_DIR, name)
        bpy.ops.render.render(write_still=True)
        print("rendered", name)
