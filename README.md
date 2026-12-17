# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 3/5: NO-280, NO-113, NO-284 · Слияние и проверка main — NO-113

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
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | По согласованию | — |  |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | Свободно | — |  |
| [NO-279](https://github.com/kamalefendie-boop/noah/issues/279) | Смута: рычаг Ноя через доверие (1Б) | В работе | agent-864c8a764cfd3b92 | core/gossip.gd, core/gossip.gd.uid, core/gossip_state.gd, core/gossip_state.gd.uid, core/state_parts.gd, core/systems.gd, core/dialogues.gd, data/gossip.json, tests/test_gossip.gd, tests/test_gossip.gd.uid, tests/test_systems.gd |
| [NO-280](https://github.com/kamalefendie-boop/noah/issues/280) | Наказания: лестница + флаги приказа (2А) | На ревью | agent-864c8a764cfd3b92 | [PR #288](https://github.com/kamalefendie-boop/noah/pull/288) · порядок сдвигает ступень лесенки · core/catches.gd, core/roles.gd, data/roles.json, tests/test_order_ladder.gd, tests/test_order_ladder.gd.uid |
| [NO-281](https://github.com/kamalefendie-boop/noah/issues/281) | Черты: один список, разделить fear (3А) | Свободно | — |  |
| [NO-113](https://github.com/kamalefendie-boop/noah/issues/113) | Числа восприятия в данные (остаток В5) | На ревью | agent-864c8a764cfd3b92 | [PR #285](https://github.com/kamalefendie-boop/noah/pull/285) · числа восприятия в tuning.json · core/perception.gd, core/meetings.gd, core/tuning.gd, data/tuning.json, tests/test_tuning.gd, tests/test_responses_special.gd |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-284](https://github.com/kamalefendie-boop/noah/issues/284) | Копилка: бои и преодоление, потолок за арку | На ревью | agent-733f1fce8ed5b04f | [PR #287](https://github.com/kamalefendie-boop/noah/pull/287) · копилка по решению 17.12 · core/growth.gd, core/faces.gd, core/head.gd, core/combat.gd, scenes/life_words.gd, scenes/noah_face.gd, tests/test_bank.gd, tests/test_session_log.gd, data/arc1/stress.json, docs/world-system.md, docs/code-notes.md |
| [NO-286](https://github.com/kamalefendie-boop/noah/issues/286) | Люди в лагере — модели вместо капсул, кости ткани | В работе | agent-94490bd96fd0673a | data/figures.json, scenes/person_figure.gd, scenes/person_figure.gd.uid, scenes/cloth_bones.gd, scenes/cloth_bones.gd.uid, scenes/world_view.gd, tests/test_person_figure.gd, tests/test_person_figure.gd.uid |
