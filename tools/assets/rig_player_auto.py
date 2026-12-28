
import bpy, bmesh, math, sys
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
OUT="/home/claude/autov2/out"
bpy.ops.wm.read_factory_settings(use_empty=True)
COL=bpy.context.scene.collection
bpy.ops.import_scene.gltf(filepath="/home/claude/autov2/in/src.glb")
src=[o for o in bpy.context.scene.objects if o.type=="MESH"][0]
src.data.transform(Matrix.Rotation(-math.pi/2,4,"Z") @ Matrix.Scale(2.65,4) @ src.matrix_world)
src.matrix_world=Matrix.Identity(4); src.name="Body_Shell"; src.data.name="Body_Shell"
def mat(name, hexc, rough=0.5, metal=0.0, alpha=1.0, emit=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    srgb = [int(hexc[i:i+2], 16) / 255 for i in (0, 2, 4)]
    lin = [c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in srgb]
    b.inputs["Base Color"].default_value = (*lin, 1)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    b.inputs["Alpha"].default_value = alpha
    if emit:
        b.inputs["Emission Color"].default_value = (*lin, 1)
        b.inputs["Emission Strength"].default_value = emit
    return m

PAINT = mat("paint", "F6BE0A", 0.32)
BLACK = mat("black", "151517", 0.45)
CANVAS = mat("canvas", "1D1D20", 0.9)
CHROME = mat("chrome", "C9CCD1", 0.25, 0.9)
RUBBER = mat("rubber", "0E0E10", 0.85)
RIM = mat("rim", "B9BCC2", 0.35, 0.8)
SEAT = mat("seat", "7A1F22", 0.55)
FLOOR = mat("floor", "55575C", 0.6, 0.4)
GLASS = mat("glass", "A9C6D8", 0.05, 0.0, 0.18)
LAMP = mat("lamp_white", "FFF6DA", 0.2, emit=0.25)
AMBER = mat("lamp_amber", "FF8A00", 0.25, emit=0.25)
RED = mat("lamp_red", "C81414", 0.25, emit=0.25)
PLATE = mat("plate", "F7D21A", 0.5)

def obj(name, verts, faces, m, parent=None, bevel=0.0, smooth=False, seg=1):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    bm = bmesh.new(); bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me); bm.free()
    me.materials.append(m)
    o = bpy.data.objects.new(name, me); COL.objects.link(o)
    if bevel:
        md = o.modifiers.new("b", "BEVEL"); md.width = bevel; md.segments = seg
        md.limit_method = "ANGLE"; md.angle_limit = math.radians(35)
    if smooth:
        for p in me.polygons: p.use_smooth = True
        me.set_sharp_from_angle(angle=math.radians(40))
    if parent: attach(o, parent)
    return o

def attach(o, parent):
    bpy.context.view_layer.update()
    o.parent = parent; o.matrix_parent_inverse = parent.matrix_world.inverted()

def empty(name, loc, parent=None):
    o = bpy.data.objects.new(name, None); COL.objects.link(o); o.location = loc
    if parent: attach(o, parent)
    return o

def box(name, c, s, m, parent=None, bevel=0.012, rx=0.0, ry=0.0, rz=0.0):
    hx, hy, hz = s[0]/2, s[1]/2, s[2]/2
    R = Matrix.Rotation(rz, 3, "Z") @ Matrix.Rotation(ry, 3, "Y") @ Matrix.Rotation(rx, 3, "X")
    v = [Vector(c) + R @ Vector((x, y, z)) for x in (-hx, hx) for y in (-hy, hy) for z in (-hz, hz)]
    f = [(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)]
    return obj(name, v, f, m, parent, bevel)

def prism(name, yz, x0, x1, m, parent=None, bevel=0.015):
    n = len(yz)
    v = [(x0, y, z) for y, z in yz] + [(x1, y, z) for y, z in yz]
    f = [tuple(range(n)), tuple(range(2*n-1, n-1, -1))]
    f += [(i, (i+1) % n, (i+1) % n + n, i + n) for i in range(n)]
    return obj(name, v, f, m, parent, bevel)

def tube(name, pts, r, m, parent=None, sides=8, cap=True):
    pts = [Vector(p) for p in pts]
    v, f = [], []
    ref = None
    for i, p in enumerate(pts):
        d = ((pts[min(i+1, len(pts)-1)] - p).normalized() + (p - pts[max(i-1, 0)]).normalized()).normalized()
        a = d.orthogonal().normalized() if ref is None else (ref - d * ref.dot(d)).normalized()
        ref = a; b = d.cross(a)
        for k in range(sides):
            t = math.tau * k / sides
            v.append(p + (a * math.cos(t) + b * math.sin(t)) * r)
    for i in range(len(pts)-1):
        for k in range(sides):
            f.append((i*sides+k, i*sides+(k+1) % sides, (i+1)*sides+(k+1) % sides, (i+1)*sides+k))
    if cap:
        f.append(tuple(range(sides))); f.append(tuple(range((len(pts)-1)*sides, len(pts)*sides)))
    return obj(name, v, f, m, parent, smooth=True)

def lathe(name, profile, m, center, parent=None, sides=20, axis="X"):
    """profile: list of (offset along axis, radius)."""
    v, f = [], []
    cx, cy, cz = center
    n = len(profile)
    for k in range(sides):
        t = math.tau * k / sides
        c, s = math.cos(t), math.sin(t)
        for a, r in profile:
            v.append((cx + a, cy + r*c, cz + r*s) if axis == "X" else (cx + r*c, cy + a, cz + r*s))
    for k in range(sides):
        j = (k+1) % sides
        for i in range(n-1):
            f.append((k*n+i, j*n+i, j*n+i+1, k*n+i+1))
    return obj(name, v, f, m, parent, smooth=True)

def loft(name, rings, m, parent=None, cap=True, bevel=0.0, smooth=True):
    n = len(rings[0]); v = [p for r in rings for p in r]; f = []
    for i in range(len(rings)-1):
        for k in range(n):
            f.append((i*n+k, i*n+(k+1) % n, (i+1)*n+(k+1) % n, (i+1)*n+k))
    if cap:
        f.append(tuple(range(n))); f.append(tuple(range((len(rings)-1)*n, len(rings)*n)))
    return obj(name, v, f, m, parent, bevel, smooth)

def disc(name, c, r, depth, m, parent=None, sides=14, axis="Y"):
    h = depth/2
    return lathe(name, [(-h, 0.001), (-h, r*0.92), (-h*0.4, r), (h*0.4, r), (h, r*0.92), (h, 0.001)], m, c, parent, sides, axis)


RUBBER_=RUBBER
PAINT=mat("paint","E9A11C",0.45)
# texture at each face, for picking out glass
base=[i for i in bpy.data.images if "basecolor" in i.name][0]
W,H=base.size; px=list(base.pixels)
def colour(uv):
    x=int((uv.x%1)*(W-1)); y=int((uv.y%1)*(H-1)); i=(y*W+x)*4
    return px[i],px[i+1],px[i+2]
me=src.data
glass_i=len(me.materials); me.materials.append(GLASS)
dark_i=len(me.materials); me.materials.append(mat("inner","1B1B1E",0.8))
def interp(z, pts):
    if z>=pts[0][0]: return pts[0][1]
    for (z0,y0),(z1,y1) in zip(pts,pts[1:]):
        if z>=z1: return y0+(y1-y0)*(z0-z)/(z0-z1)
    return pts[-1][1]
# boundary between the nose cowl and the steering front end (mudguard, fork, wheel)
front_edge=[(0.56,1.14),(0.50,1.04),(0.29,0.89),(0.0,0.80)]
def is_front(c): return abs(c.x)<0.19 and c.z<0.56 and c.y>interp(c.z,front_edge)
def is_rear_wheel(c): return 0.445<abs(c.x)<0.64 and math.hypot(c.y+0.856,c.z-0.224)<0.232 and c.z<0.50
bvh0=BVHTree.FromObject(src,bpy.context.evaluated_depsgraph_get())
def wy(z):
    h=bvh0.ray_cast(Vector((0.14,3,z)),Vector((0,-1,0)))[0]
    return h.y
WY0,WY1=wy(1.14),wy(1.52)
print("windscreen y",round(WY0,3),round(WY1,3))
bm=bmesh.new(); bm.from_mesh(me); uvl=bm.loops.layers.uv.verify(); bm.faces.ensure_lookup_table(); bm.normal_update()
drop=[]; counts={"glass":0,"inner":0}
for f in bm.faces:
    c=f.calc_center_median()
    if is_front(c) or is_rear_wheel(c): drop.append(f); continue
    uv=Vector((0,0))
    for l in f.loops: uv+=l[uvl].uv
    r,g,b=colour(uv/len(f.loops))
    if 0.66<c.y<1.18 and 1.085<c.z<1.525 and abs(c.x)<0.445: drop.append(f); counts["glass"]+=1
    elif abs(c.x)>0.455 and 0.48<c.y<0.665 and 0.975<c.z<1.085: drop.append(f); counts["stubs"]=counts.get("stubs",0)+1
    elif 0.66<c.y<1.16 and 1.08<c.z<1.56 and abs(c.x)<0.52 and (max(colour(sum((l[uvl].uv for l in f.loops),Vector((0,0)))/len(f.loops))[:3])>0.42) and (lambda k: max(k)-min(k)<0.2)(colour(sum((l[uvl].uv for l in f.loops),Vector((0,0)))/len(f.loops))):
        f.material_index=dark_i; counts["inner"]+=1
    elif 0.45<c.y<1.02 and 0.36<c.z<1.14 and abs(c.x)<0.56 and (f.normal.y<-0.25 or f.normal.x*c.x<-0.12):
        f.material_index=dark_i; counts["inner"]+=1
print("removed",len(drop),counts)
bmesh.ops.delete(bm,geom=drop,context="FACES"); bm.to_mesh(me); bm.free()

def tri_count(o):
    o.data.calc_loop_triangles(); return len(o.data.loop_triangles)
bpy.context.view_layer.objects.active=src; src.select_set(True)
bpy.ops.mesh.customdata_custom_splitnormals_clear()
before=tri_count(src)
md=src.modifiers.new("d","DECIMATE"); md.ratio=min(1.0,15500/before); md.use_collapse_triangulate=True
bpy.context.view_layer.objects.active=src; bpy.ops.object.modifier_apply(modifier="d")
print("body",before,"->",tri_count(src))
# the decimated window opening is saw-toothed: slice along straight lines, then clear what is inside
bm=bmesh.new(); bm.from_mesh(src.data)
def near(c): return 0.62<c.y<1.22 and 0.98<c.z<1.62 and abs(c.x)<0.54
for co,no in (((0,0,1.075),(0,0,1)),((0,0,1.530),(0,0,1)),((0.446,0,0),(1,0,0)),((-0.446,0,0),(1,0,0))):
    fs=[f for f in bm.faces if near(f.calc_center_median())]
    geom=list({v for f in fs for v in f.verts})+list({e for f in fs for e in f.edges})+fs
    bmesh.ops.bisect_plane(bm,geom=geom,plane_co=co,plane_no=no,dist=1e-5)
gone=[f for f in bm.faces if (lambda c: 0.66<c.y<1.18 and 1.075<c.z<1.530 and abs(c.x)<0.446)(f.calc_center_median())]
bmesh.ops.delete(bm,geom=gone,context="FACES"); bm.to_mesh(src.data); bm.free()
print("window edge cleaned, faces",len(gone))
bpy.context.view_layer.update()
bvh=BVHTree.FromObject(src,bpy.context.evaluated_depsgraph_get())
def surf(x,z,front=True):
    o=Vector((x,3 if front else -3,z)); d=Vector((0,-1 if front else 1,0))
    hit=bvh.ray_cast(o,d)[0]
    return hit.y if hit else (1.0 if front else -1.3)
root=empty("Auto",(0,0,0)); attach(src,root)
body=empty("Body",(0,0,0),root); interior=empty("Interior",(0,0,0),root)
R,FY,RY,TX=0.205,1.097,-0.856,0.543   # 4.00-8 tyre: 41 cm across
RIM_R,TYRE_HALF=0.115,0.052             # 8 inch rim flange, 4 inch section
def wheel(tag, x, y, parent, outer):
    spin = empty("Wheel_" + tag, (x, y, R), parent)
    lathe("Tyre_" + tag, [(-0.032, RIM_R-0.004), (-TYRE_HALF, 0.135), (-TYRE_HALF, 0.176), (-0.034, R), (-0.012, R-0.005),
          (0.012, R-0.005), (0.034, R), (TYRE_HALF, 0.176), (TYRE_HALF, 0.135), (0.032, RIM_R-0.004)], RUBBER, (x, y, R), spin, 24)
    for side in (-1, 1):  # raised sidewall ring: keeps the tyre's outline visible on a dark road
        lathe("Wall_%s%d" % (tag, side+1), [(side*(TYRE_HALF+0.002), 0.158), (side*(TYRE_HALF+0.002), 0.172)][::side], RUBBER, (x, y, R), spin, 24)
    lathe("Rim_" + tag, [(-0.04, 0.001), (-0.04, 0.105), (-0.045, RIM_R), (0.045*outer, RIM_R), (0.04*outer, 0.106),
          (0.012*outer, 0.092), (0.02*outer, 0.055), (0.052*outer, 0.040), (0.056*outer, 0.001)], RIM, (x, y, R), spin, 20)
    for k in range(5):
        t = math.tau*k/5
        disc("Nut_%s%d" % (tag, k), (x + 0.028*outer, y + 0.064*math.cos(t), R + 0.064*math.sin(t)), 0.013, 0.02, CHROME, spin, 6, "X")
    return spin

# ---------------- steering assembly ----------------
BAR = Vector((-0.03, 0.66, 1.110))
HUB = Vector((0.0, FY, R))
steer = empty("Steer", HUB)          # local Z is the column axis: rotate it to steer
steer.rotation_mode="QUATERNION"; steer.rotation_quaternion=(BAR-HUB).normalized().to_track_quat("Z","Y")
attach(steer, root)
wheel("F", 0.0, FY, steer, 1)
for sx in (-1, 1):
    tube("Fork_%d" % sx, [(sx*0.085, FY, R), (sx*0.085, FY-0.05, 0.42), (sx*0.055, FY-0.11, 0.54)], 0.022, BLACK, steer)
    tube("Damper_%d" % sx, [(sx*0.085, FY+0.005, 0.26), (sx*0.085, FY-0.045, 0.41)], 0.032, CHROME, steer)
tube("Column", [(0, FY-0.11, 0.54), BAR + Vector((0, 0.04, -0.09))], 0.034, BLACK, steer)
# front mudguard: arc over the tyre, turns with the wheel
def guard(name, cx, cy, a0, a1, r, halfw, m, parent, n=10, th=0.022):
    rings = []
    for i in range(n+1):
        t = math.radians(a0 + (a1-a0)*i/n); c, s = math.cos(t), math.sin(t)
        def p(x, rr): return (cx + x, cy + rr*c, R + rr*s)
        rings.append([p(-halfw, r-0.02), p(-halfw*0.8, r+th), p(halfw*0.8, r+th), p(halfw, r-0.02), p(halfw*0.7, r), p(-halfw*0.7, r)])
    return loft(name, rings, m, parent)
guard("FrontMudguard", 0, FY, 34, 158, R+0.028, 0.082, PAINT, steer)
for a0 in (38, 66, 94):
    guard("Stripe%d" % a0, 0, FY, a0, a0+11, R+0.0305, 0.084, BLACK, steer, 3)
# handlebar: cast headstock, swept bar, grips, switch pods, speedo, levers
tube("Bar", [(-0.28, 0.645, 1.108), (-0.19, 0.66, 1.110), (-0.09, 0.70, 1.105), (0.03, 0.70, 1.105), (0.13, 0.66, 1.110), (0.22, 0.645, 1.108)], 0.017, CHROME, steer)
box("Headstock", (-0.03, 0.70, 1.100), (0.15, 0.11, 0.085), BLACK, steer, 0.028, rx=0.35)
disc("Speedo", (-0.03, 0.695, 1.155), 0.048, 0.025, CHROME, steer, 16, "Y")
disc("SpeedoFace", (-0.03, 0.680, 1.155), 0.038, 0.006, BLACK, steer, 16, "Y")
box("Needle", (-0.02, 0.674, 1.162), (0.035, 0.004, 0.005), RED, steer, 0, ry=-0.6)
for gx, nm in ((0.22, "R"), (-0.28, "L")):
    s = 1 if gx > 0 else -1
    tube("Grip_" + nm, [(gx - 0.055, 0.645, 1.108), (gx + 0.055, 0.645, 1.108)], 0.027, RUBBER, steer, 10)
    disc("GripEnd_" + nm, (gx + 0.062*s, 0.645, 1.108), 0.029, 0.018, CHROME, steer, 10, "X")
    box("Switch_" + nm, (gx - 0.085*s, 0.652, 1.110), (0.05, 0.06, 0.062), BLACK, steer, 0.012)
    box("Button_" + nm, (gx - 0.085*s, 0.62, 1.125), (0.022, 0.012, 0.018), AMBER if s < 0 else RED, steer, 0.003)
    tube("Lever_" + nm, [(gx - 0.08*s, 0.69, 1.110), (gx - 0.02*s, 0.725, 1.105), (gx + 0.06*s, 0.70, 1.102)], 0.0085, CHROME, steer, 6)


for x,tag in ((-TX,"RL"),(TX,"RR")): wheel(tag,x,RY,root,1 if x>0 else -1)
tube("Axle",[(-0.50,RY,R),(0.50,RY,R)],0.030,BLACK,body)
# lamps: separate nodes so the game can light each one
for sx,t in ((-1,"L"),(1,"R")):
    disc("Lamp_Head_"+t,(sx*0.329,surf(sx*0.329,0.83)+0.004,0.83),0.058,0.02,LAMP,body)
    disc("Lamp_IndF"+t,(sx*0.462,surf(sx*0.462,0.80)+0.004,0.80),0.033,0.022,AMBER,body,10)
    y=surf(sx*0.406,0.662,False)
    disc("Lamp_Tail_"+t,(sx*0.406,y-0.004,0.662),0.052,0.02,RED,body)
    y=surf(sx*0.406,0.755,False)
    disc("Lamp_IndR"+t,(sx*0.406,y-0.006,0.755),0.030,0.022,AMBER,body,10)
WHALF,WZ0,WZ1,WRAD,WRAP=0.440,1.085,1.525,0.095,0.075
def w_(x,z,off=0.0):
    wrap=WRAP*min(1.0,abs(x)/WHALF)**3
    return Vector((x, WY0+(WY1-WY0)*(z-1.14)/0.38+off-0.022-wrap, z))
def outline():
    pts=[]
    def arc(cx,cz,a0):
        for i in range(7):
            t=math.radians(a0+90*i/6); pts.append((cx+WRAD*math.cos(t), cz+WRAD*math.sin(t)))
    def edge(x0,x1,z):
        for i in range(1,12): pts.append((x0+(x1-x0)*i/12, z))
    ix=WHALF-WRAD
    arc(ix,WZ1-WRAD,0); edge(ix,-ix,WZ1); arc(-ix,WZ1-WRAD,90); arc(-ix,WZ0+WRAD,180); edge(-ix,ix,WZ0); arc(ix,WZ0+WRAD,270)
    return pts
def bounds(x):
    d=abs(x)-(WHALF-WRAD)
    cut=0.0 if d<=0 else WRAD-math.sqrt(max(WRAD*WRAD-d*d,0.0))
    return WZ0+cut, WZ1-cut
XS=[-WHALF+2*WHALF*i/24 for i in range(25)]
gv=[]; gf=[]
for x in XS:
    lo,hi=bounds(x)
    for j in range(5): gv.append(w_(x,lo+(hi-lo)*j/4))
for i in range(24):
    for j in range(4):
        k=i*5+j; gf.append((k,k+5,k+6,k+1))
obj("Glass_Wind",gv,gf,GLASS,body)
ol=outline()
tube("WindFrame",[w_(x,z) for x,z in ol+ol[:1]],0.019,RUBBER,body,8,False)
CZ=(WZ0+WZ1)/2
def outer(x,z):
    dx,dz=x,z-CZ
    t=min(0.474/abs(dx) if dx else 9e9, (0.272 if dz>0 else 0.262)/abs(dz) if dz else 9e9)
    return dx*t, CZ+dz*t
def surround(name,top,m):
    v=[]; f=[]
    n=len(ol)
    for i in range(n):
        a,b=ol[i],ol[(i+1)%n]
        if ((a[1]+b[1])/2>WZ1-0.03)!=top: continue
        c,d=outer(*b),outer(*a)
        for off,flip in ((0.010,False),(-0.014,True)):
            k=len(v)
            v+= [w_(a[0],a[1],off), w_(b[0],b[1],off), w_(c[0],c[1],off), w_(d[0],d[1],off)]
            f.append((k,k+1,k+2,k+3) if flip else (k+3,k+2,k+1,k))
    obj(name,v,f,m,body)
surround("Surround",False,PAINT)
surround("SurroundTop",True,BLACK)
tube("WiperArm",[w_(0.02,1.135,0.03),w_(0.17,1.34,0.03)],0.008,BLACK,body,5)
tube("WiperBlade",[w_(0.10,1.24,0.022),w_(0.25,1.43,0.022)],0.011,RUBBER,body,5)
# number plates and custom text spots
def plate(name,y,z,w,h,face,m):
    x=face*w/2
    o=obj(name,[(x,y,z-h/2),(-x,y,z-h/2),(-x,y,z+h/2),(x,y,z+h/2)],[(0,1,2,3)],m,body)
    uv=o.data.uv_layers.new()
    for i,c in enumerate([(0,0),(1,0),(1,1),(0,1)]): uv.data[i].uv=c
    return o
INK=mat("ink","111111",0.6)
def text(name,s,loc,size,face,m=INK):
    cu=bpy.data.curves.new(name,"FONT"); cu.body=s; cu.size=size; cu.align_x="CENTER"; cu.align_y="CENTER"; cu.resolution_u=3
    o=bpy.data.objects.new(name,cu); COL.objects.link(o); o.location=loc
    o.rotation_euler=(math.pi/2,0,math.pi if face>0 else 0); cu.materials.append(m); return o
fy=max(surf(x,0.66) for x in (-0.14,0,0.14))+0.012
plate("Plate_Front",fy,0.66,0.30,0.085,1,PLATE); text("Demo_PlateF","TN 01 AB 1234",(0,fy+0.003,0.66),0.040,1)
ry=min(surf(x,z,False) for x in (-0.17,0,0.17) for z in (0.56,0.66))-0.012
plate("Plate_Rear",ry,0.60,0.36,0.11,-1,PLATE); text("Demo_PlateR","TN 01 AB 1234",(0,ry-0.003,0.60),0.049,-1)
ty=min(surf(x,0.84,False) for x in (-0.3,0,0.3))-0.006
text("Demo_TextRear","NAMMA CHENNAI",(0,ty,0.84),0.075,-1)
empty("Text_Rear",(0,ty,0.84),body); empty("Text_Front",(0,surf(0,0.99)+0.006,0.99),body)
# ---------------- inside ----------------
box("DashPanel",(0,0.80,0.80),(0.86,0.03,0.40),BLACK,interior,0.01)
box("DashTop",(0,0.77,1.00),(0.92,0.12,0.04),BLACK,interior,0.015)
box("GloveBox",(0.27,0.765,0.84),(0.22,0.05,0.14),BLACK,interior,0.018)
box("GloveKnob",(0.27,0.734,0.86),(0.05,0.012,0.014),CHROME,interior,0.003)
tube("MeterStalk",[(-0.36,-0.05,0.98),(-0.36,-0.09,1.04)],0.014,BLACK,interior,6)
box("Meter",(-0.36,-0.095,1.085),(0.14,0.065,0.11),BLACK,interior,0.014)
box("MeterFace",(-0.36,-0.130,1.085),(0.11,0.006,0.078),CHROME,interior,0.002)
# partition and passenger bench
tube("PartitionTop",[(-0.52,-0.05,0.98),(0.52,-0.05,0.98)],0.020,CHROME,interior)
for sx in (-0.50,0.50): tube("PartitionLeg%d"%int(sx*100),[(sx,-0.05,0.36),(sx,-0.05,0.98)],0.017,BLACK,interior,6)
box("PartitionPanel",(0,-0.05,0.60),(0.62,0.025,0.30),BLACK,interior,0.01)
bpy.context.view_layer.update()
dg=bpy.context.evaluated_depsgraph_get(); tris=0
for o in COL.objects:
    if o.type=="MESH" and not o.name.startswith("Demo"):
        m2=o.evaluated_get(dg).to_mesh(); m2.calc_loop_triangles(); tris+=len(m2.loop_triangles); o.evaluated_get(dg).to_mesh_clear()
print("TRIS",tris)
for o in list(COL.objects):
    if o.name.startswith(("Camera","Light")): bpy.data.objects.remove(o)
for im in bpy.data.images:
    if "basecolor" in im.name: im.scale(1024,1024); im.pack()
# one colour texture only: drop normal and roughness maps to save memory
sm=me.materials[0]; nt=sm.node_tree; bsdf=nt.nodes["Principled BSDF"]
for name in ("Normal","Roughness","Metallic"):
    for l in list(bsdf.inputs[name].links): nt.links.remove(l)
bsdf.inputs["Roughness"].default_value=0.45; bsdf.inputs["Metallic"].default_value=0.0
for n in list(nt.nodes):
    if n.type=="TEX_IMAGE" and "basecolor" not in n.image.name: nt.nodes.remove(n)
for im in list(bpy.data.images):
    if ("normal" in im.name or "_rm" in im.name): bpy.data.images.remove(im)
bpy.ops.wm.save_as_mainfile(filepath=OUT+"/auto.blend")

for o in list(COL.objects):
    if o.name.startswith("Demo"): bpy.data.objects.remove(o)
bpy.ops.export_scene.gltf(filepath=OUT+"/namma_auto_rigged.glb",export_format="GLB",export_apply=True,export_image_format="JPEG",export_jpeg_quality=85,export_yup=True)
