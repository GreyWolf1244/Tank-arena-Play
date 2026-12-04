class_name LoadingBar
extends Control
## Sharp, sporty progress bar: a slanted frame with angled ends, a fill made of slanted
## segments, a moving shine on the filled part, tick marks and the percentage at the end.

const CYAN := Color(0.3, 0.9, 1.0)
const SLANT := 14.0
const SEG_W := 16.0
const SEG_GAP := 5.0

var value := 0.0
var _t := 0.0


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()


func _para(x0: float, x1: float, y0: float, y1: float) -> PackedVector2Array:
	var s := SLANT * (y1 - y0) / size.y
	return PackedVector2Array([Vector2(x0 + s, y0), Vector2(x1 + s, y0), Vector2(x1, y1), Vector2(x0, y1)])


func _draw() -> void:
	var font := get_theme_default_font()
	var pct_w := 92.0
	var w := size.x - pct_w
	var h := size.y
	# Frame: dark slanted body with a cyan outline and a notch cut in the top right.
	var frame := _para(0, w - SLANT, 0, h)
	draw_colored_polygon(frame, Color(0.03, 0.06, 0.1, 0.85))
	var outline := PackedVector2Array(frame)
	outline.append(frame[0])
	draw_polyline(outline, CYAN.darkened(0.25), 2.0, true)
	# Corner accents.
	draw_line(Vector2(SLANT - 2, -5), Vector2(SLANT + 46, -5), CYAN, 3.0)
	draw_line(Vector2(w - SLANT - 46, h + 5), Vector2(w - SLANT + 2, h + 5), CYAN, 3.0)
	# Segments.
	var pad := 5.0
	var inner_x0 := pad + 2.0
	var inner_x1 := w - SLANT - pad - 2.0
	var fill_x := lerpf(inner_x0, inner_x1, clampf(value, 0.0, 1.0))
	var x := inner_x0
	var i := 0
	while x < inner_x1 - 1.0:
		var x1 := minf(x + SEG_W, inner_x1)
		var lit := x1 <= fill_x
		var col: Color
		if lit:
			col = CYAN.lerp(Color.WHITE, 0.15 * float(i % 2))
			var shine_x := fmod(_t * 520.0, inner_x1 + 300.0) - 150.0
			var d := absf((x + x1) * 0.5 - shine_x)
			if d < 70.0:
				col = col.lerp(Color.WHITE, (1.0 - d / 70.0) * 0.7)
		elif x < fill_x:
			col = CYAN.darkened(0.35)
		else:
			col = Color(1, 1, 1, 0.07)
		draw_colored_polygon(_para(x, x1 - SEG_GAP, pad, h - pad), col)
		x += SEG_W
		i += 1
	# Leading edge marker.
	if value > 0.0 and value < 1.0:
		draw_colored_polygon(_para(fill_x - 2, fill_x + 3, -3, h + 3), Color.WHITE)
	# Ticks under the bar every 10%.
	for k in 11:
		var tx := lerpf(inner_x0, inner_x1, k / 10.0)
		draw_line(Vector2(tx, h + 9), Vector2(tx, h + (15 if k % 5 == 0 else 12)), Color(1, 1, 1, 0.35), 1.0)
	# Percentage.
	var txt := "%d%%" % int(round(value * 100.0))
	var fs := 26
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2(size.x - tw, h * 0.5 + fs * 0.36), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
