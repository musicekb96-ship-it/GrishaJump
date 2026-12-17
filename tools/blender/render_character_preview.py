import bpy, os, math
from mathutils import Vector
ROOT=os.path.abspath(os.path.join(os.path.dirname(__file__),"..",".."))
ASSET=os.path.join(ROOT,"godot","assets","characters")
OUT=os.path.join(ROOT,"build","character-preview.png")
os.makedirs(os.path.dirname(OUT),exist_ok=True)
bpy.ops.object.select_all(action='SELECT'); bpy.ops.object.delete(use_global=False)
def material(name,color,metal=0.0,rough=0.65):
 m=bpy.data.materials.new(name); m.diffuse_color=(*color,1); m.use_nodes=True
 p=m.node_tree.nodes.get("Principled BSDF"); p.inputs["Base Color"].default_value=(*color,1); p.inputs["Metallic"].default_value=metal; p.inputs["Roughness"].default_value=rough
 return m
def cube(name,loc,scale,mat):
 bpy.ops.mesh.primitive_cube_add(size=1,location=loc); o=bpy.context.object; o.name=name; o.dimensions=scale; bpy.ops.object.transform_apply(location=False,rotation=False,scale=True); o.data.materials.append(mat); bevel=o.modifiers.new("Soft manufactured edges","BEVEL"); bevel.width=0.06; bevel.segments=3; o.modifiers.new("Weighted normals","WEIGHTED_NORMAL"); return o
def area(loc,power,size,color):
 bpy.ops.object.light_add(type='AREA',location=loc); l=bpy.context.object; l.data.energy=power; l.data.shape='DISK'; l.data.size=size; l.data.color=color; l.rotation_euler=(Vector((0,0,1.3))-l.location).to_track_quat('-Z','Y').to_euler()
# Ground and stylized terminal backdrop
ground=material("Asphalt",(.075,.095,.12),.12,.88); rail=material("Steel",(.38,.48,.56),.82,.28); sleeper=material("Rail timber",(.19,.12,.075),0,.9); cont=material("Container blue",(.025,.16,.29),.3,.52); yellow=material("Safety yellow",(.95,.48,.025),.2,.4)
cube("Terminal ground",(0,0,-.16),(14,10,.3),ground)
for x in (-1.0,1.0):
 cube("Rail",(x,0,.03),(.11,9,.12),rail)
for z in [i*.48-4 for i in range(18)]: cube("Sleeper",(0,z,-.005),(2.65,.16,.09),sleeper)
for x in (-3.5,3.5):
 cube("Container",(x,1.4,1.1),(1.6,4.0,2.4),cont)
 for i in range(12): cube("Container corrugation",(x+(-.82 if x<0 else .82),-0.45+i*.31,1.1),(.045,.035,2.2),rail)
# Import character GLBs; face them toward camera at y=-7.
for filename, xpos in (("grisha.glb",-1.05),("pursuer.glb",1.05)):
 path=os.path.join(ASSET,filename)
 bpy.ops.import_scene.gltf(filepath=path)
 imported=list(bpy.context.selected_objects)
 roots=[o for o in imported if o.parent is None]
 for root in roots: root.location.x += xpos; root.location.y += 0.1
# Lights
area((-4,-5,7),1100,6,(1.0,.73,.48)); area((4,-1,5),900,5,(.35,.58,1.0)); area((0,4,6),1300,4,(1,.86,.66))
# Camera framing
bpy.ops.object.camera_add(location=(0,-8.8,3.2)); cam=bpy.context.object; cam.rotation_euler=(Vector((0,0,1.15))-cam.location).to_track_quat('-Z','Y').to_euler(); cam.data.lens=52; bpy.context.scene.camera=cam
scene=bpy.context.scene; scene.render.engine='CYCLES'; scene.cycles.samples=24; scene.cycles.device='CPU'
scene.render.resolution_x=1200; scene.render.resolution_y=1200; scene.render.resolution_percentage=100
scene.world.color=(.12,.16,.22)
scene.view_settings.view_transform='AgX'
scene.render.image_settings.file_format='PNG'; scene.render.filepath=OUT
bpy.ops.render.render(write_still=True)
print("PREVIEW_RENDERED",OUT)
