# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-503 · Слияние и проверка main — свободно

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
| [NO-503](https://github.com/kamalefendie-boop/noah/issues/503) | Отыгрыш 23.12, часть 1: камера, обучение, подписи, разговор, панель | На ревью | agent-864c8a764cfd3b92 | [PR #505](https://github.com/kamalefendie-boop/noah/pull/505) · Ждём проверки GitHub · core/settings.gd, scenes/dialogue_view.gd, scenes/exploration/exploration.gd, scenes/exploration/person_menu.gd, scenes/field_layout.gd, scenes/interactions/marks.gd, scenes/interactions/targets.gd, scenes/prologue_view.gd, scenes/screen_fade.gd, scenes/wayfinding.gd, tests/test_camera_follow.gd, tests/test_dialogues.gd, tests/test_field_layout.gd, tests/test_playtest_1223.gd, tests/test_playtest_1223.gd.uid, tests/test_prologue_view.gd, tests/test_scene.gd, tests/test_wayfinding.gd |
| [NO-506](https://github.com/kamalefendie-boop/noah/issues/506) | Отыгрыш 23.12, часть 2: палатки, поимки, убийство, предметы | В работе | agent-864c8a764cfd3b92 | data/grey, core/perception.gd, core/catches.gd, core/witnesses.gd, core/grid.gd, core/arc_data.gd, core/body.gd, core/world_state.gd, core/state_schema.gd, core/death_chain.gd, core/session_log.gd, core/rules.gd, scenes/levels/camp_places.gd, scenes/levels/camp_grid.gd, scenes/main.gd, scenes/stealth_overlay.gd, data/death_chain.json, tools/bake_camp_terrain.gd, tests/test_tents_walls.gd, tests/test_tents_walls.gd.uid, tests/test_playtest_1223_world.gd, tests/test_playtest_1223_world.gd.uid, tests/test_story_camp.gd, tests/test_murder.gd, tests/test_catches.gd, tests/test_combat_motion.gd, tests/test_mill.gd, tests/test_forest.gd |
| [NO-507](https://github.com/kamalefendie-boop/noah/issues/507) | Отыгрыш 23.12, часть 3: призрачный силуэт врага, пропавшего из виду | В работе | agent-864c8a764cfd3b92 | scenes/world_view.gd, scenes/last_seen.gd, scenes/last_seen.gd.uid, scenes/last_seen.gdshader, scenes/last_seen.gdshader.uid, tests/test_last_seen.gd, tests/test_last_seen.gd.uid, docs/code-notes.md, docs/world-system.md |
