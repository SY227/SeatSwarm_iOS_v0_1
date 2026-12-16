# Unreal Editor handoff

Enable the Python Editor Script and Editor Scripting Utilities plugins in your Unreal Engine 5 project. Run `ImportFestival.py` through the editor's Python script command, keeping the archive folder structure intact. The helper resolves the adjacent `Exchange/FBX` folder and imports four props into a new folder under `/Game`. It saves these new assets, reports the static meshes in the Output Log and leaves existing content and levels alone.

The helper has not been executed in Unreal Editor. Different FBX import backends can split meshes or treat emission differently. Check scale and lighting before placing the props. Compare against the rendered references under `app/Assets/Props`.

[Unreal AssetImportTask](https://dev.epicgames.com/documentation/en-us/unreal-engine/python-api/class/AssetImportTask?application_version=5.5) · [FBX import options](https://dev.epicgames.com/documentation/en-us/unreal-engine/python-api/class/FbxImportUI?application_version=5.5)
