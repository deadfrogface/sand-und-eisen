"""Tripo-Requisit (Helm, Schild, Waffe) auf die Maße und Lage von SeGear bringen und als GLB speichern.

Aufruf (Blender 5.3, ohne Oberfläche):
  blender -b --factory-startup -P tools/blender/prop_pack.py -- --in <tripo.fbx|glb|zip-Ordner> --out assets/gear/<name>.glb \
      --kind weapon|shield|helmet|prop --size <Meter> [--rot x,y,z] [--grip 0.12] [--faces 6000] [--tex 1024]

Lage wie SeGear (scripts/gfx/gear.gd):
- weapon: längste Achse wird −Y, Griff im Ursprung (--grip = Anteil der Länge vom oberen Ende), --size = Gesamtlänge
- shield: flachste Achse wird +Y (Vorderseite), Mitte im Ursprung, --size = Durchmesser
- helmet: Mitte der Öffnung im Ursprung, oben +Y, --size = Breite; vorn = −Z (mit --rot nachdrehen)
- prop: steht auf dem Boden (Unterkante y = 0), Mitte über dem Ursprung, --size = Höhe; vorn = +Z (zur Kamera)
--rot dreht vorher (Grad, XYZ), falls Tripo die Form anders hinstellt. --faces verringert die Flächen (Decimate).
"""
import bpy
import os
import sys
from mathutils import Euler, Vector, Matrix
from math import radians

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
args = {argv[i].lstrip("-"): argv[i + 1] for i in range(0, len(argv) - 1, 2)}
KIND = args.get("kind", "weapon")
SIZE = float(args.get("size", "1.0"))
FACES = int(args.get("faces", "6000"))
TEX = int(args.get("tex", "1024"))
GRIP = float(args.get("grip", "0.12"))


def load(path: str) -> list:
    before = set(bpy.data.objects)
    low = path.lower()
    if low.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    elif low.endswith(".obj"):
        bpy.ops.wm.obj_import(filepath=path)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.data.objects if o not in before]


def main() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    objs = load(args["in"])
    meshes = [o for o in objs if o.type == "MESH"]
    for o in objs:
        if o.type != "MESH":
            o.select_set(False)
    bpy.ops.object.select_all(action="DESELECT")
    for m in meshes:
        m.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.parent = None
    for x in list(bpy.data.objects):
        if x is not o:
            bpy.data.objects.remove(x, do_unlink=True)
    o.name = os.path.splitext(os.path.basename(args["out"]))[0]
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if "rot" in args:
        # direkt am Netz drehen: glTF-Objekte stehen auf Quaternion, rotation_euler würde nichts bewirken
        r = [radians(float(v)) for v in args["rot"].split(",")]
        o.data.transform(Euler(r, "XYZ").to_matrix().to_4x4())

    if FACES > 0 and len(o.data.polygons) > FACES:
        d = o.modifiers.new("weniger", "DECIMATE")
        d.ratio = FACES / len(o.data.polygons)
        bpy.ops.object.modifier_apply(modifier=d.name)

    vs = [v.co.copy() for v in o.data.vertices]
    lo = Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs)))
    hi = Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs)))
    ext = hi - lo
    c = (lo + hi) / 2
    # Blender: Z oben, glTF-Export macht daraus +Y (Godot). Godot −Z (vorn) = Blender +Y.
    if KIND == "weapon":
        # Hauptachse (PCA, Tripo stellt Waffen oft schräg) → Blender Z (Godot Y), oberes Ende = Griff
        import numpy as np
        pts = np.array([v.co[:] for v in o.data.vertices])
        mean = pts.mean(axis=0)
        w, vec = np.linalg.eigh(np.cov((pts - mean).T))
        axis = Vector(vec[:, int(np.argmax(w))].tolist()).normalized()
        if axis.z < 0:
            axis = -axis
        rot = axis.rotation_difference(Vector((0, 0, 1))).to_matrix().to_4x4()
        o.data.transform(Matrix.Translation(-Vector(mean.tolist())))
        o.data.transform(rot)
        vs = [v.co for v in o.data.vertices]
        top = max(v.z for v in vs)
        bot = min(v.z for v in vs)
        s = SIZE / (top - bot)
        o.data.transform(Matrix.Scale(s, 4))
        top *= s
        bot *= s
        if "flip" in args:
            o.data.transform(Matrix.Rotation(radians(180), 4, "X"))
            top, bot = -bot, -top
        o.data.transform(Matrix.Translation((0, 0, -(top - (top - bot) * GRIP))))
    elif KIND == "shield":
        ax = min(range(3), key=lambda i: ext[i])
        if ax == 0:
            rot = Matrix.Rotation(radians(-90), 4, "Y")
        elif ax == 1:
            rot = Matrix.Rotation(radians(90), 4, "X")
        else:
            rot = Matrix.Identity(4)
        o.data.transform(Matrix.Translation(-c))
        o.data.transform(rot)
        vs = [v.co for v in o.data.vertices]
        d = max(max(v.x for v in vs) - min(v.x for v in vs), max(v.y for v in vs) - min(v.y for v in vs))
        o.data.transform(Matrix.Scale(SIZE / d, 4))
        if "flip" in args:
            o.data.transform(Matrix.Rotation(radians(180), 4, "X"))
    elif KIND == "prop":
        o.data.transform(Matrix.Translation(Vector((-c.x, -c.y, -lo.z))))
        o.data.transform(Matrix.Scale(SIZE / ext.z, 4))
    else:  # helmet
        o.data.transform(Matrix.Translation(Vector((-c.x, -c.y, -lo.z))))
        o.data.transform(Matrix.Scale(SIZE / max(ext.x, ext.y), 4))
        # Öffnung etwas über dem unteren Rand: Kopfmitte
        o.data.transform(Matrix.Translation((0, 0, -ext.z * SIZE / max(ext.x, ext.y) * 0.3)))
    o.location = (0, 0, 0)

    for img in list(bpy.data.images):
        low = (img.filepath + img.name).lower()
        if "metal" in low:
            continue
        if TEX > 0 and max(img.size) > TEX:
            f = TEX / max(img.size)
            img.scale(int(img.size[0] * f), int(img.size[1] * f))
        # als PNG-Datei neu schreiben: Blenders eingebettete JPEGs kann Godot nicht immer lesen
        tmp = os.path.join(bpy.app.tempdir, "%s.png" % bpy.path.clean_name(img.name))
        img.filepath_raw = tmp
        img.file_format = "PNG"
        img.save()
        img.unpack(method="REMOVE") if img.packed_file else None
        img.filepath = tmp
        img.reload()
    os.makedirs(os.path.dirname(os.path.abspath(args["out"])), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=args["out"], export_format="GLB", export_yup=True, export_animations=False)
    vs = [v.co for v in o.data.vertices]
    print("OUT:", args["out"], len(o.data.polygons), "Flächen",
          "x", round(min(v.x for v in vs), 3), round(max(v.x for v in vs), 3),
          "y", round(min(v.y for v in vs), 3), round(max(v.y for v in vs), 3),
          "z", round(min(v.z for v in vs), 3), round(max(v.z for v in vs), 3))


main()
