extends VBoxContainer

const LIMIT=120
var entry=LineEdit.new()
var feed=VBoxContainer.new()

func _ready():
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	position=Vector2(28,565)
	size.x=420
	grow_vertical=Control.GROW_DIRECTION_BEGIN
	alignment=BoxContainer.ALIGNMENT_END
	add_child(feed)
	feed.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(entry)
	entry.placeholder_text="Message hunters"
	entry.max_length=LIMIT
	entry.add_theme_font_size_override("font_size",17)
	var box=StyleBoxFlat.new()
	box.bg_color=Color("101916ef")
	box.border_color=Color("deba75")
	box.border_width_left=3
	box.content_margin_left=12
	box.content_margin_right=12
	box.content_margin_top=6
	box.content_margin_bottom=6
	entry.add_theme_stylebox_override("normal",box)
	entry.add_theme_stylebox_override("focus",StyleBoxEmpty.new())
	entry.hide()

func open():
	entry.show()
	entry.grab_focus()

func close():
	entry.release_focus()
	entry.clear()
	entry.hide()

func post(speaker:String,body:String):
	if feed.get_child_count()>=3:
		var oldest=feed.get_child(0)
		feed.remove_child(oldest)
		oldest.queue_free()
	var line=Label.new()
	line.text=speaker+"   "+body
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size",16)
	line.add_theme_color_override("font_color",Color("f6e9cf"))
	var box=StyleBoxFlat.new()
	box.bg_color=Color("0b171bd4")
	box.content_margin_left=12
	box.content_margin_right=12
	box.content_margin_top=4
	box.content_margin_bottom=4
	line.add_theme_stylebox_override("normal",box)
	feed.add_child(line)
	var fade=line.create_tween()
	fade.tween_interval(8.)
	fade.tween_property(line,"modulate:a",0.,.5)
	fade.tween_callback(line.queue_free)
