# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 5/5: NO-540, NO-562, NO-598, NO-599, NO-607 · Слияние и проверка main — свободно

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
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-540](https://github.com/kamalefendie-boop/noah/issues/540) | Бой: удары — чистой записью, без наводки | На ревью | agent-94490bd96fd0673a | [PR #549](https://github.com/kamalefendie-boop/noah/pull/549) · Не сливать, пока автор не посмотрит видео. combat_motion.gd на время у NO-574 · scenes/combat_footwork.gd, scenes/cast_equipment.gd, scenes/cast_pose.gd, scenes/noah_draw.gd, duel, tests/test_combat_motion.gd, tests/test_sweep79.gd |
| [NO-560](https://github.com/kamalefendie-boop/noah/issues/560) | Сюжет первой арки с автором — чат «Летопись» | По согласованию | — |  |
| [NO-562](https://github.com/kamalefendie-boop/noah/issues/562) | Рост мирного Ноя — ждёт решения автора | На ревью | agent-b35492f5faa93813 | [PR #600](https://github.com/kamalefendie-boop/noah/pull/600) · Обошёл (спрятался, ушёл, уговорил) и разошлись без крови; ждём CI и прогон бота · core/close_calls.gd, core/close_calls.gd.uid, core/growth.gd, core/head.gd, core/loop_manager.gd, core/catches.gd, core/searches.gd, core/systems.gd, core/tuning.gd, core/development.gd, core/session_log.gd, data/tuning.json, data/arc1/stress.json, data/grey/stress.json, data/srok/stress.json, data/arc1/deaths.json, data/grey/deaths.json, data/srok/deaths.json, data/arc1/snapshots, data/grey/snapshots, data/srok/snapshots, data/arc1/paths, data/grey/paths, scenes/noah_page.gd, tests/test_close_calls.gd, tests/test_close_calls.gd.uid, tests/test_bank.gd, tests/test_ux_337.gd, tests/test_systems.gd, docs/world-system.md, docs/code-notes.md, docs/index.md, docs/decisions/2026-12-14-karkas.md, docs/reviews/payback-2026-12-24.md |
| [NO-556](https://github.com/kamalefendie-boop/noah/issues/556) | Драматург: 24 новых события — ждёт решения автора | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-579](https://github.com/kamalefendie-boop/noah/issues/579) | Ной на риге Mixamo: заново подогнать визуальные приёмы (Codex) | Свободно | — |  |
| [NO-598](https://github.com/kamalefendie-boop/noah/issues/598) | Смерть глазами Ноя: страшнее, модели — тенями в тумане | На ревью | agent-864c8a764cfd3b92 | [PR #606](https://github.com/kamalefendie-boop/noah/pull/606) · Полная проверка идёт; ролик у автора · scenes/last_sight.gd, scenes/last_sight.gd.uid, scenes/last_sight_lean.gd, scenes/last_sight_lean.gd.uid, scenes/last_sight_hand.gd, scenes/last_sight_hand.gd.uid, shaders/last_sight_mist.gdshader, shaders/last_sight_mist.gdshader.uid, shaders/last_sight_shade.gdshader, shaders/last_sight_shade.gdshader.uid, shaders/last_sight_lids.gdshader, shaders/last_sight_lids.gdshader.uid, scenes/own_body.gd, scenes/death_gaze.gd, scenes/world_view.gd, scenes/noah_figure.gd, shaders/flashback.gdshader, tests/test_last_sight.gd, tests/test_last_sight.gd.uid, tests/test_own_body.gd, tests/test_death_gaze.gd |
| [NO-599](https://github.com/kamalefendie-boop/noah/issues/599) | Подсказка при первом появлении знака | На ревью | agent-733f1fce8ed5b04f | [PR #601](https://github.com/kamalefendie-boop/noah/pull/601) · Подсказки к знакам; ждём CI · scenes/sign_tips.gd, scenes/sign_tips.gd.uid, scenes/exploration/exploration.gd, scenes/fight_panel.gd, core/settings.gd, tests/test_sign_tips.gd, tests/test_sign_tips.gd.uid |
| [NO-607](https://github.com/kamalefendie-boop/noah/issues/607) | Возврат: «Петля» — основной звук, при каждой смерти целиком | На ревью | agent-ada03fdd764a1012 | [PR #608](https://github.com/kamalefendie-boop/noah/pull/608) · «Петля» — главный звук возврата, при каждой смерти целиком · scenes/death_show.gd, scenes/death_sound.gd, data/death_show.json, tests/test_death_show.gd, assets/audio/return/credits.md |
| [NO-609](https://github.com/kamalefendie-boop/noah/issues/609) | Предметы на поле боя | Свободно | — |  |
