# Звук возвращения Ноя

В `gasp.wav` и `gasp_short.wav` использованы фрагменты HQ-превью трёх записей Freesound.

- [DeqstersLab – Heavy Breathing Scared Male](https://freesound.org/people/DeqstersLab/sounds/721351/) — DeqstersLab, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- [Man gasp of breath](https://freesound.org/people/ckvoiceover/sounds/401333/) — ckvoiceover, [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
- [Whimper_Gasp_1_Male](https://freesound.org/people/Drkvixn91/sounds/318077/) — Drkvixn91, [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).

Фрагменты обрезаны, отфильтрованы, изменены по скорости и высоте, сведены в стерео с реверберацией и синтезированным пульсом. При распространении сохранить указание авторства, изменений и ссылки на оригинал и лицензию CC BY в титрах или в сопроводительном файле.

## Фирменный звук возврата (`motif_*.wav`, #383)

Какой клип играет и как громко — `data/death_show.json`, раздел `motif`. Обрыв клипа (секунда `cut`) ложится на конец флешбека, удар сердца и хвост звучат после него.

- `motif_petlya.wav` (основной) — фрагменты [Reversing Time / Stuck in Time](https://opengameart.org/content/reversing-time-stuck-in-time), isaiah658, [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/).
- `motif_otkhodnaya.wav` — колокол синтезирован для игры (свои частоты церковного колокола), чужих записей нет.
- `motif_chasha.wav` — [8 Sacred Tibetan Singing Bowl Chimes](https://opengameart.org/content/8-sacred-tibetan-singing-bowl-chimes-alerts-100-acoustic-wav), TeraMangala, [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/): «04_252Hz_Mani_Bowl_Hit», опущен на октаву и развёрнут. **Если этот клип попадёт в игру — указать автора в титрах.**
- Удар сердца во всех трёх — [Heartbeat sounds](https://opengameart.org/content/heartbeat-sounds), bart, [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/): `heartbeat_slow_0.wav`, ниже на 5 полутонов.

Во всех трёх: обратный набег, обрыв, удар сердца, тихий звон в ушах (синтез), общая реверберация. Сведено 20 декабря 2026.

## Звук ролика «глаза Ноя» (`assets/video/noah_wake.ogv`, #522)

Картинка — ролик автора (исходник 4K в ветке `claude/noah-wake-video`). Звук сведён 23 декабря 2026 из ударов сердца прежнего ролика возврата; тонкий звон и низкий гул — синтез. Удары стоят по точкам автора: 2,25 с — осознание смерти, 4,5 с — остаётся только взгляд, с 5,5 с сердце глохнет, к 6,875 с тишина. Первый удар (0,67 с) совпадает с ударом сердца из `motif_petlya.wav`, который доигрывает после флешбека.

Короткие ролики автора — та же смерть во второй раз (`noah_wake_short.ogv`, 2,5 с) и с третьего (`noah_wake_flash.ogv`, 1 с). Звук сведён так же и из тех же ударов сердца. Ужас стоит на 0,875 с и 0,25 с: на него приходится удар сердца из `motif_petlya.wav`.
