# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-397 · Claude 2/5: NO-364, NO-400 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-364](https://github.com/kamalefendie-boop/noah/issues/364) | Йон: новые кисти вместо оплавленных | В работе | agent-94490bd96fd0673a | assets/characters/yon/yon_rigged.glb, assets/characters/models.json |
| [NO-383](https://github.com/kamalefendie-boop/noah/issues/383) | Звук возвращения Ноя — найти живые записи дыхания и подобрать звуки для сцены смерти | Свободно | — |  |
| [NO-397](https://github.com/kamalefendie-boop/noah/issues/397) | Остаток лагеря — заменить все болванки, кроме скрытого дерева | На ревью | codex-bf67085b3ca62275 | [PR #401](https://github.com/kamalefendie-boop/noah/pull/401) · 22dbb390. GUT 1388 из 1390, 2 ожидают. Запуск успешен, ждём CI. · docs/art/camp, scenes/levels/camp, scenes/levels/camp_test.gd, scenes/levels/mill/kit.gd, shaders/mill/cut.gdshader, shaders/tent/canvas.gdshader, assets/camp, tests/test_camp_layout.gd, tests/test_mill.gd |
| [NO-399](https://github.com/kamalefendie-boop/noah/issues/399) | Рисованный лагерь — проба на восточном углу | В работе | codex-bf67085b3ca62275 | Локально 925da825. Видео 26,2 с, срез и сравнения. GUT 1391 прошли, 2 ожидают. Ждём решения по пробе и публикации NO-397. · docs/art/paint-probe, scenes/levels/paint_probe, assets/paint_probe, shaders/paint_probe, tests/test_paint_probe.gd, tests/test_paint_probe.gd.uid |
| [NO-400](https://github.com/kamalefendie-boop/noah/issues/400) | Одна клетка — один человек | На ревью | agent-864c8a764cfd3b92 | [PR #402](https://github.com/kamalefendie-boop/noah/pull/402) · Одна клетка — один человек · core/occupancy.gd, core/occupancy.gd.uid, core/occupancy_state.gd, core/occupancy_state.gd.uid, core/state_parts.gd, core/systems.gd, core/schedules.gd, core/loop_manager.gd, core/paths.gd, tests/test_occupancy.gd, tests/test_occupancy.gd.uid, tests/test_systems.gd, tests/test_schedules.gd, data/grey, data/arc1 |
