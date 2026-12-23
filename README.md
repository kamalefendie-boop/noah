# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-510 · Слияние и проверка main — свободно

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
| [NO-510](https://github.com/kamalefendie-boop/noah/issues/510) | Убрать заглушки предметов в лагере, обставить палатку Хильды | На ревью | agent-733f1fce8ed5b04f | [PR #512](https://github.com/kamalefendie-boop/noah/pull/512) · Ждём проверки GitHub · assets/props, tools/art/props, scenes/levels/prop_kit.gd, scenes/levels/prop_kit.gd.uid, scenes/levels/healer_room.gd, scenes/levels/healer_room.gd.uid, scenes/levels/hand_load.gd, scenes/levels/hand_load.gd.uid, scenes/levels/loose_props.gd, scenes/levels/loose_props.gd.uid, scenes/levels/camp_utensils.gd, scenes/levels/camp_objects.gd, scenes/levels/camp_world.gd, scenes/levels/story_view.gd, scenes/levels/camp_motion.gd, scenes/environment_signs.gd, tests/test_camp_objects.gd, tests/test_prop_kit.gd, tests/test_prop_kit.gd.uid |
| [NO-511](https://github.com/kamalefendie-boop/noah/issues/511) | Бой: отзывчивость и понятность | В работе | agent-b35492f5faa93813 | Пауза до завтра по слову автора. Черновик в claude/511-combat-response, bc9c53474. Что осталось — в Issue #511 · scenes/main.gd, scenes/hud.gd, scenes/combat_cells.gd, scenes/battle_marks.gd, scenes/battle_forecast.gd, scenes/action_preview.gd, scenes/combat_hud.gd, scenes/figure_labels.gd, scenes/wound_marks.gd, scenes/pause_page.gd, scenes/levels/live_camp.gd, scenes/exploration/exploration.gd, core/combat.gd, core/settings.gd, scenes/combat_intent.gd, scenes/combat_intent.gd.uid, scenes/battle_reach.gd, scenes/battle_reach.gd.uid, tests/test_combat_actions.gd, tests/test_controls_page.gd, tests/test_end_turn_button.gd, tests/test_combat_cells.gd, tests/test_combat_hud_layout.gd, tests/test_figure_labels.gd, tests/test_combat_intent.gd, tests/test_combat_intent.gd.uid, tests/test_battle_reach.gd, tests/test_battle_reach.gd.uid |
| [NO-513](https://github.com/kamalefendie-boop/noah/issues/513) | Обучение: фокальная точка и понятные задачи; силуэт врага на настоящем месте | Свободно | — |  |
| [NO-514](https://github.com/kamalefendie-boop/noah/issues/514) | Интерфейс: наложения строк, обрезанные карты, один шрифт | В работе | agent-94490bd96fd0673a | scenes/wayfinding.gd, scenes/field_layout.gd, scenes/interactions/marks.gd, scenes/skill_cards.gd, scenes/people_page.gd, scenes/noah_page.gd, scenes/day_tasks.gd, core/display.gd, tests/test_ui_overlaps.gd, tests/test_ui_overlaps.gd.uid, tests/test_skill_cards.gd |
