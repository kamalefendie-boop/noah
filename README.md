# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 4/5: NO-540, NO-617, NO-619, NO-620 · Слияние и проверка main — свободно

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
| [NO-556](https://github.com/kamalefendie-boop/noah/issues/556) | Драматург: 24 новых события — ждёт решения автора | По согласованию | — |  |
| [NO-565](https://github.com/kamalefendie-boop/noah/issues/565) | Модели деревенских для первой арки: Ульрих, женщина в платке, рядовые, серп (Codex) | Свободно | — |  |
| [NO-579](https://github.com/kamalefendie-boop/noah/issues/579) | Ной на риге Mixamo: заново подогнать визуальные приёмы (Codex) | Свободно | — |  |
| [NO-617](https://github.com/kamalefendie-boop/noah/issues/617) | Смерть глазами Ноя: первая секунда, удар в камеру, кровь, толчок и шаг убийцы | На ревью | agent-864c8a764cfd3b92 | [PR #618](https://github.com/kamalefendie-boop/noah/pull/618) · Ролики у автора, ждём его слова и CI · data/death_show.json, scenes/death_gaze.gd, scenes/death_show.gd, scenes/fall_ragdoll.gd, scenes/last_sight.gd, scenes/last_sight_lean.gd, scenes/noah_figure.gd, scenes/own_body.gd, scenes/world_view.gd, shaders/flashback.gdshader, shaders/last_sight_lids.gdshader, shaders/last_sight_shade.gdshader, tests/test_death_gaze.gd, tests/test_death_show.gd, tests/test_own_body.gd |
| [NO-619](https://github.com/kamalefendie-boop/noah/issues/619) | Модели вместо заглушек: предметы боя, костёр, угли, полог, сундук (Blender) | В работе | agent-733f1fce8ed5b04f | tools/art/props, assets/props, scenes/field_prop.gd, scenes/fallen_canvas.gdshader, scenes/fallen_canvas.gdshader.uid, scenes/environment_signs.gd, wash/effects.gd, scenes/levels/prop_kit.gd, scenes/levels/camp_objects.gd, scenes/levels/camp_utensils.gd, scenes/levels/utensil_ink.gdshader, scenes/levels/utensil_ink.gdshader.uid, scenes/levels/tent/items.gd, tests/test_prop_kit.gd, tests/test_field_props.gd, tests/test_environment_signs.gd, tests/test_tent.gd |
| [NO-620](https://github.com/kamalefendie-boop/noah/issues/620) | Донос — погоня: за Ноем посылают | На ревью | agent-b35492f5faa93813 | [PR #622](https://github.com/kamalefendie-boop/noah/pull/622) · Погоня по доносу: код, тесты, знак и документы готовы; снимки и пути без отличий. Ждём CI, смотрю ботом · core/hunts.gd, core/hunts.gd.uid, core/hunts_state.gd, core/hunts_state.gd.uid, core/systems.gd, core/state_parts.gd, core/tuning.gd, core/relations.gd, core/witnesses.gd, core/catches.gd, core/perception.gd, core/searches.gd, core/close_calls.gd, core/death_chain.gd, core/thefts.gd, data/tuning.json, data/relations.json, scenes/hunt_mark.gd, scenes/hunt_mark.gd.uid, scenes/edge_marks.gd, scenes/main.gd, scenes/sign_tips.gd, tests/test_hunts.gd, tests/test_hunts.gd.uid, tests/test_thefts.gd, tests/test_relations.gd, tests/test_murder.gd, tests/test_state_parts.gd, tests/test_systems.gd, tests/test_catches.gd, tests/test_audit_fixes.gd, tests/test_close_calls.gd, tests/test_sign_tips.gd, data/arc1/snapshots, data/grey/snapshots, data/srok/snapshots, data/arc1/paths, data/grey/paths, docs/world-system.md, docs/code-notes.md, docs/index.md, docs/decisions/2026-12-14-karkas.md |
| [NO-621](https://github.com/kamalefendie-boop/noah/issues/621) | Воспоминание о смерти: чёткая картинка, без квадратов | Свободно · ждёт NO-617 | — |  |
