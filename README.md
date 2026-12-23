# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 3/5: NO-522, NO-540, NO-573 · Слияние и проверка main — свободно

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
| [NO-540](https://github.com/kamalefendie-boop/noah/issues/540) | Бой: удары — чистой записью, без наводки | На ревью | agent-94490bd96fd0673a | [PR #549](https://github.com/kamalefendie-boop/noah/pull/549) · Не сливать, пока автор не посмотрит видео. combat_motion.gd на время у NO-574 · scenes/combat_footwork.gd, scenes/cast_equipment.gd, scenes/cast_pose.gd, scenes/noah_draw.gd, duel, tests/test_combat_motion.gd, tests/test_sweep79.gd |
| [NO-560](https://github.com/kamalefendie-boop/noah/issues/560) | Сюжет первой арки с автором — чат «Летопись» | По согласованию | — |  |
| [NO-562](https://github.com/kamalefendie-boop/noah/issues/562) | Рост мирного Ноя — ждёт решения автора | По согласованию | — |  |
| [NO-556](https://github.com/kamalefendie-boop/noah/issues/556) | Драматург: 24 новых события — ждёт решения автора | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-573](https://github.com/kamalefendie-boop/noah/issues/573) | Второй аудит: 11 багов — встречные, сохранения, сон, подписи | На ревью | agent-b35492f5faa93813 | [PR #586](https://github.com/kamalefendie-boop/noah/pull/586) · ff53cbbfe; локальный GUT пройден (два упавших исправлены), ждём CI · core/occupancy.gd, core/occupancy_state.gd, core/body.gd, core/world.gd, core/schedules.gd, core/actions.gd, core/drama_state.gd, core/head.gd, core/responses.gd, core/relations.gd, core/timeline.gd, core/faces.gd, data/passage.json, data/thoughts.json, data/arc1/snapshots, data/arc1/paths, data/grey/snapshots, data/grey/paths, data/srok/snapshots, scenes/wayfinding.gd, scenes/main.gd, scenes/figure_labels.gd, scenes/exploration, scenes/noah_figure.gd, scenes/hud.gd, scenes/watch_feedback.gd, tests/test_audit_two.gd, tests/test_audit_two.gd.uid, tests/test_occupancy.gd, tests/test_figure_labels.gd, docs/code-notes.md, docs/world-system.md, docs/index.md |
| [NO-579](https://github.com/kamalefendie-boop/noah/issues/579) | Ной на риге Mixamo: заново подогнать визуальные приёмы (Codex) | Свободно | — |  |
| [NO-581](https://github.com/kamalefendie-boop/noah/issues/581) | Лагерь: знаки вместо слов | В работе | agent-733f1fce8ed5b04f | scenes/signs.gd, scenes/fight_panel.gd, scenes/minigame_band.gd, scenes/turn_portraits.gd, scenes/message_line.gd, scenes/interactions, scenes/journal_feather.gd, scenes/journal_feather.gd.uid, scenes/replay_chip.gd, scenes/replay_chip.gd.uid, tests/test_audit_fable_12_11.gd, tests/test_bug_hunt.gd, tests/test_camp_signs.gd, tests/test_combat_hud_layout.gd, tests/test_exploration.gd, tests/test_message_line.gd, tests/test_noah_panel.gd, tests/test_replay_hint.gd, tests/test_scene.gd, tests/test_thoughts.gd, tests/test_turn_window.gd |
| [NO-584](https://github.com/kamalefendie-boop/noah/issues/584) | Смерть глазами Ноя: взгляд держится на лице убийцы | В работе | agent-864c8a764cfd3b92 | scenes/world_view.gd, scenes/death_gaze.gd, scenes/death_gaze.gd.uid, tests/test_death_gaze.gd, tests/test_death_gaze.gd.uid |
| [NO-585](https://github.com/kamalefendie-boop/noah/issues/585) | Бой: рывок, обмен за усталость, нож за 2 шага | В работе | agent-733f1fce8ed5b04f | core/combat.gd, core/combat_noah.gd, core/combat_fatigue.gd, data/combat.json, scenes/battle_forecast.gd, scenes/combat_cells.gd, scenes/battle_marks.gd, scenes/action_preview.gd, tests/test_combat.gd, tests/test_combat_trade.gd |
