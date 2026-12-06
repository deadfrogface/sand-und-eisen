"""Tripo-Figur (T-Pose, ohne Skelett) auf das Mixamo-Skelett setzen, damit alle Mixamo-Animationen passen.

Aufruf (Blender 5.3, ohne Oberfläche):
  blender -b --factory-startup -P tools/blender/tripo_rig.py -- --mesh <tripo.fbx> --skel <mixamo_figur.fbx> --out <figur.blend>

Ablauf:
1. Mixamo-Figur (z. B. Mannequin) laden: Skelett behalten, ihr Netz dient als Gewichtsvorlage.
2. Tripo-Netz laden, auf die Höhe der Mixamo-Figur skalieren und mittig stellen.
3. Skelett und Vorlage-Netz an die Proportionen anpassen: Höhe gleich, Arme bis zu den Händen der Tripo-Figur,
   Armhöhe auf die Höhe ihrer Arme.
4. Gewichte: erst automatisch (Bone Heat); scheitert das, von der Vorlage übertragen (nächste Fläche).
Ergebnis ist eine .blend, die tools/blender/mixamo_pack.py statt einer FBX lesen kann.
"""
import bpy
import sys
from mathutils import Vector

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
args = {argv[i].lstrip("-"): argv[i + 1] for i in range(0, len(argv) - 1, 2)}


def imp(path: str) -> list:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.fbx(filepath=path, ignore_leaf_bones=True)
    return [o for o in bpy.data.objects if o not in before]


def world_verts(o) -> list:
    return [o.matrix_world @ v.co for v in o.data.vertices]


def measure(vs: list) -> dict:
    """Höhe, Spannweite und Armhöhe (Mitte der Armquerschnitte bei 70 % der halben Spannweite)."""
    zmin = min(v.z for v in vs)
    zmax = max(v.z for v in vs)
    span = max(abs(v.x) for v in vs)
    probe = [v.z for v in vs if abs(abs(v.x) - span * 0.7) < span * 0.04]
    arm_z = (min(probe) + max(probe)) / 2 if probe else zmin + (zmax - zmin) * 0.8
    return {"zmin": zmin, "h": zmax - zmin, "span": span, "arm_z": arm_z}


def apply_all(o) -> None:
    bpy.ops.object.select_all(action="DESELECT")
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    sk_objs = imp(args["skel"])
    arm = next(o for o in sk_objs if o.type == "ARMATURE")
    tmpl = [o for o in sk_objs if o.type == "MESH"]
    bpy.ops.object.select_all(action="DESELECT")
    for m in tmpl:
        m.select_set(True)
    bpy.context.view_layer.objects.active = tmpl[0]
    if len(tmpl) > 1:
        bpy.ops.object.join()
    tmpl = bpy.context.view_layer.objects.active
    tmpl.name = "Vorlage"
    src = measure(world_verts(tmpl))

    new = imp(args["mesh"])
    body = next(o for o in new if o.type == "MESH")
    for o in new:
        if o is not body:
            bpy.data.objects.remove(o, do_unlink=True)
    body.name = "Figur"
    apply_all(body)
    vs = world_verts(body)
    m0 = measure(vs)
    s = src["h"] / m0["h"]
    cx = (min(v.x for v in vs) + max(v.x for v in vs)) / 2
    cy = (min(v.y for v in vs) + max(v.y for v in vs)) / 2
    for v in body.data.vertices:
        v.co = Vector(((v.co.x - cx) * s, (v.co.y - cy) * s, (v.co.z - m0["zmin"]) * s + src["zmin"]))
    dst = measure(world_verts(body))
    print("MASS Vorlage", {k: round(v, 3) for k, v in src.items()}, "Figur", {k: round(v, 3) for k, v in dst.items()})

    # Abbildung Vorlage → Figur: Arme (außerhalb der Schulter) in x gestreckt und in z verschoben
    shoulder_x = src["span"] * 0.18
    kx = (dst["span"] - shoulder_x) / max(src["span"] - shoulder_x, 0.01)
    dz = dst["arm_z"] - src["arm_z"]

    def fit(p: Vector) -> Vector:
        q = p.copy()
        if abs(p.x) > shoulder_x:
            sign = 1.0 if p.x > 0 else -1.0
            q.x = sign * (shoulder_x + (abs(p.x) - shoulder_x) * kx)
            w = min(1.0, (abs(p.x) - shoulder_x) / (shoulder_x * 0.6))
            q.z = p.z + dz * w
        return q

    mw = tmpl.matrix_world
    inv = mw.inverted()
    for v in tmpl.data.vertices:
        v.co = inv @ fit(mw @ v.co)
    bpy.ops.object.select_all(action="DESELECT")
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    aw = arm.matrix_world
    ainv = aw.inverted()
    for eb in arm.data.edit_bones:
        eb.head = ainv @ fit(aw @ eb.head)
        eb.tail = ainv @ fit(aw @ eb.tail)
    bpy.ops.object.mode_set(mode="OBJECT")

    # Gewichte: Bone Heat, sonst Übertragung von der Vorlage
    for o in (body, tmpl):
        for mod in list(o.modifiers):
            if mod.type == "ARMATURE":
                o.modifiers.remove(mod)
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    ok = True
    try:
        bpy.ops.object.parent_set(type="ARMATURE_AUTO")
    except RuntimeError as e:
        ok = False
        print("GEWICHTE: Bone Heat fehlgeschlagen:", e)
    empty = sum(1 for v in body.data.vertices if not v.groups)
    if not ok or empty > len(body.data.vertices) * 0.02:
        print("GEWICHTE: Übertragung von der Vorlage (ohne Gruppe: %d)" % empty)
        for g in list(body.vertex_groups):
            body.vertex_groups.remove(g)
        for g in tmpl.vertex_groups:
            body.vertex_groups.new(name=g.name)
        dt = body.modifiers.new("Gewichte", "DATA_TRANSFER")
        dt.object = tmpl
        dt.use_vert_data = True
        dt.data_types_verts = {"VGROUP_WEIGHTS"}
        dt.vert_mapping = "POLYINTERP_NEAREST"
        bpy.context.view_layer.objects.active = body
        bpy.ops.object.datalayout_transfer(modifier=dt.name)
        bpy.ops.object.modifier_apply(modifier=dt.name)
        if not any(m.type == "ARMATURE" for m in body.modifiers):
            am = body.modifiers.new("Skelett", "ARMATURE")
            am.object = arm
        body.parent = arm
        body.matrix_parent_inverse = arm.matrix_world.inverted()
    else:
        print("GEWICHTE: Bone Heat ok")
    bpy.data.objects.remove(tmpl, do_unlink=True)
    bpy.ops.wm.save_as_mainfile(filepath=args["out"])
    print("OUT:", args["out"], len(body.data.vertices), "Punkte")


main()
