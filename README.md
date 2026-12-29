# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-713 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Пауза | agent-94490bd96fd0673a | Текст готов, ждёт утверждения автора: claude/tester-memo.md в проекте · docs/tester-memo.md |
| [NO-420](https://github.com/kamalefendie-boop/noah/issues/420) | Сивый v2 — тело CC0 и пальцы | Пауза | codex-b8aeec422a390123 | ЗАМОРОЖЕНО НАДОЛГО — решение автора 20.12. Не продолжать без слова автора. Коммит Codex 47e3d040 — локально у Codex. В игре прежняя модель. · assets/characters/sivy/sivy_rigged_v2.glb, assets/characters/sivy/sivy_rigged_v2.glb.import, docs/art/review/420, tests/test_sivy_v2.gd, tests/test_sivy_v2.gd.uid |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
| [NO-472](https://github.com/kamalefendie-boop/noah/issues/472) | Испытать бесплатные анимации броска ножа и камня на риге Mixamo | Свободно · ждёт NO-459 | — |  |
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | Свободно | — | Готовые правки вошли через #729, main b045c674. Дальнейшие стопы и контакт диагонали у вожака остаются открыты. |
| [NO-516](https://github.com/kamalefendie-boop/noah/issues/516) | Интерфейс: единый материал журнала, рамка места, кнопки (Codex) | Свободно | — |  |
| [NO-521](https://github.com/kamalefendie-boop/noah/issues/521) | Интерфейс: «Память» по людям, срок поручения на дуге солнца (Codex) | Свободно · ждёт NO-516 | — |  |
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-560](https://github.com/kamalefendie-boop/noah/issues/560) | Сюжет первой арки с автором — чат «Летопись» | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-624](https://github.com/kamalefendie-boop/noah/issues/624) | Художественная доводка моделей-предметов: чтобы не выбивались из общей картинки (Codex) | Свободно | — |  |
| [NO-653](https://github.com/kamalefendie-boop/noah/issues/653) | Кровь в сцене смерти: новые эффекты под камеру глаз Ноя (Codex) | Свободно | — |  |
| [NO-687](https://github.com/kamalefendie-boop/noah/issues/687) | Память, дневник и следы событий лагеря | В работе | codex-b8aeec422a390123 | codex/687-life-memory dbcc49ea от e5423a02. 156/156. Для общей интеграции, проверить панель навыков и полный GUT. Код локально. · scenes/afterlife, core/life_memory.gd, core/life_memory.gd.uid, core/head.gd, core/loop_manager.gd, core/dialogues.gd, scenes/levels/story_camp.gd, data/life_memory.json, tests/test_life_memory.gd, tests/test_life_memory.gd.uid, docs/art/no-687.md, core/systems.gd, core/recorder.gd, scenes/levels/camp_world.gd, shaders/tent/canvas.gdshader, shaders/paint_probe/ink.gdshader, shaders/paint_probe/plaza.gdshader, scenes/sfx.gd, scenes/levels/camp_test.gd, tools/camp_session.gd, core/gossip.gd, core/development.gd, scenes/last_sight.gd, scenes/own_body.gd, tests/test_loop.gd, scenes/main.gd, scenes/hud.gd, core/rescues.gd, core/perception.gd, core/growth.gd, core/world_state.gd, core/combat_push.gd |
| [NO-395](https://github.com/kamalefendie-boop/noah/issues/395) | Производительность и размер сборки. Первый этап — повторные вычисления и загрузка ресурсов | Пауза | codex-b8aeec422a390123 | Первый этап вошёл в #708, main 3c34cc15. Остался профиль релизной сборки и проверка размера поставки. · tests/test_grid_half.gd |
| [NO-689](https://github.com/kamalefendie-boop/noah/issues/689) | Опрокинутая бочка: лежит на боку, лужа видна (Codex) | В работе | codex-b8aeec422a390123 | codex/689-barrel 3cec75de..8a401a5d, 88/88, кадры 7 и 13, 1x. Полный GUT идёт. Сохранить oil в wash/effects.gd при слиянии с NO-728. · scenes/environment_signs.gd, scenes/levels/camp_objects.gd, tests/test_camp_objects.gd, wash/cask_fall.gd, wash/cask_fall.gd.uid, wash/spill.gdshader, wash/spill.gdshader.uid, tests/test_wash.gd, scenes/levels/story_view.gd |
| [NO-695](https://github.com/kamalefendie-boop/noah/issues/695) | Карты навыков и на пробуждении, которое закрепляет точку | Свободно · ждёт NO-687 | — |  |
| [NO-696](https://github.com/kamalefendie-boop/noah/issues/696) | Срыв не стирает узнанное в трёх жизнях | Свободно · ждёт NO-687 | — |  |
| [NO-712](https://github.com/kamalefendie-boop/noah/issues/712) | Индивидуальные лица и имена рядовых | В работе | codex-b8aeec422a390123 | codex/712-portraits da281031 от 3c34cc15. 32/32. Листы 1080 просмотрены. Для общей интеграции, перепроверить выход Godot и полный GUT. Код локально. · art/portraits/parts, scenes/portraits.gd, scenes/portrait_parts, data/portrait_parts.json, tests/test_portrait_parts.gd, tests/test_portrait_parts.gd.uid, docs/art/no-712.md, core/arc_data.gd, core/portrait_identity.gd, core/portrait_identity.gd.uid, scenes/turn_portraits.gd |
| [NO-713](https://github.com/kamalefendie-boop/noah/issues/713) | Голоса: своя манера речи у каждого именного персонажа | На ревью | agent-94490bd96fd0673a | [PR #717](https://github.com/kamalefendie-boop/noah/pull/717) · ce0f61616f, только docs; ждёт решения автора, до него не сливать · docs/voices.md, docs/reviews/voices-fable-2026-12-28.md |
| [NO-722](https://github.com/kamalefendie-boop/noah/issues/722) | Никто не проходит сквозь предметы лагеря | В работе | codex-b8aeec422a390123 | Автор разрешил принять у Claude изменения технической сетки лагеря и объединить с NO-720 в демоверсии NO-728 · scenes/levels/tent/shell.gd, scenes/levels/camp_grid.gd, scenes/levels/camp_motion.gd, core/footing.gd, core/footing.gd.uid, data/camp_footing.json, core/combat_grid.gd, tools/footing, tests/test_footing.gd, tests/test_footing.gd.uid, data/grey/painted_terrain.json, data/srok/painted_terrain.json, docs/index.md, tools/bake_camp_terrain.gd |
