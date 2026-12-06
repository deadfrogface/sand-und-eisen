"""Mixamo → Godot: Figur + Animationen zu einer GLB bündeln.

Aufruf (Blender 5.3, ohne Oberfläche):
  blender -b --factory-startup -P tools/blender/mixamo_pack.py -- --char <figur.fbx> --anims <ordner> --out <datei.glb>

- Figur: Mixamo-Download „FBX Binary, With Skin, T-Pose“ oder eine .blend aus tools/blender/tripo_rig.py.
- Animationen: Mixamo-Downloads „FBX Binary, Without Skin“ (Laufen mit „In Place“). Dateiname = Animationsname in Godot,
  z. B. idle.fbx, run.fbx, slash.fbx. Andere Namen lassen sich über anims.json (Dateiname → Name) abbilden.
- Das Netz wird nach dem stärksten Knochen je Fläche in Teile getrennt (part_head, part_armR, part_armL, part_legR,
  part_legL, part_torso), damit Godot Glieder einzeln abtrennen kann. Alle Teile bleiben am selben Skelett.
- --maps pbr (Standard) behält Normalen- und Rauheitskarte, --maps color nur die Farbe.
- --tex 0 lässt Texturen weg (Figur wird im Shader eingefärbt), sonst werden sie auf höchstens --tex Pixel verkleinert.
- Knochen verlieren das Präfix „mixamorig:“ (Godot-Pfade ohne Doppelpunkt).
"""
import bpy
import bmesh
import json
import os
import sys

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
args = {argv[i].lstrip("-"): argv[i + 1] for i in range(0, len(argv) - 1, 2)}
CHAR = args["char"]
ANIMS = args.get("anims", "")
OUT = args["out"]
MAPS = args.get("maps", "pbr")  # pbr = Farbe + Normale + Rauheit, color = nur Farbe
TEX = int(args.get("tex", "1024"))  # 0 = Texturen weglassen, sonst größte Kantenlänge

# Knochen → Teil (Kinder erben über die Kette)
PART_ROOTS = {
    "Neck": "head", "Head": "head",
    "RightShoulder": "armR", "LeftShoulder": "armL",
    "RightUpLeg": "legR", "LeftUpLeg": "legL",
}


def clean(name: str) -> str:
    return name.split(":")[-1]


def reset() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def import_fbx(path: str) -> list:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path, automatic_bone_orientation=False, ignore_leaf_bones=True)
    return [o for o in bpy.data.objects if o not in before]


def part_of_bone(arm, bone_name: str) -> str:
    b = arm.data.bones.get(bone_name)
    while b is not None:
        p = PART_ROOTS.get(clean(b.name))
        if p:
            # Schulter gehört zum Rumpf, erst der Oberarm zum Arm
            if clean(b.name).endswith("Shoulder") and clean(bone_name).endswith("Shoulder"):
                return "torso"
            if clean(b.name) == "Neck" and clean(bone_name) == "Neck":
                return "torso"
            return p
        b = b.parent
    return "torso"


def split_parts(arm, mesh_obj) -> None:
    groups = {g.index: g.name for g in mesh_obj.vertex_groups}
    me = mesh_obj.data
    vpart = []
    for v in me.vertices:
        best, w = "torso", -1.0
        for g in v.groups:
            if g.weight > w and g.group in groups:
                best, w = part_of_bone(arm, groups[g.group]), g.weight
        vpart.append(best)
    parts = sorted(set(vpart))
    for part in parts:
        if part == "torso":
            continue
        dup = mesh_obj.copy()
        dup.data = mesh_obj.data.copy()
        bpy.context.collection.objects.link(dup)
        bm = bmesh.new()
        bm.from_mesh(dup.data)
        kill = [f for f in bm.faces if not _face_in(f, vpart, part)]
        bmesh.ops.delete(bm, geom=kill, context="FACES")
        bm.to_mesh(dup.data)
        bm.free()
        dup.name = "part_" + part
    bm = bmesh.new()
    bm.from_mesh(me)
    kill = [f for f in bm.faces if not _face_in(f, vpart, "torso")]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.to_mesh(me)
    bm.free()
    mesh_obj.name = "part_torso" if mesh_obj.name != "part_torso" else mesh_obj.name


def _face_in(f, vpart, part) -> bool:
    votes = [vpart[v.index] for v in f.verts]
    return max(set(votes), key=votes.count) == part


def main() -> None:
    reset()
    if CHAR.lower().endswith(".blend"):  # z. B. aus tools/blender/tripo_rig.py
        bpy.ops.wm.open_mainfile(filepath=CHAR)
        new = list(bpy.data.objects)
    else:
        new = import_fbx(CHAR)
    arm = next(o for o in new if o.type == "ARMATURE")
    meshes = [o for o in new if o.type == "MESH"]
    # alle Netze zu einem, dann in Teile trennen
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    body = bpy.context.view_layer.objects.active
    split_parts(arm, body)
    arm.name = "Gladiator"
    arm.animation_data_create()

    names = {}
    mapf = os.path.join(ANIMS, "anims.json") if ANIMS else ""
    if mapf and os.path.exists(mapf):
        names = json.load(open(mapf, encoding="utf-8"))
    files = sorted(f for f in os.listdir(ANIMS) if f.lower().endswith(".fbx")) if ANIMS else []
    for f in files:
        name = names.get(f, os.path.splitext(f)[0])
        objs = import_fbx(os.path.join(ANIMS, f))
        src = next((o for o in objs if o.type == "ARMATURE"), None)
        act = src.animation_data.action if src and src.animation_data else None
        if act is None:
            print("ANIM: keine Bewegung in", f)
        else:
            act.name = name
            act.use_fake_user = True
            tr = arm.animation_data.nla_tracks.new()
            tr.name = name
            strip = tr.strips.new(name, int(act.frame_range[0]), act)
            strip.name = name
            tr.mute = True
            print("ANIM:", name, int(act.frame_range[1] - act.frame_range[0]), "Bilder")
        for o in objs:
            bpy.data.objects.remove(o, do_unlink=True)
    arm.animation_data.action = None

    for b in arm.data.bones:
        b.name = clean(b.name)
    for o in bpy.data.objects:
        if o.type == "MESH":
            for g in o.vertex_groups:
                g.name = clean(g.name)

    for img in list(bpy.data.images):
        low = (img.filepath + img.name).lower()
        drop = ("metal",) if MAPS == "pbr" else ("normal", "rough", "metal")
        if TEX <= 0 or any(k in low for k in drop):
            bpy.data.images.remove(img)
        elif max(img.size) > TEX:
            f = TEX / max(img.size)
            img.scale(int(img.size[0] * f), int(img.size[1] * f))
    os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_animations=True,
                              export_animation_mode="NLA_TRACKS", export_yup=True, export_apply=False,
                              export_force_sampling=True, export_optimize_animation_size=True)
    print("OUT:", OUT, [o.name for o in bpy.data.objects])


main()
