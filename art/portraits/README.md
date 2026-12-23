# Портреты

Источник — Google Диск, «Референсы / Портреты для игры (480×600)»: все лица уже приведены к одному
размеру и рамке 4:5. Файлы `<кто>_portrait_<n>_<выражение>.png` лежат здесь как
`<код>/<выражение>.png`. С 10 декабря 2026 портреты обозных девок на Диске названы по именам
(раньше `pompushka_*`, `devka2_*`, `khabalka_*`; папки «Пия», «Вероника», «Матильда»).

| Диск | Код | Замены выражений |
|---|---|---|
| agnes | agnes | — (ещё hatred, cry, smile) |
| hilda | hilda | — |
| horst | horst | — |
| laska | laska | — |
| matilda | matilda | hungover → angry, tipsy → drunk, dead_drunk → drunk2 |
| noah | noah | norm → normal, strain → tremor (стадии стресса; ещё fear, cry, laugh) |
| pia | pia | confused → wary, pout → angry (ещё clueless, blank); Лия берёт лицо Пии (`npcs.json → portrait`) |
| shchuka | shchuka | — (ещё grief, smile) |
| sivy | sivy | — (ещё laugh, drunk, drunk_angry) |
| veronika | veronika | hurt → afraid (ещё irritated, scheming) |
| yon | yon | — (ещё sly) |

Выражение в игре: тег реплики `[#mood=…]`, иначе по состоянию (`Hud._portrait`): angry / drunk_angry,
wary, drunk / drunk2, calm. Нет файла — `Hud.PORTRAIT_FALLBACK`, потом calm, потом буква-заглушка.

## Бойцы без имени

`beggar`, `spearman`, `archer`, `knight`, `goblin_chief` — по одному лицу `calm.png`, вырезаны из концептов
«Референсы / Концепт-арты» (Оборванец, Копейщик, Арбалетчик, Латник, Гоблин-вожак), фон — под пергамент
именных портретов. Код — имя модели из `figures.json`. Дозорные берут лицо своей модели.
