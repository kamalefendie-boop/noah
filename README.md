# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 2/5: NO-506, NO-507 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-420](https://github.com/kamalefendie-boop/noah/issues/420) | Сивый v2 — тело CC0 и пальцы | Пауза | codex-b8aeec422a390123 | ЗАМОРОЖЕНО НАДОЛГО — решение автора 20.12. Не продолжать без слова автора. Коммит Codex 47e3d040 — локально у Codex. В игре прежняя модель. · assets/characters/sivy/sivy_rigged_v2.glb, assets/characters/sivy/sivy_rigged_v2.glb.import, docs/art/review/420, tests/test_sivy_v2.gd, tests/test_sivy_v2.gd.uid |
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | Пауза | codex-b8aeec422a390123 | Пауза. Карту лагеря временно правит NO-506 (разрешение автора 23.12), потом бронь ваша. · docs/tasks/no-422.md |
| [NO-432](https://github.com/kamalefendie-boop/noah/issues/432) | Звук костра рядом с огнём | Свободно | — | Звук лежит (assets/audio/world/fire_campfire.ogg). Осталось подключить к кострам — после слияния лагеря Codex, вместе с дымом и огнём тушью (#179). |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-465](https://github.com/kamalefendie-boop/noah/issues/465) | Убрать висяки показа и арта по аудиту 22.12 | Свободно | — |  |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
| [NO-472](https://github.com/kamalefendie-boop/noah/issues/472) | Испытать бесплатные анимации броска ножа и камня на риге Mixamo | Свободно · ждёт NO-459 | — |  |
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | Свободно | — |  |
| [NO-506](https://github.com/kamalefendie-boop/noah/issues/506) | Отыгрыш 23.12, часть 2: палатки, поимки, убийство, предметы | На ревью | agent-864c8a764cfd3b92 | [PR #508](https://github.com/kamalefendie-boop/noah/pull/508) · Ждём проверки GitHub · core/arc_data.gd, core/body.gd, core/catches.gd, core/death_chain.gd, core/grid.gd, core/perception.gd, core/session_log.gd, core/witnesses.gd, data/grey/catches.json, data/grey/deaths.json, data/grey/events.json, data/grey/murder.json, data/grey/objects.json, data/grey/painted_terrain.json, data/grey/paths/agnes_spill_rp5.json, data/grey/paths/agnes_talk_rp3.json, data/grey/paths/alone_ford_rp1.json, data/grey/paths/alone_forest_rp2.json, data/grey/paths/quiet_drown_rp1.json, data/grey/paths/quiet_horst_rp2.json, data/grey/paths/quiet_yon_rp5.json, data/grey/snapshots/rp1.json, data/grey/snapshots/rp2.json, data/grey/snapshots/rp3.json, data/grey/snapshots/rp4.json, data/grey/snapshots/rp5.json, data/grey/start.json, data/grey/zones.json, scenes/interactions/marks.gd, scenes/levels/camp_grid.gd, scenes/levels/camp_places.gd, scenes/main.gd, scenes/stealth_overlay.gd, tests/test_playtest_1223_world.gd, tests/test_playtest_1223_world.gd.uid, tests/test_story_camp.gd, tests/test_tents_walls.gd, tests/test_tents_walls.gd.uid, tools/bake_camp_terrain.gd, data/grey/paths, data/grey/snapshots, tests/test_live_camp.gd |
| [NO-507](https://github.com/kamalefendie-boop/noah/issues/507) | Отыгрыш 23.12, часть 3: призрачный силуэт врага, пропавшего из виду | На ревью | agent-864c8a764cfd3b92 | [PR #509](https://github.com/kamalefendie-boop/noah/pull/509) · Ждём проверки GitHub · scenes/world_view.gd, scenes/last_seen.gd, scenes/last_seen.gd.uid, scenes/last_seen.gdshader, scenes/last_seen.gdshader.uid, tests/test_last_seen.gd, tests/test_last_seen.gd.uid, docs/code-notes.md, docs/world-system.md |
| [NO-510](https://github.com/kamalefendie-boop/noah/issues/510) | Убрать заглушки предметов в лагере, обставить палатку Хильды | В работе | agent-733f1fce8ed5b04f | assets/props, tools/art/props, scenes/levels/prop_kit.gd, scenes/levels/prop_kit.gd.uid, scenes/levels/healer_room.gd, scenes/levels/healer_room.gd.uid, scenes/levels/hand_load.gd, scenes/levels/hand_load.gd.uid, scenes/levels/camp_utensils.gd, scenes/levels/camp_objects.gd, scenes/levels/camp_world.gd, scenes/levels/story_view.gd, scenes/levels/camp_motion.gd, scenes/environment_signs.gd, tests/test_camp_objects.gd, tests/test_prop_kit.gd, tests/test_prop_kit.gd.uid |
