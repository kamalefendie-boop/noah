# Вода в пробе лагеря · #406

Открыть [camp_test.tscn](../../../../scenes/levels/camp_test.tscn) в Godot 4.7.2 и нажать F6.
WASD ведёт Ноя, колесо мыши меняет масштаб, O переключает бумагу и тушь.
Для показа использована [роспись #399](https://github.com/kamalefendie-boop/noah/tree/b9cd9f2e64110ab272c83039c3dbbe18feed11a8/scenes/levels/paint_probe).
Она интегрируется отдельно. Вода и привод работают и в обычной пробе лагеря.

После [приёмки](https://github.com/kamalefendie-boop/noah/issues/406#issuecomment-7877019245)
пена стала кремовой с контуром тушью. Светлый клин остаётся за 17 камнями основного ряда,
за 16 боковыми — только тёмная рябь. Переход на мель сглажен вдоль течения.
Кадры и видео ниже сохранены с принятого показа до этих трёх правок.

## [Видео после разбора Claude](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/406/water.mp4)

18 секунд, 1920 × 1080, 30 кадров/с. В каждой сцене камера приближается с 13 до 7.

| Время | Участок | Общий план | Крупный план |
| --- | --- | --- | --- |
| 00:00 | Вход лопастей, брызги и след за колесом | [13](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/406/01.jpg) | [7](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/406/02.jpg) |
| 00:06 | Течение и мокрый берег | [13](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/406/03.jpg) | [7](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/406/04.jpg) |
| 00:12 | Клин за камнем и кольца от шагов Ноя | [13](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/406/05.jpg) | [7](https://github.com/kamalefendie-boop/noah/blob/f24a833807/docs/art/review/406/06.jpg) |

На глубине преобладают редкие длинные штрихи. К берегу их сменяют короткие.
Брызги выходят по очереди у переднего края лопасти и при выходе из воды.
След за колесом затухает на протяжении 5,75 м. На броде направление света и тени
по контуру каждого камня считается вдоль течения независимо от поворота рисунка.
Брызги от шага длятся полсекунды, три разорванных кольца затухают за секунду.

[Разбор](https://github.com/kamalefendie-boop/noah/issues/406#issuecomment-7876886626)
· [Первый показ](https://github.com/kamalefendie-boop/noah/tree/cc5dc2cee68bc4ec053d1204e94593012c9aecdb/docs/art/review/406)
· [Второй показ](https://github.com/kamalefendie-boop/noah/tree/bdcd3aece1eb6ee1ab448c8b2911801ca735b94c/docs/art/review/406)

## Где менять

[Вода](../../../../shaders/ground_water.gdshader) читает из water_pad красную маску русла
и зелёную маску мели. Течение идёт по +X в сторону движения нижней лопасти.
[Следы камней](../../../../shaders/ford_wake.gdshader) ставятся из patches.json одним MultiMesh.
Порядок прозрачных слоёв от нижнего к верхнему — вода, следы, круги, камни.
[Бурун и брызги](../../../../shaders/mill/foam.gdshader) зависят от фазы привода.
[Круги](../../../../shaders/step_ring.gdshader) живут внутри water_splash.
В игре событие даёт WorldView.step_fx. В изолированной пробе под ногами проверяется
синяя компонента маски, которая отмечает пересечение русла и брода.
[Тесты реки](../../../../tests/test_river.gd) запускать также с видеодрайвером для проверки
матриц MultiMesh и анимации. test_ink_fx проверяет отключение эффектов в headless.

Решения по показам — в [#406](https://github.com/kamalefendie-boop/noah/issues/406).
