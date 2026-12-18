# Ной · Задачи агентов

Скажи чату «Возьми NO-NNN», подставив код из таблицы. По коду открывается задание. Для проверки чужого PR скажи «Проверь PR #номер».

Состояние меняет команда из [инструкции](https://github.com/kamalefendie-boop/noah/blob/main/AGENT_WORKFLOW.md). Не сливайте служебную ветку в main.

Места PR · Codex 0/3 · Claude 2/5: NO-341, NO-359 · Слияние и проверка main — свободно

Для старых рабочих копий возьмите клиент очереди из свежей main.

| Задача | Что сделать | Состояние | Исполнитель | Условия и результат |
|---|---|---|---|---|
| [NO-010](https://github.com/kamalefendie-boop/noah/issues/10) | После отыгрыша автора | По согласованию | — | Только после отыгрыша автора |
| [NO-076](https://github.com/kamalefendie-boop/noah/issues/76) | Проверка на слабом компьютере | Свободно | — |  |
| [NO-094](https://github.com/kamalefendie-boop/noah/issues/94) | Проверить с чистого старта, как игрок сам меняет план во второй жизни | По согласованию | — |  |
| [NO-097](https://github.com/kamalefendie-boop/noah/issues/97) | Сравнить поручения, еду, сон и вещи в первой и третьей жизнях | По согласованию | — |  |
| [NO-283](https://github.com/kamalefendie-boop/noah/issues/283) | Проба палатки отряда — ткань, снаряжение и вид в разрезе | Пауза | codex-a00a11e5ffbad4bd | Ждём выбора автора. Коллаж в codex/283-tent, ceb531c. Сцену не начинали. · docs/art/tent |
| [NO-341](https://github.com/kamalefendie-boop/noah/issues/341) | Меню: строка о сохранении на экране «Загрузка…» новой игры | На ревью | agent-864c8a764cfd3b92 | [PR #361](https://github.com/kamalefendie-boop/noah/pull/361) · Строка о сохранении на экране загрузки · scenes/start_menu.gd, tests/test_main_menu_info.gd |
| [NO-342](https://github.com/kamalefendie-boop/noah/issues/342) | Меню: мелочи одним заходом | Свободно | — |  |
| [NO-343](https://github.com/kamalefendie-boop/noah/issues/343) | Настройки: по умолчанию полный экран без рамки, «Сбросить настройки» | В работе | agent-864c8a764cfd3b92 | core/settings.gd, scenes/pause_page.gd, tests/test_settings_reset.gd, tests/test_settings_reset.gd.uid |
| [NO-344](https://github.com/kamalefendie-boop/noah/issues/344) | Меню: места под звуки кнопок | Свободно | — |  |
| [NO-345](https://github.com/kamalefendie-boop/noah/issues/345) | Лог сессии: события меню | Свободно | — |  |
| [NO-346](https://github.com/kamalefendie-boop/noah/issues/346) | Памятка тестеру | Свободно | — |  |
| [NO-347](https://github.com/kamalefendie-boop/noah/issues/347) | Меню: атмосфера — фон, музыка, логотип, переходы | Свободно | — |  |
| [NO-359](https://github.com/kamalefendie-boop/noah/issues/359) | Прицел камня конусом | На ревью | agent-733f1fce8ed5b04f | [PR #360](https://github.com/kamalefendie-boop/noah/pull/360) · Конус 120°, без подсказки, место под анимацию · core/actions.gd, core/tuning.gd, data/tuning.json, scenes/main.gd, scenes/noah_figure.gd, tests/test_stone_aim.gd, docs/world-system.md, docs/code-notes.md |
