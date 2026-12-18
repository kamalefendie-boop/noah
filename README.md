# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 3/5: NO-337, NO-348, NO-350 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-337](https://github.com/kamalefendie-boop/noah/issues/337) | UX: остаток ревью 17.12 | На ревью | agent-733f1fce8ed5b04f | [PR #349](https://github.com/kamalefendie-boop/noah/pull/349) · Остаток ревью UX 17.12, 9 пунктов; test_ux_337 · tests/test_combat_tell.gd |
| [NO-339](https://github.com/kamalefendie-boop/noah/issues/339) | Меню: настройки из игры — одно имя, Esc назад в паузу | Свободно | — |  |
| [NO-340](https://github.com/kamalefendie-boop/noah/issues/340) | Меню: стоп-кадр на месте портрета | Свободно | — |  |
| [NO-341](https://github.com/kamalefendie-boop/noah/issues/341) | Меню: строка о сохранении на экране «Загрузка…» новой игры | Свободно | — |  |
| [NO-342](https://github.com/kamalefendie-boop/noah/issues/342) | Меню: мелочи одним заходом | Свободно | — |  |
| [NO-343](https://github.com/kamalefendie-boop/noah/issues/343) | Настройки: по умолчанию полный экран без рамки, «Сбросить настройки» | Свободно | — |  |
| [NO-344](https://github.com/kamalefendie-boop/noah/issues/344) | Меню: места под звуки кнопок | Свободно | — |  |
| [NO-345](https://github.com/kamalefendie-boop/noah/issues/345) | Лог сессии: события меню | Свободно | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-348](https://github.com/kamalefendie-boop/noah/issues/348) | Меню: шесть правок до теста на друзьях | На ревью | agent-864c8a764cfd3b92 | [PR #350](https://github.com/kamalefendie-boop/noah/pull/350) · PR на самом деле 351, 350 введён по ошибке · scenes/pause_menu.gd, scenes/start_menu.gd, scenes/main.gd, core/settings.gd, scenes/pause_page.gd, core/loop_manager.gd, scenes/exploration/ink.gd, fonts, data/menu.json, scenes/bug_report.gd, scenes/bug_report.gd.uid, tests/test_pause_menu.gd, tests/test_main_menu_info.gd, tests/test_bug_report.gd, tests/test_bug_report.gd.uid, tests/test_settings_page.gd, tests/test_start_menu.gd |
| [NO-350](https://github.com/kamalefendie-boop/noah/issues/350) | Силуэт Ноя сквозь преграду | На ревью | agent-94490bd96fd0673a | [PR #352](https://github.com/kamalefendie-boop/noah/pull/352) · Силуэт тушью сквозь преграду; tests 9/9 · scenes/noah_locator.gd, tests/test_noah_locator.gd, shaders/noah_xray.gdshader, shaders/noah_xray.gdshader.uid, shaders/noah_xray_mark.gdshader, shaders/noah_xray_mark.gdshader.uid |
