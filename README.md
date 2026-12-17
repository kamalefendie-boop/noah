# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 1/5: NO-251 · Слияние и проверка main — свободно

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
| [NO-113](https://github.com/kamalefendie-boop/noah/issues/113) | Важные находки аудита В3–В12 | Пауза | agent-94490bd96fd0673a | Слиты В5-бой, В6-В8, В10. Ждут: В12, В5 прочее, В9 (Идеи) · core/settings.gd |
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | По согласованию | — |  |
| [NO-138](https://github.com/kamalefendie-boop/noah/issues/138) | Каркас: убрать лагерь и сеттинг из системных имён | Пауза | agent-80f9f5ca582f92c0 | Ждёт NO-198: остаток в scenes/camp.gd (строка о теле и имя сцены). Код остальной части слит, PR #205, 34c9174. · scenes/day_tasks.gd |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | Свободно | — |  |
| [NO-246](https://github.com/kamalefendie-boop/noah/issues/246) | Почистить старые логи тестов на компьютере автора | По согласованию | — |  |
| [NO-251](https://github.com/kamalefendie-boop/noah/issues/251) | Значок «доносит» над тем, кто идёт доносить на Ноя | На ревью | agent-733f1fce8ed5b04f | [PR #252](https://github.com/kamalefendie-boop/noah/pull/252) · Значок «доносит» · scenes/world_view.gd, core/relations.gd, tests/test_report_mark.gd, tests/test_report_mark.gd.uid, docs/world-system.md, docs/code-notes.md |
| [NO-253](https://github.com/kamalefendie-boop/noah/issues/253) | Пол первой арки — тёмная вода, камни брода, границы покрытий и проба печати | В работе | codex-a00a11e5ffbad4bd | docs/art/ground, assets/ground, tools/art/ground, shaders/ground.gdshader, shaders/ground_water.gdshader, shaders/ground_print.gdshader, shaders/ground_print.gdshader.uid, scenes/levels/ground_test.gd, scenes/levels/ground_test.tscn, tests/test_ground_layout.gd |
