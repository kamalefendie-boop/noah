# Проба палатки отряда · #283

## Свет под холстом · #381

[До и после при size 7](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/tent/light-7.jpg) · [До и после при size 13](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/tent/light-13.jpg)

Слева исходный свет из #283, справа исправленный. Верхняя пара рядов без бумаги, нижняя с ней. В обеих версиях совпадают положение камеры, размер и фаза стойки Ноя. На листах фрагменты 1920 × 1080 в исходном масштабе.

Полная оболочка отбрасывает тень даже во время среза. Видимые полотнища и стойка у входа делят геометрию со своими невидимыми копиями для теней. Проём у входа сохраняется. Когда Ной на пороге, стойка под креплением плавно исчезает за 0,3 с. После отхода от входа возвращается.

Тёплый OmniLight3D без теней под коньком освещает вещи и Ноя внутри. Маска исключает землю, наружную ткань и Ноя снаружи. Земля под палаткой остаётся в ровной тени. В проверке на GPU кадры земли без предметов и фигуры совпали попиксельно на обоих масштабах при закрытой палатке, половине перехода, полном срезе и на пороге, с включённым и выключенным внутренним светом.

## Исходная проба · #283

[А1 и Д рядом с env_09](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/tent/compare.png) · [Четыре положения](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/tent/overview.jpg) · [Слой, size 7](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/tent/size7.jpg) · [Слой, size 13](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/tent/size13.jpg)

Открыть `scenes/levels/tent_test.tscn` и нажать F6. Клавиши WASD двигают Ноя по экрану, колесо меняет размер от 7 до 13, O переключает бумагу и тушь. В начале Ной перед палаткой. Чтобы увидеть разрез, идти вверх. Для полного силуэта встать вплотную за глухим торцом слева. Для сравнения слоя общий Grade скрывается на время пробы и возвращается при выходе. Настройки не меняются.

- Взяты светлая ткань А1 с новой крапинкой и грязным подолом, все Б, В, Г и Е. Стоячие вещи Д перерисованы с высокого ракурса, сундук собран из объёмных досок, крышки и оковки. [Первые рисунки](choices/selection.png) и [запросы](choices/prompts.md) сохранены отдельно.
- Холст 1024 × 1024, развёртка около 170 пикселей на метр. Кромка с грязью у земли. Габариты предметов в метрах указаны в `scenes/levels/tent/items.gd`. Для стоячих картинок используется видимый размер с учётом ракурса. Нормали стен определяют ближний торец и скат. За 0,3 с экранный дизеринг убирает ближнюю часть выше 0,4 м и жердь.
- Та же сцена земли, камера и слой печати. Тени принимает отдельная плоскость. Силуэт через Stencil X-Ray работает на копиях материалов только в экземпляре сцены. Показывается перекрытая часть фигуры.
- Только визуальная проба. Основание определяет разрез, столкновений со стенами и предметами нет. С основной игрой сцена не связана.

## Воспроизведение

После получения файлов LFS и импорта проекта:

```powershell
godot_console --headless -s addons/gut/gut_cmdln.gd -gdir=res://tests -gselect=test_tent.gd -gexit
godot_console --resolution 1920x1080 --borderless --disable-vsync -s res://tools/art/tent/capture.gd -- "$env:TEMP/noah-tent"
```

Получится 16 PNG в разрешении 1920 × 1080. Для сравнения зафиксирована поза на 0,35 с цикла стойки. В таблицах показаны фрагменты в исходных пикселях. Заново вырезать предметы из утверждённых листов можно через `godot_console --headless -s res://tools/art/tent/pack.gd`, затем повторить импорт. Готовые текстуры уже в `assets/tent/`.

## Доработки во встроенном imagegen

### А1

Edit the FIRST image A1 into ONE 1024x1024 square seamless repeatable game albedo map of weathered coarse linen tent canvas. Flat front orthographic scan of material, covers entire square. Preserve the A1 four dark uneven vertical hand-stitched seams in their original positions and tiny hand repairs. CRUCIAL change: remove all broad folds, all gradients of light and shadow, no baked highlights or directional light. Flat uniform desaturated pale warm biscuit flax beige ground, NOT orange, with fine black ink freckles, short scratchy engraved hatch strokes and tiny ink splatter everywhere over entire surface as on the lightest tent panels of the SECOND image. Distinct near-black pin dots like a distressed medieval pen and ink etching. Concentrate weathering at the very BOTTOM edge: a band of irregularly rising umber mud splash and fine vertical dark dried drips with ragged speckled tops on bottom 15%, fades into the linen above. Left and right edges must meet. No objects, no environment, no borders, no labels.

### Д

Redraw the first sprite sheet as FOUR isolated assets on transparent background with a major CAMERA ANGLE change, all seen from HIGH ABOVE looking down at 50 degrees below horizontal, three-quarter orthographic RPG view. Match camera of crate and barrels in reference 2. Drastically foreshorten: we see the entire TOP of each object. Preserve dense antique woodcut etching style, black ink hatching, worn muted umber and tan colors. Wide landscape transparent sheet, four completely separate silhouettes in a horizontal row with clear gaps. Left to right: (1) fat patched sack from above with tied mouth like a rosette toward CENTER of rounded shoulders and folds radiating out like spokes, (2) smaller darker squat sack seen from above with full tied top exposed, (3) standing round wooden shield turned obliquely to camera, seen steeply from above, prominent thick top edge, iron rim, rivets, boss, faded red band, shield reads as an inclined diagonal ELLIPSE not a front view circle; (4) entire long wooden spear leaning slightly to the right, iron point at top with visible top facet, foreshortened from high oblique angle. Absolutely NO chest or box, no ground, no drop shadows or glow, no text, objects do not touch or overlap.

### Дерево

One seamless square flat game albedo texture of rough weathered medieval wood planking. Closely follow ONLY the ink drawing style and muted dark brown oak wood on the crates of this reference. 8 horizontal planks extending edge to edge, each the same height, grain horizontal with long black-ink etched fibers, deep scratches and a few small knots, very thin dark gaps, carved lines in faded tan and dark walnut umber, hand-engraved woodcut, flat even diffuse lighting. Face-on flat projection. No hardware, no perspective, no edges of crate, no frames, no objects, no lettering.
