import bpy, math, os, random
from array import array
from mathutils import Vector, Matrix

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "godot", "assets", "characters")
os.makedirs(OUT, exist_ok=True)

def clear():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for datablocks in (bpy.data.meshes, bpy.data.curves, bpy.data.materials, bpy.data.armatures, bpy.data.actions):
        pass

def make_packed_surface_texture(name, color):
    # glTF cannot carry Blender's procedural Noise/Bump node graph. Bake a
    # subtle, deterministic albedo texture so the Android model keeps its
    # fabric grain, skin variation and brushed material detail.
    size=512
    lower=name.lower()
    if "skin" in lower or "eye" in lower or "mouth" in lower:
        surface="skin"
    elif "metal" in lower or "reflective" in lower or "safety" in lower:
        surface="metal"
    elif "shoe" in lower or "rubber" in lower:
        surface="rubber"
    elif "hair" in lower or "brow" in lower:
        surface="hair"
    else:
        surface="fabric"
    rng=random.Random(sum((index+1)*ord(char) for index,char in enumerate(name)))
    pixels=array('f')
    for y in range(size):
        for x in range(size):
            noise=rng.random()-0.5
            if surface=="fabric":
                weave=0.014 if ((x+y*2)%9)<4 else -0.010
                variation=1.0+noise*0.055+weave+0.008*math.sin(y*0.18)
            elif surface=="skin":
                pore=0.004*math.sin(x*0.71)*math.sin(y*0.63)
                variation=1.0+noise*0.026+pore
            elif surface=="metal":
                brush=0.025*math.sin(y*0.62)+0.008*math.sin(y*2.7)
                variation=1.0+noise*0.035+brush
            elif surface=="rubber":
                grain=0.012*math.sin(x*1.1)*math.sin(y*1.1)
                variation=0.96+noise*0.045+grain
            else:
                variation=1.0+noise*0.04+0.008*math.sin(x*0.21)
            pixels.extend((
                max(0.0,min(1.0,color[0]*variation)),
                max(0.0,min(1.0,color[1]*variation)),
                max(0.0,min(1.0,color[2]*variation)),
                1.0
            ))
    image=bpy.data.images.new(name+" | packed albedo",width=size,height=size,alpha=True)
    image.pixels.foreach_set(pixels)
    image.pack()
    return image

def mat(name, color, metallic=0.0, rough=0.55):
    m=bpy.data.materials.new(name)
    m.diffuse_color=(*color,1)
    m.use_nodes=True
    nodes=m.node_tree.nodes
    links=m.node_tree.links
    p=nodes.get("Principled BSDF")
    p.inputs["Metallic"].default_value=metallic
    p.inputs["Roughness"].default_value=rough
    albedo=nodes.new("ShaderNodeTexImage")
    albedo.name="Packed PBR albedo"
    albedo.label="Baked fabric / surface detail"
    albedo.image=make_packed_surface_texture(name,color)
    albedo.interpolation='Linear'
    links.new(albedo.outputs["Color"],p.inputs["Base Color"])
    # Retain subtle bump in Blender previews; the packed albedo remains the
    # portable material detail used by the glTF/Android runtime.
    noise=nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value=155.0
    noise.inputs["Detail"].default_value=2.0
    noise.inputs["Roughness"].default_value=0.72
    bump=nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value=0.055
    bump.inputs["Distance"].default_value=0.008
    links.new(noise.outputs["Fac"],bump.inputs["Height"])
    links.new(bump.outputs["Normal"],p.inputs["Normal"])
    return m

SKIN=mat("Skin | warm natural", (0.62,0.36,0.24),0,0.48)
HOOD=mat("Hoodie | warm white", (0.82,0.84,0.82),0,0.78)
VEST=mat("Bomber jacket | deep teal", (0.018,0.19,0.22),0.08,0.48)
PANTS=mat("Track pants | deep black", (0.025,0.035,0.05),0,0.8)
STRIPE=mat("Reflective white stripe", (0.88,0.9,0.92),0.25,0.32)
SHOE=mat("Sneakers | rubber and textile", (0.08,0.1,0.13),0.05,0.7)
HAIR=mat("Hair | dark brown", (0.09,0.045,0.025),0,0.85)
YELLOW=mat("Safety yellow", (0.95,0.68,0.04),0.15,0.4)
ORANGE=mat("Hardware | vivid orange", (0.98,0.24,0.035),0.18,0.32)
SKIN_LIGHT=mat("Skin | warm highlight", (0.73,0.46,0.33),0,0.52)
SKIN_SHADOW=mat("Skin | warm contour", (0.42,0.22,0.16),0,0.58)
DARK=mat("Workwear navy", (0.035,0.065,0.09),0,0.8)
EYE_WHITE=mat("Eyes | ivory white", (0.94,0.91,0.84),0,0.28)
IRIS=mat("Eyes | hazel iris", (0.24,0.12,0.055),0,0.32)
PUPIL=mat("Eyes | deep pupil", (0.012,0.009,0.008),0,0.2)
BROW=mat("Brows | dark", (0.075,0.038,0.022),0,0.8)
MOUTH=mat("Mouth | natural shadow", (0.22,0.075,0.055),0,0.65)

def uv(name, loc, scale, material, bone, groups, segments=32, rings=20):
    # Custom superellipsoid volume: softly squared anatomy, not primitive spheres
    # or beveled cubes. The exponent shapes shoulders, jaw, palms and shoes.
    exponent=0.78
    vertices=[]
    faces=[]
    def signed_power(value, power):
        return math.copysign(abs(value)**power,value)
    for ring in range(rings+1):
        latitude=-math.pi*0.5+math.pi*ring/rings
        cl=math.cos(latitude)
        sl=math.sin(latitude)
        for segment in range(segments):
            longitude=2.0*math.pi*segment/segments
            x=signed_power(cl*math.cos(longitude),exponent)*scale[0]
            y=signed_power(cl*math.sin(longitude),exponent)*scale[1]
            z=signed_power(sl,exponent)*scale[2]
            vertices.append((x+loc[0],y+loc[1],z+loc[2]))
    for ring in range(rings):
        for segment in range(segments):
            a=ring*segments+segment
            b=ring*segments+(segment+1)%segments
            c=(ring+1)*segments+(segment+1)%segments
            d=(ring+1)*segments+segment
            faces.append((a,b,c,d))
    mesh=bpy.data.meshes.new(name+" anatomical mesh")
    mesh.from_pydata(vertices,[],faces)
    mesh.materials.append(material)
    mesh.update()
    uv_layer=mesh.uv_layers.new(name="UVMap")
    for ring in range(rings):
        for segment in range(segments):
            polygon=mesh.polygons[ring*segments+segment]
            u0=segment/segments
            u1=(segment+1)/segments
            v0=ring/rings
            v1=(ring+1)/rings
            coordinates=((u0,v0),(u1,v0),(u1,v1),(u0,v1))
            for loop_index,coordinate in zip(polygon.loop_indices,coordinates):
                uv_layer.data[loop_index].uv=coordinate
    o=bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(o)
    for polygon in mesh.polygons:
        polygon.use_smooth=True
    vg=o.vertex_groups.new(name=bone)
    vg.add(list(range(len(o.data.vertices))),1.0,'REPLACE')
    smooth=o.modifiers.new("Anatomical surface smoothing","SUBSURF")
    smooth.levels=1
    smooth.render_levels=1
    return o

def capsule(name, a, b, radius, material, bone, groups, width=None):
    mid=(Vector(a)+Vector(b))*0.5
    direction=Vector(b)-Vector(a)
    rotation=Vector((0,0,1)).rotation_difference(direction.normalized())
    o=uv(name,(0,0,0),(width or radius,radius,direction.length*0.5+radius),material,bone,groups)
    # Apply the segment transform to mesh vertices themselves. Keeping the
    # object matrix at identity lets the armature modifier deform the sleeve
    # around its bone without a second object-space rotation/translation.
    for vertex in o.data.vertices:
        vertex.co=rotation @ vertex.co + mid
    return o

def organic_union(name, elements, material, bone, groups, arm, resolution=0.035):
    # Fuse overlapping anatomical volumes into a single continuous skin surface.
    data=bpy.data.metaballs.new(name+' fused skin')
    data.resolution=resolution
    data.render_resolution=resolution
    data.threshold=0.62
    obj=bpy.data.objects.new(name+' | continuous anatomy',data)
    bpy.context.collection.objects.link(obj)
    for position, radii in elements:
        element=data.elements.new()
        element.type='ELLIPSOID'
        element.co=position
        element.radius=1.0
        element.size_x=radii[0]
        element.size_y=radii[1]
        element.size_z=radii[2]
    bpy.context.view_layer.objects.active=obj
    obj.select_set(True)
    bpy.ops.object.convert(target='MESH')
    obj=bpy.context.object
    obj.name=name+' | fused anatomical mesh'
    obj.data.materials.append(material)
    for polygon in obj.data.polygons: polygon.use_smooth=True
    obj.parent=arm
    obj.matrix_parent_inverse=arm.matrix_world.inverted()
    group=obj.vertex_groups.new(name=bone)
    group.add(list(range(len(obj.data.vertices))),1.0,'REPLACE')
    deform=obj.modifiers.new('Deform | '+name,'ARMATURE')
    deform.object=arm
    return obj
def text_obj(body, loc, size, material, rotation=None):
    cu=bpy.data.curves.new("Embossed lettering","FONT"); cu.body=body; cu.align_x='CENTER'; cu.align_y='CENTER'
    cu.size=size
    cu.extrude=0.012
    cu.bevel_depth=0.003
    cu.bevel_resolution=4
    cu.resolution_u=16
    cu.space_character=1.08
    cu.space_word=1.12
    o=bpy.data.objects.new(body,cu); bpy.context.collection.objects.link(o); o.location=loc; o.data.materials.append(material)
    if rotation is None:
        # Back-facing lettering: outward normal +Y, upright local text, readable from behind.
        basis=Matrix(((-1,0,0),(0,0,1),(0,1,0)))
        o.rotation_mode='QUATERNION'; o.rotation_quaternion=basis.transposed().to_quaternion()
    else:
        o.rotation_euler=rotation
    bpy.ops.object.select_all(action='DESELECT'); o.select_set(True); bpy.context.view_layer.objects.active=o
    bpy.ops.object.convert(target='MESH')
    return bpy.context.object

def make_rig(name, chaser=False):
    clear()
    arm_data=bpy.data.armatures.new(name+" Skeleton")
    arm=bpy.data.objects.new(name+" Rig",arm_data); bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active=arm; arm.select_set(True)
    bpy.ops.object.mode_set(mode='EDIT')
    bones={}
    # Keep both arms outside the torso silhouette so they read clearly from
    # the rear chase camera and have room for a full running swing.
    arm_inner=0.47 if not chaser else 0.56
    arm_outer=0.74 if not chaser else 0.86
    arm_wrist=0.86 if not chaser else 0.98
    specs=[
      ("root",(0,0,0),(0,0,0.95),None),
      ("spine",(0,0,0.95),(0,0,1.55),"root"),
      ("chest",(0,0,1.45),(0,0,1.92),"spine"),
      ("head",(0,0,1.88),(0,0,2.38),"chest"),
      ("upper_arm.L",(-arm_inner,0,1.78),(-arm_outer,0,1.38),"chest"),
      ("lower_arm.L",(-arm_outer,0,1.38),(-arm_wrist,-0.02,1.02),"upper_arm.L"),
      ("upper_arm.R",(arm_inner,0,1.78),(arm_outer,0,1.38),"chest"),
      ("lower_arm.R",(arm_outer,0,1.38),(arm_wrist,-0.02,1.02),"upper_arm.R"),
      ("thigh.L",(-0.16,0,1.0),(-0.18,0,0.55),"root"),
      ("shin.L",(-0.18,0,0.55),(-0.18,-0.02,0.12),"thigh.L"),
      ("thigh.R",(0.16,0,1.0),(0.18,0,0.55),"root"),
      ("shin.R",(0.18,0,0.55),(0.18,-0.02,0.12),"thigh.R")]
    for n,h,t,parent in specs:
        eb=arm_data.edit_bones.new(n); eb.head=h; eb.tail=t
        if parent: eb.parent=arm_data.edit_bones[parent]
        bones[n]=(h,t)
    bpy.ops.object.mode_set(mode='OBJECT'); arm.select_set(False)
    groups=list(bones.keys())
    def part(n,loc,scale,material,bone):
        o=uv(n,loc,scale,material,bone,groups)
        o.parent=arm; o.matrix_parent_inverse=arm.matrix_world.inverted()
        mod=o.modifiers.new("Deform | "+name,"ARMATURE"); mod.object=arm
        return o
    def limb(n,a,b,r,material,bone,w=None):
        o=capsule(n,a,b,r,material,bone,groups,w); o.parent=arm; o.matrix_parent_inverse=arm.matrix_world.inverted()
        mod=o.modifiers.new("Deform | "+name,"ARMATURE"); mod.object=arm
        return o
    def part_rigid(n,loc,scale,material,bone):
        # Rigid bone parenting is ideal for stylized sleeves, cuffs and hands:
        # each volume follows its joint as one piece without armature skinning
        # collapsing the small rounded meshes into the torso.
        o=uv(n,loc,scale,material,bone,groups)
        world_matrix=o.matrix_world.copy()
        o.parent=arm
        o.parent_type='BONE'
        o.parent_bone=bone
        o.matrix_world=world_matrix
        return o

    def tailored_torso(n, rings, material, bone):
        # Continuous tapered garment mesh: waist, ribcage and shoulder silhouette.
        vertices=[]
        faces=[]
        segments=32
        for z, radius_x, radius_y, center_y in rings:
            for index in range(segments):
                angle=2.0*math.pi*index/segments
                vertices.append((radius_x*math.cos(angle), center_y+radius_y*math.sin(angle), z))
        for ring_index in range(len(rings)-1):
            for index in range(segments):
                a=ring_index*segments+index
                b=ring_index*segments+(index+1)%segments
                c=(ring_index+1)*segments+(index+1)%segments
                d=(ring_index+1)*segments+index
                faces.append((a,b,c,d))
        faces.append(tuple(reversed(range(segments))))
        faces.append(tuple((len(rings)-1)*segments+i for i in range(segments)))
        mesh=bpy.data.meshes.new(n+" tailored mesh")
        mesh.from_pydata(vertices,[],faces)
        mesh.materials.append(material)
        mesh.update()
        uv_layer=mesh.uv_layers.new(name="UVMap")
        for ring_index in range(len(rings)-1):
            for index in range(segments):
                polygon=mesh.polygons[ring_index*segments+index]
                u0=index/segments
                u1=(index+1)/segments
                v0=ring_index/(len(rings)-1)
                v1=(ring_index+1)/(len(rings)-1)
                coordinates=((u0,v0),(u1,v0),(u1,v1),(u0,v1))
                for loop_index,coordinate in zip(polygon.loop_indices,coordinates):
                    uv_layer.data[loop_index].uv=coordinate
        for polygon in mesh.polygons[(len(rings)-1)*segments:]:
            for loop_index in polygon.loop_indices:
                vertex=mesh.vertices[mesh.loops[loop_index].vertex_index].co
                uv_layer.data[loop_index].uv=(0.5+vertex.x/1.2,0.5+vertex.y/0.8)
        obj=bpy.data.objects.new(n,mesh)
        bpy.context.collection.objects.link(obj)
        for polygon in mesh.polygons:
            polygon.use_smooth=True
        group=obj.vertex_groups.new(name=bone)
        group.add(list(range(len(vertices))),1.0,'REPLACE')
        obj.parent=arm
        obj.matrix_parent_inverse=arm.matrix_world.inverted()
        deform=obj.modifiers.new("Deform | "+name,"ARMATURE")
        deform.object=arm
        smooth=obj.modifiers.new("Tailored silhouette","SUBSURF")
        smooth.levels=2
        smooth.render_levels=2
        return obj

    def face_features(label, center_z=2.15):
        # Layered facial planes: recessed sockets, iris rings, wet eye highlights,
        # shaped brows, eyelids, nose bridge, nostrils and a subtle lip volume.
        for side in (-1,1):
            part(label+' eye socket',(side*0.091,-0.194,center_z+0.055),(0.060,0.026,0.048),BROW,'head')
            part(label+' eye white',(side*0.091,-0.215,center_z+0.055),(0.046,0.018,0.031),EYE_WHITE,'head')
            part(label+' iris outer ring',(side*0.087,-0.229,center_z+0.054),(0.025,0.011,0.027),SKIN_SHADOW,'head')
            part(label+' iris',(side*0.087,-0.235,center_z+0.054),(0.020,0.010,0.022),IRIS,'head')
            part(label+' pupil',(side*0.086,-0.243,center_z+0.054),(0.010,0.006,0.014),PUPIL,'head')
            part(label+' eye catchlight',(side*0.078,-0.249,center_z+0.064),(0.006,0.004,0.007),EYE_WHITE,'head')
            part(label+' eyebrow',(side*0.091,-0.211,center_z+0.112),(0.065,0.018,0.016),BROW,'head')
            part(label+' upper eyelid',(side*0.091,-0.232,center_z+0.086),(0.052,0.018,0.018),SKIN_LIGHT,'head')
            part(label+' lower eyelid',(side*0.091,-0.229,center_z+0.025),(0.050,0.014,0.012),SKIN_SHADOW,'head')
            part(label+' ear inner',(side*0.242,-0.066,center_z+0.005),(0.018,0.018,0.043),SKIN_SHADOW,'head')
        part(label+' nose bridge',(0,-0.226,center_z-0.005),(0.035,0.040,0.075),SKIN_LIGHT,'head')
        part(label+' nose tip',(0,-0.259,center_z-0.047),(0.044,0.038,0.032),SKIN_LIGHT,'head')
        for side in (-1,1):
            part(label+' nostril',(side*0.025,-0.286,center_z-0.064),(0.010,0.008,0.007),SKIN_SHADOW,'head')
        part(label+' upper lip',(0,-0.250,center_z-0.105),(0.060,0.012,0.012),SKIN_SHADOW,'head')
        part(label+' mouth line',(0,-0.260,center_z-0.118),(0.052,0.008,0.006),MOUTH,'head')
        part(label+' lower lip',(0,-0.249,center_z-0.133),(0.045,0.010,0.010),SKIN_LIGHT,'head')

    if not chaser:
        tailored_torso("Hoodie torso",[(1.02,0.27,0.20,0.0),(1.15,0.36,0.24,0.0),(1.42,0.39,0.25,0.0),(1.68,0.43,0.26,0.0),(1.88,0.35,0.23,0.0),(1.98,0.25,0.19,0.0)],HOOD,"chest")
        part("Hood volume",(0,0.12,1.84),(0.32,0.28,0.28),HOOD,"chest")
        part("Hood opening",(0,-0.245,1.66),(0.22,0.035,0.22),DARK,"chest")
        part("Vest back panel",(0,0.286,1.52),(0.39,0.045,0.43),VEST,"chest")
        # Tailored vest details: shoulder webbing, utility pockets, seams and hem.
        for x in (-0.25,0.25):
            part("Vest shoulder strap",(x,0.285,1.83),(0.075,0.035,0.22),VEST,"chest")
            part("Vest front pocket",(x,-0.278,1.40),(0.15,0.035,0.17),VEST,"chest")
            part("Pocket flap",(x,-0.310,1.50),(0.16,0.025,0.045),STRIPE,"chest")
        part("Bomber ribbed hem",(0,0.302,1.18),(0.35,0.025,0.045),DARK,"chest")
        part("Bomber collar",(0,-0.02,1.91),(0.29,0.24,0.075),VEST,"chest")
        part("Bomber zipper",(0,-0.322,1.51),(0.014,0.018,0.34),STRIPE,"chest")
        part("Orange zipper pull",(0,-0.345,1.34),(0.035,0.018,0.055),ORANGE,"chest")
        part("Left chest patch",(-0.22,-0.306,1.69),(0.105,0.018,0.075),ORANGE,"chest")
        part("Right chest patch",(0.22,-0.306,1.69),(0.105,0.018,0.075),YELLOW,"chest")
        # A tailored back yoke, double stitching and utility pocket add readable
        # construction detail without hiding the ПТТ lettering.
        part("Vest back yoke",(0,0.318,1.78),(0.34,0.018,0.055),VEST,"chest")
        part("Vest center seam",(0,0.319,1.43),(0.012,0.016,0.34),STRIPE,"chest")
        part("Vest utility pocket",(0,0.322,1.25),(0.19,0.035,0.105),VEST,"chest")
        part("Vest utility flap",(0,0.344,1.31),(0.20,0.018,0.035),STRIPE,"chest")
        # Compact everyday backpack, deliberately below the ПТТ lettering.
        part("Backpack main shell",(0,0.365,1.20),(0.245,0.115,0.19),DARK,"chest")
        part("Backpack front panel",(0,0.485,1.20),(0.19,0.018,0.13),VEST,"chest")
        for x in (-0.205,0.205):
            part("Backpack side pocket",(x,0.40,1.18),(0.055,0.09,0.12),VEST,"chest")
            part("Backpack orange tab",(x,0.495,1.20),(0.025,0.012,0.045),ORANGE,"chest")
        part("Backpack top handle",(0,0.40,1.42),(0.12,0.035,0.025),ORANGE,"chest")
        for x in (-0.34,0.34):
            part("Vest piping",(x,0.325,1.52),(0.025,0.018,0.42),STRIPE,"chest")
            part("Vest side buckle",(x,0.305,1.27),(0.055,0.035,0.075),YELLOW,"chest")
        part("Hoodie front pocket",(0,-0.275,1.30),(0.30,0.035,0.11),HOOD,"chest")
        for x in (-0.09,0.09):
            limb("Hood drawstring",(x,-0.29,1.68),(x,-0.30,1.48),0.012,STRIPE,"chest",0.012)
        # Branded, layered back insignia: raised orange frame, dark inset and
        # thick metallic lettering, positioned above the backpack silhouette.
        part("PTT badge orange outer frame",(0,0.337,1.55),(0.245,0.026,0.145),ORANGE,"chest")
        part("PTT badge dark inset",(0,0.361,1.55),(0.218,0.018,0.119),DARK,"chest")
        text_obj("ПТТ",(0,0.383,1.55),0.235,STRIPE)

        # Compact crane emblem above the ПТТ plaque: tower, jib, counterweight,
        # diagonal brace and hanging hook. All pieces are chest-weighted.
        part("Crane logo | tower",(0,0.374,1.795),(0.018,0.012,0.075),YELLOW,"chest")
        part("Crane logo | mast",(0,0.374,1.855),(0.014,0.012,0.025),ORANGE,"chest")
        part("Crane logo | jib",(-0.005,0.374,1.895),(0.115,0.012,0.012),YELLOW,"chest")
        part("Crane logo | counterweight",(-0.105,0.374,1.875),(0.025,0.012,0.025),ORANGE,"chest")
        part("Crane logo | diagonal brace",(-0.045,0.374,1.825),(0.010,0.010,0.052),STRIPE,"chest")
        part("Crane logo | cable",(0.075,0.374,1.855),(0.006,0.008,0.040),STRIPE,"chest")
        part("Crane logo | hook",(0.075,0.374,1.812),(0.014,0.010,0.010),ORANGE,"chest")

        # Small turbine mark on the backpack: four rounded blades around a
        # bright hub, kept compact so it reads as a secondary manufacturer mark.
        part("Turbine logo | upper blade",(0,0.509,1.255),(0.018,0.010,0.043),YELLOW,"chest")
        part("Turbine logo | lower blade",(0,0.509,1.145),(0.018,0.010,0.043),YELLOW,"chest")
        part("Turbine logo | left blade",(-0.055,0.509,1.20),(0.043,0.010,0.018),ORANGE,"chest")
        part("Turbine logo | right blade",(0.055,0.509,1.20),(0.043,0.010,0.018),ORANGE,"chest")
        part("Turbine logo | hub",(0,0.523,1.20),(0.022,0.012,0.022),STRIPE,"chest")

        organic_union("Grisha head and neck",[
            ((0,0,2.17),(0.235,0.215,0.285)),
            ((0,-0.005,2.015),(0.145,0.145,0.16)),
            ((0,-0.055,2.045),(0.155,0.17,0.105)),
            ((-0.235,-0.005,2.16),(0.055,0.075,0.085)),
            ((0.235,-0.005,2.16),(0.055,0.075,0.085)),
            ((0,-0.205,2.145),(0.040,0.045,0.095)),
            ((0,-0.245,2.125),(0.050,0.045,0.040)),
            ((-0.125,-0.165,2.095),(0.080,0.065,0.055)),
            ((0.125,-0.165,2.095),(0.080,0.065,0.055)),
            ((0,-0.16,2.005),(0.105,0.065,0.045))
        ],SKIN,"head",groups,arm,0.025)
        face_features("Grisha face",2.15)
        part("Hair cap",(0,0.025,2.34),(0.24,0.22,0.12),HAIR,"head")
        # Layered swept fringe: varied tapered locks create a sculpted silhouette
        # rather than a row of identical spheres, while keeping the approved haircut.
        for i in range(13):
            x=-0.205+i*0.034
            phase=float(i)/12.0
            lock=part("Sculpted swept hair lock",(x,-0.095,2.405+0.030*math.sin(i*0.62)),(0.032+0.006*math.sin(i),0.105,0.062+0.012*math.cos(i*0.7)),HAIR,"head")
            lock.rotation_euler[1]=(-0.28+phase*0.56)
        for side in (-1,1):
            part("Hair temple transition",(side*0.207,-0.045,2.245),(0.038,0.070,0.095),HAIR,"head")
            part("Hair sideburn",(side*0.205,-0.005,2.20),(0.045,0.075,0.14),HAIR,"head")
        for side in (-1,1):
            upper_bone = "upper_arm.L" if side<0 else "upper_arm.R"
            lower_bone = "lower_arm.L" if side<0 else "lower_arm.R"
            thigh_bone = "thigh.L" if side<0 else "thigh.R"
            shin_bone = "shin.L" if side<0 else "shin.R"
            # Sleeves sit beyond the torso edge, leaving a clear human arm silhouette.
            part_rigid("Rounded shoulder cap",(side*arm_inner,0.0,1.68),(0.11,0.13,0.13),HOOD,upper_bone)
            limb("Hoodie upper sleeve",(side*arm_inner,0.0,1.67),(side*arm_outer,0.0,1.35),0.105,HOOD,upper_bone)
            limb("Hoodie forearm",(side*arm_outer,0.0,1.35),(side*arm_wrist,0.0,1.08),0.095,HOOD,lower_bone)
            part_rigid("Wrist cuff",(side*arm_wrist,0.0,1.075),(0.105,0.115,0.055),STRIPE,lower_bone)
            # Continuous trouser volumes overlap at the knee and ankle for a solid readable run silhouette.
            part("Upper trouser leg",(side*0.17,0.005,0.73),(0.235,0.225,0.43),PANTS,thigh_bone)
            part("Lower trouser leg",(side*0.18,-0.005,0.34),(0.205,0.205,0.34),PANTS,shin_bone)
            part("Knee reinforcement",(side*0.18,-0.205,0.58),(0.17,0.035,0.16),DARK,thigh_bone)
            part("Cargo pocket",(side*0.30,0.015,0.73),(0.075,0.19,0.20),PANTS,thigh_bone)
            part("Cargo pocket flap",(side*0.30,-0.085,0.82),(0.08,0.025,0.045),STRIPE,thigh_bone)
            part("Ankle cuff",(side*0.18,-0.015,0.17),(0.20,0.22,0.075),STRIPE,shin_bone)
            hand_bone = "lower_arm.L" if side<0 else "lower_arm.R"
            organic_union("Grisha continuous hand",[
                ((side*arm_wrist,0.0,1.045),(0.078,0.070,0.075)),
                ((side*(arm_wrist-0.015),0.0,0.975),(0.024,0.027,0.075)),
                ((side*(arm_wrist+0.025),0.0,0.965),(0.023,0.026,0.080)),
                ((side*(arm_wrist+0.065),0.0,0.970),(0.022,0.025,0.075)),
                ((side*(arm_wrist+0.105),0.0,0.980),(0.021,0.024,0.065)),
                ((side*(arm_wrist-0.075),-0.005,1.035),(0.030,0.030,0.070))
            ],SKIN,hand_bone,groups,arm)
            part("Sneaker",(side*0.18,-0.10,0.10),(0.16,0.27,0.105),SHOE,"shin.L" if side<0 else "shin.R")
            part("Sneaker sole",(side*0.18,-0.12,0.035),(0.17,0.28,0.035),STRIPE,"shin.L" if side<0 else "shin.R")
            part("Sneaker toe cap",(side*0.18,-0.245,0.115),(0.145,0.055,0.060),HOOD,"shin.L" if side<0 else "shin.R")
            part("Sneaker heel tab",(side*0.18,0.035,0.12),(0.10,0.035,0.075),YELLOW,"shin.L" if side<0 else "shin.R")
            for lace in range(3):
                part("Sneaker lace",(side*0.18,-0.305,0.12+lace*0.035),(0.10,0.012,0.012),STRIPE,"shin.L" if side<0 else "shin.R")
            part("White side stripe",(side*0.302,0.0,0.67),(0.018,0.025,0.24),STRIPE,"thigh.L" if side<0 else "thigh.R")
    else:
        tailored_torso("Work jacket",[(1.00,0.30,0.22,0.0),(1.15,0.41,0.27,0.0),(1.42,0.45,0.28,0.0),(1.70,0.49,0.29,0.0),(1.90,0.38,0.25,0.0),(2.00,0.27,0.20,0.0)],DARK,"chest")
        part("Reflective belt",(0,0.0,1.12),(0.49,0.30,0.095),YELLOW,"spine")
        part("Back reflective yoke",(0,0.292,1.83),(0.39,0.035,0.075),YELLOW,"chest")
        for side in (-1,1):
            part("Jacket reflective shoulder",(side*0.39,0.0,1.72),(0.07,0.30,0.045),YELLOW,"chest")
            part("Work jacket pocket",(side*0.27,-0.292,1.42),(0.15,0.035,0.15),DARK,"chest")
        part("Jacket seam",(0,0.305,1.24),(0.36,0.018,0.022),YELLOW,"chest")
        organic_union("Pursuer bald head and neck",[
            ((0,0,2.18),(0.25,0.23,0.30)),
            ((0,-0.005,2.015),(0.15,0.15,0.17)),
            ((0,-0.055,2.045),(0.165,0.18,0.11)),
            ((-0.25,-0.005,2.16),(0.058,0.078,0.09)),
            ((0.25,-0.005,2.16),(0.058,0.078,0.09)),
            ((0,-0.215,2.145),(0.042,0.047,0.10)),
            ((0,-0.255,2.125),(0.052,0.048,0.042)),
            ((-0.13,-0.17,2.095),(0.085,0.07,0.06)),
            ((0.13,-0.17,2.095),(0.085,0.07,0.06)),
            ((0,-0.165,2.005),(0.11,0.07,0.05))
        ],SKIN,"head",groups,arm,0.025)
        face_features("Pursuer face",2.16)
        # Pursuer identification uses a two-line industrial nameplate so the
        # full organisation and surname remain legible on a moving character.
        part("UTZ badge orange outer frame",(0,0.300,1.55),(0.285,0.026,0.155),ORANGE,"chest")
        part("UTZ badge dark inset",(0,0.324,1.55),(0.258,0.018,0.129),DARK,"chest")
        text_obj("УТЗ",(0,0.346,1.585),0.145,STRIPE)
        text_obj("ГРУЗДЕВ",(0,0.346,1.505),0.092,STRIPE)
        for side in (-1,1):
            upper_bone = "upper_arm.L" if side<0 else "upper_arm.R"
            lower_bone = "lower_arm.L" if side<0 else "lower_arm.R"
            thigh_bone = "thigh.L" if side<0 else "thigh.R"
            shin_bone = "shin.L" if side<0 else "shin.R"
            part_rigid("Rounded jacket shoulder",(side*arm_inner,0.0,1.68),(0.12,0.14,0.14),DARK,upper_bone)
            limb("Pursuer upper sleeve",(side*arm_inner,0.29,1.68),(side*arm_outer,0.0,1.32),0.12,DARK,upper_bone)
            limb("Pursuer forearm",(side*arm_outer,0.0,1.32),(side*arm_wrist,0.0,1.06),0.095,DARK,lower_bone)
            part_rigid("Reflective sleeve cuff",(side*arm_wrist,0.0,1.075),(0.105,0.115,0.055),YELLOW,lower_bone)
            part("Upper work trouser",(side*0.19,0.005,0.72),(0.25,0.24,0.44),DARK,thigh_bone)
            part("Lower work trouser",(side*0.20,-0.005,0.34),(0.22,0.22,0.36),DARK,shin_bone)
            part("Work knee pad",(side*0.20,-0.22,0.58),(0.18,0.04,0.16),YELLOW,thigh_bone)
            part("Boot cuff",(side*0.20,-0.015,0.16),(0.22,0.23,0.08),YELLOW,shin_bone)
            hand_bone = "lower_arm.L" if side<0 else "lower_arm.R"
            organic_union("Pursuer continuous gloved hand",[
                ((side*arm_wrist,0.0,1.045),(0.082,0.073,0.078)),
                ((side*(arm_wrist-0.015),0.0,0.975),(0.027,0.031,0.075)),
                ((side*(arm_wrist+0.032),0.0,0.965),(0.026,0.030,0.080)),
                ((side*(arm_wrist+0.079),0.0,0.970),(0.025,0.029,0.075)),
                ((side*(arm_wrist+0.126),0.0,0.980),(0.024,0.028,0.065)),
                ((side*(arm_wrist-0.075),-0.005,1.035),(0.034,0.036,0.070))
            ],DARK,hand_bone,groups,arm)
            part("Work boot",(side*0.20,-0.1,0.10),(0.17,0.28,0.12),SHOE,"shin.L" if side<0 else "shin.R")

    # Parent lettering and non-deforming detail to the rig as a whole.
    for obj in list(bpy.context.scene.objects):
        if obj.type=='MESH' and obj.parent is None and obj != arm:
            obj.parent=arm; obj.matrix_parent_inverse=arm.matrix_world.inverted()
            if obj.name in ("ПТТ","УТЗ Груздев","УТЗ","ГРУЗДЕВ"):
                vg=obj.vertex_groups.new(name="chest"); vg.add(list(range(len(obj.data.vertices))),1.0,'REPLACE')
                md=obj.modifiers.new("Deform | "+name,"ARMATURE"); md.object=arm

    # Export eleven genuinely distinct, pose-authored actions. Each profile is a five-pose
    # performance across the clip, with separate upper/lower limb, torso and head motion.
    scene=bpy.context.scene
    scene.frame_start=1
    scene.frame_end=25
    arm.animation_data_create()
    frames=(1,7,13,19,25)
    profiles={
      "Idle": {
        "spine":[(0,0,0),(0.012,0,0),(0,0,0),(-0.012,0,0),(0,0,0)],
        "chest":[(0,0,0),(0.018,0,0),(0,0,0),(-0.018,0,0),(0,0,0)],
        "head":[(0,0,0),(0,0.018,0),(0,0,0),(0,-0.018,0),(0,0,0)],
        "upper_arm.L":[(0,0,0)]*5,
        "upper_arm.R":[(0,0,0)]*5,
        "lower_arm.L":[(0,0,0)]*5,"lower_arm.R":[(0,0,0)]*5,
        "thigh.L":[(0,0,0)]*5,"thigh.R":[(0,0,0)]*5,
        "shin.L":[(0,0,0)]*5,"shin.R":[(0,0,0)]*5},
      "Run": {
        "spine": [(0.04,0,0)]*5, "chest": [(0.02,0,0)]*5, "head": [(0,0,0)]*5,
        "upper_arm.L": [(-0.55,0,-0.08),(0.05,0,-0.04),(0.55,0,0.08),(-0.05,0,0.04),(-0.55,0,-0.08)],
        "upper_arm.R": [(0.55,0,0.08),(-0.05,0,0.04),(-0.55,0,-0.08),(0.05,0,-0.04),(0.55,0,0.08)],
        "lower_arm.L": [(-0.35,0,0)]*5, "lower_arm.R": [(-0.35,0,0)]*5,
        "thigh.L": [(0.62,0,0),(-0.05,0,0),(-0.62,0,0),(0.05,0,0),(0.62,0,0)],
        "thigh.R": [(-0.62,0,0),(0.05,0,0),(0.62,0,0),(-0.05,0,0),(-0.62,0,0)],
        "shin.L": [(0.1,0,0),(0.65,0,0),(0.08,0,0),(0.0,0,0),(0.1,0,0)],
        "shin.R": [(0.08,0,0),(0.0,0,0),(0.1,0,0),(0.65,0,0),(0.08,0,0)]},
      "LaneChange": {
        "spine":[(0,0,-0.12),(0,0,-0.48),(0,0,-0.22),(0,0,0.08),(0,0,0)],
        "chest":[(0,0,-0.08),(0,0,-0.24),(0,0,-0.10),(0,0,0.04),(0,0,0)],
        "head":[(0,0,0.06),(0,0,0.20),(0,0,0.08),(0,0,-0.04),(0,0,0)],
        "upper_arm.L":[(-0.25,0,-0.2),(-0.85,0,-0.35),(-0.55,0,-0.18),(-0.2,0,0),(0,0,0)],
        "upper_arm.R":[(0.25,0,0.2),(0.7,0,0.35),(0.4,0,0.18),(0.1,0,0),(0,0,0)],
        "lower_arm.L":[(-0.2,0,0),(-0.55,0,0),(-0.25,0,0),(0,0,0),(0,0,0)],
        "lower_arm.R":[(-0.1,0,0),(-0.45,0,0),(-0.2,0,0),(0,0,0),(0,0,0)],
        "thigh.L":[(0,0,0),(0.25,0,-0.12),(0.12,0,0),(0,0,0),(0,0,0)],
        "thigh.R":[(0,0,0),(-0.18,0,0.12),(-0.08,0,0),(0,0,0),(0,0,0)]},
      "JumpTakeoff": {
        "spine":[(0.28,0,0),(0.08,0,0),(-0.25,0,0),(-0.18,0,0),(0,0,0)],
        "chest":[(0.12,0,0),(0.04,0,0),(-0.16,0,0),(-0.10,0,0),(0,0,0)],
        "head":[(-0.08,0,0),(0,0,0),(0.12,0,0),(0.08,0,0),(0,0,0)],
        "upper_arm.L":[(-0.25,0,-0.1),(-0.65,0,-0.12),(-1.25,0,-0.12),(-1.15,0,-0.08),(-0.35,0,0)],
        "upper_arm.R":[(-0.25,0,0.1),(-0.65,0,0.12),(-1.25,0,0.12),(-1.15,0,0.08),(-0.35,0,0)],
        "lower_arm.L":[(-0.15,0,0),(-0.25,0,0),(-0.35,0,0),(-0.25,0,0),(0,0,0)],
        "lower_arm.R":[(-0.15,0,0),(-0.25,0,0),(-0.35,0,0),(-0.25,0,0),(0,0,0)],
        "thigh.L":[(0.72,0,0),(0.25,0,0),(-0.25,0,0),(-0.15,0,0),(0,0,0)],
        "thigh.R":[(0.72,0,0),(0.25,0,0),(-0.25,0,0),(-0.15,0,0),(0,0,0)],
        "shin.L":[(0.45,0,0),(0.15,0,0),(0.05,0,0),(0.08,0,0),(0,0,0)],
        "shin.R":[(0.45,0,0),(0.15,0,0),(0.05,0,0),(0.08,0,0),(0,0,0)]},
      "Airborne": {
        "spine":[(-0.12,0,0),(-0.18,0,0),(-0.12,0,0),(-0.05,0,0),(-0.12,0,0)],
        "chest":[(-0.08,0,0),(-0.12,0,0),(-0.08,0,0),(0,0,0),(-0.08,0,0)],
        "head":[(0.08,0,0),(0.08,0,0),(0.04,0,0),(0,0,0),(0.08,0,0)],
        "upper_arm.L":[(-1.15,0,-0.18),(-1.05,0,-0.24),(-0.95,0,-0.18),(-1.0,0,-0.1),(-1.15,0,-0.18)],
        "upper_arm.R":[(-1.15,0,0.18),(-1.05,0,0.24),(-0.95,0,0.18),(-1.0,0,0.1),(-1.15,0,0.18)],
        "lower_arm.L":[(-0.25,0,0)]*5,"lower_arm.R":[(-0.25,0,0)]*5,
        "thigh.L":[(-0.38,0,0),(-0.48,0,0),(-0.38,0,0),(-0.28,0,0),(-0.38,0,0)],
        "thigh.R":[(-0.38,0,0),(-0.48,0,0),(-0.38,0,0),(-0.28,0,0),(-0.38,0,0)],
        "shin.L":[(0.55,0,0),(0.62,0,0),(0.55,0,0),(0.48,0,0),(0.55,0,0)],
        "shin.R":[(0.55,0,0),(0.62,0,0),(0.55,0,0),(0.48,0,0),(0.55,0,0)]},
      "Landing": {
        "spine":[(0,0,0),(0.25,0,0),(0.55,0,0),(0.30,0,0),(0.05,0,0)],
        "chest":[(0,0,0),(0.15,0,0),(0.30,0,0),(0.16,0,0),(0,0,0)],
        "head":[(0,0,0),(-0.12,0,0),(-0.18,0,0),(-0.08,0,0),(0,0,0)],
        "upper_arm.L":[(-0.75,0,-0.25),(-0.95,0,-0.35),(-0.55,0,-0.25),(-0.25,0,-0.1),(0,0,0)],
        "upper_arm.R":[(-0.75,0,0.25),(-0.95,0,0.35),(-0.55,0,0.25),(-0.25,0,0.1),(0,0,0)],
        "lower_arm.L":[(-0.2,0,0),(-0.45,0,0),(-0.25,0,0),(0,0,0),(0,0,0)],
        "lower_arm.R":[(-0.2,0,0),(-0.45,0,0),(-0.25,0,0),(0,0,0),(0,0,0)],
        "thigh.L":[(0.15,0,0),(0.65,0,0),(0.95,0,0),(0.45,0,0),(0,0,0)],
        "thigh.R":[(0.15,0,0),(0.65,0,0),(0.95,0,0),(0.45,0,0),(0,0,0)],
        "shin.L":[(0,0,0),(0.35,0,0),(0.75,0,0),(0.35,0,0),(0,0,0)],
        "shin.R":[(0,0,0),(0.35,0,0),(0.75,0,0),(0.35,0,0),(0,0,0)]},
      "Slide": {
        "spine":[(0.75,0,0),(0.92,0,0),(0.98,0,0),(0.88,0,0),(0.72,0,0)],
        "chest":[(0.28,0,0),(0.32,0,0),(0.30,0,0),(0.25,0,0),(0.20,0,0)],
        "head":[(-0.22,0,0),(-0.25,0,0),(-0.22,0,0),(-0.18,0,0),(-0.16,0,0)],
        "upper_arm.L":[(0.65,0,-0.12),(0.75,0,-0.12),(0.72,0,-0.12),(0.62,0,-0.12),(0.55,0,-0.12)],
        "upper_arm.R":[(0.65,0,0.12),(0.75,0,0.12),(0.72,0,0.12),(0.62,0,0.12),(0.55,0,0.12)],
        "lower_arm.L":[(-0.35,0,0)]*5,"lower_arm.R":[(-0.35,0,0)]*5,
        "thigh.L":[(0.55,0,0),(0.70,0,0),(0.72,0,0),(0.65,0,0),(0.5,0,0)],
        "thigh.R":[(0.55,0,0),(0.70,0,0),(0.72,0,0),(0.65,0,0),(0.5,0,0)],
        "shin.L":[(-0.25,0,0),(-0.35,0,0),(-0.32,0,0),(-0.25,0,0),(-0.18,0,0)],
        "shin.R":[(-0.25,0,0),(-0.35,0,0),(-0.32,0,0),(-0.25,0,0),(-0.18,0,0)]},
      "Stumble": {
        "spine":[(0,0,0),(0.22,0,-0.22),(0.42,0,-0.32),(0.18,0,0.18),(0,0,0)],
        "chest":[(0,0,0),(0.16,0,-0.15),(0.25,0,-0.18),(0.08,0,0.1),(0,0,0)],
        "head":[(0,0,0),(-0.15,0,0.18),(-0.25,0,0.28),(0.12,0,-0.18),(0,0,0)],
        "upper_arm.L":[(-0.3,0,-0.1),(-1.15,0,-0.65),(0.65,0,-0.75),(-0.85,0,-0.4),(-0.2,0,0)],
        "upper_arm.R":[(-0.3,0,0.1),(0.55,0,0.65),(-1.1,0,0.75),(0.72,0,0.4),(-0.2,0,0)],
        "lower_arm.L":[(-0.1,0,0),(-0.8,0,0.15),(-0.2,0,0),(0.25,0,0),(0,0,0)],
        "lower_arm.R":[(-0.1,0,0),(0.2,0,0),(0.85,0,0),(0.2,0,0),(0,0,0)],
        "thigh.L":[(0,0,0),(0.55,0,-0.18),(-0.45,0,0.18),(0.25,0,0),(0,0,0)],
        "thigh.R":[(0,0,0),(-0.42,0,0.18),(0.52,0,-0.18),(-0.2,0,0),(0,0,0)],
        "shin.L":[(0,0,0),(0.45,0,0),(0.7,0,0),(0.1,0,0),(0,0,0)],
        "shin.R":[(0,0,0),(0.1,0,0),(0.55,0,0),(0.65,0,0),(0,0,0)]},
      "JetpackFlight": {
        "spine":[(-0.30,0,0),(-0.34,0,0),(-0.30,0,0),(-0.26,0,0),(-0.30,0,0)],
        "chest":[(-0.18,0,0),(-0.20,0,0),(-0.18,0,0),(-0.15,0,0),(-0.18,0,0)],
        "head":[(0.10,0,0),(0.10,0,0),(0.08,0,0),(0.08,0,0),(0.10,0,0)],
        "upper_arm.L":[(-1.45,0,-0.28),(-1.50,0,-0.32),(-1.40,0,-0.28),(-1.45,0,-0.24),(-1.45,0,-0.28)],
        "upper_arm.R":[(-1.45,0,0.28),(-1.50,0,0.32),(-1.40,0,0.28),(-1.45,0,0.24),(-1.45,0,0.28)],
        "lower_arm.L":[(-0.2,0,0)]*5,"lower_arm.R":[(-0.2,0,0)]*5,
        "thigh.L":[(-0.48,0,0),(-0.52,0,0),(-0.48,0,0),(-0.44,0,0),(-0.48,0,0)],
        "thigh.R":[(-0.48,0,0),(-0.52,0,0),(-0.48,0,0),(-0.44,0,0),(-0.48,0,0)],
        "shin.L":[(0.58,0,0),(0.62,0,0),(0.58,0,0),(0.55,0,0),(0.58,0,0)],
        "shin.R":[(0.58,0,0),(0.62,0,0),(0.58,0,0),(0.55,0,0),(0.58,0,0)]},
      "CoinPickup": {
        "spine":[(0.05,0,0),(0.35,0,0),(0.55,0,0),(0.28,0,0),(0.05,0,0)],
        "chest":[(0,0,0),(0.15,0,0),(0.25,0,0),(0.10,0,0),(0,0,0)],
        "head":[(0,0,0),(0.22,0,0),(0.30,0,0),(0.15,0,0),(0,0,0)],
        "upper_arm.L":[(-0.15,0,-0.15),(-0.65,0,-0.28),(-1.10,0,-0.35),(-0.55,0,-0.22),(-0.15,0,-0.15)],
        "upper_arm.R":[(-0.15,0,0.15),(-0.35,0,0.25),(-0.65,0,0.35),(-0.30,0,0.20),(-0.15,0,0.15)],
        "lower_arm.L":[(-0.1,0,0),(-0.35,0,0),(-0.55,0,0),(-0.25,0,0),(-0.1,0,0)],
        "lower_arm.R":[(-0.1,0,0),(-0.25,0,0),(-0.35,0,0),(-0.2,0,0),(-0.1,0,0)],
        "thigh.L":[(0,0,0),(0.10,0,0),(0.18,0,0),(0.08,0,0),(0,0,0)],
        "thigh.R":[(0,0,0),(-0.08,0,0),(-0.12,0,0),(-0.05,0,0),(0,0,0)]},
      "Chase": {
        "spine":[(0.18,0,0),(0.24,0,0),(0.18,0,0),(0.12,0,0),(0.18,0,0)],
        "chest":[(0.10,0,0),(0.14,0,0),(0.10,0,0),(0.06,0,0),(0.10,0,0)],
        "head":[(-0.06,0,0),(-0.08,0,0),(-0.06,0,0),(-0.04,0,0),(-0.06,0,0)],
        "upper_arm.L":[(-0.82,0,-0.12),(-0.28,0,-0.08),(0.82,0,0.12),(0.28,0,0.08),(-0.82,0,-0.12)],
        "upper_arm.R":[(0.82,0,0.12),(0.28,0,0.08),(-0.82,0,-0.12),(-0.28,0,-0.08),(0.82,0,0.12)],
        "lower_arm.L":[(-0.48,0,0),(-0.28,0,0),(-0.48,0,0),(-0.28,0,0),(-0.48,0,0)],
        "lower_arm.R":[(-0.28,0,0),(-0.48,0,0),(-0.28,0,0),(-0.48,0,0),(-0.28,0,0)],
        "thigh.L":[(0.68,0,0),(0.12,0,0),(-0.68,0,0),(-0.12,0,0),(0.68,0,0)],
        "thigh.R":[(-0.68,0,0),(-0.12,0,0),(0.68,0,0),(0.12,0,0),(-0.68,0,0)],
        "shin.L":[(0.08,0,0),(0.72,0,0),(0.08,0,0),(0.0,0,0),(0.08,0,0)],
        "shin.R":[(0.08,0,0),(0.0,0,0),(0.08,0,0),(0.72,0,0),(0.08,0,0)]},
      "GameOverFall": {
        "spine":[(0,0,0),(0.22,0,0.28),(0.55,0,0.62),(0.92,0,0.85),(1.15,0,1.05)],
        "chest":[(0,0,0),(0.15,0,0.18),(0.32,0,0.42),(0.55,0,0.58),(0.72,0,0.72)],
        "head":[(0,0,0),(-0.10,0,0.12),(-0.22,0,0.22),(-0.30,0,0.28),(-0.35,0,0.32)],
        "upper_arm.L":[(-0.2,0,0),(0.45,0,-0.35),(0.75,0,-0.75),(0.95,0,-1.0),(1.05,0,-1.15)],
        "upper_arm.R":[(-0.2,0,0),(0.25,0,0.35),(0.65,0,0.75),(0.85,0,1.0),(0.95,0,1.15)],
        "lower_arm.L":[(0,0,0),(0.35,0,0),(0.55,0,0),(0.72,0,0),(0.85,0,0)],
        "lower_arm.R":[(0,0,0),(0.25,0,0),(0.45,0,0),(0.62,0,0),(0.75,0,0)],
        "thigh.L":[(0,0,0),(0.25,0,-0.15),(0.45,0,-0.28),(0.68,0,-0.35),(0.82,0,-0.4)],
        "thigh.R":[(0,0,0),(-0.18,0,0.15),(-0.35,0,0.28),(-0.55,0,0.35),(-0.7,0,0.4)],
        "shin.L":[(0,0,0),(0.18,0,0),(0.35,0,0),(0.48,0,0),(0.58,0,0)],
        "shin.R":[(0,0,0),(-0.12,0,0),(-0.25,0,0),(-0.38,0,0),(-0.48,0,0)]}
    }
    for clip_name, pose_data in profiles.items():
        action=bpy.data.actions.new(name=name+"_"+clip_name)
        arm.animation_data.action=action
        for bone_name, poses in pose_data.items():
            pose=arm.pose.bones[bone_name]
            pose.rotation_mode='XYZ'
            for frame, euler in zip(frames, poses):
                pose.rotation_euler=euler
                pose.keyframe_insert(data_path="rotation_euler",frame=frame,group=clip_name)
        # Blender 5.x stores keyframes in layered Action channel bags and
        # no longer exposes the legacy Action.fcurves collection. Blender's
        # default keyframe interpolation is BEZIER, so no legacy pass is needed.
        action.use_fake_user=True
    # Keep the exported model preview in a neutral pose; gameplay selects
    # Run explicitly when a new run begins.
    arm.animation_data.action=bpy.data.actions.get(name+"_Idle")
    bpy.ops.object.select_all(action='DESELECT'); arm.select_set(True)
    for o in bpy.context.scene.objects:
        if o != arm: o.select_set(True)
    bpy.context.view_layer.objects.active=arm
    path=os.path.join(OUT, name.lower()+".glb")
    bpy.ops.export_scene.gltf(filepath=path,export_format='GLB',use_selection=True,export_animations=True,export_skins=True,export_apply=True,export_animation_mode='ACTIONS')
    print("EXPORTED",path)

make_rig("Grisha",False)
make_rig("Pursuer",True)
