# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 5/5: NO-113, NO-255, NO-258, NO-264, NO-266 · Слияние и проверка main — свободно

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
| [NO-113](https://github.com/kamalefendie-boop/noah/issues/113) | Важные находки аудита В3–В12 | В работе | agent-864c8a764cfd3b92 | [PR #262](https://github.com/kamalefendie-boop/noah/pull/262) · В11 вне боя и В9 слиты (PR 262); дальше В5 вне боя · core/settings.gd, core/tuning.gd, core/tuning.gd.uid, data/tuning.json, core/systems.gd, core/actions.gd, core/schedules.gd, core/catches.gd, core/dialogues.gd, core/rules.gd, tests/test_tuning.gd, tests/test_tuning.gd.uid, docs/world-system.md, docs/plan.md |
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | По согласованию | — |  |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | Свободно | — |  |
| [NO-255](https://github.com/kamalefendie-boop/noah/issues/255) | Мелкие баги аудита: дни после пятого, замер скорости | На ревью | agent-733f1fce8ed5b04f | [PR #257](https://github.com/kamalefendie-boop/noah/pull/257) · Шаг мира быстрее на четверть · tests_perf/test_perf.gd, core/perception.gd, core/senses.gd, core/faces.gd, core/roles.gd, tests/test_step_speed.gd, tests/test_step_speed.gd.uid |
| [NO-258](https://github.com/kamalefendie-boop/noah/issues/258) | Журнал изменений помнит неделю, поступки Ноя — всю жизнь | На ревью | agent-733f1fce8ed5b04f | [PR #260](https://github.com/kamalefendie-boop/noah/pull/260) · Журнал помнит неделю · core/responses.gd, tests/test_changes_memory.gd, tests/test_changes_memory.gd.uid |
| [NO-261](https://github.com/kamalefendie-boop/noah/issues/261) | Время словами после пятого дня | Свободно | — |  |
| [NO-264](https://github.com/kamalefendie-boop/noah/issues/264) | Разбудил бой — это не пробуждение | На ревью | agent-733f1fce8ed5b04f | [PR #265](https://github.com/kamalefendie-boop/noah/pull/265) · Бой — не пробуждение · core/body.gd, tests/test_wake_in_combat.gd, tests/test_wake_in_combat.gd.uid |
| [NO-266](https://github.com/kamalefendie-boop/noah/issues/266) | Документы: CLAUDE.md (версия сохранения, структура), PLAN, AGENT_TASKS | На ревью | agent-733f1fce8ed5b04f | [PR #267](https://github.com/kamalefendie-boop/noah/pull/267) · CLAUDE.md и AGENT_TASKS · claude.md, .github/agent_tasks.md |
| [NO-268](https://github.com/kamalefendie-boop/noah/issues/268) | Модели героев от Codex в git через LFS | В работе | agent-94490bd96fd0673a | .gitattributes, .gitignore, assets/characters, tests/test_noah_model.gd, tests/test_character_catalog.gd, tests/test_character_catalog.gd.uid, .github/workflows/tests.yml |
