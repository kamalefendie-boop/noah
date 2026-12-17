# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 2/3: NO-037, NO-208 · Claude 5/5: NO-221, NO-222, NO-223, NO-224, NO-240 · Слияние и проверка main — свободно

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
| [NO-221](https://github.com/kamalefendie-boop/noah/issues/221) | UX: срочные строки вперёд очереди | На ревью | agent-864c8a764cfd3b92 | [PR #241](https://github.com/kamalefendie-boop/noah/pull/241) · UX срочные строки, CI зелёный · scenes/message_line.gd, scenes/camp.gd, tests/test_message_line.gd, tests/test_message_line.gd.uid |
| [NO-222](https://github.com/kamalefendie-boop/noah/issues/222) | UX: кнопка «Конец хода · Пробел» | В работе | agent-864c8a764cfd3b92 | scenes/hud.gd, tests/test_end_turn_button.gd, tests/test_end_turn_button.gd.uid |
| [NO-223](https://github.com/kamalefendie-boop/noah/issues/223) | UX: выход в меню и из игры | В работе | agent-864c8a764cfd3b92 | scenes/pause_page.gd, scenes/start_menu.gd, tests/test_exit_buttons.gd, tests/test_exit_buttons.gd.uid |
| [NO-224](https://github.com/kamalefendie-boop/noah/issues/224) | UX: мини-игра в нижнюю треть | В работе | agent-864c8a764cfd3b92 | scenes/minigame_band.gd, tests/test_minigame_place.gd, tests/test_minigame_place.gd.uid |
| [NO-240](https://github.com/kamalefendie-boop/noah/issues/240) | Тесты пишут в свою папку прогона, не в файлы игры | На ревью | agent-733f1fce8ed5b04f | [PR #243](https://github.com/kamalefendie-boop/noah/pull/243) · Тесты в папке своего прогона · claude.md, core/session_log.gd, docs/code-notes.md, tests/kit.gd, tests/test_arc_restart.gd, tests/test_camera_follow.gd, tests/test_camp_signs.gd, tests/test_controls_page.gd, tests/test_debug_keys.gd, tests/test_exploration.gd, tests/test_field_layout.gd, tests/test_figure_labels.gd, tests/test_journal_layout.gd, tests/test_scene.gd, tests/test_second_limit.gd, tests/test_start_menu.gd, tests/test_test_runs.gd, tests/test_test_runs.gd.uid |
