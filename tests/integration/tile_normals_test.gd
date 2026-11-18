extends SceneTree
const DOC = preload("res://scripts/maps/map_document.gd")
var failures := 0
func check(ok: bool, text: String) -> void:
	if not ok:
		push_error(text)
		failures += 1
func _initialize() -> void: run.call_deferred()
func clockwise_normals(mesh: ArrayMesh) -> bool:
	for surface in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(surface)
		var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var count := indices.size() if not indices.is_empty() else vertices.size()
		for triangle in range(0,count,3):
			var a: int = indices[triangle] if not indices.is_empty() else triangle
			var b: int = indices[triangle+1] if not indices.is_empty() else triangle+1
			var c: int = indices[triangle+2] if not indices.is_empty() else triangle+2
			var winding := (vertices[b]-vertices[a]).cross(vertices[c]-vertices[a])
			if winding.length_squared() < 0.00000001: continue
			if winding.normalized().dot(normals[a].normalized()) > -0.99: return false
	return true
func run() -> void:
	var cube := DOC.piece("cube",Vector3.ZERO,Vector3(2,2,2))
	var ramp := DOC.piece("ramp",Vector3.ZERO,Vector3(6,3,4),35)
	ramp.pitch = 20
	var edited := cube.duplicate(true)
	var tile := DOC.TILES.pick([edited],Vector3(0.25,0.25,4),Vector3.FORWARD,0.5)
	DOC.TILES.extrude(edited,[tile],0.5)
	var cap := DOC.TILES.pick([edited],Vector3(0.25,0.25,4),Vector3.FORWARD,0.5)
	DOC.TILES.extrude(edited,[cap],-0.2)
	for item in [cube,ramp,edited]:
		item.tiles = []
		var faces := DOC.TILES.faces(item)
		for face in faces.size():
			var polygon: PackedVector3Array = faces[face].duplicate()
			# Old saved paint can contain either polygon order; the face owns its normal.
			if face % 2 == 0: polygon.reverse()
			item.tiles.append({"face":face,"vertices":DOC.TILES.encode(polygon,DOC.vector(item.size)),"color":"3984ff","step":0.5})
		var map := DOC.build([item],true)
		root.add_child(map)
		for i in 3: await process_frame
		var solid = map.get_node("Geometry").get_child(0)
		var painted := 0
		for child in solid.get_children():
			if child is MeshInstance3D:
				painted += 1
				check(clockwise_normals(child.mesh),"Paint triangle winding agrees with outward normal: " + item.type)
		check(painted > 0,"Painted faces were exercised")
		var baked: Array = solid.get_meshes()
		if baked.size() > 1: check(clockwise_normals(baked[1]),"Boolean geometry keeps correct front-face normals")
		map.queue_free()
		await process_frame
	print("Tile normal failures: ",failures)
	quit(1 if failures else 0)
