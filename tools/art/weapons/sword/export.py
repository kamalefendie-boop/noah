"""Меч Хорста и Латника: python3 tools/art/weapons/sword/export.py [папка для sword_wolf.blend] -> assets/weapons/sword.glb"""
import sys, tempfile
from pathlib import Path
import bpy, cv2
import numpy as np
sys.path.insert(0, str(Path(__file__).parent))
import build, paint

ROOT = Path(__file__).resolve().parents[4]
QUALITY = 93


def game_paint(name, src):
    """Игре — вдвое меньше краски. Шейдер снаряжения высветляет сталь, поэтому она темнее: ярче крови ничего не должно быть."""
    if name == "steel":
        f = src.astype(np.float32) / 255
        src = (255 * f ** 1.45 * .92).round().astype(np.uint8)
    return cv2.resize(src, None, fx=.5, fy=.5, interpolation=cv2.INTER_AREA)


def run(keep=None):
    parts, steel, hide = build.build()
    with tempfile.TemporaryDirectory() as tmp:
        sheets = {}
        for mat, name, img in zip((steel, hide), ("steel", "hide"), paint.paint()):
            src = np.round(np.clip(img, 0, 1)[..., ::-1] * 255).astype(np.uint8)
            tex = mat.node_tree.nodes.new("ShaderNodeTexImage")
            tex.location = (-400, 200)
            sheets[name] = (tex, src)
            tex.image = _load(tmp, "sword_" + name, src)
            shader = mat.node_tree.nodes["Principled BSDF"]
            mat.node_tree.links.new(tex.outputs[0], shader.inputs["Base Color"])
            shader.inputs["Roughness"].default_value = .9
            shader.inputs["Metallic"].default_value = 0.
            mat.use_backface_culling = True
        bpy.ops.object.select_all(action="DESELECT")
        for part in parts:
            part.select_set(True)
        bpy.context.view_layer.objects.active = parts[0]
        bpy.ops.object.join()                       # один меш: при выхватывании прячется одна вещь
        sword = bpy.context.view_layer.objects.active
        sword.name = sword.data.name = "sword"
        if keep:
            Path(keep).mkdir(parents=True, exist_ok=True)
            bpy.ops.wm.save_as_mainfile(filepath=str(Path(keep) / "sword_wolf.blend"), compress=True)
        for name, (tex, src) in sheets.items():
            tex.image = _load(tmp, "sword_" + name + "_game", game_paint(name, src))
        bpy.ops.export_scene.gltf(filepath=str(ROOT / "assets/weapons/sword.glb"), export_format="GLB", use_selection=True,
                                  export_yup=True, export_image_format="JPEG", export_image_quality=QUALITY, export_tangents=False)


def _load(folder, name, img):
    path = Path(folder) / (name + ".png")
    cv2.imwrite(str(path), img)
    out = bpy.data.images.load(str(path))
    out.name = name
    out.pack()
    return out


if __name__ == "__main__":
    run(sys.argv[1] if len(sys.argv) > 1 else None)
