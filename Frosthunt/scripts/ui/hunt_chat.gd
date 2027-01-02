extends VBoxContainer

const LIMIT=120
class Message extends Label:
	var fade:Tween

	func fade_out(delay:float,duration:float):
		if fade:fade.kill()
		fade=create_tween()
		fade.tween_property(self,"modulate:a",0.,duration).set_delay(delay)
		fade.tween_callback(queue_free)

func style_text(control:Control):
	control.add_theme_color_override("font_color",Color.WHITE)
	control.add_theme_color_override("font_outline_color",Color.BLACK)
	control.add_theme_constant_override("outline_size",3)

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
	style_text(entry)
	entry.add_theme_color_override("font_placeholder_color",Color.WHITE)
	box.draw_center=false
	box.border_color=Color("deba75")
	box.border_width_left=3
	box.content_margin_left=8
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
	var line=Message.new()
	line.text=speaker+"   "+body
	line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	line.add_theme_font_size_override("font_size",16)
	style_text(line)
	feed.add_child(line)
	line.fade_out(8.,.5)
	# Keep the three newest lines legible while older ones fade in place.
	if feed.get_child_count()>=4:feed.get_child(-4).fade_out(0.,1.)
	if feed.get_child_count()>=5:feed.get_child(-5).fade_out(0.,.18)
