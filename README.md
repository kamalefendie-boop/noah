# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 2/5: NO-527, NO-529 · Слияние и проверка main — свободно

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
| [NO-527](https://github.com/kamalefendie-boop/noah/issues/527) | Шрифты игры: роли и новый набор | На ревью | agent-94490bd96fd0673a | [PR #530](https://github.com/kamalefendie-boop/noah/pull/530) · Последний прогон на свежем main · fonts, scenes/lettering.gd, scenes/lettering.gd.uid, scenes/engraving.gd, scenes/serif.gd, scenes/exploration/ink.gd, scenes/exploration/bar.gd, scenes/exploration/person_menu.gd, scenes/hud.gd, scenes/hover_line.gd, scenes/dialogue_view.gd, scenes/dialogue_panel.gd, scenes/noah_page.gd, scenes/people_page.gd, scenes/death_album.gd, scenes/memory_page.gd, scenes/skill_cards.gd, scenes/pause_menu.gd, scenes/start_menu.gd, core/display.gd, tools/build_fonts.py, tests/test_skill_cards.gd, tests/test_ui_overlaps.gd, tests/test_person_menu_cost.gd, tests/test_lettering.gd, tests/test_lettering.gd.uid, tests/test_scene.gd, tests/test_thoughts.gd, scenes/pause_page.gd |
| [NO-529](https://github.com/kamalefendie-boop/noah/issues/529) | Движение без остановок на каждой клетке | На ревью | agent-b35492f5faa93813 | [PR #531](https://github.com/kamalefendie-boop/noah/pull/531) · 16d103bd: GUT 1908/1908, CI зелёный; main сдвинулся (#533) — обновляю ветку и повторяю. PR открыт до reserve, место учтено задним числом · scenes/world_view.gd, tests/test_occupancy.gd, tests/test_figure_pick.gd |
| [NO-536](https://github.com/kamalefendie-boop/noah/issues/536) | Бой: показ чужого хода обрывается, камера, край поля | В работе | agent-733f1fce8ed5b04f | scenes/main.gd, scenes/camera_follow.gd, data/camera.json, scenes/combat_hud.gd, scenes/turn_portraits.gd, scenes/action_preview.gd, scenes/combat_cells.gd, scenes/battle_reach.gd, scenes/battle_marks.gd, scenes/combat_motion.gd, core/combat.gd, core/combat_strikes.gd, core/combat_ai.gd, core/clock.gd, core/world.gd, scenes/arena, data/arena.json, tests/test_arena.gd, tests/test_combat_show.gd, tests/test_combat_show.gd.uid, tests/test_camera_follow.gd, tests/test_combat_hud_layout.gd, tests/test_combat_cells.gd |
