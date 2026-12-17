# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 2/3: NO-037, NO-208 · Claude 1/5: NO-219 · Слияние и проверка main — свободно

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
| [NO-208](https://github.com/kamalefendie-boop/noah/issues/208) | Пол мира первой арки — земля, тропы, берег и вода | На ревью | codex-a00a11e5ffbad4bd | [PR #213](https://github.com/kamalefendie-boop/noah/pull/213) · 709be07. Новые тесты 4/4. Полный прогон 1111/1113, два ожидают. Повтор на новой базе и CI идут. · docs/art/ground, assets/ground, tools/art/ground, scenes/levels/ground_test.gd, scenes/levels/ground_test.gd.uid, scenes/levels/ground_test.tscn, shaders/ground.gdshader, shaders/ground.gdshader.uid, shaders/ground_water.gdshader, shaders/ground_water.gdshader.uid, tests/test_ground_layout.gd, tests/test_ground_layout.gd.uid |
| [NO-219](https://github.com/kamalefendie-boop/noah/issues/219) | Срыв без «Ной сидит»; добровольный срыв всю арку | На ревью | agent-733f1fce8ed5b04f | [PR #225](https://github.com/kamalefendie-boop/noah/pull/225) · 7de1358, GUT 1109/1111, снимки и пути те же; ждёт CI · core/arc_data.gd, core/development.gd, core/head.gd, core/loop_manager.gd, core/session_log.gd, data/arc1/breakdown.json, data/arc1/deaths.json, data/return_points.json, docs/code-notes.md, docs/world-system.md, scenes/breakdown_choice.gd, scenes/breakdown_show.gd, scenes/breakdown_show.gd.uid, scenes/camp.gd, scenes/hud.gd, scenes/world_view.gd, tests/kit.gd, tests/test_audit_fable_12_11.gd, tests/test_breakdown_depth.gd, tests/test_development.gd, tests/test_journal.gd, tests/test_second_limit.gd, tests/test_speed_fixes.gd |
| [NO-220](https://github.com/kamalefendie-boop/noah/issues/220) | UX: меню человека — цена, имя, зацепка | В работе | agent-94490bd96fd0673a | scenes/exploration/person_menu.gd, tests/test_person_menu_cost.gd, tests/test_person_menu_cost.gd.uid |
| [NO-221](https://github.com/kamalefendie-boop/noah/issues/221) | UX: срочные строки вперёд очереди | Свободно | — |  |
| [NO-222](https://github.com/kamalefendie-boop/noah/issues/222) | UX: кнопка «Конец хода · Пробел» | Свободно | — |  |
| [NO-223](https://github.com/kamalefendie-boop/noah/issues/223) | UX: выход в меню и из игры | Свободно | — |  |
| [NO-224](https://github.com/kamalefendie-boop/noah/issues/224) | UX: мини-игра в нижнюю треть | Свободно | — |  |
| [NO-226](https://github.com/kamalefendie-boop/noah/issues/226) | Точка ноль — снимок мира этой жизни | Свободно · ждёт NO-219 | — |  |
| [NO-227](https://github.com/kamalefendie-boop/noah/issues/227) | UX: время стоит, пока открыто меню человека | В работе | agent-94490bd96fd0673a | core/clock.gd, core/world.gd, scenes/exploration/exploration.gd, tests/test_menu_pause.gd, tests/test_menu_pause.gd.uid |
