extends Control
## Universal gun warning: immediate small arc, eased sequence fill, quick close.
const PIXEL_FILL := preload("res://scripts/ui/pixel_bar_fill.gd")
@export var bar_width: float = 9.0
@export var ring_gap: float = 9.0
@export var half_span_degrees: float = 12.0
@export var pixel_size: float = 3.0
@export var initial_fill: float = 0.05
@export var close_seconds: float = 0.18
@export var fallback_sequence_seconds: float = 1.5
@export var edge_cells: float = 8.0
@export var initial_glow_seconds: float = 0.50
@export var full_fill_lead_seconds: float = 2.0 / 60.0
var camera: Camera3D
var observer: Node3D
var damage_indicator: Control
var warnings: Dictionary = {}
var closing_cycles: Array[Dictionary] = []
var had_threats: bool = false
var glow: ColorRect
func sequence_fill(progress: float) -> float:
    return lerpf(initial_fill,1.0,1.0-pow(1.0-clampf(progress,0.0,1.0),2.0))
func _sync_warnings(delta: float) -> void:
    if not is_instance_valid(camera) or not is_instance_valid(observer):
        warnings.clear()
        closing_cycles.clear()
        return
    var receiver := observer.get_node_or_null("CombatReceiver")
    if receiver != null and receiver.health <= 0.0:
        warnings.clear()
        closing_cycles.clear()
        return
    var active: Dictionary = {}
    var fired: Dictionary = {}
    for threat in get_tree().get_nodes_in_group("gun_threat_sources"):
        var key: int = threat.get_instance_id()
        var timing: Dictionary = threat.get_sequence_timing()
        if timing.has("shot_time") and float(timing.get("elapsed",0.0)) >= float(timing["shot_time"]): fired[key] = true
        if not threat.is_active_for(observer): continue
        if timing.has("shot_time") and float(timing.get("elapsed",0.0)) >= float(timing["shot_time"]): continue
        active[key] = true
        var entry: Dictionary = warnings.get(key,{"position":threat.get_source_position(),"source_id":threat.get_source_id(),"age":0.0,"elapsed":0.0,"cycle":timing.get("cycle",0),"fill":initial_fill,"closing":false,"close_age":0.0})
        var elapsed: float = timing.get("elapsed",float(entry["age"])+delta)
        var duration: float = timing.get("duration",fallback_sequence_seconds)
        var cycle: int = timing.get("cycle",0)
        var restarted := bool(entry["closing"]) or cycle != int(entry["cycle"]) or elapsed < float(entry["elapsed"]) - 0.0001
        if restarted:
            var tail := entry.duplicate()
            tail["close_age"] = 0.0
            tail["start_fill"] = 1.0 if cycle != int(entry["cycle"]) else entry["fill"]
            tail["closing"] = true
            closing_cycles.append(tail)
            entry["age"] = 0.0
            if not timing.has("elapsed"): elapsed = 0.0
        entry["age"] += delta
        entry["elapsed"] = elapsed
        entry["cycle"] = cycle
        entry["position"] = threat.get_source_position()
        entry["closing"] = false
        var fill_deadline: float = maxf(float(timing.get("shot_time",duration))-full_fill_lead_seconds,0.001)
        entry["fill"] = sequence_fill(elapsed/fill_deadline)
        warnings[key] = entry
    for key in warnings.keys():
        if active.has(key): continue
        var entry: Dictionary = warnings[key]
        if not entry["closing"]:
            if fired.has(key):
                entry["fill"] = 1.0
            entry["closing"] = true
            entry["start_fill"] = entry["fill"]
            entry["close_age"] = 0.0
        entry["close_age"] += delta
        if entry["close_age"] >= close_seconds:
            warnings.erase(key)
        else:
            entry["fill"] = float(entry["start_fill"]) * (1.0-smoothstep(0.0,maxf(close_seconds,0.001),entry["close_age"]))
    for i in range(closing_cycles.size()-1,-1,-1):
        var tail := closing_cycles[i]
        tail["close_age"] += delta
        if tail["close_age"] >= close_seconds: closing_cycles.remove_at(i)
        else: tail["fill"] = float(tail["start_fill"]) * (1.0-smoothstep(0.0,maxf(close_seconds,0.001),tail["close_age"]))
func threat_spans() -> Array[Dictionary]:
    _sync_warnings(0.0)
    var spans: Array[Dictionary] = []
    var entries: Array = warnings.values()
    entries.append_array(closing_cycles)
    for entry in entries:
        var fill: float = entry["fill"]
        if fill <= 0.0001: continue
        var direction: Vector2 = damage_indicator.direction_to(entry["position"])
        var pulse := 0.0 if entry.get("closing",false) else 1.0-smoothstep(0.0,maxf(initial_glow_seconds,0.001),float(entry["age"]))
        spans.append({"angle":direction.angle(),"half_span":deg_to_rad(half_span_degrees)*fill,"opacity":1.0,"edge_scale":fill,"source_id":entry["source_id"],"fill":fill,"glow":pulse})
    return spans
func ring_geometry() -> Dictionary:
    var radius := minf(damage_indicator.bar_radius,minf(size.x,size.y)*0.34)
    var damage_outer_edge: float = radius + damage_indicator.bar_width*0.5 + damage_indicator.outer_bar_width
    return {"radius":damage_outer_edge+ring_gap+bar_width*0.5,"width":bar_width,"damage_outer_edge":damage_outer_edge}
func _process(delta: float) -> void:
    _sync_warnings(delta)
    var threats := not warnings.is_empty() or not closing_cycles.is_empty()
    if threats or had_threats: queue_redraw()
    had_threats = threats
func _draw() -> void:
    var spans := threat_spans()
    var geometry := ring_geometry()
    _update_glow(spans,geometry)
    if spans.is_empty(): return
    PIXEL_FILL.draw_circular_bar(self,size*0.5,geometry["radius"],bar_width,Color.WHITE,spans,PIXEL_FILL.seed_for(self),0.0,pixel_size,damage_indicator.end_slant,false,edge_cells)




func _update_glow(spans: Array[Dictionary], geometry: Dictionary) -> void:
    var arcs := PackedVector4Array()
    for span in spans:
        if span["glow"] > 0.001:
            arcs.append(Vector4(span["angle"],span["half_span"],span["glow"],0.0))
            if arcs.size() >= 32: break
    if arcs.is_empty():
        if is_instance_valid(glow): glow.hide()
        return
    if not is_instance_valid(glow):
        glow = ColorRect.new()
        glow.name = "InitialWarningGlow"
        glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
        glow.show_behind_parent = true
        var shader := ShaderMaterial.new()
        shader.shader = preload("res://scripts/ui/gun_sequence_glow.gdshader")
        glow.material = shader
        add_child(glow)
    var extent := Vector2.ONE * (float(geometry["radius"])+bar_width*0.5+32.0)*2.0
    glow.size = extent
    glow.position = size*0.5-extent*0.5
    glow.material.set_shader_parameter("rect_size",extent)
    glow.material.set_shader_parameter("radius",geometry["radius"])
    glow.material.set_shader_parameter("bar_width",bar_width)
    glow.material.set_shader_parameter("arc_count",arcs.size())
    while arcs.size()<32: arcs.append(Vector4.ZERO)
    glow.material.set_shader_parameter("arcs",arcs)
    glow.show()



