"""Build one original modular parotta showcase GLB. Blender 4.x:
blender -b -t 2 --python tools/art/bake_parotta_showcase.py
Axes: Blender +Y is street (Godot -Z). Units metres.
Geometry uses three named groups; map textures assigned in Godot, not duplicated in GLB.
"""
from pathlib import Path
import math, random
import bpy
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/"assets/models/city/shops/parotta_showcase.glb"
random.seed(187)
bpy.ops.object.select_all(action="SELECT"); bpy.ops.object.delete(use_global=False)
NAMES=("steel","iron","paint","roof","plaster","wood","dough","parotta","gravy","leaf","onion","plastic","rubber","cloth","sign","egg")
GROUPS={"Furnishing":[],"Gravy":[],"Tube":[]}
mats={}
for g in GROUPS:
    m=bpy.data.materials.new(g); mats[g]=m

def finish(obj, material, group="Furnishing"):
    # Tile UVs with 8 pixel edge padding. Blender origin is bottom-left.
    k=NAMES.index(material); col=k%4; row=k//4
    if not obj.data.uv_layers: obj.data.uv_layers.new(name="UVMap")
    uv=obj.data.uv_layers.active
    for loop in uv.data:
        u,v=loop.uv
        loop.uv=((col*256+8+max(0,min(1,u))*240)/1024,
                 (1024-(row+1)*256+8+max(0,min(1,v))*240)/1024)
    obj.data.materials.clear(); obj.data.materials.append(mats[group]); GROUPS[group].append(obj)
    return obj

def box(name,loc,size,mat,bevel=.018,rot=0,group="Furnishing"):
    bpy.ops.mesh.primitive_cube_add(size=1,location=loc)
    o=bpy.context.object; o.name=name; o.dimensions=size; o.rotation_euler.z=rot
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if bevel:
        b=o.modifiers.new("Real edge radius","BEVEL"); b.width=bevel; b.segments=2
        bpy.ops.object.modifier_apply(modifier=b.name)
        w=o.modifiers.new("Weighted corners","WEIGHTED_NORMAL"); bpy.ops.object.modifier_apply(modifier=w.name)
    return finish(o,mat,group)

def cyl(name,loc,r,depth,mat,vertices=20,rot=(0,0,0),group="Furnishing"):
    bpy.ops.mesh.primitive_cylinder_add(vertices=vertices,radius=r,depth=depth,location=loc,rotation=rot)
    o=bpy.context.object; o.name=name
    for p in o.data.polygons: p.use_smooth=len(p.vertices)==4
    return finish(o,mat,group)

def ellipsoid(name,loc,scale,mat,segments=16,rings=8,group="Furnishing"):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments,ring_count=rings,location=loc)
    o=bpy.context.object; o.name=name; o.scale=scale
    bpy.ops.object.transform_apply(location=False,rotation=False,scale=True)
    for p in o.data.polygons: p.use_smooth=True
    return finish(o,mat,group)

def rod(name,a,b,r,mat="steel",vertices=12):
    a,b=Vector(a),Vector(b); d=b-a
    o=cyl(name,(a+b)*.5,r,d.length,mat,vertices)
    o.rotation_euler=d.to_track_quat("Z","Y").to_euler()
    return o

def mesh(name,verts,faces,uvs,mat,group="Furnishing",smooth=False):
    m=bpy.data.meshes.new(name); m.from_pydata(verts,[],faces); m.update()
    o=bpy.data.objects.new(name,m); bpy.context.collection.objects.link(o)
    uv=m.uv_layers.new(name="UVMap")
    for p in m.polygons:
        p.use_smooth=smooth
        for j,li in enumerate(p.loop_indices): uv.data[li].uv=uvs[p.index][j]
    return finish(o,mat,group)

def lathe(name,at,profile,mat,segments=32,group="Furnishing",jitter=0):
    """Closed cross-section profile, pairs (radius,z). Profile includes inner wall."""
    verts=[]; faces=[]; uvs=[]
    phase=random.uniform(0,math.tau) if jitter else 0
    for r,z in profile:
        for j in range(segments):
            a=math.tau*j/segments
            wobble=1+jitter*(.6*math.sin(3*a+phase)+.4*math.cos(5*a+1+phase))
            verts.append((at[0]+r*wobble*math.cos(a),at[1]+r*wobble*math.sin(a),at[2]+z + (jitter * .012 * math.sin(4*a+phase) if r > .01 else 0)))
    for i in range(len(profile)-1):
        for j in range(segments):
            jp=(j+1)%segments
            faces.append((i*segments+j,i*segments+jp,(i+1)*segments+jp,(i+1)*segments+j))
            # Top food faces get planar UV so the toasted texture is not pinched into rings.
            if mat in ("parotta","dough","gravy"):
                rad=max(r for r,_ in profile) or 1
                uvs.append([(.5+(verts[k][0]-at[0])/(2*rad),.5+(verts[k][1]-at[1])/(2*rad)) for k in faces[-1]])
            else:
                uvs.append(((j/segments,i/(len(profile)-1)),((j+1)/segments,i/(len(profile)-1)),((j+1)/segments,(i+1)/(len(profile)-1)),(j/segments,(i+1)/(len(profile)-1))))
    return mesh(name,verts,faces,uvs,mat,group,True)

def table(x,y,w,d,z=.88):
    box("rolled steel worktop",(x,y,z),(w,d,.07),"steel",.028)
    for dx in (-w/2+.08,w/2-.08):
        for dy in (-d/2+.08,d/2-.08):
            rod("tubular leg",(x+dx,y+dy,.02),(x+dx,y+dy,z-.03),.023)
    box("lower shelf",(x,y,.27),(w-.12,d-.12,.035),"steel",.01)
    for dx in (-w/2+.09,w/2-.09):
        rod("side brace",(x+dx,y-d/2+.08,.32),(x+dx,y+d/2-.08,.32),.014)

def pot(x,y,z,r=.20,h=.28,open_=True):
    # Bottom + curved outer body + rolled rim + real hollow interior, not a solid capped cylinder.
    lathe("rolled rim salna vessel",(x,y,z),[(0,.012),(.78*r,.012),(.93*r,.04),(r,h*.4),(r,h-.014),(r+.012,h),(r-.009,h+.007),(r-.018,h-.014),(r-.024,.04),(0,.036)],"steel")
    for s in (-1,1):
        a=x+s*r
        rod("handle lower",(a,y-.06,z+h*.69),(a+s*.06,y-.06,z+h*.69),.013)
        rod("handle grip",(a+s*.06,y-.06,z+h*.69),(a+s*.06,y+.06,z+h*.69),.013)
        rod("handle upper",(a+s*.06,y+.06,z+h*.69),(a,y+.06,z+h*.69),.013)
    if open_:
        lathe("salna surface",(x,y,z),[(r-.025,h-.045),(r-.026,h-.052),(0,h-.052)],"gravy",32,"Gravy")
        for i in range(4):
            a=random.uniform(0,math.tau); rr=random.uniform(0,r*.68)
            o=ellipsoid("floating curry leaf",(x+rr*math.cos(a),y+rr*math.sin(a),z+h-.049),(.028,.011,.003),"leaf",10,5)
            o.rotation_euler.z=a
    else:
        lathe("domed lid",(x,y,z+h),[(r+.01,0),(r+.01,.012),(.72*r,.032),(.23*r,.047),(0,.05)],"steel")
        cyl("lid knob",(x,y,z+h+.064),.034,.027,"rubber",16)

def parotta(x,y,z,r=.098,raw=False):
    # Distinct scalloped laminated layers, not a solid coloured puck.
    h=.012 if raw else .020
    profile=[(0,0),(.76*r,0),(r*.96,.004),(r*.98,h*.28),(r*.93,h*.38),(r,h*.5),(r*.94,h*.67),(r*.98,h*.81),(.80*r,h),(.38*r,h*1.05),(0,h*1.02)]
    lathe("laminated parotta",(x,y,z),profile,"dough" if raw else "parotta",28,jitter=.10)
    # One shallow spiral relief strip on the top, tapering and varying radius.
    v=[]; f=[]; uv=[]
    for j in range(57):
        t=j/56; a=t*math.tau*2.5; rr=(.1+.69*t)*r
        for side in (-1,1):
            rad=rr+side*.003
            v.append((x+rad*math.cos(a),y+rad*math.sin(a),z+h*1.055+.0007*math.sin(a*2)))
    for j in range(56):
        q=(2*j,2*j+1,2*j+3,2*j+2); f.append(q)
        uv.append([(.5+(v[k][0]-x)/(2*r),.5+(v[k][1]-y)/(2*r)) for k in q])
    mesh("folded spiral",v,f,uv,"dough" if raw else "parotta",smooth=True)

# Open frontage. Separate steel supports, low back wall and asymmetric roof.
box("raised masonry plinth",(0,0,.045),(3.74,2.80,.09),"plaster",.045)
box("back plaster wall",(0,-1.24,1.12),(3.62,.15,2.15),"plaster",.025)
for x0 in (-1.72,1.72):
    box("painted side kickwall",(x0,-.65,.36),(.11,1.20,.64),"paint",.022)
    for y0 in (-1.12,1.16):
        rod("steel canopy upright",(x0,y0,.08),(x0,y0,2.57+.12*y0),.038,"paint",12)
    rod("side roof rail",(x0,-1.22,2.46),(x0,1.32,2.84),.036,"paint")
    rod("front angle brace",(x0,1.16,2.36),(x0,1.0,2.70),.023,"paint")
rod("front fascia rail",(-1.84,1.32,2.77),(1.84,1.32,2.77),.034,"paint")
rod("back roof rail",(-1.84,-1.3,2.43),(1.84,-1.3,2.43),.034,"paint")
# Corrugated roof: ridges are silhouette geometry, with lower-cost texture microdetail.
verts=[]; faces=[]; uv=[]
for i in range(97):
    xx=-1.94+i*3.88/96
    ridge=.023*math.cos(i*math.pi/2)
    for yy in (-1.46,1.55): verts.append((xx,yy,2.64+.13*yy+ridge))
for i in range(96):
    faces.append((2*i,2*i+2,2*i+3,2*i+1)); uv.append(((i/96,0),((i+1)/96,0),((i+1)/96,1),(i/96,1)))
# Give the sheet an underside and folded edges so it cannot disappear from below.
base=len(verts)
top=verts[:]
verts.extend([(a,b,c-.015) for a,b,c in top])
faces.extend([tuple(base+k for k in reversed(q)) for q in faces[:]])
uv.extend([tuple(reversed(q)) for q in uv[:]])
for i in range(96):
    for edge in (0,1):
        a=2*i+edge; b=2*(i+1)+edge
        faces.append((a,b,b+base,a+base) if edge==0 else (b,a,a+base,b+base))
        uv.append(((0,0),(1,0),(1,1),(0,1)))
mesh("sloped corrugated roof",verts,faces,uv,"roof",smooth=True)
# Curved fascia board, separate trim and sign. Road-facing Tamil only.
box("fascia backing",(0,1.37,2.52),(3.25,.095,.43),"paint",.067)
box("sign frame",(0,1.425,2.52),(2.98,.022,.37),"wood",.035)
mesh("Tamil sign",[(-1.44,1.44,2.36),(1.44,1.44,2.36),(1.44,1.44,2.68),(-1.44,1.44,2.68)],[(3,2,1,0)],[((1,1),(0,1),(0,0),(1,0))],"sign")
# Fluorescent tube and separate mount. Glass emission is assigned only in Godot after dusk.
box("tube housing",(0,1.13,2.32),(1.48,.14,.064),"steel",.018)
rod("wire left",(-.67,1.13,2.34),(-.67,.87,2.53),.008,"rubber")
rod("tube holder left",(-.69,1.13,2.28),(-.65,1.13,2.28),.032,"plastic")
rod("tube holder right",(.65,1.13,2.28),(.69,1.13,2.28),.032,"plastic")
cyl("tube diffuser",(0,1.13,2.275),.023,1.31,"egg",20,(0,math.pi/2,0),"Tube")
# Workstations: cook and dough.
table(-.86,.62,1.60,.88)
table(.91,.62,1.60,.88)
box("burner surround",(-.87,.66,.98),(1.41,.74,.13),"iron",.065)
for xx in (-1.54,-.20):
    for zz in (.965,1.0):
        cyl("fastener",(xx,1.034,zz),.014,.006,"steel",10,(math.pi/2,0,0))
lathe("wide seasoned tawa",(-.88,.64,1.052),[(0,0),(.50,0),(.58,.015),(.594,.037),(.587,.048),(.572,.039),(.54,.025),(0,.025)],"iron",64)
for x0,y0 in [(-1.19,.48),(-1.02,.78),(-.70,.45),(-.51,.72)]:
    parotta(x0,y0,1.080,.101)
# Chopped ingredients on tawa; separate irregular shapes, clustered not scattered.
for i in range(43):
    a=random.random()*math.tau; r=.13*math.sqrt(random.random()); xx=-.84+r*math.cos(a); yy=.91+r*math.sin(a)
    mat=random.choices(("parotta","onion","leaf","egg"),(6,2,1,2))[0]
    o=ellipsoid("chopped food",(xx,yy,1.085+random.uniform(0,.022)),(random.uniform(.012,.032),random.uniform(.009,.021),random.uniform(.004,.012)),mat,8,5)
    if mat in ("parotta","egg"):
        for vert in o.data.vertices:
            vert.co.x *= random.uniform(.65,1.2)
            vert.co.y *= random.uniform(.65,1.2)
            vert.co.z *= random.uniform(.55,1.3)
    o.rotation_euler.z=a
# Dough balls, rolled raw rounds and layered cooked stack on a real steel plate.
for row in range(2):
    for i in range(4):
        xx=.45+i*.23; yy=.45+row*.22
        ellipsoid("resting dough ball",(xx,yy,.952),(.076,.069,.044),"dough")
parotta(1.25,.88,.92,.115,True)
lathe("serving plate",(.47,.94,.921),[(0,0),(.13,0),(.15,.012),(.152,.017),(.139,.01),(0,.005)],"steel",32)
for i in range(5):
    parotta(.47+random.uniform(-.014,.014),.94+random.uniform(-.014,.014),.938+i*.018,.108+random.uniform(-.009,.006))
# Spatulas: thin blade with distinct edge and long gripping shaft.
for xx,yy,ang in [(-.34,.97,.35),(.11,.36,-.45)]:
    box("bevelled spatula blade",(xx,yy,.936),(.095,.14,.008),"steel",.003,ang)
    d=Vector((-math.sin(ang),math.cos(ang),0))
    a=Vector((xx,yy,.94))+d*.06;b=a+d*.16
    rod("spatula shaft",a,b,.009)
    rod("spatula grip",b,b+d*.075,.02,"wood")
# Rear shelf with gravy vessels, serving cups, plate stacks and storage.
table(0,-.76,2.75,.69,.88)
pot(-.98,-.77,.92,.23,.32,True); pot(-.34,-.77,.92,.19,.29,False); pot(.23,-.77,.92,.19,.28,True)
for i in range(5):
    lathe("nested plates",(.80,-.73,.923+i*.019),[(0,0),(.115,0),(.145,.025),(.147,.029),(.132,.023),(0,.006)],"steel",24)
for xx in (1.09,1.24):
    lathe("steel tumbler",(xx,-.75,.92),[(0,0),(.035,0),(.047,.113),(.049,.119),(.044,.120),(.039,.013),(0,.010)],"steel",24)
box("wall shelf",(0,-1.11,1.62),(2.85,.22,.05),"wood",.012)
for xx in (-1.2,-.58,.04,.66,1.22):
    rod("shelf brace",(xx,-1.24,1.40),(xx,-1.04,1.59),.014,"steel")
for i in range(4):
    pot(-1.10+.43*i,-1.08,1.65,.10,.135,False)
# Bumpy egg tray, eggs and folded tea towel.
box("moulded egg tray",(1.12,-1.06,1.65),(.36,.19,.035),"wood",.017)
for i in range(4):
    for j in range(2): ellipsoid("egg",(.99+i*.085,-1.12+j*.096,1.705),(.034,.034,.048),"egg",12,7)
box("folded cloth",(1.28,.95,.931),(.24,.15,.026),"cloth",.012)
# LPG cylinder with curved top/base and guard, and visible burner pipe.
lathe("LPG bottle",(-1.19,-.25,.09),[(0,0),(.13,0),(.16,.05),(.168,.12),(.168,.46),(.155,.54),(.10,.58),(.05,.60),(0,.60)],"plastic",32)
cyl("brass valve",(-1.19,-.25,.718),.025,.06,"iron",12)
for a in (0,2.094,4.189):
    xx=-1.19+.065*math.cos(a); yy=-.25+.065*math.sin(a)
    rod("valve guard",(xx,yy,.68),(xx,yy,.77),.011,"steel")
# Rounded stool, separate legs and footrest.
lathe("round stool seat",(1.44,-.13,.49),[(0,0),(.16,0),(.19,.014),(.195,.035),(.183,.052),(0,.057)],"plastic",28)
for a in range(4):
    angle=math.tau*a/4
    rod("splayed stool leg",(1.44+.21*math.cos(angle),-.13+.21*math.sin(angle),.10),(1.44+.12*math.cos(angle),-.13+.12*math.sin(angle),.49),.022,"plastic")
# Join by render group: no hundreds of per-prop nodes/draw calls.
for name,objects in GROUPS.items():
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects: o.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]; bpy.ops.object.join()
    o=bpy.context.object; o.name=name; o.data.name=name
    bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
    print(name, len(o.data.vertices),"vertices",len(o.data.polygons),"faces")
bpy.ops.object.select_all(action="SELECT")
OUT.parent.mkdir(parents=True,exist_ok=True)
bpy.ops.export_scene.gltf(filepath=str(OUT),export_format="GLB",export_materials="EXPORT",export_texcoords=True,export_normals=True,export_yup=True,export_apply=True)
print("Exported",OUT)
