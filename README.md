# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 3/5: NO-179, NO-312, NO-313 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-037](https://github.com/kamalefendie-boop/noah/issues/37) | Видимость Ноя и его клетки в толпе | На ревью | codex-6c4e68921ff008d2 | [PR #70](https://github.com/kamalefendie-boop/noah/pull/70) · Черновик 8c6254a на e9de09e. GUT 876/876. Не сливать до проверки итоговых моделей. · scenes/noah_locator.gd, scenes/noah_locator.gd.uid, tests/test_noah_locator.gd, tests/test_noah_locator.gd.uid |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-085](https://github.com/kamalefendie-boop/noah/issues/85) | Бой — компактная сводка хода и единое оформление панели Ноя | Свободно | — | Решение автора 14.12: сводку хода оставить как в #36; остаток #85 — проверка глазами на отыгрыше |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | На ревью | agent-864c8a764cfd3b92 | [PR #309](https://github.com/kamalefendie-boop/noah/pull/309) · шаг 2 PR 315: тушь в бою и при смерти · tests/test_ink_fx.gd, core/combat_strikes.gd, scenes/world_view.gd, scenes/death_show.gd |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-312](https://github.com/kamalefendie-boop/noah/issues/312) | Драматург: куски истории из шаблонов | На ревью | agent-94490bd96fd0673a | [PR #314](https://github.com/kamalefendie-boop/noah/pull/314) · Шаблоны Драматурга, ждёт CI · core/drama.gd, core/drama_state.gd, data/drama_templates.json, tests/test_drama_templates.gd, tests/test_drama_templates.gd.uid |
| [NO-313](https://github.com/kamalefendie-boop/noah/issues/313) | Серая арка: потолок 15, новые имена, срыв | На ревью | agent-733f1fce8ed5b04f | [PR #316](https://github.com/kamalefendie-boop/noah/pull/316) · серая арка по поручению автора · data/grey/stress.json, data/grey/npcs.json, data/grey/deaths.json, data/grey/breakdown.json, data/grey/dialogues/sivy.dialogue, data/grey/dialogues/yon.dialogue, data/grey/dialogues/horst.dialogue, data/grey/snapshots, data/grey/paths |
