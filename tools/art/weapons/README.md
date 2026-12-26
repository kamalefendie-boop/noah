# Оружие (Blender)

## Меч Хорста и Латника

`python3 tools/art/weapons/sword/export.py [папка]` — нужны `pip install bpy opencv-python-headless`. Кладёт `assets/weapons/sword.glb`; с папкой — ещё `sword_wolf.blend` с полной краской 4096×1024.

- `build.py` — форма, `paint.py` — краска и тушь, `check.py` — сетка, вес и центр тяжести.
- Оси как у всего оружия: Y — вдоль клинка, Z — ширина, X — толщина, ноль — середина кулака.
- Два материала, `Steel | engraving` и `Hide | engraving`: по этим именам `burin/gear.gd` даёт стали и коже свой вид. Меш один — при выхватывании прячется целиком.
- Игровая сталь темнее исходной: шейдер снаряжения её высветляет.
- Клинок шире и тяжелее настоящего (2,1 кг), иначе с игровой камеры он пропадает.
- Поменялась форма — сверить: рукоять с `grips.json` (пальцы подогнаны под овал 29 × 46 мм), начало клинка с `impact/patina.gd → BLADES`, остриё (0,86 м) с `cast_equipment.gd` и `trace/trail.gd`. Следит `tests/test_sword_model.gd`.
