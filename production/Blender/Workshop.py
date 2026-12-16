"""Reusable solid geometry and lit transparent render setup for Blender 4.3."""
import bpy
import bmesh
from math import sin, cos, pi
from mathutils import Matrix, Vector
from pathlib import Path

BASE = Path(__file__).resolve().parents[1]
SPRITES = BASE.parent / 'app' / 'Assets' / 'Props'
TAU = 2 * pi


def linear(hex_value):
    srgb = [int(hex_value[i:i+2], 16) / 255 for i in (0, 2, 4)]
    return tuple(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4 for v in srgb) + (1,)


def material(name, rgb, rough=.45, metal=0, glow=0):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    pbr = mat.node_tree.nodes.get('Principled BSDF')
    mat.diffuse_color = pbr.inputs['Base Color'].default_value = linear(rgb)
    pbr.inputs['Roughness'].default_value = rough
    pbr.inputs['Metallic'].default_value = metal
    if glow:
        pbr.inputs['Emission Color'].default_value = linear(rgb)
        pbr.inputs['Emission Strength'].default_value = glow
    return mat


def use_set(name):
    global collection, label
    label = name
    collection = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(collection)
    return collection


def group(name):
    global label
    label = name


def add(mesh, mat, loc=(0,0,0), angle=(0,0,0), smooth=True, weighted=False):
    if mat:
        mesh.materials.append(mat)
    obj = bpy.data.objects.new(label, mesh)
    obj.location = loc
    obj.rotation_euler = angle
    obj['Part'] = label
    collection.objects.link(obj)
    if smooth:
        mesh.polygons.foreach_set('use_smooth', [True]*len(mesh.polygons))
    if weighted:
        normal = obj.modifiers.new('Silky bevels','WEIGHTED_NORMAL')
        normal.weight = 75
        normal.keep_sharp = True
    return obj


def from_bm(bm, mat, **kwargs):
    mesh = bpy.data.meshes.new(label)
    bm.to_mesh(mesh)
    bm.free()
    return add(mesh, mat, **kwargs)


def box(loc, size, mat, radius=0, segments=3, rot=(0,0,0)):
    bm = bmesh.new()
    if collection.name == 'Bus':
        segments = max(1,segments-1)
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=size, verts=list(bm.verts))
    if radius:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(radius,min(size)*.49),
                        segments=segments, profile=.5, affect='EDGES', clamp_overlap=True)
    return from_bm(bm,mat,loc=loc,angle=rot,smooth=radius>0,weighted=radius>0)


def oval(loc, radius, mat, rot=(0,0,0), n=16, bands=8):
    bm = bmesh.new()
    if collection.name == 'Bus':
        n,bands=max(8,round(n*.7)),max(4,round(bands*.75))
    bmesh.ops.create_uvsphere(bm, u_segments=n, v_segments=bands, radius=1)
    bmesh.ops.scale(bm, vec=radius, verts=list(bm.verts))
    return from_bm(bm,mat,loc=loc,angle=rot)


def drum(loc, radius, height, mat, axis='z', bevel=0, n=24, end=None):
    bm = bmesh.new()
    if collection.name == 'Bus':
        n=max(6,round(n*.72))
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=n, radius1=radius,
                          radius2=end if end is not None else radius, depth=height)
    if bevel:
        bmesh.ops.bevel(bm, geom=[e for e in bm.edges if abs(e.verts[0].co.z-e.verts[1].co.z)<1e-6],
                        offset=min(height*.45,bevel), segments=2, profile=.5, affect='EDGES')
    rot = {'x':(0,pi/2,0),'y':(pi/2,0,0),'z':(0,0,0)}[axis]
    return from_bm(bm,mat,loc=loc,angle=rot,weighted=True)


def poly(vertices, faces, mat, smooth=True):
    mesh = bpy.data.meshes.new(label)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    return add(mesh,mat,smooth=smooth)


def tube(points, radius, mat, normal=(0,1,0), closed=False, sides=6):
    """Sweep a circular profile along a path, with a stable reference normal."""
    if collection.name == 'Bus':
        sides=max(4,sides-2)
    pts = [Vector(p) for p in points]
    rings, faces = [], []
    count = len(pts)
    for i,p in enumerate(pts):
        before = pts[i-1] if i > 0 or closed else p
        after = pts[(i+1)%count] if i < count-1 or closed else p
        tangent = (after-before).normalized()
        side = tangent.cross(Vector(normal)).normalized()
        if side.length < .1:
            side = tangent.orthogonal().normalized()
        up = side.cross(tangent)
        for j in range(sides):
            a = TAU*j/sides
            rings.append(p+radius*(cos(a)*up+sin(a)*side))
            if closed or i < count-1:
                l, m = i*sides, (i+1)%count*sides
                k = (j+1)%sides
                faces.append((l+j,l+k,m+k,m+j))
    if not closed:
        faces += [tuple(reversed(range(sides))),tuple(range((count-1)*sides,count*sides))]
    return poly(rings,faces,mat)


def ring(loc, radius, wire, mat, axis='z', n=28, sides=6):
    if collection.name == 'Bus':
        n=max(10,round(n*.72))
    a,b,c = loc
    points=[]
    for k in range(n):
        x,y = radius*cos(TAU*k/n), radius*sin(TAU*k/n)
        points.append({'x':(a,b+x,c+y),'y':(a+x,b,c+y),'z':(a+x,b+y,c)}[axis])
    return tube(points,wire,mat,normal={'x':(1,0,0),'y':(0,1,0),'z':(0,0,1)}[axis],closed=True,sides=sides)


def select(objects):
    bpy.ops.object.select_all(action='DESELECT')
    for obj in objects:
        obj.select_set(True)
    bpy.context.view_layer.objects.active=objects[0]


def finish(coll):
    """Apply shading modifiers and consolidate named components for interchange."""
    all_obj = list(coll.objects)
    select(all_obj)
    bpy.ops.object.convert(target='MESH')
    groups = {}
    for obj in coll.objects:
        groups.setdefault(obj['Part'],[]).append(obj)
    for label, group_objects in groups.items():
        select(group_objects)
        if len(group_objects)>1:
            bpy.ops.object.join()
        obj = bpy.context.view_layer.objects.active
        bpy.ops.object.transform_apply(location=True,rotation=True,scale=True)
        obj.name = obj.data.name = coll.name+' · '+label
        if 'Part' in obj: del obj['Part']
    select(list(coll.objects))


def export(coll):
    select(list(coll.objects))
    for fmt in ('GLB','FBX'):
        folder=BASE/'Exchange'/fmt
        folder.mkdir(parents=True,exist_ok=True)
        path=folder/(coll.name+'.'+fmt.lower())
        if fmt == 'GLB':
            bpy.ops.export_scene.gltf(filepath=str(path),export_format='GLB',use_selection=True,
                export_texcoords=False,export_animations=False,export_cameras=False,export_lights=False)
        else:
            bpy.ops.export_scene.fbx(filepath=str(path),use_selection=True,object_types={'MESH'},
                use_triangles=True,add_leaf_bones=False,bake_anim=False,axis_forward='-Z',axis_up='Y',
                apply_unit_scale=True,apply_scale_options='FBX_SCALE_UNITS')
        print('EXPORT',path.name,path.stat().st_size)


def prepare_scene():
    if not bpy.app.background:
        raise RuntimeError('Use a clean batch invocation. This job replaces the working scene.')
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.context.preferences.filepaths.save_version=0
    bpy.context.preferences.edit.use_global_undo=False
    s = bpy.context.scene
    s.render.engine='CYCLES'
    s.cycles.device='CPU'
    s.cycles.use_denoising=False
    s.cycles.use_adaptive_sampling=True
    s.cycles.adaptive_threshold=.025
    s.cycles.max_bounces=4
    s.cycles.diffuse_bounces=2
    s.cycles.glossy_bounces=2
    s.cycles.sample_clamp_indirect=4
    s.cycles.seed=227
    s.render.film_transparent=True
    s.render.resolution_percentage=100
    s.render.image_settings.file_format='PNG'
    s.render.image_settings.color_mode='RGBA'
    s.render.image_settings.color_depth='8'
    s.render.image_settings.compression=75
    s.view_settings.view_transform='AgX'
    s.view_settings.look='AgX - Medium High Contrast'
    s.world=bpy.data.worlds.new('Porcelain bounce')
    s.world.use_nodes=True
    n=s.world.node_tree.nodes['Background']
    n.inputs[0].default_value=(.94,.91,.87,1)
    n.inputs[1].default_value=.68
    return s


def set_light(name,target,relative,color,power,size):
    lamp=bpy.data.lights.new(name,'AREA')
    lamp.color=color
    lamp.shape='DISK'
    lamp.size=size
    lamp.energy=power
    obj=bpy.data.objects.new(name,lamp)
    bpy.context.scene.collection.objects.link(obj)
    obj.location=Vector(target)+Vector(relative)
    obj.rotation_euler=(-Vector(relative)).to_track_quat('-Z','Y').to_euler()
    return obj


def render(collection, direction, size, samples, output, exposure=0, margin=1.07):
    """Automatically frame the actual silhouette in a square-pixel orthographic camera."""
    scene=bpy.context.scene
    for c in scene.collection.children:
        c.hide_render=(c!=collection)
    data=bpy.data.cameras.new(collection.name+' · hero')
    camera=bpy.data.objects.new(data.name,data)
    scene.collection.objects.link(camera)
    scene.camera=camera
    data.type='ORTHO'
    data.clip_start=.01
    data.clip_end=1000
    quat=(-Vector(direction)).normalized().to_track_quat('-Z','Y')
    camera.rotation_euler=quat.to_euler()
    bpy.context.view_layer.update()
    projected=[quat.inverted() @ (obj.matrix_world @ vertex.co) for obj in collection.objects for vertex in obj.data.vertices]
    lo=Vector(min(p[i] for p in projected) for i in range(3))
    hi=Vector(max(p[i] for p in projected) for i in range(3))
    ext=hi-lo
    center=quat@((lo+hi)*.5)
    w,h=size
    data.ortho_scale=margin*max(w,h)*max(ext.x/w,ext.y/h)
    camera.location=center+Vector(direction).normalized()*max(5,data.ortho_scale*2)
    scale=max(ext.x,ext.y)*.25
    lights=[set_light(name,center,Vector(pos)*scale,color,power*scale**2,spread*scale)
            for name,pos,color,power,spread in
            [('Warm key',(-2.9,-4.2,5.2),(1,.81,.57),575,4),
             ('Cool fill',(4.8,-1,3.2),(.73,.86,1),330,4),
             ('Honey rim',(-2,3.4,4.4),(1,.63,.31),835,3.4)]]
    scene.render.resolution_x=w
    scene.render.resolution_y=h
    scene.cycles.samples=samples
    scene.view_settings.exposure=exposure
    output.mkdir(parents=True,exist_ok=True)
    scene.render.filepath=str(output/(collection.name+'.png'))
    bpy.ops.render.render(write_still=True)
    scene.render.filepath='//'
    for obj in [camera]+lights:
        bpy.data.objects.remove(obj,do_unlink=True)
    for c in scene.collection.children:
        c.hide_render=False


def profile(center, path, depth, mat, axis='y'):
    a,b,c=center
    vertices=[]
    for t in [-depth*.5,depth*.5]:
        for x,y in path:
            vertices.append({'x':(a+t,b+x,c+y),'y':(a+x,b-t,c+y),'z':(a+x,b+y,c+t)}[axis])
    n=len(path)
    faces=[tuple(reversed(range(n))),tuple(range(n,2*n))]
    faces+=[(j,(j+1)%n,n+(j+1)%n,n+j) for j in range(n)]
    return poly(vertices,faces,mat,smooth=False)


def panel(center, width, height, depth, radius, mat, axis='y', n=4):
    if collection.name == 'Bus':
        n=max(1,n-2)
    path=[]
    r=min(width/2-.0001,height/2-.0001,radius)
    for i,(u,v) in enumerate([(1,1),(-1,1),(-1,-1),(1,-1)]):
        for j in range(n+1):
            a=pi/2*(i+j/n)
            path.append((u*(width*.5-r)+r*cos(a),v*(height*.5-r)+r*sin(a)))
    return profile(center,path,depth,mat,axis)


def duplicate(source, loc, scale, turn=0):
    matrix=Matrix.Translation(Vector(loc)) @ Matrix.Rotation(turn,4,'Z') @ Matrix.Scale(scale,4)
    for original in source.objects:
        obj=original.copy()
        obj.data=original.data.copy()
        obj.matrix_world=matrix @ original.matrix_world
        obj['Part']=label
        collection.objects.link(obj)
