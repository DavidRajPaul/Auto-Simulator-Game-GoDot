class_name Sunglasses
extends BoneAttachment3D
## Dark glasses on a person's head, so one officer model reads as two different men. One shared
## mesh and material (one draw call, only at close range).

## Lens centre from the head joint, in the model's own space (+Z front).
const AT: Vector3 = Vector3(0.0, 0.028, 0.117)

static var _mesh: ArrayMesh

## `back` moves them towards the head, for a face flatter than the constable's.
static func attach(model: Node, back: float = 0.0) -> Sunglasses:
	if model == null:
		return null
	var skeletons: Array[Node] = model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return null
	var skeleton: Skeleton3D = skeletons[0] as Skeleton3D
	var head: int = skeleton.find_bone("Head")
	if head < 0:
		return null
	var glasses: Sunglasses = Sunglasses.new()
	glasses.name = "Sunglasses"
	glasses.bone_name = "Head"
	skeleton.add_child(glasses)
	var rest: Transform3D = skeleton.get_bone_global_rest(head)
	var mi: MeshInstance3D = MeshInstance3D.new()
	mi.mesh = glasses_mesh()
	mi.transform = rest.affine_inverse() * Transform3D(Basis.IDENTITY, rest.origin + AT - Vector3(0.0, 0.0, back))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 30.0
	glasses.add_child(mi)
	return glasses

static func glasses_mesh() -> ArrayMesh:
	if _mesh != null:
		return _mesh
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lens: Color = Color(0.015, 0.02, 0.03)
	var frame: Color = Color(0.22, 0.2, 0.16)
	for side: float in [-1.0, 1.0]:
		PhoneProp.slab(st, 0.05, 0.034, 0.003, 0.014, Vector3(side * 0.033, 0.0, 0.0), frame, lens)
		# The arm back to the ear.
		PhoneProp.slab(st, 0.003, 0.004, 0.1, 0.0014, Vector3(side * 0.069, 0.01, -0.05), frame, frame)
		PhoneProp.slab(st, 0.012, 0.004, 0.003, 0.0014, Vector3(side * 0.063, 0.01, 0.0), frame, frame)
	PhoneProp.slab(st, 0.02, 0.0045, 0.003, 0.0014, Vector3(0.0, 0.008, 0.002), frame, frame)
	st.generate_normals()
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.12
	material.metallic = 0.5
	st.set_material(material)
	_mesh = st.commit()
	return _mesh
