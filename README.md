# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 4/5: NO-522, NO-540, NO-545, NO-551 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Пауза | agent-94490bd96fd0673a | Текст готов, ждёт утверждения автора: claude/tester-memo.md в проекте · docs/tester-memo.md |
| [NO-420](https://github.com/kamalefendie-boop/noah/issues/420) | Сивый v2 — тело CC0 и пальцы | Пауза | codex-b8aeec422a390123 | ЗАМОРОЖЕНО НАДОЛГО — решение автора 20.12. Не продолжать без слова автора. Коммит Codex 47e3d040 — локально у Codex. В игре прежняя модель. · assets/characters/sivy/sivy_rigged_v2.glb, assets/characters/sivy/sivy_rigged_v2.glb.import, docs/art/review/420, tests/test_sivy_v2.gd, tests/test_sivy_v2.gd.uid |
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | Пауза | codex-b8aeec422a390123 | Пауза. Карту лагеря временно правит NO-506 (разрешение автора 23.12), потом бронь ваша. · docs/tasks/no-422.md |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
| [NO-472](https://github.com/kamalefendie-boop/noah/issues/472) | Испытать бесплатные анимации броска ножа и камня на риге Mixamo | Свободно · ждёт NO-459 | — |  |
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | Свободно | — |  |
| [NO-516](https://github.com/kamalefendie-boop/noah/issues/516) | Интерфейс: единый материал журнала, рамка места, кнопки (Codex) | Свободно | — |  |
| [NO-521](https://github.com/kamalefendie-boop/noah/issues/521) | Интерфейс: «Память» по людям, срок поручения на дуге солнца (Codex) | Свободно · ждёт NO-516 | — |  |
| [NO-522](https://github.com/kamalefendie-boop/noah/issues/522) | Видео возвращения Ноя к жизни: поставить после смерти, со звуком | На ревью | agent-94490bd96fd0673a | [PR #550](https://github.com/kamalefendie-boop/noah/pull/550) · Ждём, пока автор послушает звук · scenes/death_show.gd, assets/video, assets/audio/return, data/death_show.json, tests/test_death_show.gd, docs/art/return |
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-540](https://github.com/kamalefendie-boop/noah/issues/540) | Бой: удары — чистой записью, без наводки | На ревью | agent-94490bd96fd0673a | [PR #549](https://github.com/kamalefendie-boop/noah/pull/549) · Не сливать, пока автор не посмотрит видео · scenes/combat_motion.gd, scenes/combat_footwork.gd, scenes/cast_equipment.gd, scenes/cast_pose.gd, scenes/noah_draw.gd, duel, tests/test_combat_motion.gd, tests/test_sweep79.gd |
| [NO-545](https://github.com/kamalefendie-boop/noah/issues/545) | Поиск ошибок 23.12: семь мелких и средних | На ревью | agent-b35492f5faa93813 | [PR #546](https://github.com/kamalefendie-boop/noah/pull/546) · Полный GUT 1937 из 1937, повтор на свежем main · scenes/main.gd, scenes/hud.gd, scenes/world_view.gd, scenes/exploration/bar.gd, scenes/levels/camp_motion.gd, tests/test_bug_hunt.gd, tests/test_bug_hunt.gd.uid, tests/test_scene.gd |
| [NO-548](https://github.com/kamalefendie-boop/noah/issues/548) | Бой: знаки вместо слов; нож с земли — действие | В работе | agent-733f1fce8ed5b04f | scenes/action_preview.gd, scenes/combat_hud.gd, scenes/battle_marks.gd, scenes/battle_forecast.gd, scenes/battle_reach.gd, scenes/signs.gd, scenes/signs.gd.uid, scenes/fight_panel.gd, scenes/fight_panel.gd.uid, scenes/turn_portraits.gd, core/combat.gd, core/combat_noah.gd, core/combat_strikes.gd, tests/test_combat.gd, tests/test_combat_hud_layout.gd, tests/test_combat_tell.gd, tests/test_noah_panel.gd, tests/test_end_turn_button.gd, tests/test_signs.gd, tests/test_signs.gd.uid, tests/test_arena.gd, scenes/arena |
| [NO-551](https://github.com/kamalefendie-boop/noah/issues/551) | Звук: исправить найденное аудитом 23.12 (12 пунктов) | На ревью | agent-ada03fdd764a1012 | [PR #553](https://github.com/kamalefendie-boop/noah/pull/553) · 75166a1c: 12 пунктов аудита звука, 11 новых тестов. Полный GUT — в Actions · assets/sound, data/sounds.json, data/sound_levels.json, tools/sound_levels.py, scenes/sfx.gd, scenes/fight_steps.gd, scenes/fight_steps.gd.uid, scenes/death_sound.gd, scenes/menu_sounds.gd, scenes/watch_feedback.gd, scenes/pause_page.gd, core/display.gd, tests/test_sound_audit.gd, tests/test_sound_audit.gd.uid, tests/test_sfx.gd |
| [NO-554](https://github.com/kamalefendie-boop/noah/issues/554) | После ужина не ругают; слова о смерти — голосом Ноя | В работе | agent-864c8a764cfd3b92 | core/errands.gd, scenes/life_words.gd, scenes/memory_page.gd, data/grey/errands.json, data/arc1/errands.json, tests/test_idler.gd, tests/test_return_words.gd, tests/test_novelty_replay.gd, tests/test_second_day.gd, docs/code-notes.md, docs/world-system.md |
| [NO-555](https://github.com/kamalefendie-boop/noah/issues/555) | Бот: окупается ли смерть | Свободно | — |  |
