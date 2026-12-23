# Предметы лагеря (Blender)

`python3 tools/art/props/build.py [wine|water|cauldron]` — нужен `pip install bpy`. Кладёт GLB и лист 1024×1024 в `assets/props/`.

- Рисунок дерева и камня берётся из `assets/mill`, тушь, штриховка и тени под обручами рисуются в текстуре (`ink_texture.py`).
- Контур — вывернутая оболочка, материал `ink`. Остальное — `paint`.
- Узел `Fill` — содержимое (вино, вода, рагу), в игре скрывается, когда предмет пуст. `Ember` — светящиеся угли.
- Показ — `scenes/levels/camp_objects.gd`, шейдер `assets/props/prop_ink.gdshader`: принимает свет как роспись.
- Какая модель у предмета — `objects.json → visual` и `PAINTED` в `scenes/levels/story_view.gd`.
- Кадры проверять в Forward+: в режиме Compatibility слой времени суток не виден.

## Набор мелочи

`python3 tools/art/props/kit.py` — одним файлом `camp_kit.glb` + лист 2048×2048: посуда, инструменты, вещи Ноя, мебель палатки лекарки. Имя узла — имя вещи.

- Показ — `scenes/levels/prop_kit.gd`: `make("bucket")`. Материал и контур общие на весь набор.
- Утварь людей за работой — `camp_utensils.gd`; вещи на земле — `loose_props.gd` (код вещи → модель); вещь в руках Ноя — `hand_load.gd`; палатка Хильды по концепту `env_48` — `healer_room.gd`.
- Новая вещь в `items.json` без модели лежит узелком, а `tests/test_prop_kit.gd` падает: добавьте модель в `kit.py`.
