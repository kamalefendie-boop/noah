# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 3/5: NO-121, NO-281, NO-303 · Слияние и проверка main — свободно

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
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | В работе | agent-864c8a764cfd3b92 | [PR #299](https://github.com/kamalefendie-boop/noah/pull/299) · шаги 1-2 слиты, PR 299 и 301 · core/death_chain.gd, core/death_chain.gd.uid, core/loop_manager.gd, core/head.gd, core/catches.gd, core/relations.gd, core/combat_strikes.gd, data/death_chain.json, scenes/death_album.gd, tests/test_death_chain.gd, tests/test_death_chain.gd.uid |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | Свободно | — |  |
| [NO-281](https://github.com/kamalefendie-boop/noah/issues/281) | Черты: один список, разделить fear (3А) | На ревью | agent-733f1fce8ed5b04f | [PR #305](https://github.com/kamalefendie-boop/noah/pull/305) · черты одним списком, fear разделён · data/traits.json, core/combat.gd, core/state_schema.gd, core/growth.gd, core/development.gd, core/dialogue_script.gd, core/dialogues.gd, core/arc_data.gd, scenes/dialogue_view.gd, data/arc1/npcs.json, data/arc1/stress.json, data/arc1/dialogues/sivy.dialogue, data/arc1/dialogues/yon.dialogue, tests/test_fear.gd, tests/test_cruel.gd, tests/test_supports.gd, tests/test_trait_list.gd, tests/test_trait_list.gd.uid, docs/world-system.md |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-303](https://github.com/kamalefendie-boop/noah/issues/303) | Проверка «мир без Ноя» | На ревью | agent-94490bd96fd0673a | [PR #304](https://github.com/kamalefendie-boop/noah/pull/304) · Мир без Ноя, ждёт CI · core/run_state.gd, core/perception.gd, core/death_mark.gd, core/drama.gd, core/no_noah_run.gd, core/no_noah_run.gd.uid, tools/no_noah.gd, tools/no_noah.gd.uid, tools/no_noah_run.gd, tools/no_noah_run.gd.uid, tests/test_no_noah.gd, tests/test_no_noah.gd.uid |
