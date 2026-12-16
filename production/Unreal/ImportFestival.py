"""Execute in an Unreal Editor project with Python scripting enabled."""
from pathlib import Path
import unreal


def import_props():
    source = Path(__file__).resolve().parents[1] / 'Exchange' / 'FBX'
    files = [source / (name + '.fbx') for name in ['Bus', 'Lantern', 'Blanket', 'Ticket']]
    for path in files:
        if not path.is_file():
            raise FileNotFoundError(path)

    lib = unreal.EditorAssetLibrary
    root = '/Game/SeatSwarmProps'
    suffix = 1
    while lib.does_directory_exist(root):
        suffix += 1
        root = '/Game/SeatSwarmProps_' + str(suffix)

    tasks = []
    for path in files:
        ui = unreal.FbxImportUI()
        ui.set_editor_property('mesh_type_to_import', unreal.FBXImportType.FBXIT_STATIC_MESH)
        ui.set_editor_property('import_as_skeletal', False)
        ui.set_editor_property('import_mesh', True)
        ui.set_editor_property('import_textures', False)
        ui.set_editor_property('import_materials', True)
        ui.set_editor_property('import_animations', False)
        data = ui.get_editor_property('static_mesh_import_data')
        data.set_editor_property('combine_meshes', True)
        data.set_editor_property('auto_generate_collision', False)

        task = unreal.AssetImportTask()
        task.set_editor_property('filename', str(path))
        task.set_editor_property('destination_path', root + '/' + path.stem)
        task.set_editor_property('automated', True)
        task.set_editor_property('save', True)
        task.set_editor_property('replace_existing', False)
        task.set_editor_property('options', ui)
        tasks.append(task)

    unreal.AssetToolsHelpers.get_asset_tools().import_asset_tasks(tasks)
    for path in files:
        folder = root + '/' + path.stem
        imported = lib.list_assets(folder, recursive=True, include_folder=False)
        meshes = [p for p in imported if isinstance(lib.load_asset(p), unreal.StaticMesh)]
        if not meshes:
            raise RuntimeError('No static mesh was imported for ' + path.name + '. See the Output Log.')
        unreal.log(path.name + ' imported ' + ', '.join(meshes))


if __name__ == '__main__':
    import_props()
