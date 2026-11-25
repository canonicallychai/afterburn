extends RefCounted
const PLAYER_REFERENCE = preload("res://scripts/maps/player_reference.gd")
const EXTENSIONS = preload("res://scripts/maps/piece_extensions.gd")
## Convex surface polygons in normalized object coordinates survive transforms.
static func faces(item: Dictionary, include_extensions := true) -> Array:
	var size := Vector3(item.size[0],item.size[1],item.size[2])
	var points: Array = []
	var indices: Array
	if item.type == "ramp":
		var x := size.x/2
		points = [Vector3(-x,0,0),Vector3(x,0,0),Vector3(x,size.y,0),Vector3(-x,0,-size.z),Vector3(x,0,-size.z),Vector3(x,size.y,-size.z)]
		indices = [[0,1,2],[3,5,4],[0,3,4,1],[1,4,5,2],[2,5,3,0]]
	else:
		var offset := Vector3.ZERO
		if item.type.begins_with("spawn"):
			size = PLAYER_REFERENCE.SIZE
			offset = PLAYER_REFERENCE.CENTER
		for vertex in [Vector3(-1,-1,-1),Vector3(1,-1,-1),Vector3(1,-1,1),Vector3(-1,-1,1),Vector3(-1,1,-1),Vector3(1,1,-1),Vector3(1,1,1),Vector3(-1,1,1)]: points.append(vertex*size/2+offset)
		indices = [[0,3,2,1],[4,5,6,7],[0,1,5,4],[3,7,6,2],[0,4,7,3],[1,2,6,5]]
	var center := Vector3.ZERO
	for point in points: center += point/points.size()
	var result := []
	for face in indices:
		var polygon := PackedVector3Array()
		for index in face: polygon.append(points[index])
		var midpoint := Vector3.ZERO
		for point in polygon: midpoint += point/polygon.size()
		if normal(polygon).dot(midpoint-center) < 0: polygon.reverse()
		result.append(polygon)
	if include_extensions:
		for extension in item.get("extensions",[]):
			var extension_faces := EXTENSIONS.faces(extension,vector(item.size))
			if extension.get("operation","union") == "subtract":
				for face in extension_faces: face.reverse()
			result.append_array(extension_faces)
	return result
static func vector(values: Array) -> Vector3:
	return Vector3(values[0],values[1],values[2])
static func normal(polygon: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for i in range(1,polygon.size()-1): sum += (polygon[i]-polygon[0]).cross(polygon[i+1]-polygon[0])
	return sum.normalized()
static func clip(polygon: PackedVector3Array, axis: Vector3, boundary: float, less := true) -> PackedVector3Array:
	var result := PackedVector3Array()
	if polygon.is_empty(): return result
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i+1)%polygon.size()]
		var da := axis.dot(a)-boundary
		var db := axis.dot(b)-boundary
		if not less: da = -da; db = -db
		if da <= 0.000001: result.append(a)
		if (da < -0.000001 and db > 0.000001) or (da > 0.000001 and db < -0.000001): result.append(a.lerp(b,da/(da-db)))
	return result
static func area(polygon: PackedVector3Array) -> float:
	if polygon.size() < 3: return 0
	var sum := Vector3.ZERO
	for i in range(1,polygon.size()-1): sum += (polygon[i]-polygon[0]).cross(polygon[i+1]-polygon[0])/2
	return sum.length()
static func subtract(subject: PackedVector3Array, cutter: PackedVector3Array) -> Array:
	var result := []
	var remaining := subject
	var n := normal(cutter)
	for i in cutter.size():
		var edge := cutter[(i+1)%cutter.size()]-cutter[i]
		var outward := edge.cross(n).normalized()
		var boundary := outward.dot(cutter[i])
		var outside := clip(remaining,outward,boundary,false)
		if area(outside)>0.0000001: result.append(outside)
		remaining = clip(remaining,outward,boundary)
		if area(remaining)<0.0000001: break
	return result
static func encode(polygon: PackedVector3Array, dimensions: Vector3) -> Array:
	var values := []
	for point in polygon:
		var p := point/dimensions
		values.append([p.x,p.y,p.z])
	return values
static func decode(values: Array, dimensions := Vector3.ONE) -> PackedVector3Array:
	var points := PackedVector3Array()
	for value in values: points.append(vector(value)*dimensions)
	return points
static func pick(data: Array, origin: Vector3, direction: Vector3, spacing: float) -> Dictionary:
	var nearest := INF
	var result := {}
	for index in data.size():
		var item: Dictionary = data[index]
		
		if item.type in [
			"spawn1",
			"spawn2",
			"point_light",
			"spot_light",
			"world_light",
			"pursuer_spawn",
			"gunner_spawn",
			"encounter_trigger"
		]:
			continue

		var rotation := Vector3(item.get("pitch",0.0),item.get("yaw",0.0),item.get("roll",0.0))*(PI/180.0)
		var transform := Transform3D(Basis.from_euler(rotation),vector(item.position))
		var polygons := faces(item)
		for face in polygons.size():
			var polygon: PackedVector3Array = polygons[face]
			for i in range(1,polygon.size()-1):
				var hit = Geometry3D.ray_intersects_triangle(origin,direction,transform*polygon[0],transform*polygon[i],transform*polygon[i+1])
				if hit == null or origin.distance_to(hit) >= nearest: continue
				if not boundary_hit(item,transform.affine_inverse()*hit,normal(polygon)): continue
				nearest = origin.distance_to(hit)
				var world := PackedVector3Array()
				for vertex in polygon: world.append(transform*vertex)
				var n := normal(world).abs()
				var axes := [0,2] if n.y >= n.x and n.y >= n.z else ([1,2] if n.x >= n.z else [0,1])
				var cell := []
				for axis in axes:
					var coordinate: float = floor((hit[axis]+0.000001)/spacing)*spacing
					cell.append(coordinate)
					var unit := Vector3.ZERO
					unit[axis] = 1
					world = clip(world,unit,coordinate,false)
					world = clip(world,unit,coordinate+spacing)
				var local := PackedVector3Array()
				for vertex in world: local.append(transform.affine_inverse()*vertex)
				result = {"piece":index,"face":face,"vertices":encode(local,vector(item.size)),"step":spacing,"key":"%d:%d:%s:%s:%s" % [index,face,spacing,cell[0],cell[1]]}
	return result if not result.is_empty() and result.vertices.size() >= 3 else {}
static func paint(item: Dictionary, selected: Array, color: String, erase := false) -> void:
	if item.type in [
		"pursuer_spawn",
		"gunner_spawn",
		"encounter_trigger"
	]:
		return
	var patches: Array = item.get("tiles",[]).duplicate(true)
	for tile in selected:
		var next := []
		var cutter := decode(tile.vertices)
		for patch in patches:
			if patch.face != tile.face: next.append(patch); continue
			for polygon in subtract(decode(patch.vertices),cutter):
				var copy: Dictionary = patch.duplicate(true)
				copy.vertices = encode(polygon,Vector3.ONE)
				next.append(copy)
		if not erase: next.append({"face":tile.face,"vertices":tile.vertices.duplicate(true),"color":color,"step":tile.step})
		patches = next
	item.tiles = patches
static func mesh(polygon: PackedVector3Array, offset: Vector3) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var n := offset.normalized() if offset.length_squared() > 0 else normal(polygon)
	for i in range(1,polygon.size()-1):
		var winding := (polygon[i]-polygon[0]).cross(polygon[i+1]-polygon[0])
		if winding.length_squared() < 0.000000000001: continue
		# Godot's front face is clockwise relative to the outward normal.
		# Saved/clipped polygons can arrive in either order, so check each triangle.
		var triangle := [0,i+1,i] if winding.dot(n) > 0 else [0,i,i+1]
		for index in triangle:
			vertices.append(polygon[index]+offset)
			normals.append(n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result
static func attach(node: Node3D, item: Dictionary) -> void:
	var dimensions := vector(item.size)
	for patch in item.get("tiles",[]):
		var polygon := decode(patch.vertices,dimensions)
		var n := face_normal(item,int(patch.face))
		var midpoint := Vector3.ZERO
		for point in polygon: midpoint += point/polygon.size()
		if not boundary_hit(item,midpoint,n): continue
		var instance := MeshInstance3D.new()
		instance.name = "PaintedTile"
		instance.mesh = mesh(polygon,n*0.001)
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var material := ShaderMaterial.new()
		material.shader = preload("res://scripts/maps/painted_tile.gdshader")
		material.set_shader_parameter("base_color",Color.html(patch.color))
		material.set_shader_parameter("grid_spacing",patch.get("step",0.5))
		instance.material_override = material
		node.add_child(instance)
static func valid(patches: Variant) -> bool:
	if not patches is Array or patches.size() > 4096: return false
	for patch in patches:
		if not patch is Dictionary: return false
		if not patch.get("face") is float and not patch.get("face") is int: return false
		if patch.face < 0 or patch.face > 4614: return false
		if not patch.get("color") is String or not Color.html_is_valid(patch.color): return false
		if not patch.get("step") in [0.1,0.5,1.0,2.0]: return false
		var vertices = patch.get("vertices")
		if not vertices is Array or vertices.size() < 3 or vertices.size() > 16: return false
		for vertex in vertices:
			if not vertex is Array or vertex.size() != 3: return false
			for coordinate in vertex:
				if not coordinate is int and not coordinate is float: return false
				if not is_finite(coordinate) or absf(coordinate) > 2000: return false
		if area(decode(vertices)) < 0.0000001: return false
	return true

static func face_normal(item: Dictionary, face: int) -> Vector3:
	var polygons := faces(item)
	return normal(polygons[face]) if face >= 0 and face < polygons.size() else Vector3.UP
static func extrude(item: Dictionary, selected: Array, distance: float) -> bool:
	if item.type in [
		"spawn1",
		"spawn2",
		"kill_zone",
		"point_light",
		"spot_light",
		"world_light",
		"pursuer_spawn",
		"gunner_spawn",
		"encounter_trigger"
	]:
		return false

	var dimensions := vector(item.size)
	var extensions: Array = item.get("extensions",[]).duplicate(true)
	var old_faces := faces(item)
	for tile in selected:
		if tile.face < 0 or tile.face >= old_faces.size(): return false
		var direction := normal(old_faces[tile.face])
		var offset := direction*distance/dimensions
		extensions.append({"base":tile.vertices.duplicate(true),"offset":[offset.x,offset.y,offset.z],"operation":"subtract" if distance < 0 else "union"})
	if not EXTENSIONS.valid(extensions): return false
	# Paint on the selected source cells is carried onto the new end faces.
	var caps := []
	var face_index := old_faces.size()
	for tile in selected:
		var end_tile: Dictionary = tile.duplicate(true)
		var direction := normal(old_faces[tile.face])*distance/dimensions
		var points := decode(tile.vertices)
		for i in points.size(): points[i] += direction
		end_tile.vertices = encode(points,Vector3.ONE)
		end_tile.face = face_index+1
		caps.append(end_tile)
		face_index += tile.vertices.size()+2
	var original_patches: Array = item.get("tiles",[]).duplicate(true)
	paint(item,selected,"",true)
	item.extensions = extensions
	if distance < 0:
		for extension in extensions.slice(extensions.size()-selected.size()):
			var kept := []
			for patch in item.get("tiles",[]):
				for polygon in subtract_volume(decode(patch.vertices),EXTENSIONS.faces(extension,Vector3.ONE)):
					var copy: Dictionary = patch.duplicate(true)
					copy.vertices = encode(polygon,Vector3.ONE)
					kept.append(copy)
			item.tiles = kept
	for i in selected.size():
		for patch in original_patches:
			if patch.face != selected[i].face: continue
			var intersection := decode(patch.vertices)
			var cutter := decode(selected[i].vertices)
			var n := normal(cutter)
			for edge_index in cutter.size():
				var a := cutter[edge_index]
				var edge := cutter[(edge_index+1)%cutter.size()]-a
				var outward := edge.cross(n).normalized()
				intersection = clip(intersection,outward,outward.dot(a))
			if area(intersection) <= 0.0000001: continue
			var direction := normal(old_faces[selected[i].face])*distance/dimensions
			for v in intersection.size(): intersection[v] += direction
			var migrated: Dictionary = patch.duplicate(true)
			migrated.vertices = encode(intersection,Vector3.ONE)
			migrated.face = caps[i].face
			item.tiles.append(migrated)
	return true

static func extrusion_caps(item: Dictionary, selected: Array, distance: float) -> Array:
	var result := []
	var polygons := faces(item)
	var next_face := polygons.size()
	var dimensions := vector(item.size)
	for tile in selected:
		var cap: Dictionary = tile.duplicate(true)
		var offset := normal(polygons[tile.face])*distance/dimensions
		var points := decode(tile.vertices)
		for i in points.size(): points[i] += offset
		cap.vertices = encode(points,Vector3.ONE)
		cap.face = next_face+1
		cap.key = "cap:%d:%s" % [cap.face,tile.key]
		result.append(cap)
		next_face += tile.vertices.size()+2
	return result

static func in_convex(point: Vector3, polygons: Array) -> bool:
	for polygon in polygons:
		if normal(polygon).dot(point-polygon[0]) > 0.000001: return false
	return true
static func solid_at(item: Dictionary, point: Vector3) -> bool:
	var inside := in_convex(point,faces(item,false))
	for extension in item.get("extensions",[]):
		var in_extension := in_convex(point,EXTENSIONS.faces(extension,vector(item.size)))
		if extension.get("operation","union") == "subtract": inside = inside and not in_extension
		else: inside = inside or in_extension
	return inside
static func boundary_hit(item: Dictionary, point: Vector3, outward: Vector3) -> bool:
	if item.get("extensions",[]).is_empty(): return true
	return solid_at(item,point-outward*0.0001) and not solid_at(item,point+outward*0.0001)
static func visible_caps(item: Dictionary, caps: Array) -> Array:
	var result := []
	for cap in caps:
		var polygon := decode(cap.vertices,vector(item.size))
		var midpoint := Vector3.ZERO
		for point in polygon: midpoint += point/polygon.size()
		if boundary_hit(item,midpoint,face_normal(item,int(cap.face))): result.append(cap)
	return result

static func subtract_volume(subject: PackedVector3Array, planes: Array) -> Array:
	var result := []
	var remaining := subject
	for face in planes:
		var n := normal(face)
		var boundary: float = n.dot(face[0])
		var outside := clip(remaining,n,boundary,false)
		if area(outside) > 0.0000001: result.append(outside)
		remaining = clip(remaining,n,boundary)
		if area(remaining) < 0.0000001: break
	return result
