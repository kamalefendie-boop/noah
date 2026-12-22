# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 1/5: NO-480 · Слияние и проверка main — свободно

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
| [NO-422](https://github.com/kamalefendie-boop/noah/issues/422) | Основное прохождение в рисованном лагере и первая петля | Пауза | codex-b8aeec422a390123 | Синхронизировано с main. Сохранена бронь карты, проверки наполнения в NO-452. · data/grey/map.json, data/grey/painted_terrain.json |
| [NO-432](https://github.com/kamalefendie-boop/noah/issues/432) | Звук костра рядом с огнём | Свободно | — | Звук лежит (assets/audio/world/fire_campfire.ogg). Осталось подключить к кострам — после слияния лагеря Codex, вместе с дымом и огнём тушью (#179). |
| [NO-444](https://github.com/kamalefendie-boop/noah/issues/444) | Повторный аудит анимаций игры и источников движений | В работе | codex-acec9c4146206888 | docs/reviews/animation-audit.md |
| [NO-459](https://github.com/kamalefendie-boop/noah/issues/459) | Перевести всех персонажей на риги Mixamo до назначения анимаций | Пауза | codex-acec9c4146206888 | Резчик 94/94, поддержка стойки 6d0b18aa для общего PR. Остальные риги отложены по решению автора. · assets/characters/goblin |
| [NO-463](https://github.com/kamalefendie-boop/noah/issues/463) | Проба: мирная сетка 0,5 м, как в бою | Пауза | agent-b35492f5faa93813 | Шаг 1 слит (#479, 9bedd0e15). Переход мира на 0,5 м приостановлен: автору полметра нужны для боя, а бой уже на 0,5 м с NO-460. Ждёт слова автора · docs/reviews/grid-half-probe.md, tools/grid_half.py |
| [NO-465](https://github.com/kamalefendie-boop/noah/issues/465) | Убрать висяки показа и арта по аудиту 22.12 | Свободно | — |  |
| [NO-466](https://github.com/kamalefendie-boop/noah/issues/466) | Вынести картинки проверок docs/art на Диск | По согласованию | — |  |
| [NO-472](https://github.com/kamalefendie-boop/noah/issues/472) | Испытать бесплатные анимации броска ножа и камня на риге Mixamo | Свободно · ждёт NO-459 | — |  |
| [NO-480](https://github.com/kamalefendie-boop/noah/issues/480) | Удар без лишних шагов: записи играют как есть | На ревью | agent-b35492f5faa93813 | [PR #484](https://github.com/kamalefendie-boop/noah/pull/484) · e26bc2ee6 на свежем main; GUT 1804/1804 до перебазирования, повтор и CI идут · scenes/combat_motion.gd, scenes/combat_footwork.gd, scenes/cast_equipment.gd, scenes/noah_draw.gd, scenes/noah_figure.gd, tests/test_combat_motion.gd |
| [NO-483](https://github.com/kamalefendie-boop/noah/issues/483) | Серая арка: наполнение под системы | В работе | agent-864c8a764cfd3b92 | data/grey/notes_closed.md, data/grey/actions.json, data/grey/activities.json, data/grey/deductions.json, data/grey/designs.json, data/grey/dialogues, data/grey/drama.json, data/grey/events.json, data/grey/facts.json, data/grey/flags.json, data/grey/items.json, data/grey/leads.json, data/grey/npcs.json, data/grey/outcomes.json, data/grey/paths, data/grey/responses, data/grey/schedules.json, data/grey/snapshots, data/grey/objects.json, data/grey/errands.json, data/grey/passive.json, tests/test_grey_fill.gd, tests/test_grey_fill.gd.uid, tools/play_density.gd, docs/code-notes.md |
