# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 3/5: NO-515, NO-527, NO-528 · Слияние и проверка main — NO-528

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
| [NO-515](https://github.com/kamalefendie-boop/noah/issues/515) | Громкость по умолчанию, шрифт журнала и разговора | На ревью | agent-ada03fdd764a1012 | [PR #533](https://github.com/kamalefendie-boop/noah/pull/533) · ebc5216, settings 13/13, полный GUT — CI · core/settings.gd, scenes/pause_page.gd, tests/test_settings_page.gd |
| [NO-516](https://github.com/kamalefendie-boop/noah/issues/516) | Интерфейс: единый материал журнала, рамка места, кнопки (Codex) | Свободно | — |  |
| [NO-521](https://github.com/kamalefendie-boop/noah/issues/521) | Интерфейс: «Память» по людям, срок поручения на дуге солнца (Codex) | Свободно · ждёт NO-516 | — |  |
| [NO-522](https://github.com/kamalefendie-boop/noah/issues/522) | Видео возвращения Ноя к жизни: поставить после смерти, со звуком | Свободно | — |  |
| [NO-526](https://github.com/kamalefendie-boop/noah/issues/526) | Меню: живой костёр и лагерь (Codex) | Свободно | — |  |
| [NO-527](https://github.com/kamalefendie-boop/noah/issues/527) | Шрифты игры: роли и новый набор | На ревью | agent-94490bd96fd0673a | [PR #530](https://github.com/kamalefendie-boop/noah/pull/530) · Идёт полный прогон на свежем main · fonts, scenes/lettering.gd, scenes/lettering.gd.uid, scenes/engraving.gd, scenes/serif.gd, scenes/exploration/ink.gd, scenes/exploration/bar.gd, scenes/exploration/person_menu.gd, scenes/hud.gd, scenes/hover_line.gd, scenes/dialogue_view.gd, scenes/dialogue_panel.gd, scenes/noah_page.gd, scenes/people_page.gd, scenes/death_album.gd, scenes/memory_page.gd, scenes/skill_cards.gd, scenes/pause_menu.gd, scenes/start_menu.gd, core/display.gd, tools/build_fonts.py, tests/test_skill_cards.gd, tests/test_ui_overlaps.gd, tests/test_person_menu_cost.gd, tests/test_lettering.gd, tests/test_lettering.gd.uid |
| [NO-528](https://github.com/kamalefendie-boop/noah/issues/528) | Пробные бои: оценить боевую систему без прохождения | На ревью | agent-733f1fce8ed5b04f | [PR #532](https://github.com/kamalefendie-boop/noah/pull/532) · Ждём проверки GitHub · scenes/arena, data/arena.json, core/combat.gd, scenes/main.gd, tests/test_arena.gd, tests/test_arena.gd.uid |
| [NO-529](https://github.com/kamalefendie-boop/noah/issues/529) | Движение без остановок на каждой клетке | В работе | agent-b35492f5faa93813 | scenes/world_view.gd, tests/test_occupancy.gd |
| [NO-534](https://github.com/kamalefendie-boop/noah/issues/534) | Звук с места: слева — в левом ухе, ближе — громче | В работе | agent-ada03fdd764a1012 | scenes/sfx.gd, scenes/fire_sound.gd, scenes/sound_ear.gd, scenes/sound_ear.gd.uid, data/sounds.json, tests/test_sound_ear.gd, tests/test_sound_ear.gd.uid, tests/test_sfx.gd, tests/test_fire_sound.gd, docs/code-notes.md, assets/sound/readme.md |
