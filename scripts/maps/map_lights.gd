extends RefCounted
const TYPES = ["point_light","spot_light","world_light"]
static func is_light(item: Dictionary) -> bool:
	return item.get("type","") in TYPES
static func default_world() -> Dictionary:
	return {"type":"world_light","position":[0.0,5.0,0.0],"size":[1.0,1.0,1.0],"pitch":-60.0,"yaw":-30.0,"roll":0.0,"color":"ffffff","light_energy":1.5,"light_shadows":false,"ambient_energy":0.0,"ambient_color":"ffffff","background_color":"202936","sky_enabled":true,"sky_preset":"blue_day"}
static func valid(item: Dictionary) -> bool:
	for field in {"light_energy":Vector2(0,64),"light_range":Vector2(0.1,500),"spot_angle":Vector2(1,89),"ambient_energy":Vector2(0,8)}:
		if not item.has(field): continue
		var value = item[field]
		if not value is int and not value is float: return false
		var limits: Vector2 = {"light_energy":Vector2(0,64),"light_range":Vector2(0.1,500),"spot_angle":Vector2(1,89),"ambient_energy":Vector2(0,8)}[field]
		if not is_finite(value) or value < limits.x or value > limits.y: return false
	if item.has("sky_enabled") and not item.sky_enabled is bool: return false
	if item.has("light_shadows") and not item.light_shadows is bool: return false
	return true
static func build(item: Dictionary, preview: bool) -> Light3D:
	var light: Light3D
	if item.type == "point_light":
		light = OmniLight3D.new()
		light.omni_range = item.get("light_range",10.0)
	elif item.type == "spot_light":
		light = SpotLight3D.new()
		light.spot_range = item.get("light_range",10.0)
		light.spot_angle = item.get("spot_angle",40.0)
	else: light = DirectionalLight3D.new()
	light.name = item.type.to_pascal_case()
	light.light_color = Color.html(item.get("color","ffffff"))
	light.light_energy = item.get("light_energy",1.5)
	light.shadow_enabled = item.get("light_shadows",false)
	if preview:
		var marker := MeshInstance3D.new()
		marker.name = "EditorLightMarker"
		var sphere := SphereMesh.new()
		sphere.radius = 0.2
		sphere.height = 0.4
		marker.mesh = sphere
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = light.light_color
		marker.material_override = material
		marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		light.add_child(marker)
		if item.type != "point_light":
			var direction := MeshInstance3D.new()
			direction.name = "LightDirection"
			var cone := CylinderMesh.new()
			cone.top_radius = 0
			cone.bottom_radius = 0.18
			cone.height = 0.6
			direction.mesh = cone
			direction.rotation_degrees.x = -90
			direction.position.z = -0.4
			direction.material_override = material
			direction.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			light.add_child(direction)
	return light
