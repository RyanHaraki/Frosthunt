extends Control

const Species=preload("res://scripts/animals/catalog.gd")
const GOLD=Color("e6c685")
const CREAM=Color("fff0c9")
var index:int
var mask:int
var reserve:Label
var summary:Label
var atlas=TextureRect.new()
var rows=VBoxContainer.new()
var scroll=ScrollContainer.new()
var launch:TextureButton
var previous:TextureButton
var plate=TextureRect.new()
var choices={}

func setup(game):
	name="SelectAnimals"
	position=Vector2(72,207)
	plate.texture=preload("res://textures/ui/plate.png")
	plate.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	plate.self_modulate=Color(.56,.55,.5)
	add_child(plate)
	var frame=Panel.new()
	plate.add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var edge=StyleBoxFlat.new()
	edge.draw_center=false
	edge.border_color=Color("b49353")
	edge.set_border_width_all(1)
	frame.add_theme_stylebox_override("panel",edge)
	atlas.position=Vector2(12,12)
	atlas.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	atlas.size=Vector2(48,48)
	add_child(atlas)
	reserve=game.label(self,"",72,8,21,CREAM)
	summary=game.label(self,"",72,36,15,GOLD)
	scroll.position=Vector2(12,72)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	add_child(scroll)
	rows.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",4)
	scroll.add_child(rows)
	launch=game.command(self,null,"Start hunt",0,0,func():
		if mask!=0:game.start(game.hunt_mode,index,mask))
	previous=game.command(self,preload("res://textures/ui/back.png"),"Back",0,0,game.back)

func show_reserve(game,id):
	index=id
	reserve.text=game.valley.RESERVES[id][0]
	atlas.texture=game.valley.map_image(id)
	launch.texture_normal=preload("res://textures/ui/command1.png") if game.hunt_mode==1 else preload("res://textures/ui/command0.png")
	for old in rows.get_children():
		rows.remove_child(old)
		old.queue_free()
	var selected=choices.get(id,Species.available(id))
	for animal in Species.options(id):
		add_option(animal,bool(selected & animal.bit))
	scroll.scroll_vertical=0
	scroll.size=Vector2(366,mini(4,rows.get_child_count())*50-4)
	plate.size=Vector2(390,scroll.position.y+scroll.size.y+12)
	launch.position.y=plate.size.y+6
	previous.position.y=launch.position.y+69
	refresh()

func add_option(animal,selected):
	var row=Button.new()
	row.name=animal.title
	row.text=animal.title
	row.custom_minimum_size.y=46
	row.alignment=HORIZONTAL_ALIGNMENT_LEFT
	row.toggle_mode=true
	row.button_pressed=selected
	row.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	row.add_theme_font_size_override("font_size",19)
	row.add_theme_color_override("font_color",GOLD)
	for state in ["normal","hover","pressed","hover_pressed","focus"]:
		var box=StyleBoxFlat.new()
		box.content_margin_left=46
		box.set_border_width_all(1)
		box.border_color=GOLD if state in ["hover","hover_pressed","focus"] else Color("907346")
		box.bg_color=Color("544026dc") if state in ["pressed","hover_pressed"] else Color("110f09b0")
		if state=="focus":box.draw_center=false
		row.add_theme_stylebox_override(state,box)
		row.add_theme_color_override("font_"+state+"_color",CREAM)
	row.draw.connect(func():
		var area=Rect2(14,14,18,18)
		row.draw_rect(area,Color("17130d"))
		row.draw_rect(area,GOLD,false,1.)
		if row.button_pressed:
			row.draw_polyline(PackedVector2Array([Vector2(17,22),Vector2(22,27),Vector2(29,18)]),CREAM,2.5,true)
		var font=row.get_theme_font("font")
		row.draw_string(font,Vector2(row.size.x-65,29),str(animal.count),HORIZONTAL_ALIGNMENT_RIGHT,50,17,GOLD))
	row.toggled.connect(func(_on):refresh())
	rows.add_child(row)

func refresh():
	mask=0
	var total=0
	var options=Species.options(index)
	for row in rows.get_children():
		if row.button_pressed:
			var animal=options[row.get_index()]
			mask|=animal.bit
			total+=animal.count
	if mask:choices[index]=mask
	summary.text="1 animal selected" if total==1 else ("%d animals selected" % total if mask else "Select at least one species.")
	launch.disabled=mask==0
	launch.self_modulate=Color.WHITE if mask else Color(.45,.45,.45)

# A replay keeps the reserve and transport. The host can still change species.
func for_replay(game):
	reparent(game.death_menu,false)
	position=Vector2(862,290)
	choices[game.valley.reserve]=game.selected_species
	show_reserve(game,game.valley.reserve)
	reserve.text="Next hunt"
	launch.hide()
	previous.hide()
	show()
