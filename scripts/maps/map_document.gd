extends RefCounted
## Only known piece types and bounded numeric values are accepted from disk.
const PLAYER_REFERENCE = preload("res://scripts/maps/player_reference.gd")
const SKY = preload("res://scripts/maps/map_sky.gd")
const LIGHTS = preload("res://scripts/maps/map_lights.gd")
const EXTENSIONS = preload("res://scripts/maps/piece_extensions.gd")
const TILES = preload("res://scripts/maps/surface_tiles.gd")
const GRID = preload("res://scripts/maps/map_grid.gd")


const TYPES = [
	"cube",
	"floor",
	"wall",
	"platform",
	"cover",
	"ramp",
	"spawn1",
	"spawn2",
	"kill_zone",
	"point_light",
	"spot_light",
	"world_light",
	"pursuer_spawn",
	"gunner_spawn",
	"encounter_trigger"
]


const CAMPAIGN_TYPES = [
	"pursuer_spawn",
	"gunner_spawn",
	"encounter_trigger"
]

static func starter() -> Array:
	return [piece("floor", Vector3(0,-0.5,0),Vector3(20,1,20)), piece("spawn1",Vector3(0,0.05,6)),piece("spawn2",Vector3(0,0.05,-6),Vector3.ONE,180),piece("kill_zone",Vector3(0,-12,0),Vector3(100,4,100))]
static func piece(kind: String, pos := Vector3.ZERO, size := Vector3.ONE, yaw := 0.0) -> Dictionary:
	if kind == "world_light": return LIGHTS.default_world()
	if kind in ["spawn1","spawn2"]: size = PLAYER_REFERENCE.SIZE
	var result := {"type":kind,"position":[pos.x,pos.y,pos.z],"size":[size.x,size.y,size.z],"pitch":0.0,"yaw":yaw,"roll":0.0,"color":default_color(kind).to_html(false)}
	if kind in LIGHTS.TYPES:
		result.light_energy = 1.5
		result.light_range = 10.0
		result.spot_angle = 40.0
		result.light_shadows = false
		if kind == "spot_light": result.pitch = -90.0
	
	if kind in CAMPAIGN_TYPES:
		result.encounter_id = 1
		
	return result
static func normalize_player_references(data: Array) -> Array:
	var result: Array = data.duplicate(true)
	for item in result:
		if item.type in ["spawn1","spawn2"]:
			var dimensions := PLAYER_REFERENCE.SIZE
			item.size = [dimensions.x,dimensions.y,dimensions.z]
	return result

static func default_color(kind: String) -> Color:
	if kind in LIGHTS.TYPES: return Color.WHITE
	if kind == "spawn1": return Color.CYAN
	if kind == "spawn2": return Color.ORANGE
	if kind == "kill_zone": return Color(1,0.1,0.15)
	if kind == "pursuer_spawn": return Color("e45b5b")
	if kind == "gunner_spawn": return Color("e6ac45")
	if kind == "encounter_trigger": return Color("36d9b4")
	
	return Color("b8bfc9")

static func valid_hex(value: Variant) -> bool:
	if not value is String: return false
	var hex: String = value.trim_prefix("#")
	if hex.length() != 6 and hex.length() != 3: return false
	for character in hex.to_lower():
		if not character in "0123456789abcdef": return false
	return true
static func piece_color(item: Dictionary) -> Color:
	return Color.html(item.color) if item.has("color") and valid_hex(item.color) else default_color(item.type)


static func valid_encounter_id(value: Variant) -> bool:
	if not (value is int or value is float):
		return false
	
	var numeric_id := float(value)
	
	if not is_finite(numeric_id):
		return false
	
	if numeric_id < 1 or numeric_id > 500:
		return false
	
	return numeric_id == floorf(numeric_id)


static func valid(data: Variant) -> bool:
	if not data is Array or data.size() > 500: return false
	var seen_spawns := {}
	for item in data:
		if not item is Dictionary:
			return false
	
		if not item.get("type") in TYPES:
			return false
	
		if item.type in CAMPAIGN_TYPES:
			if not valid_encounter_id(item.get("encounter_id")):
				return false
	
			if item.has("extensions") or item.has("tiles"):
				return false
	
		if not LIGHTS.valid(item) or not SKY.valid(item): return false
		for color_field in ["ambient_color","background_color"]:
			if item.has(color_field) and not valid_hex(item[color_field]): return false
		if item.type == "world_light":
			if seen_spawns.has("world_light"): return false
			seen_spawns.world_light = true
		if item.has("extensions"):
			if item.type in LIGHTS.TYPES or item.type in ["spawn1","spawn2","kill_zone"] or not EXTENSIONS.valid(item.extensions): return false
		if item.has("tiles") and not TILES.valid(item.tiles): return false
		if item.has("color") and not valid_hex(item.color): return false
		if item.type in ["spawn1", "spawn2"]:
			if seen_spawns.has(item.type): return false
			seen_spawns[item.type] = true
		for field in ["position","size"]:
			var values = item.get(field)
			if not values is Array or values.size() != 3: return false
			for value in values:
				if not (value is float or value is int) or not is_finite(float(value)) or absf(value) > 2000: return false
				if field == "size" and value < 0.1: return false
		for field in ["pitch","yaw","roll"]:
			var value = item.get(field,0.0)
			if not (value is float or value is int) or not is_finite(float(value)) or absf(value) > 36000: return false
	return true
static func rotation_degrees(item: Dictionary) -> Vector3:
	return Vector3(item.get("pitch",0.0),item.get("yaw",0.0),item.get("roll",0.0))
static func piece_basis(item: Dictionary) -> Basis:
	return Basis.from_euler(rotation_degrees(item) * (PI/180.0))
static func set_basis(item: Dictionary, basis: Basis) -> void:
	var degrees := basis.orthonormalized().get_euler() * (180.0/PI)
	item.pitch = degrees.x
	item.yaw = degrees.y
	item.roll = degrees.z
static func vector(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])
const RAMP_TRIANGLES = [[0,1,2],[3,5,4],[0,3,4],[0,4,1],[1,4,5],[1,5,2],[2,5,3],[2,3,0]]
static func ramp_vertices(dimensions: Vector3) -> PackedVector3Array:
	var x := dimensions.x / 2.0
	var h := dimensions.y
	var d := dimensions.z
	return PackedVector3Array([Vector3(-x,0,0),Vector3(x,0,0),Vector3(x,h,0),Vector3(-x,0,-d),Vector3(x,0,-d),Vector3(x,h,-d)])
static func ramp_selection_mesh(dimensions: Vector3) -> ArrayMesh:
	var points := ramp_vertices(dimensions)
	var vertices := PackedVector3Array()
	for triangle in RAMP_TRIANGLES:
		for index in triangle: vertices.append(points[index])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
static func visual_center(item: Dictionary) -> Vector3:
	if not item.get("extensions",[]).is_empty():
		var bounds := AABB()
		var first := true
		var polygons := TILES.faces(item,false)
		for extension in item.extensions:
			if extension.get("operation","union") != "subtract": polygons.append_array(EXTENSIONS.faces(extension,vector(item.size)))
		for face in polygons:
			for point in face:
				if first: bounds = AABB(point,Vector3.ZERO); first = false
				else: bounds = bounds.expand(point)
		return bounds.get_center()
	if item.type == "ramp":
		var dimensions := vector(item.size)
		return Vector3(0,dimensions.y/2,-dimensions.z/2)
	if item.type.begins_with("spawn"): return PLAYER_REFERENCE.CENTER
	if item.type in ["pursuer_spawn", "gunner_spawn"]:
		return Vector3(0, vector(item.size).y / 2.0, 0)
	return Vector3.ZERO


static func build_campaign_preview(item: Dictionary) -> Node3D:
	var marker := Marker3D.new()
	marker.name = item.type.to_pascal_case()

	var dimensions := vector(item.size)
	var mesh := MeshInstance3D.new()

	mesh.name = "PreviewMesh"
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if item.type == "encounter_trigger":
		var box := BoxMesh.new()
		box.size = dimensions
		mesh.mesh = box

		var material := ShaderMaterial.new()
		material.shader = preload(
			"res://scripts/maps/piece_edges_ghost.gdshader"
		)

		var tint := piece_color(item)
		tint.a = 0.25

		material.set_shader_parameter("base_color", tint)
		material.set_shader_parameter("piece_size", dimensions)
		material.set_shader_parameter("grid_spacing", GRID.STEP)

		mesh.material_override = material
	else:
		var capsule := CapsuleMesh.new()
		capsule.radius = 0.5
		capsule.height = 2.1

		mesh.mesh = capsule
		mesh.scale = dimensions / Vector3(1, 2.1, 1)
		mesh.position.y = dimensions.y / 2.0

		var material := StandardMaterial3D.new()
		material.albedo_color = piece_color(item)
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

		mesh.material_override = material

	marker.add_child(mesh)

	return marker


static func build(data: Array, preview := false, attach_duel_script := true) -> Node3D:
	var map := Node3D.new()
	map.name = "CustomMap"
	if not preview and attach_duel_script:
		map.set_script(load("res://scripts/testing/duel_test.gd"))
		map.authored_map = true
	var geometry := Node3D.new()
	geometry.name = "Geometry"
	map.add_child(geometry)
	var spawns := Node3D.new()
	spawns.name = "Spawns"
	map.add_child(spawns)
	var normalized := normalize_player_references(data)
	for i in normalized.size():
		var item: Dictionary = normalized[i]
		var kind: String = item.type
		if kind in CAMPAIGN_TYPES and not preview:
			continue
			
		var node: Node3D
		var size := vector(item.size)
		
		if kind in CAMPAIGN_TYPES:
			node = build_campaign_preview(item)
			map.add_child(node)
		elif kind in LIGHTS.TYPES:
			node = LIGHTS.build(item, preview)
			map.add_child(node)

		elif kind.begins_with("spawn"):
			node = Marker3D.new()
			node.name = "Player" + kind.right(1)
			spawns.add_child(node)
			if preview:
				var mesh := MeshInstance3D.new()
				var shape := CapsuleMesh.new()
				shape.radius = PLAYER_REFERENCE.RADIUS
				shape.height = PLAYER_REFERENCE.HEIGHT
				mesh.mesh = shape
				mesh.position.y = PLAYER_REFERENCE.HEIGHT/2
				var material := ShaderMaterial.new()
				material.shader = preload("res://scripts/maps/piece_edges.gdshader")
				material.set_shader_parameter("base_color",piece_color(item))
				material.set_shader_parameter("piece_size",PLAYER_REFERENCE.SIZE)
				material.set_shader_parameter("grid_spacing",GRID.STEP)
				mesh.material_override = material
				node.add_child(mesh)
		elif kind == "kill_zone":
			node = load("res://scenes/maps/pieces/kill_zone.tscn").instantiate()
			node.get_node("CollisionShape3D").shape = BoxShape3D.new()
			node.get_node("CollisionShape3D").shape.size = size
			map.add_child(node)
			if preview:
				node.set_script(null)
				var mesh := MeshInstance3D.new()
				var box := BoxMesh.new()
				box.size = size
				mesh.mesh = box
				var mat := ShaderMaterial.new()
				mat.shader = preload("res://scripts/maps/piece_edges_ghost.gdshader")
				var tint := piece_color(item)
				tint.a = 0.15
				mat.set_shader_parameter("base_color",tint)
				mat.set_shader_parameter("piece_size",size)
				mat.set_shader_parameter("grid_spacing",GRID.STEP)
				mesh.material_override = mat
				node.add_child(mesh)
		else:
			# Generated maps must not retain prefab instance state: PackedScene can
			# omit class-default overrides (e.g. ramp depth=1) and reload prefab depth=4.
			node = CSGPolygon3D.new() if kind == "ramp" else CSGBox3D.new()
			node.name = kind.to_pascal_case()
			node.set_script(preload("res://scripts/maps/piece_surface.gd"))
			node.use_collision = true
			if kind == "ramp":
				node.polygon = PackedVector2Array([Vector2(-size.x/2,0),Vector2(size.x/2,0),Vector2(size.x/2,size.y)])
				node.depth = size.z
			else: node.size = size
			node.surface_color = piece_color(item)
			node.update_surface()
			EXTENSIONS.attach(node,item,piece_color(item))
			geometry.add_child(node)
		
		if (
			not kind in CAMPAIGN_TYPES
			and not kind in LIGHTS.TYPES
			and not kind.begins_with("spawn")
			and (preview or kind != "kill_zone")
		):
			TILES.attach(node, item)

		node.position = vector(item.position)
		node.basis = piece_basis(item)
		node.set_meta("piece_index",i)
	var world_settings := LIGHTS.default_world()
	var authored_sun := false
	for item in data:
		if item.type == "world_light":
			world_settings = item
			authored_sun = true
	if not authored_sun:
		var sun := LIGHTS.build(world_settings,false)
		sun.rotation_degrees = rotation_degrees(world_settings)
		map.add_child(sun)
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	SKY.apply(world.environment,world_settings.get("sky_enabled",true),world_settings)
	world.environment.background_color = Color.html(world_settings.get("background_color","202936"))
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color.html(world_settings.get("ambient_color","ffffff"))
	world.environment.ambient_light_sky_contribution = 0.0
	world.environment.ambient_light_energy = world_settings.get("ambient_energy",0.0)
	map.add_child(world)
	return map
	
static func issues(data: Array, require_player2 := true) -> PackedStringArray:
	var result := PackedStringArray()
	var required_types := ["spawn1", "kill_zone"]

	if require_player2:
		required_types.append("spawn2")

	for kind in required_types:
		var count := 0
		for item in data:
			if item.type == kind: count += 1
		if count != 1: result.append("Map needs exactly one %s." % kind)
	var geometry := 0
	for item in data:
		if item.type in ["cube","floor","wall","platform","cover","ramp"]: geometry += 1
	if geometry == 0: result.append("Add a floor or other solid geometry.")
	return result


static func campaign_issues(data: Array) -> PackedStringArray:
	var result := PackedStringArray()

	if not valid(data):
		result.append("Map contains invalid piece data.")
		return result

	result = issues(data, false)

	var encounters: Dictionary = {}

	for item in data:
		if not item.type in CAMPAIGN_TYPES:
			continue

		var id: int = int(item.encounter_id)

		if not encounters.has(id):
			encounters[id] = {
				"enemies": 0,
				"triggers": 0
			}

		var counts: Dictionary = encounters[id]

		if item.type == "encounter_trigger":
			counts["triggers"] += 1
		else:
			counts["enemies"] += 1

	if encounters.is_empty():
		result.append("Campaign needs at least one encounter.")
		return result

	var ids: Array = encounters.keys()
	ids.sort()

	for id in ids:
		var counts: Dictionary = encounters[id]

		if counts["enemies"] == 0:
			result.append("Encounter %d needs at least one enemy." % id)

		if counts["triggers"] != 1:
			result.append("Encounter %d needs exactly one trigger." % id)

	return result
