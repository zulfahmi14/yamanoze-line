class_name MeshKit
extends RefCounted
## Small procedural-mesh toolkit: smooth lofted bodies, materials, simple shapes.

static var _mat_cache := {}
static var _tex_cache := {}


static func tex(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		_tex_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex_cache[path]


## Shared materials (so the same color is one material = fewer draw-state changes on mobile).
static func mat(c: Color, rough := 0.85, metal := 0.0, texture_path := "", uv_scale := Vector3.ONE,
		triplanar := false) -> StandardMaterial3D:
	var key := "%s|%.2f|%.2f|%s|%s|%s" % [c.to_html(), rough, metal, texture_path, uv_scale, triplanar]
	if _mat_cache.has(key):
		return _mat_cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if texture_path != "":
		m.albedo_texture = tex(texture_path)
		m.uv1_scale = uv_scale
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if triplanar:
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
	_mat_cache[key] = m
	return m


static func emissive(c: Color, energy := 1.0, texture: Texture2D = null) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	if texture:
		m.albedo_texture = texture
		m.emission_texture = texture
		m.albedo_color = Color.WHITE
		m.emission = Color.WHITE
	return m


static func clear_cache() -> void:
	_mat_cache.clear()


## Loft: smooth closed body through elliptical sections.
## sections: Array of Vector4(y, radius_x, radius_z, z_offset). Bottom to top.
static func loft(sections: Array, segments := 16, cap_bottom := true, cap_top := true) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for s in sections:
		var ring: Array[Vector3] = []
		for i in segments:
			var a := TAU * i / segments
			ring.append(Vector3(cos(a) * s.y, s.x, sin(a) * s.z + s.w))
		rings.append(ring)
	for r in rings.size() - 1:
		var lo: Array = rings[r]
		var hi: Array = rings[r + 1]
		for i in segments:
			var j := (i + 1) % segments
			st.add_vertex(lo[i]); st.add_vertex(hi[j]); st.add_vertex(hi[i])
			st.add_vertex(lo[i]); st.add_vertex(lo[j]); st.add_vertex(hi[j])
	if cap_bottom:
		var ring0: Array = rings[0]
		var c0 := Vector3(0, sections[0].x, sections[0].w)
		for i in segments:
			st.add_vertex(c0); st.add_vertex(ring0[(i + 1) % segments]); st.add_vertex(ring0[i])
	if cap_top:
		var ringn: Array = rings[rings.size() - 1]
		var last: Vector4 = sections[sections.size() - 1]
		var cn := Vector3(0, last.x, last.w)
		for i in segments:
			st.add_vertex(cn); st.add_vertex(ringn[i]); st.add_vertex(ringn[(i + 1) % segments])
	st.generate_normals()
	return st.commit()


static func sphere(r: float, segs := 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = segs
	s.rings = maxi(4, segs / 2)
	return s


static func cyl(r_bottom: float, r_top: float, h: float, segs := 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = r_bottom
	c.top_radius = r_top
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	return c


static func box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func add(parent: Node3D, mesh: Mesh, material: Material, pos := Vector3.ZERO,
		rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


## Gable roof (triangular prism) of width w (x), depth d (z), height h, sitting on y=0.
static func gable_roof(w: float, d: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var hd := d * 0.5
	var a := Vector3(-hw, 0, -hd)
	var b := Vector3(hw, 0, -hd)
	var c := Vector3(0, h, -hd)
	var a2 := Vector3(-hw, 0, hd)
	var b2 := Vector3(hw, 0, hd)
	var c2 := Vector3(0, h, hd)
	for tri in [[a, c, b], [a2, b2, c2], [a, a2, c2], [a, c2, c], [b, c, c2], [b, c2, b2]]:
		# Godot front faces are clockwise: emit each triangle reversed
		st.add_vertex(tri[0]); st.add_vertex(tri[2]); st.add_vertex(tri[1])
	st.generate_normals()
	return st.commit()
