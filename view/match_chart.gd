extends Control

# A sample stores time, followed by (damage, gold) for each row in roster order.
# Sorting the scoreboard must never reorder this array.
var report: Dictionary
var metric := 0
var cursor := -1
var maximum := 1.0
const MUTED := Color("#bfa98b")
const GRID := Color("#554534")


func configure(data: Dictionary, series: int) -> void:
	report = data
	metric = series
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	mouse_default_cursor_shape = CURSOR_CROSS
	for sample: Array in report.samples:
		for i in report.players.size():
			maximum = maxf(maximum, sample[1 + metric + 2*i])
	mouse_exited.connect(func() -> void:
		cursor = -1
		queue_redraw())


func _plot() -> Rect2:
	return Rect2(95, 19, size.x - 124, size.y - 54)


func _point(sample: Array, index: int) -> Vector2:
	var plot := _plot()
	return Vector2(plot.position.x + plot.size.x * sample[0] / maxi(1, report.seconds),
		plot.end.y - plot.size.y * float(sample[1 + metric + 2*index]) / maximum)


func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseMotion:
		return
	var plot := _plot()
	var at: float = (event.position.x - plot.position.x) / plot.size.x * report.seconds
	var gap := INF
	for i in report.samples.size():
		var diff := absf(at - report.samples[i][0])
		if diff < gap:
			cursor = i
			gap = diff
	queue_redraw()


func _draw() -> void:
	var plot := _plot()
	if plot.size.x < 10 or plot.size.y < 10:
		return
	var face := get_theme_default_font()
	for i in 5:
		var y := plot.end.y - plot.size.y * i / 4.0
		draw_line(Vector2(plot.position.x,y), Vector2(plot.end.x,y), GRID)
		draw_string(face, Vector2(0,y+5), str(roundi(maximum*i/4.0)), HORIZONTAL_ALIGNMENT_RIGHT, 83, 14, MUTED)
		var time := roundi(report.seconds*i/4.0)
		var x := plot.position.x + plot.size.x * i / 4.0
		draw_string(face, Vector2(x-30,plot.end.y+23), "%02d:%02d" % [time/60,time%60], HORIZONTAL_ALIGNMENT_CENTER, 60, 14, MUTED)
	for i in report.players.size():
		var row: Dictionary = report.players[i]
		var line := PackedVector2Array()
		for sample: Array in report.samples:
			line.append(_point(sample, i))
		if line.size() > 1:
			draw_polyline(line, row.color, 3.0 if row.id == report.local else 2.0, true)
		draw_circle(line[-1], 3.5, row.color)
	if cursor < 0:
		return
	var selected: Array = report.samples[cursor]
	var px := _point(selected, 0).x
	draw_line(Vector2(px,plot.position.y),Vector2(px,plot.end.y),Color("#efdba4"))
	var box := Rect2(px + 10, 4, 240, 33 + 19 * report.players.size())
	if box.end.x > size.x:
		box.position.x = px - 250
	draw_rect(box, Color("#100e0bf5"))
	draw_rect(box, MUTED, false, 1)
	draw_string(face, box.position+Vector2(12,21), "%02d:%02d" % [selected[0]/60,selected[0]%60], HORIZONTAL_ALIGNMENT_LEFT, 200, 15)
	for i in report.players.size():
		var row: Dictionary = report.players[i]
		draw_circle(_point(selected,i),4,row.color)
		var pos := box.position+Vector2(12,41+i*19)
		var caption: String = row.name if not row.name.is_empty() else tr(row.role)
		draw_string(face,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,132,14,row.color)
		draw_string(face,pos,str(selected[1+metric+2*i]),HORIZONTAL_ALIGNMENT_RIGHT,216,14)

