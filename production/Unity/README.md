# Unity editor handoff

Copy `Editor/SeatSwarmImport.cs` into the Unity project's `Assets/Editor` folder. In the editor, run **Tools → Seat Swarm → Import festival props** and choose this package's `production/Exchange/FBX` folder. The helper creates a new Assets folder for each import, checks each model for meshes and selects the results. It does not modify open scenes.

This optional helper targets Unity 6. It has not been run inside Unity. The models are static and use material colors. Review scale and adapt the imported materials for your render pipeline. Use the transparent game sprites in `app/Assets/Props` as color references.

[Unity model material import modes](https://docs.unity3d.com/6000.0/Documentation/ScriptReference/ModelImporterMaterialImportMode.html)
