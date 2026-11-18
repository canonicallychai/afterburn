extends RefCounted
const DEFAULT_SKY = preload("res://assets/environment/default_sky.tres")
const AURORA = preload("res://scripts/maps/aurora_sky.gdshader")
const PRESETS = {
	"blue_day":{"name":"Blue Day","top":"2e61ad","horizon":"c2d9ef","ground":"1f2633","sun":[-60.0,-30.0],"light":"ffffff","energy":1.5,"ambient":"ffffff","fill":0.0},
	"cotton_dawn":{"name":"Cotton Candy Dawn","top":"6151a8","horizon":"ffacd8","ground":"674064","sun":[-8.0,-70.0],"light":"ffb9ca","energy":0.7,"ambient":"b7a1dc","fill":0.15},
	"peach_sunrise":{"name":"Peach Sunrise","top":"718fea","horizon":"ffd0a5","ground":"73506b","sun":[-15.0,-60.0],"light":"ffd0a1","energy":1.2,"ambient":"c5b4e7","fill":0.18},
	"golden_hour":{"name":"Golden Hour","top":"578bba","horizon":"ffd47f","ground":"805b54","sun":[-20.0,-45.0],"light":"ffcb7e","energy":1.3,"ambient":"b0c2e7","fill":0.12},
	"coral_sunset":{"name":"Coral Sunset","top":"5a3c91","horizon":"ff8197","ground":"472d5d","sun":[-5.0,35.0],"light":"ff9c70","energy":0.9,"ambient":"9a80bc","fill":0.15},
	"violet_twilight":{"name":"Violet Twilight","top":"202d68","horizon":"d88bc7","ground":"252144","sun":[-8.0,70.0],"light":"b9c9ff","energy":0.25,"ambient":"9291d9","fill":0.12},
	"midnight":{"name":"Indigo Midnight","top":"050e2b","horizon":"30375e","ground":"080e1e","sun":[-35.0,120.0],"light":"9fbaff","energy":0.2,"ambient":"7184b9","fill":0.08},
	"aurora":{"name":"Aurora Night","top":"040a1b","horizon":"102c3b","ground":"030610","sun":[-20.0,100.0],"light":"a8d5e8","energy":0.12,"ambient":"70bfc0","fill":0.1}
}
const AURORA_LIMITS = {"aurora_brightness":Vector2(0,5),"aurora_speed":Vector2(0,1),"aurora_height":Vector2(1,100),"aurora_scale":Vector2(0.1,3)}
static func valid(settings: Dictionary) -> bool:
	if settings.has("sky_preset") and (not settings.sky_preset is String or not PRESETS.has(settings.sky_preset)): return false
	for field in AURORA_LIMITS:
		if not settings.has(field): continue
		var value = settings[field]
		if not value is float and not value is int: return false
		var limits: Vector2 = AURORA_LIMITS[field]
		if not is_finite(value) or value < limits.x or value > limits.y: return false
	return true
static func apply(environment: Environment, enabled := true, settings: Dictionary = {}) -> void:
	environment.background_mode = Environment.BG_SKY if enabled else Environment.BG_COLOR
	if not enabled:
		environment.sky = null
		return
	var id: String = settings.get("sky_preset","blue_day")
	if not PRESETS.has(id): id = "blue_day"
	var preset: Dictionary = PRESETS[id]
	if id == "blue_day":
		environment.sky = DEFAULT_SKY.duplicate(true)
		return
	var sky := Sky.new()
	if id == "aurora":
		var material := ShaderMaterial.new()
		material.shader = AURORA
		var base_gradient := Gradient.new()
		base_gradient.offsets = PackedFloat32Array([0.0,0.5,0.75,1.0])
		base_gradient.colors = PackedColorArray([Color(preset.ground),Color(preset.horizon),Color("080e28"),Color(preset.top)])
		var night := GradientTexture2D.new()
		night.width = 512
		night.height = 256
		night.fill_from = Vector2.ZERO
		night.fill_to = Vector2(0,1)
		night.gradient = base_gradient
		material.set_shader_parameter("equirectangular_sky_texture",night)
		var aurora_gradient := Gradient.new()
		aurora_gradient.offsets = PackedFloat32Array([0.0,0.25,0.6,1.0])
		aurora_gradient.colors = PackedColorArray([Color("52ef99"),Color("64ffce"),Color("7373f4"),Color("eb8bdf")])
		var gradient := GradientTexture1D.new()
		gradient.width = 256
		gradient.gradient = aurora_gradient
		material.set_shader_parameter("color_gradient",gradient)
		for pair in [["brightness","aurora_brightness",1.7],["speed","aurora_speed",0.12],["height","aurora_height",42.0],["scale","aurora_scale",0.8]]:
			material.set_shader_parameter(pair[0],settings.get(pair[1],pair[2]))
		sky.sky_material = material
		sky.process_mode = Sky.PROCESS_MODE_REALTIME
		sky.radiance_size = Sky.RADIANCE_SIZE_128
	else:
		var material := ProceduralSkyMaterial.new()
		material.sky_top_color = Color(preset.top)
		material.sky_horizon_color = Color(preset.horizon)
		material.ground_bottom_color = Color(preset.ground)
		material.ground_horizon_color = Color(preset.horizon)
		material.sky_curve = 0.22
		material.ground_curve = 0.25
		sky.sky_material = material
	environment.sky = sky
