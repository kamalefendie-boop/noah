# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 2/5: NO-107, NO-113 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-037](https://github.com/kamalefendie-boop/noah/issues/37) | Видимость Ноя и его клетки в толпе | На ревью | codex-6c4e68921ff008d2 | [PR #70](https://github.com/kamalefendie-boop/noah/pull/70) · Черновик 8c6254a на e9de09e. GUT 876/876. Не сливать до проверки итоговых моделей. · scenes/noah_locator.gd, scenes/noah_locator.gd.uid, tests/test_noah_locator.gd, tests/test_noah_locator.gd.uid |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-085](https://github.com/kamalefendie-boop/noah/issues/85) | Бой — компактная сводка хода и единое оформление панели Ноя | Свободно | — | Решение автора 14.12: сводку хода оставить как в #36; остаток #85 — проверка глазами на отыгрыше |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-109](https://github.com/kamalefendie-boop/noah/issues/109) | Значки состояний и иконки предметов (ждёт картинки) | Свободно | — |  |
| [NO-107](https://github.com/kamalefendie-boop/noah/issues/107) | Пролог: настоящий начальный бой (ждёт автора) | В работе | agent-864c8a764cfd3b92 | data/grey/combats/prologue_edge.json, data/grey/paths, data/grey/snapshots, data/grey/prologue.json, tests/test_grey_prologue.gd, tests/test_prologue_fight.gd, tests/test_prologue_fight.gd.uid, docs/plan.md |
| [NO-113](https://github.com/kamalefendie-boop/noah/issues/113) | Важные находки аудита В3–В12 | На ревью | agent-94490bd96fd0673a | [PR #211](https://github.com/kamalefendie-boop/noah/pull/211) · В7, В5 бой: PR 211, GUT 1109/1109 · core/rule_words.gd, tests/test_audit_v7.gd, tests/test_audit_v7.gd.uid, core/combat.gd, core/combat_strikes.gd, core/combat_holds.gd, core/combat_ai.gd, core/arc_data.gd, data/combat.json, docs/code-notes.md |
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | По согласованию | — |  |
| [NO-138](https://github.com/kamalefendie-boop/noah/issues/138) | Каркас: убрать лагерь и сеттинг из системных имён | Пауза | agent-80f9f5ca582f92c0 | Ждёт NO-198: остаток в scenes/camp.gd (строка о теле и имя сцены). Код остальной части слит, PR #205, 34c9174. · scenes/day_tasks.gd |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | Свободно | — |  |
| [NO-198](https://github.com/kamalefendie-boop/noah/issues/198) | Интерфейс: разрезать hud.gd и camp.gd | В работе | agent-733f1fce8ed5b04f | Автор 17.12 01:45: чат-владелец не найден, задачу передал agent-733f1fce8ed5b04f. Часть 1 (PR 202) слита. · scenes/hud.gd, scenes/camp.gd |
| [NO-208](https://github.com/kamalefendie-boop/noah/issues/208) | Пол мира первой арки — земля, тропы, берег и вода | В работе | codex-a00a11e5ffbad4bd | Пробы 3×3 и масштаб готовы. До масок согласовать выход goblin_camp за северный край на 1 м. Ветка codex/208-ground, 59cfc65. · docs/art/ground, assets/ground, tools/art/ground, scenes/levels/ground_test.gd, scenes/levels/ground_test.gd.uid, scenes/levels/ground_test.tscn, shaders/ground.gdshader, shaders/ground.gdshader.uid, shaders/ground_water.gdshader, shaders/ground_water.gdshader.uid, tests/test_ground_layout.gd, tests/test_ground_layout.gd.uid |
