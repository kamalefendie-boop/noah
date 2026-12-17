# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 3/5: NO-121, NO-284, NO-300 · Слияние и проверка main — свободно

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
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | На ревью | agent-864c8a764cfd3b92 | [PR #299](https://github.com/kamalefendie-boop/noah/pull/299) · шаг 2 PR 302: альбом смертей · core/loop_manager.gd, scenes/main.gd, scenes/camera_follow.gd, scenes/people_page.gd, core/thoughts.gd, data/thoughts.json, tests/test_killer_seen.gd, tests/test_killer_seen.gd.uid, scenes/hud.gd, scenes/death_album.gd, scenes/death_album.gd.uid, tests/test_death_album.gd, tests/test_death_album.gd.uid |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | Свободно | — |  |
| [NO-281](https://github.com/kamalefendie-boop/noah/issues/281) | Черты: один список, разделить fear (3А) | Свободно | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-284](https://github.com/kamalefendie-boop/noah/issues/284) | Копилка: бои и преодоление, потолок за арку | На ревью | agent-733f1fce8ed5b04f | [PR #287](https://github.com/kamalefendie-boop/noah/pull/287) · копилка по решению 17.12 · core/growth.gd, core/faces.gd, core/head.gd, core/combat.gd, scenes/life_words.gd, scenes/noah_face.gd, tests/test_bank.gd, tests/test_session_log.gd, data/arc1/stress.json, docs/world-system.md, docs/code-notes.md |
| [NO-300](https://github.com/kamalefendie-boop/noah/issues/300) | Молва: мелкое забывается, громкое — нет | На ревью | agent-94490bd96fd0673a | [PR #302](https://github.com/kamalefendie-boop/noah/pull/302) · Молва забывает мелкое, ждёт CI · core/forgetting.gd, core/forgetting.gd.uid, core/forgetting_state.gd, core/forgetting_state.gd.uid, core/relations.gd, core/systems.gd, core/state_parts.gd, data/relations.json, tests/test_forgetting.gd, tests/test_forgetting.gd.uid, tests/test_systems.gd, data/grey/snapshots, data/arc1/snapshots, data/grey/paths, data/arc1/paths |
