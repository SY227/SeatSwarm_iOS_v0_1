"""Check that the source and each exchange mesh agree in physical size.

Run in Blender's batch mode. This opens a fresh scene for each import.
"""
import bpy
import math
import struct
import json
import sys
from pathlib import Path

if not bpy.app.background:
    raise RuntimeError("Use blender --background --factory-startup --python-exit-code 1 --python verify.py")

BASE = Path(__file__).resolve().parents[1]
ART = BASE.parent / 'app' / 'Assets' / 'Props'
SIZES = {'Bus': (960, 600), 'Lantern': (512, 768), 'Blanket': (640, 384), 'Ticket': (640, 384)}
names = sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else list(SIZES)


def measure(objects):
    meshes = [obj for obj in objects if obj.type == 'MESH']
    assert meshes, 'Missing model'
    vertices = [obj.matrix_world @ v.co for obj in meshes for v in obj.data.vertices]
    assert all(math.isfinite(a) for v in vertices for a in v), 'Invalid transform'
    faces = sum(len(f.vertices)-2 for obj in meshes for f in obj.data.polygons)
    extents = [max(v[i] for v in vertices) - min(v[i] for v in vertices) for i in range(3)]
    assert min(extents) > 0.001 and faces > 64
    assert len({material.name for m in meshes for material in m.data.materials if material}) >= 3
    return extents, faces


source = BASE / 'Blender' / 'Festival.blend'
bpy.ops.wm.open_mainfile(filepath=str(source), load_ui=False)
assert not any(bpy.utils.blend_paths(absolute=True, packed=False)), 'External Blender dependency'
metrics = {name: measure(bpy.data.collections[name].all_objects) for name in names}
for name in names:
    image = ART / (name + '.png')
    header = image.read_bytes()[:32]
    assert header[:8] == b'\x89PNG\r\n\x1a\n'
    assert header[25] == 6, 'PNG requires RGBA'
    assert tuple(struct.unpack('>II',header[16:24])) == SIZES[name]
    loaded = bpy.data.images.load(str(image))
    alpha = loaded.pixels[:][3::4]
    assert min(alpha) == 0 and max(alpha) > 0.99
    w,h = SIZES[name]
    assert not any(alpha[:w] + alpha[-w:] + alpha[::w] + alpha[w-1::w]), 'Clipped outer edge'
    for fmt in ('glb','fbx'):
        path = BASE / 'Exchange' / fmt.upper() / (name + '.' + fmt)
        if fmt == 'glb':
            raw=path.read_bytes()
            magic,version,size,chunk_size,kind = struct.unpack('<4sIII4s',raw[:20])
            assert (magic,version,size,kind)==(b'glTF',2,len(raw),b'JSON')
            scene = json.loads(raw[20:20+chunk_size])
            assert not any('uri' in b for b in scene['buffers']+scene.get('images',[]))
        bpy.ops.wm.read_factory_settings(use_empty=True)
        if fmt=='glb':
            bpy.ops.import_scene.gltf(filepath=str(path))
        else:
            bpy.ops.import_scene.fbx(filepath=str(path))
        bounds,faces = measure(bpy.context.scene.objects)
        extent,count = metrics[name]
        assert all(abs(a-b) < 0.003 for a,b in zip(bounds,extent)), (name,fmt,bounds,extent)
        assert faces == count, (name,fmt,faces,count)
        print(f'CHECK {name} {fmt.upper()} triangles={faces} size_m={",".join(f"{d:.4f}" for d in bounds)} bytes={path.stat().st_size}')
print(f'CHECK {len(names)} props, {2*len(names)} mesh imports and {len(names)} alpha renders')
