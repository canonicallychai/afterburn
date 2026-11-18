extends RefCounted
## Convex prisms are unioned into their original CSG object, including collision.
const SHADER = preload("res://scripts/maps/extension_surface.gdshader")
static func vector(value: Array) -> Vector3:
	return Vector3(value[0],value[1],value[2])
static func polygon(values: Array, dimensions: Vector3) -> PackedVector3Array:
	var result := PackedVector3Array()
	for value in values: result.append(vector(value)*dimensions)
	return result
static func normal(points: PackedVector3Array) -> Vector3:
	var sum := Vector3.ZERO
	for i in range(1,points.size()-1): sum += (points[i]-points[0]).cross(points[i+1]-points[0])
	return sum.normalized()
static func faces(extension: Dictionary, dimensions: Vector3) -> Array:
	var bottom := polygon(extension.base,dimensions)
	var offset := vector(extension.offset)*dimensions
	var top := PackedVector3Array()
	var center := Vector3.ZERO
	for point in bottom:
		top.append(point+offset)
		center += (point+offset/2)/bottom.size()
	var result: Array = [bottom,top]
	for i in bottom.size():
		var j := (i+1)%bottom.size()
		result.append(PackedVector3Array([bottom[i],bottom[j],top[j],top[i]]))
	for face in result:
		var midpoint := Vector3.ZERO
		for point in face: midpoint += point/face.size()
		if normal(face).dot(midpoint-center) < 0: face.reverse()
	return result
static func mesh(polygons: Array) -> ArrayMesh:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for face in polygons:
		var n := normal(face)
		for i in range(1,face.size()-1):
			# Godot front faces use clockwise winding; normals point out of the solid.
			for index in [0,i+1,i]:
				vertices.append(face[index])
				normals.append(n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return result
static func attach(node: Node3D, item: Dictionary, color: Color) -> void:
	var dimensions := vector(item.size)
	for extension in item.get("extensions",[]):
		var polygons := faces(extension,dimensions)
		var solid := CSGMesh3D.new()
		solid.name = "Extension"
		solid.operation = CSGShape3D.OPERATION_SUBTRACTION if extension.get("operation","union") == "subtract" else CSGShape3D.OPERATION_UNION
		solid.mesh = mesh(polygons)
		var surface := ShaderMaterial.new()
		surface.shader = SHADER
		surface.set_shader_parameter("base_color",color)
		var planes := PackedVector4Array()
		for face in polygons:
			var n := normal(face)
			planes.append(Vector4(n.x,n.y,n.z,n.dot(face[0])))
		var count := planes.size()
		while planes.size() < 18: planes.append(Vector4.ZERO)
		surface.set_shader_parameter("planes",planes)
		surface.set_shader_parameter("plane_count",count)
		solid.material = surface
		node.add_child(solid)
static func valid(data: Variant) -> bool:
	if not data is Array or data.size() > 256: return false
	for extension in data:
		if not extension is Dictionary: return false
		if not extension.get("operation","union") in ["union","subtract"]: return false
		var base = extension.get("base")
		var offset = extension.get("offset")
		if not base is Array or base.size() < 3 or base.size() > 16: return false
		if not offset is Array or offset.size() != 3: return false
		var values: Array = base.duplicate()
		values.append(offset)
		for value in values:
			if not value is Array or value.size() != 3: return false
			for coordinate in value:
				if not coordinate is float and not coordinate is int: return false
				if not is_finite(coordinate) or absf(coordinate) > 4000: return false
		var points := polygon(base,Vector3.ONE)
		if normal(points).length_squared() < 0.5 or vector(offset).length_squared() < 0.00000001: return false
	return true
