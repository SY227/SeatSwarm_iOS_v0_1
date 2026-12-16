#if UNITY_EDITOR
using System;
using System.IO;
using System.Collections.Generic;
using UnityEditor;
using UnityEngine;

// Optional editor helper. The source game has no runtime Unity dependency.
namespace SeatSwarm.Art
{
    public static class SeatSwarmImport
    {
        private static readonly string[] Props = { "Bus", "Lantern", "Blanket", "Ticket" };

        [MenuItem("Tools/Seat Swarm/Import festival props")]
        public static void Import()
        {
            var input = EditorUtility.OpenFolderPanel("Select production/Exchange/FBX", "", "");
            if (String.IsNullOrEmpty(input)) return;
            foreach (var name in Props)
                if (!File.Exists(Path.Combine(input, name + ".fbx")))
                    throw new FileNotFoundException("Missing " + name + ".fbx in " + input);

            // Choose a new folder even when a previous import exists.
            var id = AssetDatabase.CreateFolder("Assets", "SeatSwarmProps");
            var destination = AssetDatabase.GUIDToAssetPath(id);
            if (String.IsNullOrEmpty(destination)) throw new IOException("Cannot create art folder.");
            var imported = new List<UnityEngine.Object>();
            foreach (var name in Props)
            {
                var file = name + ".fbx";
                var path = destination + "/" + file;
                File.Copy(Path.Combine(input, file), Path.GetFullPath(path), false);
                AssetDatabase.ImportAsset(path, ImportAssetOptions.ForceSynchronousImport);
                var importer = AssetImporter.GetAtPath(path) as ModelImporter;
                if (importer == null) throw new IOException("No model importer for " + path);
                importer.importAnimation = false;
                importer.importCameras = false;
                importer.importLights = false;
                importer.materialImportMode = ModelImporterMaterialImportMode.ImportStandard;
                importer.importNormals = ModelImporterNormals.Import;
                importer.globalScale = 1.0f;
                importer.SaveAndReimport();
                var model = AssetDatabase.LoadAssetAtPath<GameObject>(path);
                if (model == null || model.GetComponentsInChildren<MeshFilter>(true).Length == 0)
                    throw new InvalidDataException("No meshes in " + file);
                imported.Add(model);
            }
            Selection.objects = imported.ToArray();
            Debug.Log($"Imported {imported.Count} festival props under {destination}.");
        }
    }
}
#endif
