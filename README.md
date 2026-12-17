# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 3/5: NO-113, NO-268, NO-272 · Слияние и проверка main — NO-113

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
| [NO-113](https://github.com/kamalefendie-boop/noah/issues/113) | Важные находки аудита В3–В12 | На ревью | agent-864c8a764cfd3b92 | [PR #262](https://github.com/kamalefendie-boop/noah/pull/262) · шаг 2: В5 вне боя, PR 269 · core/settings.gd, core/tuning.gd, core/tuning.gd.uid, data/tuning.json, core/systems.gd, core/actions.gd, core/schedules.gd, core/catches.gd, core/dialogues.gd, core/rules.gd, tests/test_tuning.gd, tests/test_tuning.gd.uid, tests/test_systems.gd, docs/world-system.md, docs/plan.md |
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | По согласованию | — |  |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | Свободно | — |  |
| [NO-261](https://github.com/kamalefendie-boop/noah/issues/261) | Время словами после пятого дня | Свободно | — |  |
| [NO-268](https://github.com/kamalefendie-boop/noah/issues/268) | Модели героев от Codex в git через LFS | На ревью | agent-94490bd96fd0673a | [PR #270](https://github.com/kamalefendie-boop/noah/pull/270) · Модели через LFS, ждёт CI · .gitattributes, .gitignore, assets/characters, tests/test_noah_model.gd, tests/test_character_catalog.gd, tests/test_character_catalog.gd.uid, .github/workflows/tests.yml |
| [NO-271](https://github.com/kamalefendie-boop/noah/issues/271) | Development → Growth: убрать 23 обёртки, звать Growth напрямую | В работе | agent-733f1fce8ed5b04f | core/development.gd, core/loop_manager.gd, core/session_log.gd, scenes/death_show.gd, scenes/main.gd, scenes/minigame_band.gd, scenes/noah_face.gd, scenes/noah_page.gd, scenes/quiet_thoughts.gd, scenes/turn_portraits.gd, tests/test_cards.gd, tests/test_combat_reactions.gd, tests/test_cruel.gd, tests/test_death_cost.gd, tests/test_death_pair.gd, tests/test_death_show.gd, tests/test_development.gd, tests/test_fear.gd, tests/test_grey_cruel_idler.gd, tests/test_grudges.gd, tests/test_jumpy.gd, tests/test_novelty_replay.gd, tests/test_rewards.gd, tests/test_stealth.gd, tests/test_thoughts.gd, tools/bot_server_body.gd |
| [NO-272](https://github.com/kamalefendie-boop/noah/issues/272) | Бой: части боя зовут открытые функции, а не закрытые | На ревью | agent-733f1fce8ed5b04f | [PR #273](https://github.com/kamalefendie-boop/noah/pull/273) · Открытые функции боя · core/combat.gd, core/combat_ai.gd, core/combat_fatigue.gd, core/combat_goals.gd, core/combat_holds.gd, core/combat_lessons.gd, core/combat_memory.gd, core/combat_noah.gd, core/combat_strikes.gd, tests/test_combat_abduction.gd, tests/test_combat_memory.gd, tests/test_combat_review_12_11.gd, tests/test_figure_labels.gd, tests/test_noah_guard.gd |
| [NO-274](https://github.com/kamalefendie-boop/noah/issues/274) | Разбить world_view.gd: модель и анимации Ноя — свой файл | В работе | agent-733f1fce8ed5b04f | scenes/world_view.gd, scenes/noah_figure.gd, scenes/noah_figure.gd.uid |
