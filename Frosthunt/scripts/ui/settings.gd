extends Control

const GOLD=Color("e6c685")
const CREAM=Color("fff0c9")
var preferences
var rows=VBoxContainer.new()
var notice:Label
var scroll=ScrollContainer.new()
var devices=PackedStringArray()
var refresh_in=0.

func setup(game,back):
	name="SettingsPanel"
	preferences=game.mic_settings
	size=Vector2(390,344)
	var plate=TextureRect.new()
	plate.texture=preload("res://textures/ui/plate.png")
	plate.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	plate.size=Vector2(390,270)
	plate.modulate=Color(.56,.55,.5)
	add_child(plate)
	var frame=Panel.new()
	frame.size=plate.size
	var edge=StyleBoxFlat.new()
	edge.bg_color=Color("130f0844")
	edge.set_border_width_all(2)
	edge.border_color=Color("ad9058")
	frame.add_theme_stylebox_override("panel",edge)
	add_child(frame)
	var icon=TextureRect.new()
	icon.texture=preload("res://textures/ui/microphone.svg")
	icon.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	icon.position=Vector2(16,17)
	icon.size=Vector2(26,26)
	add_child(icon)
	game.label(self,"MICROPHONE",49,16,20,GOLD)
	scroll.position=Vector2(17,57)
	scroll.size=Vector2(356,166)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",2)
	scroll.add_child(rows)
	notice=game.label(self,"",19,234,14,GOLD)
	game.command(self,preload("res://textures/ui/back.png"),"Back",0,278,back)
	visibility_changed.connect(func():
		if is_visible_in_tree():refresh(true))
	hide()

func _process(dt):
	if not is_visible_in_tree():return
	refresh_in-=dt
	if refresh_in<=0.:refresh()

func refresh(force=false):
	refresh_in=1.
	var available=preferences.devices()
	if not force and devices==available:return
	devices=available
	for old in rows.get_children():
		rows.remove_child(old)
		old.queue_free()
	for device in devices:
		var row=Button.new()
		row.custom_minimum_size.y=40
		row.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		row.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
		row.alignment=HORIZONTAL_ALIGNMENT_LEFT
		row.clip_text=true
		row.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		row.toggle_mode=true
		row.text="System default" if device=="Default" else device
		row.tooltip_text=row.text
		row.add_theme_font_size_override("font_size",16)
		for state in ["normal","hover","focus","pressed","hover_pressed"]:
			var box=StyleBoxFlat.new()
			var selected=state in ["pressed","hover_pressed"]
			box.bg_color=Color("574327") if selected else Color("342b1d") if state=="hover" else Color("100f0bbb")
			box.content_margin_left=35
			box.content_margin_right=10
			box.border_color=GOLD if state=="focus" else Color("b49353") if selected else Color("615236")
			box.set_border_width_all(1)
			if state=="focus":box.draw_center=false
			row.add_theme_stylebox_override(state,box)
			row.add_theme_color_override("font_"+state+"_color",CREAM)
		row.add_theme_color_override("font_color",CREAM)
		row.draw.connect(func():
			var center=Vector2(18,row.size.y*.5)
			row.draw_circle(center,7,GOLD,false,1.5,true)
			if row.button_pressed:row.draw_circle(center,4,CREAM,true,-1.,true))
		row.pressed.connect(choose.bind(device))
		rows.add_child(row)
	update_selection()
	reveal_selection.call_deferred()

func reveal_selection():
	for row in rows.get_children():
		if row.button_pressed:scroll.ensure_control_visible(row)

func choose(device):
	var saved=preferences.select_device(device)
	update_selection()
	if not saved:notice.text="Could not save microphone settings."

func update_selection():
	var selected=preferences.resolve(devices)
	var missing=selected=="Default" and preferences.preferred!="Default"
	for row in rows.get_children():
		row.set_pressed_no_signal(devices[row.get_index()]==selected)
		row.queue_redraw()
	notice.text="Saved mic unavailable. Using system default." if missing else "Hold V to talk in multiplayer."
	notice.tooltip_text=preferences.preferred if missing else ""
