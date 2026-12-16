# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 1/3: NO-037 · Claude 0/5 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-037](https://github.com/kamalefendie-boop/noah/issues/37) | Видимость Ноя и его клетки в толпе | На ревью | codex-6c4e68921ff008d2 | [PR #70](https://github.com/kamalefendie-boop/noah/pull/70) · Черновик 8c6254a на e9de09e. GUT 876/876. Не сливать до проверки итоговых моделей. · scenes/noah_locator.gd, scenes/noah_locator.gd.uid, tests/test_noah_locator.gd, tests/test_noah_locator.gd.uid |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-085](https://github.com/kamalefendie-boop/noah/issues/85) | Бой — компактная сводка хода и единое оформление панели Ноя | Свободно | — | Решение автора 14.12: сводку хода оставить как в #36; остаток #85 — проверка глазами на отыгрыше |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-096](https://github.com/kamalefendie-boop/noah/issues/96) | Проверить, понимает ли застрявший игрок цену повторной смерти и способы восстановиться | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-109](https://github.com/kamalefendie-boop/noah/issues/109) | Значки состояний и иконки предметов (ждёт картинки) | Свободно | — |  |
| [NO-107](https://github.com/kamalefendie-boop/noah/issues/107) | Пролог: настоящий начальный бой (ждёт автора) | По согласованию | — |  |
| [NO-113](https://github.com/kamalefendie-boop/noah/issues/113) | Важные находки аудита В3–В12 | Свободно | — | Остались В9 (данные) и В12 (hud); paths.gd отпущен для NO-137 |
| [NO-121](https://github.com/kamalefendie-boop/noah/issues/121) | Петля: подача — убийца, строка-цепочка, альбом смертей, узнавание убийцы | По согласованию | — |  |
| [NO-130](https://github.com/kamalefendie-boop/noah/issues/130) | Проверка: где системы смотрят на сюжет (Fable) | По согласованию | — | ГОТОВО прямым коммитом 6beae5f (только документы, PR нет), Issue закрыт — не брать |
| [NO-138](https://github.com/kamalefendie-boop/noah/issues/138) | Каркас: убрать лагерь и сеттинг из системных имён | Пауза | agent-80f9f5ca582f92c0 | Ждёт NO-198: остаток в scenes/camp.gd (строка о теле и имя сцены). Код остальной части слит, PR #205, 34c9174. · scenes/day_tasks.gd |
| [NO-179](https://github.com/kamalefendie-boop/noah/issues/179) | Эффекты тушью в игре | Свободно | — |  |
| [NO-198](https://github.com/kamalefendie-boop/noah/issues/198) | Интерфейс: разрезать hud.gd и camp.gd | В работе | agent-733f1fce8ed5b04f | Автор 17.12 01:45: чат-владелец не найден, задачу передал agent-733f1fce8ed5b04f. Часть 1 (PR 202) слита. · scenes/hud.gd, scenes/camp.gd |
| [NO-208](https://github.com/kamalefendie-boop/noah/issues/208) | Пол мира первой арки — земля, тропы, берег и вода | В работе | codex-a00a11e5ffbad4bd | Шаг 1, codex/208-ground 59cfc65. Ожидаем выбора автора по коллажу из 18 плиток и 5 листов. До выбора шаги 2–4 и PR не начинать. · docs/art/ground |
