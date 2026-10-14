extends RefCounted
## Plan #20: the camera only ever displays zooms where one art pixel covers a
## whole number of screen pixels, and its position sits on that pixel grid.

func run(t: Object) -> void:
	t.check(
		is_equal_approx(GameCamera.pixel_perfect_zoom(3.0, 1.0), 3.0),
		"integer zoom at 1x stretch is kept as is"
	)
	t.check(
		is_equal_approx(GameCamera.pixel_perfect_zoom(1.5, 1.0, 1.5, 5.0), 2.0),
		"a half-step zoom rounds to the nearest whole screen-pixel scale"
	)
	t.check(
		is_equal_approx(GameCamera.pixel_perfect_zoom(2.5, 1.0, 1.5, 5.0), 3.0),
		"2.5x shows as 3x instead of smearing every other pixel"
	)
	var stretched: float = GameCamera.pixel_perfect_zoom(2.0, 1.5, 1.5, 5.0)
	t.check(
		is_equal_approx(stretched * 1.5, 3.0),
		"window stretch is included: zoom times stretch lands on a whole number"
	)
	t.check(
		is_equal_approx(GameCamera.pixel_perfect_zoom(0.2, 1.0, 0.0, 10.0), 1.0),
		"zoom never drops below one screen pixel per art pixel"
	)
	t.check(
		GameCamera.pixel_perfect_zoom(9.0, 1.5, 1.5, 5.0) * 1.5 <= 5.0 * 1.5 + 0.001,
		"the snapped zoom respects max_zoom"
	)
	t.check(
		GameCamera.pixel_perfect_zoom(1.0, 1.5, 1.5, 5.0) >= 1.5 - 0.001,
		"the snapped zoom respects min_zoom"
	)

	var snapped: Vector2 = GameCamera.snap_to_screen_pixels(Vector2(10.3, 7.74), 3.0)
	t.check(
		is_equal_approx(snapped.x * 3.0, roundf(snapped.x * 3.0)) \
				and is_equal_approx(snapped.y * 3.0, roundf(snapped.y * 3.0)),
		"camera position snaps to the screen pixel grid"
	)
	t.check(
		snapped.distance_to(Vector2(10.3, 7.74)) <= 0.5 / 3.0 * sqrt(2.0) + 0.001,
		"snapping moves the camera by at most half a screen pixel"
	)

	var camera := GameCamera.new()
	camera.min_zoom = 1.5
	camera.max_zoom = 5.0
	camera.zoom_step = 0.5
	camera.set_zoom_level(2.0)
	camera.zoom_in()
	t.check(
		is_equal_approx(camera._display_zoom(), 3.0),
		"zooming in moves one whole screen-pixel step"
	)
	camera.zoom_out()
	camera.zoom_out()
	t.check(
		is_equal_approx(camera._display_zoom(), 2.0),
		"zooming out stops at the smallest whole step above min_zoom"
	)
	camera.set_zoom_level(2.5)
	t.check(
		is_equal_approx(camera.zoom.x, 3.0),
		"settings zoom applies the pixel-perfect zoom immediately"
	)
	camera.free()
