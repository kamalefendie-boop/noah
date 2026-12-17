extends GutTest
## Мини-игра броска (#224): полоса в нижней трети экрана, не по центру поверх цели.


func test_band_sits_in_the_lower_third() -> void:
	var band: MinigameBand = MinigameBand.new()
	autofree(band)
	assert_gte(band.anchor_top, 2.0 / 3.0 - 0.05, "в нижней трети")
	assert_lt(band.anchor_bottom, 0.85, "над кнопками боя и нижней полосой")
	assert_lt(band.anchor_top, band.anchor_bottom)
