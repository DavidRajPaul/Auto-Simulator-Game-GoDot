"""Second bake step: merge the rigged parts into one mesh with 4 surfaces for the game.
Surfaces: 0 textured body, 1 solid parts (vertex colour), 2 glass, 3 mirror glass.
UV2.x = part / colour role, UV2.y = motion group (see AutoRickshawModel.gd).
Mesh space matches the old model: centimetres, front +Z, node turned 180 deg and scaled 0.01."""
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix

args = sys.argv[sys.argv.index("--") + 1:]
blend, out = args[0], args[1]
bpy.ops.wm.open_mainfile(filepath=blend)
sc = bpy.context.scene
for o in list(sc.objects):
    if o.name.startswith("Demo"):
        bpy.data.objects.remove(o)

def add_box(name, c, s, hexmat):
    hx, hy, hz = s[0]/2, s[1]/2, s[2]/2
    v = [Vector(c) + Vector((x, y, z)) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
    f = [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    me = bpy.data.meshes.new(name); me.from_pydata(v, [], f)
    bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(me); bm.free()
    me.materials.append(bpy.data.materials[hexmat])
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); return o

# a mark on the throttle grip so its twist can be seen, and speedometer ticks
add_box("Grip_R_mark", (0.22, 0.645, 1.136), (0.07, 0.008, 0.008), "chrome")
for i in range(9):
    a = -2.2 + 4.4*i/8
    add_box("SpeedoTick%d" % i, (-0.03 + 0.030*math.sin(a), 0.6755, 1.155 + 0.030*math.cos(a)), (0.004, 0.002, 0.006), "chrome")
# needle: points up at rest, turned by the shader
nd = bpy.data.objects.get("Needle")
if nd:
    bpy.data.objects.remove(nd)
add_box("Needle", (-0.03, 0.672, 1.169), (0.004, 0.003, 0.030), "lamp_red")
# brake pedal under the driver's right foot (pivots at its front edge)
add_box("BrakePedal", (0.165, 0.615, 0.362), (0.085, 0.125, 0.016), "chrome")
for i in range(4):
    add_box("BrakePedal_rib%d" % i, (0.165, 0.57+0.03*i, 0.372), (0.085, 0.008, 0.006), "rubber")
# dark holes round each rim, so the spin can be seen
for tag, y, faces in (("F", 1.097, (-0.049, 0.058)), ("R", -0.856, (-0.602, 0.602))):
    for j, x in enumerate(faces):
        for i in range(5):
            a = 2*math.pi*i/5
            add_box("WheelMark%s%d_%d" % (tag, j, i), (x, y + 0.068*math.sin(a), 0.205 + 0.068*math.cos(a)), (0.006, 0.028, 0.028), "rubber")
# mirror glass, facing back at the driver
def quad(name, pts, m):
    me = bpy.data.meshes.new(name); me.from_pydata(pts, [], [(0,1,2,3)])
    uv = me.uv_layers.new()
    for i, c in enumerate([(0,0),(1,0),(1,1),(0,1)]): uv.data[i].uv = c
    me.materials.append(m)
    o = bpy.data.objects.new(name, me); sc.collection.objects.link(o); return o
mm = bpy.data.materials.new("mirror")
bpy.context.view_layer.update()
shell = bpy.data.objects["Body_Shell"]
smw = shell.matrix_world
for sx, part in ((-1, 1), (1, 2)):
    near = [smw @ p.center for p in shell.data.polygons
            if sx*(smw @ p.center).x > 0.525 and 1.30 < (smw @ p.center).z < 1.53 and 0.50 < (smw @ p.center).y < 0.80]
    if near:
        lo = [min(p[i] for p in near) for i in range(3)]; hi = [max(p[i] for p in near) for i in range(3)]
        cx, cz, y = (lo[0]+hi[0])/2, (lo[2]+hi[2])/2, lo[1]-0.004
        w, h = (hi[0]-lo[0])*0.40, (hi[2]-lo[2])*0.40
        print("MIRROR", part, round(cx,3), round(y,3), round(cz,3), round(w,3), round(h,3))
        q = quad("MirrorGlass_%d" % part, [(cx-w, y, cz-h), (cx+w, y, cz-h), (cx+w, y, cz+h), (cx-w, y, cz+h)], mm)

# lamps and plates stand proud of the (slightly wavy) body so they never flicker through it
for o in sc.objects:
    if o.type == "MESH" and o.name.startswith(("Lamp_", "Plate_")):
        ys = [(o.matrix_world @ v.co).y for v in o.data.vertices]
        o.matrix_world = Matrix.Translation((0, 0.018 if sum(ys) > 0 else -0.018, 0)) @ o.matrix_world
bpy.context.view_layer.update()

# roles and motions by object name
def classify(o):
    n = o.name
    chain = []
    p = o
    while p:
        chain.append(p.name); p = p.parent
    motion = 0
    if "Steer" in chain or n.startswith(("Grip_", "GripEnd_", "Needle", "SpeedoTick", "Grip_R_mark")): motion = 1
    if "Wheel_F" in chain: motion = 2
    if n in ("Grip_R", "GripEnd_R", "Grip_R_mark"): motion = 3
    if n == "Needle": motion = 4
    if n.startswith("WheelMarkF"): motion = 2
    if n.startswith("WheelMarkR"): motion = 5
    if "Wheel_RL" in chain or "Wheel_RR" in chain: motion = 5
    if n.startswith("BrakePedal"): motion = 6
    if n.startswith("Wiper"): motion = 7
    role = 0
    if n.startswith(("FrontMudguard",)) or n == "Surround": role = 10
    elif n.startswith(("Rim_",)): role = 11
    elif n.startswith(("Tyre_",)): role = 12
    elif n.startswith("Lamp_Head"): role = 30
    elif n.startswith("Lamp_Tail"): role = 31
    elif n.startswith(("Lamp_IndFL", "Lamp_IndRL")): role = 32
    elif n.startswith(("Lamp_IndFR", "Lamp_IndRR")): role = 33
    elif n.startswith("Glass_Wind"): role = 3
    elif n.startswith("MirrorGlass_"): role = int(n[-1])
    elif n.startswith("MeterDigits"): role = 40
    elif n == "Needle" or n.startswith("SpeedoTick"): role = 41
    mat_name = o.data.materials[0].name if o.data.materials else ""
    if n.startswith("Wall_"): role = 13
    if n == "SpeedoFace": role = 42
    elif motion in (1, 3) and role == 0:  # handlebar finishes, drawn procedurally by the shader
        role = {"chrome": 50, "rubber": 51, "black": 52}.get(mat_name, 0)
    return role, motion

def colour_of(m):
    b = m.node_tree.nodes.get("Principled BSDF") if m.use_nodes else None
    return tuple(b.inputs["Base Color"].default_value[:3]) if b else (0.5, 0.5, 0.5)

tex_mat = shell.data.materials[0]
surf = {k: {"v": [], "n": [], "uv": [], "uv2": [], "col": [], "f": []} for k in range(4)}
dg = bpy.context.evaluated_depsgraph_get()
for o in list(sc.objects):
    if o.type != "MESH":
        continue
    ev = o.evaluated_get(dg); me = ev.to_mesh(); me.calc_loop_triangles()
    mw = o.matrix_world; nm = mw.to_3x3().inverted_safe().transposed()
    uvl = me.uv_layers.active
    cn = me.corner_normals
    role, motion = classify(o)
    for t in me.loop_triangles:
        m = me.materials[t.material_index]
        if o.name == "Body_Shell" and m.name == tex_mat.name: s = 0
        elif m.name == "mirror": s = 3
        elif m.name.startswith("glass"): s = 2
        else: s = 1
        r = role
        if o.name == "Body_Shell":
            c = mw @ me.polygons[t.polygon_index].center
            r = 0
            if abs(c.x) > 0.525 and 1.30 < c.z < 1.53 and 0.50 < c.y < 0.80: r = 1 if c.x < 0 else 2
            for sx in (-1, 1):
                if c.y > 0.9 and math.hypot(c.x - sx*0.329, c.z - 0.83) < 0.075: r = 5
        d = surf[s]
        base = len(d["v"])
        col = colour_of(m) if s == 1 else (1, 1, 1)
        for li, vi in zip(t.loops, t.vertices):
            d["v"].append(mw @ me.vertices[vi].co)
            d["n"].append((nm @ Vector(cn[li].vector)).normalized())
            d["uv"].append(tuple(uvl.data[li].uv) if uvl else (0.0, 0.0))
            d["uv2"].append((float(r), 1.0 - float(motion)))
            d["col"].append((*col, 1.0))
        d["f"].append((base, base+1, base+2))
    ev.to_mesh_clear()

# one object, mesh space = cm with front toward glTF +Z
to_mesh = Matrix.Scale(100, 4) @ Matrix.Rotation(math.pi, 4, "Z")
to_dir = Matrix.Rotation(math.pi, 3, "Z")
verts, faces, mats_of_face, uv, uv2, col, nor = [], [], [], [], [], [], []
glass = bpy.data.materials.new("auto_glass_m"); glass.use_nodes = True
b = glass.node_tree.nodes["Principled BSDF"]
b.inputs["Base Color"].default_value = (0.03, 0.05, 0.06, 1); b.inputs["Alpha"].default_value = 0.22
b.inputs["Roughness"].default_value = 0.08; glass.surface_render_method = "BLENDED"
solid = bpy.data.materials.new("auto_solid"); solid.use_nodes = True
nt = solid.node_tree; vc = nt.nodes.new("ShaderNodeVertexColor"); vc.layer_name = "Col"
nt.links.new(vc.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])
mirror = bpy.data.materials.new("auto_mirror"); mirror.use_nodes = True
mirror.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = 1.0
mirror.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.05
tex_mat.name = "auto_body_tex"
mats = [tex_mat, solid, glass, mirror]
for s in range(4):
    d = surf[s]; base = len(verts)
    verts += [to_mesh @ v for v in d["v"]]; nor += [to_dir @ n for n in d["n"]]
    uv += d["uv"]; uv2 += d["uv2"]; col += d["col"]
    faces += [tuple(i + base for i in f) for f in d["f"]]; mats_of_face += [s]*len(d["f"])
    print("SURFACE", s, "tris", len(d["f"]))
me = bpy.data.meshes.new("AutoBody"); me.from_pydata(verts, [], faces)
for m in mats: me.materials.append(m)
for i, p in enumerate(me.polygons): p.material_index = mats_of_face[i]; p.use_smooth = True
a = me.uv_layers.new(name="UVMap"); b2 = me.uv_layers.new(name="UV2")
for i, l in enumerate(me.loops):
    a.data[i].uv = uv[l.vertex_index]; b2.data[i].uv = uv2[l.vertex_index]
ca = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
for i, l in enumerate(me.loops): ca.data[i].color = col[l.vertex_index]
me.normals_split_custom_set_from_vertices(nor)
for o in list(sc.objects): bpy.data.objects.remove(o)
o = bpy.data.objects.new("AutoBody", me); sc.collection.objects.link(o)
o.scale = (0.01, 0.01, 0.01); o.rotation_euler = (0, 0, math.pi)
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_yup=True, export_image_format="JPEG",
                          export_jpeg_quality=85, export_vertex_color="ACTIVE", export_all_vertex_colors=True)
print("TOTAL", len(faces))
