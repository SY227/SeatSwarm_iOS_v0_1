# Festival prop workshop

These original static props carry the same red, jade, honey and brass palette from the first bus ride to the festival. The app reads four transparent PNG renders from `app/Assets/Props`. The editable scene, object exports and editor helpers stay out of the iOS app bundle.

| Prop | Transparent render | Geometry |
| --- | --- | --- |
| Bus | 960 × 600 | Jade carriage, folded doors, individual wheels, luggage rack, leather travel cases, checked picnic roll and pendant lamps |
| Lantern | 512 × 768 | Pleated paper, knotted tassel, carrying hoop, pierced-looking gold ornament and a luminous flame emblem |
| Blanket | 640 × 384 | Checked weave, spiral ends, leather binding and buckles |
| Ticket | 640 × 384 | Scalloped stock, binding marks and a foiled star seal |

Open [Festival.blend](Blender/Festival.blend) in Blender 4.3.2. Each prop has its own collection. The shaded display uses meters and a Z-up workspace. The [GLB](Exchange/GLB) files retain material appearance for glTF viewers. [FBX](Exchange/FBX) files contain static meshes with embedded material colors. The side facing the visible bus doors is negative Y. The bus travels along positive X.

## Rebuild

From the repository root, use a separate background process. The first command regenerates the editable scene, exports and PNGs from the Blender scripts. Save hand edits elsewhere first. The second command reopens the source and imports each exchange file into an empty scene. It also checks dimensions, triangle counts, materials, external dependencies and transparent edges.

```bash
blender --background --factory-startup --python-exit-code 1 --python production/Blender/Festival.py
blender --background --factory-startup --python-exit-code 1 --python production/Blender/verify.py
```

For a quick composition check, append `-- --draft /tmp/festival-drafts --only Bus Lantern` to the first command. This mode writes only small preview images. All geometry, winding, colors, camera framing and lights come from the two local scripts. Production sprites use CPU Cycles with an 84-sample cap and the AgX view transform. The [validation log](Blender/checks.txt) records independent Blender reimports.

## Editor handoff

Use the optional [Unity helper](Unity/README.md) or [Unreal helper](Unreal/README.md) to bring the same objects into another project. No third-party asset downloads are required. Blender was used to create and render these props. Unity, Unreal Engine and Tripo were not run.
