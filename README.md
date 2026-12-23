# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 2/5: NO-536, NO-538 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-420](https://github.com/kamalefendie-boop/noah/issues/420) | Сивый v2 — тело CC0 и пальцы | Пауза | codex-b8aeec422a390123 | ЗАМОРОЖЕНО НАДОЛГО — решение автора 20.12. Не продолжать без слова автора. Коммит Codex 47e3d040 — локально у Codex. В игре прежняя модель. · assets/characters/sivy/sivy_rigged_v2.glb, assets/characters/sivy/sivy_rigged_v2.glb.import, docs/art/review/420, tests/test_sivy_v2.gd, tests/test_sivy_v2.gd.uid |
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | Пауза | codex-b8aeec422a390123 | Пауза. Карту лагеря временно правит NO-506 (разрешение автора 23.12), потом бронь ваша. · docs/tasks/no-422.md |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-465](https://github.com/kamalefendie-boop/noah/issues/465) | Убрать висяки показа и арта по аудиту 22.12 | Свободно | — |  |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
| [NO-472](https://github.com/kamalefendie-boop/noah/issues/472) | Испытать бесплатные анимации броска ножа и камня на риге Mixamo | Свободно · ждёт NO-459 | — |  |
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | Свободно | — |  |
| [NO-516](https://github.com/kamalefendie-boop/noah/issues/516) | Интерфейс: единый материал журнала, рамка места, кнопки (Codex) | Свободно | — |  |
| [NO-521](https://github.com/kamalefendie-boop/noah/issues/521) | Интерфейс: «Память» по людям, срок поручения на дуге солнца (Codex) | Свободно · ждёт NO-516 | — |  |
| [NO-522](https://github.com/kamalefendie-boop/noah/issues/522) | Видео возвращения Ноя к жизни: поставить после смерти, со звуком | Свободно | — |  |
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-536](https://github.com/kamalefendie-boop/noah/issues/536) | Бой: показ чужого хода обрывается, камера, край поля | На ревью | agent-733f1fce8ed5b04f | [PR #541](https://github.com/kamalefendie-boop/noah/pull/541) · Показ чужого хода, камера боя, очередь, край поля · scenes/main.gd, scenes/camera_follow.gd, data/camera.json, scenes/combat_hud.gd, scenes/turn_portraits.gd, scenes/action_preview.gd, scenes/combat_cells.gd, scenes/battle_reach.gd, scenes/battle_marks.gd, scenes/combat_motion.gd, core/combat.gd, core/combat_strikes.gd, core/combat_ai.gd, core/clock.gd, core/world.gd, scenes/arena, data/arena.json, tests/test_arena.gd, tests/test_combat_show.gd, tests/test_combat_show.gd.uid, tests/test_camera_follow.gd, tests/test_combat_hud_layout.gd, tests/test_combat_cells.gd |
| [NO-537](https://github.com/kamalefendie-boop/noah/issues/537) | Второй день и вторая жизнь: ожидание, приказы, усталость, слова о смерти | В работе | agent-864c8a764cfd3b92 | core/errands.gd, core/body.gd, core/thoughts.gd, core/knowledge.gd, core/catches.gd, data/thoughts.json, data/traits.json, scenes/life_words.gd, scenes/day_tasks.gd, scenes/quiet_thoughts.gd, tests/test_day_tasks.gd, tests/test_thoughts.gd, tests/test_faces.gd, tests/test_return_words.gd, tests/test_novelty_replay.gd, tests/test_interject.gd, tests/test_knowledge.gd, tests/test_responses_special.gd, tests/test_second_day.gd, tests/test_second_day.gd.uid, docs/code-notes.md, docs/world-system.md |
| [NO-538](https://github.com/kamalefendie-boop/noah/issues/538) | Живой звук: записи вместо синтеза, занятия людей, природа, голоса боя | На ревью | agent-ada03fdd764a1012 | [PR #539](https://github.com/kamalefendie-boop/noah/pull/539) · 051fd400 на свежем main: 184 файла CC0, живые звуки, вода, голоса боя, удары со своей стороны. Полный GUT — в Actions. На слух файлы не проверены · scenes/world_view.gd, assets/sound, data/sounds.json, data/living_sounds.json, scenes/sfx.gd, scenes/living_sounds.gd, scenes/living_sounds.gd.uid, scenes/water_sound.gd, scenes/water_sound.gd.uid, scenes/environment_signs.gd, scenes/watch_feedback.gd, tests/test_sfx.gd, tests/test_living_sounds.gd, tests/test_living_sounds.gd.uid, docs/tasks/no-538.md |
| [NO-540](https://github.com/kamalefendie-boop/noah/issues/540) | Бой: удары — чистой записью, без наводки | Свободно · ждёт NO-536 | — |  |
