# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 2/5: NO-432, NO-518 · Слияние и проверка main — свободно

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
| [NO-432](https://github.com/kamalefendie-boop/noah/issues/432) | Звук костра рядом с огнём | На ревью | agent-94490bd96fd0673a | [PR #523](https://github.com/kamalefendie-boop/noah/pull/523) · Ждёт CI · assets/audio/world, assets/sound, scenes/sfx.gd, scenes/fire_sound.gd, scenes/fire_sound.gd.uid, data/sounds.json, scenes/levels/camp_backdrop.gd, scenes/environment_signs.gd, tests/test_fire_sound.gd, tests/test_fire_sound.gd.uid |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-465](https://github.com/kamalefendie-boop/noah/issues/465) | Убрать висяки показа и арта по аудиту 22.12 | Свободно | — |  |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
| [NO-472](https://github.com/kamalefendie-boop/noah/issues/472) | Испытать бесплатные анимации броска ножа и камня на риге Mixamo | Свободно · ждёт NO-459 | — |  |
| [NO-500](https://github.com/kamalefendie-boop/noah/issues/500) | Вожак гоблинов: анимации и художественный стиль новой модели (Codex) | Свободно | — |  |
| [NO-511](https://github.com/kamalefendie-boop/noah/issues/511) | Бой: отзывчивость и понятность | В работе | agent-b35492f5faa93813 | Пауза до завтра по слову автора. Черновик в claude/511-combat-response, bc9c53474. Что осталось — в Issue #511 · scenes/main.gd, scenes/hud.gd, scenes/combat_cells.gd, scenes/battle_marks.gd, scenes/battle_forecast.gd, scenes/action_preview.gd, scenes/combat_hud.gd, scenes/figure_labels.gd, scenes/wound_marks.gd, scenes/pause_page.gd, scenes/levels/live_camp.gd, scenes/exploration/exploration.gd, core/combat.gd, core/settings.gd, scenes/combat_intent.gd, scenes/combat_intent.gd.uid, scenes/battle_reach.gd, scenes/battle_reach.gd.uid, tests/test_combat_actions.gd, tests/test_controls_page.gd, tests/test_end_turn_button.gd, tests/test_combat_cells.gd, tests/test_combat_hud_layout.gd, tests/test_figure_labels.gd, tests/test_combat_intent.gd, tests/test_combat_intent.gd.uid, tests/test_battle_reach.gd, tests/test_battle_reach.gd.uid |
| [NO-513](https://github.com/kamalefendie-boop/noah/issues/513) | Обучение: фокальная точка и понятные задачи; силуэт врага на настоящем месте | В работе | agent-864c8a764cfd3b92 | core/prologue.gd, core/errands.gd, core/combat_lessons.gd, scenes/prologue_view.gd, scenes/tutorial_focus.gd, scenes/tutorial_focus.gd.uid, scenes/tutorial_focus.gdshader, scenes/tutorial_focus.gdshader.uid, scenes/last_seen.gd, scenes/last_seen.gd.uid, scenes/last_seen.gdshader, scenes/last_seen.gdshader.uid, scenes/unseen_ghosts.gd, scenes/unseen_ghosts.gd.uid, scenes/unseen_ghosts.gdshader, scenes/unseen_ghosts.gdshader.uid, scenes/world_view.gd, scenes/camera_follow.gd, scenes/exploration/bar.gd, data/grey/prologue.json, data/arc1/prologue.json, tests/test_last_seen.gd, tests/test_last_seen.gd.uid, tests/test_unseen_ghosts.gd, tests/test_unseen_ghosts.gd.uid, tests/test_tutorial_focus.gd, tests/test_tutorial_focus.gd.uid, tests/test_prologue_focus.gd, tests/test_prologue_view.gd, tests/test_prologue_life.gd, tests/test_prologue_path.gd, tests/test_grey_prologue.gd, tests/test_playtest_1223.gd, docs/code-notes.md, docs/world-system.md, docs/index.md |
| [NO-515](https://github.com/kamalefendie-boop/noah/issues/515) | Громкость по умолчанию, шрифт журнала и разговора | Свободно · ждёт NO-511 | — |  |
| [NO-516](https://github.com/kamalefendie-boop/noah/issues/516) | Интерфейс: единый материал журнала, рамка места, кнопки (Codex) | Свободно | — |  |
| [NO-518](https://github.com/kamalefendie-boop/noah/issues/518) | Портреты в бою для бойцов без лица | На ревью | agent-733f1fce8ed5b04f | [PR #519](https://github.com/kamalefendie-boop/noah/pull/519) · Ждём проверки GitHub · art/portraits, scenes/portraits.gd, scenes/turn_portraits.gd, tests/test_portraits.gd, tests/test_dialogues.gd |
| [NO-521](https://github.com/kamalefendie-boop/noah/issues/521) | Интерфейс: «Память» по людям, срок поручения на дуге солнца (Codex) | Свободно · ждёт NO-516 | — |  |
| [NO-522](https://github.com/kamalefendie-boop/noah/issues/522) | Видео возвращения Ноя к жизни: поставить после смерти, со звуком | Свободно | — |  |
