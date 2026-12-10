# Портреты

Источник — Google Диск, «Референсы / Портреты для игры (480×600)»: все лица уже приведены к одному
размеру и рамке 4:5. Файлы `<кто>_portrait_<n>_<выражение>.png` лежат здесь как
`<код>/<выражение>.png`.

| Диск | Код | Замены выражений |
|---|---|---|
| agnes | agnes | — (ещё hatred, cry, smile) |
| devka2 | veronika | hurt → afraid (ещё irritated, scheming) |
| hilda | hilda | — |
| horst | horst | — |
| khabalka | matilda | hungover → angry, tipsy → drunk, dead_drunk → drunk2 |
| laska | laska | — |
| noah | noah | norm → normal, strain → tremor (стадии стресса; ещё fear, cry, laugh) |
| pompushka | pia | confused → wary, pout → angry (ещё clueless, blank); Лия берёт лицо Пии (`npcs.json → portrait`) |
| shchuka | shchuka | — (ещё grief, smile) |
| sivy | sivy | — (ещё laugh, drunk, drunk_angry) |
| yon | yon | — (ещё sly) |

Выражение в игре: тег реплики `[#mood=…]`, иначе по состоянию (`Hud._portrait`): angry / drunk_angry,
wary, drunk / drunk2, calm. Нет файла — `Hud.PORTRAIT_FALLBACK`, потом calm, потом буква-заглушка.
