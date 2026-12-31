"""Build one original modular parotta showcase GLB. Blender 4.x:
blender -b -t 2 --python tools/art/bake_parotta_showcase.py
Axes: Blender +Y is street (Godot -Z). Units metres.
Geometry uses three named groups; map textures assigned in Godot, not duplicated in GLB.
"""
from pathlib import Path
import math, random, sys
import bpy
from mathutils import Vector
ROOT=Path(__file__).resolve().parents[2]
VARIANT = int(sys.argv[sys.argv.index("--")+1]) if "--" in sys.argv else 0
assert 0 <= VARIANT <= 2
OUT=ROOT/("assets/models/city/shops/parotta_showcase"+("" if VARIANT == 0 else "_"+str(VARIANT))+".glb")
random.seed(187 + VARIANT)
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

# Three authored footprint archetypes. Street is +Y; the work stations do not scale the food.
width, depth, height = [(3.74,2.80,2.64),(2.70,2.12,2.44),(5.10,3.30,2.86)][VARIANT]
hx,hy=width/2,depth/2
front=hy-.22; back=-hy+.13
box("raised masonry plinth",(0,0,.045),(width,depth,.09),"plaster",.045)
if VARIANT!=1:
    box("back plaster wall",(0,back,1.10),(width-.14,.15,2.08),"plaster",.025)
else:
    # Small kiosk has mismatched metal panels and a partly open side.
    for i in range(3):
        box("patched corrugated rear panel",(-hx+.46+i*.87,back,1.10),(.84,.055,2.03),"roof",.009)
for x0 in (-hx+.13,hx-.13):
    if VARIANT!=1:
        box("painted side kickwall",(x0,back+.5,.36),(.11,1.00,.64),"paint",.022)
    for y0 in (back,front):
        rod("steel canopy upright",(x0,y0,.08),(x0,y0,height+.12*y0),.038,"paint",12)
    rod("side roof rail",(x0,back,height-.16),(x0,front,height+.13),.036,"paint")
    rod("front angle brace",(x0,front,height-.30),(x0,front-.13,height+.10),.023,"paint")
rod("front fascia rail",(-hx,front,height+.10),(hx,front,height+.10),.034,"paint")
# Corrugated silhouette and underside. Wide stall has a shallow ridge; compact kiosk a single slope.
verts=[]; faces=[]; uv=[]
steps=80 if VARIANT==1 else (112 if VARIANT==2 else 96)
for i in range(steps+1):
    xx=-hx-.12+i*(width+.24)/steps
    ridge=.023*math.cos(i*math.pi/2)
    for yy in (-hy-.13,hy+.17):
        verts.append((xx,yy,height+(.075 if VARIANT==2 else .13)*yy+ridge))
for i in range(steps):
    faces.append((2*i,2*i+2,2*i+3,2*i+1)); uv.append(((i/steps,0),((i+1)/steps,0),((i+1)/steps,1),(i/steps,1)))
base=len(verts); verts.extend([(a,b,c-.015) for a,b,c in verts[:]])
faces.extend([tuple(base+k for k in reversed(q)) for q in faces[:]])
uv.extend([tuple(reversed(q)) for q in uv[:]])
for i in range(steps):
    for edge in (0,1):
        a=2*i+edge; b=2*(i+1)+edge
        faces.append((a,b,b+base,a+base) if edge==0 else (b,a,a+base,b+base))
        uv.append(((0,0),(1,0),(1,1),(0,1)))
mesh("sloped corrugated roof",verts,faces,uv,"roof",smooth=True)
# Sign shapes and placement differ; artwork selected in the shared shader.
sw=[3.0,2.12,3.42][VARIANT]; sx=[0,.08,-.55][VARIANT]
sy=front+.16; sz=height-.12; sh=[.40,.32,.48][VARIANT]
box("fascia backing",(sx,sy,sz),(sw+.13,.085,sh+.08),"paint",.04 if VARIANT!=1 else .012)
if VARIANT!=1:
    box("sign frame",(sx,sy+.055,sz),(sw+.05,.022,sh+.03),"wood",.025)
mesh("Tamil sign",[(sx-sw/2,sy+.071,sz-sh/2),(sx+sw/2,sy+.071,sz-sh/2),(sx+sw/2,sy+.071,sz+sh/2),(sx-sw/2,sy+.071,sz+sh/2)],[(3,2,1,0)],[((1,1),(0,1),(0,0),(1,0))],"sign")
# Visible tube below fascia, inside the front edge (second tube on wide stall).
for tx in ([0] if VARIANT!=2 else [-1.0,1.0]):
    ty=front-.12; tz=height-.42
    box("tube housing",(tx,ty,tz+.045),(1.40,.13,.045),"steel",.012)
    cyl("tube diffuser",(tx,ty,tz),.026,1.28,"egg",20,(0,math.pi/2,0),"Tube")
# Commercial rectangular iron kal on a metal stand, not a household stove.
# Compact kiosk uses a single shared counter; wide shop separates its work zones.
cx,px,cy,py=[(-.87,.91,.62,.62),(-.62,.66,.39,.39),(-1.25,.91,.78,.61)][VARIANT]
cw=[1.53,1.24,1.82][VARIANT]; pw=[1.60,1.16,1.72][VARIANT]
table(cx,cy,cw,.79); table(px,py,pw,.76)
box("fabricated commercial kal body",(cx,cy,.955),(cw-.08,.70,.10),"iron",.022)
box("thick seasoned rectangular cooking plate",(cx,cy,1.025),(cw-.04,.73,.050),"iron",.020)
# Rim on three sides and grease edge; surface remains flat.
box("rear splash lip",(cx,cy-.345,1.062),(cw-.07,.030,.064),"iron",.006)
for xx in (cx-cw/2+.06,cx+cw/2-.06):
    box("side grease lip",(xx,cy,1.054),(.025,.64,.035),"iron",.006)
for dx,dy in [(-.39,-.17),(-.13,.10),(.16,-.15),(.40,.095)][:3 if VARIANT==1 else 4]:
    parotta(cx+dx,cy+dy,1.053,.101)
# Chopped kothu ingredients clustered toward a spare corner of the kal.
for i in range(38):
    a=random.random()*math.tau; r=.104*math.sqrt(random.random())
    xx=cx+.13+r*math.cos(a); yy=cy+.23+r*math.sin(a)
    mat=random.choices(("parotta","onion","leaf","egg"),(6,2,1,2))[0]
    o=ellipsoid("chopped food",(xx,yy,1.054+random.uniform(0,.018)),(random.uniform(.012,.030),random.uniform(.009,.019),random.uniform(.004,.011)),mat,8,5)
    o.rotation_euler.z=a
# Separate cool dough bench. Vary density and arrangement instead of a perfectly ordered grid.
for i in range([7,5,9][VARIANT]):
    xx=px-.39+(i%4)*.205+random.uniform(-.038,.038)
    yy=py-.15+(i//4)*.19+random.uniform(-.04,.04)
    ellipsoid("resting dough ball",(xx,yy,.952),(.070,.066,.044),"dough")
parotta(px+.33,py+.22,.92,.112,True)
lathe("serving plate",(px-.32,py+.23,.921),[(0,0),(.13,0),(.15,.012),(.152,.017),(.139,.01),(0,.005)],"steel",24)
for i in range([4,3,5][VARIANT]):
    parotta(px-.32+random.uniform(-.016,.016),py+.23+random.uniform(-.016,.016),.938+i*.018,.108+random.uniform(-.009,.006))
for xx,yy,ang in [(cx+.35,cy-.22,.63),(px-.06,py+.29,-.62)]:
    z=1.055 if xx<0 else .925
    box("bevelled spatula blade",(xx,yy,z),(.095,.14,.008),"steel",.003,ang)
    d=Vector((-math.sin(ang),math.cos(ang),0)); a=Vector((xx,yy,z+.012))+d*.06;b=a+d*.16
    rod("spatula shaft",a,b,.009); rod("spatula grip",b,b+d*.075,.02,"wood")
# Rear/side serving furniture: deliberately asymmetrical, with different storage styles.
ry=back+.37
if VARIANT==0:
    table(.16,ry,2.62,.65)
    pot(-.88,ry+.035,.92,.25,.30,True); pot(-.18,ry-.10,.92,.15,.24,False); pot(.47,ry+.07,.92,.19,.28,True)
    pot(-.59,ry+.02,.30,.16,.23,False)
elif VARIANT==1:
    table(.13,ry,1.92,.45)
    pot(-.42,ry-.015,.92,.21,.32,True); pot(.31,ry+.025,.92,.13,.21,False)
    pot(.67,ry,.30,.16,.25,False)
else:
    table(-.57,ry,2.85,.62)
    pot(-1.52,ry+.03,.92,.26,.35,True); pot(-.78,ry-.06,.92,.16,.22,False); pot(-.18,ry+.07,.92,.19,.28,True)
    pot(.47,ry-.05,.30,.20,.29,False)
    table(1.53,ry,1.10,.64)
    # Small auxiliary round tawa on separate station, for omelettes/other dishes.
    box("auxiliary burner base",(1.53,ry,.976),(.56,.51,.11),"iron",.035)
    lathe("small auxiliary tawa",(1.53,ry,1.045),[(0,0),(.22,0),(.25,.015),(.25,.027),(.23,.017),(0,.017)],"iron",32)
    ellipsoid("egg on auxiliary pan",(1.56,ry,1.068),(.105,.087,.009),"egg",14,6)
# Shelf is not a perfect line of identical pots.
box("wall shelf",(-.15,back+.13,1.63),(width*.68,.20,.05),"wood",.012)
for xx in (-width*.24,width*.21):
    rod("shelf brace",(xx,back,1.40),(xx,back+.21,1.60),.014,"steel")
for i,(fraction,r,h) in enumerate([[( -.24,.08,.12),(.17,.085,.16)], [(.13,.075,.15)], [(-.26,.09,.14),(-.15,.065,.10),(.15,.085,.17)]][VARIANT]):
    pot(width*fraction,back+.13,1.66,r,h,False)
for i in range(3):
    lathe("nested plates",(min(hx-.30,px+.12),ry,.923+i*.019),[(0,0),(.105,0),(.13,.025),(.133,.029),(.12,.022),(0,.006)],"steel",20)
for xx in (px-.10,px+.08):
    lathe("steel tumbler",(xx,ry+.10,.92),[(0,0),(.035,0),(.047,.113),(.049,.119),(.044,.120),(.039,.013),(0,.010)],"steel",20)
box("folded cloth",(px+.10,py-.29,.934),(.25,.15,.028),"cloth",.010,.43)
# Visible cylinder at open side, not blocking work aisle. Wide variant hides cylinder behind a low side panel.
gx,gy=[(-hx+.30,cy-.49),(hx-.23,py-.44),(-hx+.32,ry+.48)][VARIANT]
lathe("LPG bottle",(gx,gy,.09),[(0,0),(.13,0),(.16,.05),(.168,.12),(.168,.46),(.155,.54),(.10,.58),(.05,.60),(0,.60)],"plastic",24)
cyl("brass valve",(gx,gy,.718),.025,.06,"iron",12)
for a in (0,2.094,4.189):
    xx=gx+.065*math.cos(a); yy=gy+.065*math.sin(a)
    rod("valve guard",(xx,yy,.68),(xx,yy,.77),.011,"steel")
# Irregular utilitarian clutter within footprint: crate, bucket, stool, loose towels.
if VARIANT!=1:
    x=hx-.32; y=.02
    lathe("stool seat",(x,y,.49),[(0,0),(.16,0),(.19,.014),(.195,.035),(.183,.052),(0,.057)],"plastic",20)
    for j in range(4):
        a=math.tau*j/4
        rod("splayed stool leg",(x+.18*math.cos(a),y+.18*math.sin(a),.10),(x+.12*math.cos(a),y+.12*math.sin(a),.49),.02,"plastic")
    box("uneven supply crate",(px,ry+.10,.17),(.33,.27,.24),"wood",.014,.13)
lathe("water bucket",(hx-.30,back+.24,.10),[(0,0),(.10,0),(.14,.24),(.145,.25),(.135,.25),(.095,.01),(0,.01)],"plastic",20)
# Front-edge utilities: inside the checked footprint, outside the serving aisle.
# Lathed plastic uses the same authored scratch/roughness/normal atlas as all props.
bx=[-hx+.23,-hx+.20,-hx+.30][VARIANT]
by=[1.23,.92,1.45][VARIANT]
r=[.16,.13,.18][VARIANT]; h=[.37,.32,.43][VARIANT]
lathe("open rubbish bin",(bx,by,.09),[(0,0),(r*.74,0),(r*.95,h-.035),(r+.008,h),(r-.008,h),(r-.021,h-.035),(r*.70,.025),(0,.025)],"plastic",24)
lathe("bin raised foot ring",(bx,by,.09),[(r*.70,0),(r*.78,0),(r*.82,.024),(r*.70,.024)],"rubber",20)
# Capped ribbed water can, with a short screw neck and moulded grip.
wx=hx-[.24,.19,.27][VARIANT]; wy=[1.19,.88,1.39][VARIANT]
for k in range(2 if VARIANT==2 else 1):
    xx=wx-k*.37; yy=wy-k*.16
    rr=.135 if VARIANT!=1 else .115; hh=.44 if VARIANT!=1 else .36
    profile=[(0,0),(.75*rr,0),(rr,.035),(rr,.075)]
    for frac in (.25,.40,.55,.70): profile.extend([(rr,hh*frac-.012),(rr*.92,hh*frac),(rr,hh*frac+.012)])
    profile.extend([(rr,hh*.83),(.83*rr,hh*.91),(.36*rr,hh*.98),(.36*rr,hh),(0,hh)])
    lathe("ribbed water can",(xx,yy,.09),profile,"plastic",24)
    cyl("water can screw cap",(xx,yy,.09+hh+.018),rr*.39,.035,"paint",16)
    rod("water can grip upright",(xx-.08,yy,.09+hh*.85),(xx-.08,yy,.09+hh+.03),.014,"plastic")
    rod("water can grip top",(xx-.08,yy,.09+hh+.03),(xx+.04,yy,.09+hh+.03),.014,"plastic")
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

