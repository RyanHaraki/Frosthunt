extends Node3D
# Render the text once. The billboard stays in the depth buffer with the hunter.
const INK=Color("102025")
const PAPER=Color("e5eade")
var surface=SubViewport.new()
var card=Node2D.new()
var sprite=Sprite3D.new()
var paragraph=TextParagraph.new()
var animation:Tween

func _ready():
	surface.transparent_bg=true
	surface.disable_3d=true
	add_child(surface)
	surface.add_child(card)
	card.draw.connect(draw_card)
	sprite.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	# Write depth so distant fog and foliage cannot cover the text.
	sprite.alpha_cut=SpriteBase3D.ALPHA_CUT_DISCARD
	sprite.texture=surface.get_texture()
	sprite.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sprite)

func show_message(body:String):
	paragraph.clear()
	paragraph.width=280
	paragraph.alignment=HORIZONTAL_ALIGNMENT_CENTER
	paragraph.break_flags=TextServer.BREAK_WORD_BOUND|TextServer.BREAK_ADAPTIVE
	paragraph.add_string(body,ThemeDB.fallback_font,18)
	var width=0.
	for i in paragraph.get_line_count():
		width=maxf(width,paragraph.get_line_width(i))
	surface.size=Vector2i(ceili(width)+30,ceili(paragraph.get_size().y)+28)
	sprite.offset.y=surface.size.y*.5
	card.queue_redraw()
	surface.render_target_update_mode=SubViewport.UPDATE_ONCE
	if animation:animation.kill()
	sprite.modulate=Color.WHITE
	sprite.scale=Vector3.ONE*.55
	animation=create_tween()
	animation.tween_property(sprite,"scale",Vector3.ONE,.23).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	animation.tween_interval(clampf(body.length()*.06,3.,7.2))
	animation.tween_property(sprite,"scale",Vector3.ONE*.01,.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	animation.tween_callback(queue_free)

func draw_card():
	var w=surface.size.x*.5
	var h=surface.size.y-12.
	var box=StyleBoxFlat.new()
	box.bg_color=PAPER
	box.border_color=INK
	box.set_border_width_all(2)
	box.set_corner_radius_all(10)
	card.draw_style_box(box,Rect2(1,1,2*w-2,h-1))
	card.draw_colored_polygon([Vector2(w-11,h-2),Vector2(w,h+11),Vector2(w+11,h-2)],INK)
	card.draw_colored_polygon([Vector2(w-9,h-3),Vector2(w,h+8),Vector2(w+9,h-3)],PAPER)
	paragraph.draw(card.get_canvas_item(),Vector2(w-140,8),INK)

func _process(_dt):
	var hunter=get_parent()
	global_position=hunter.overhead_position()
	var camera=get_viewport().get_camera_3d()
	if camera:
		if hunter.voice_icon.visible:
			# Leave the microphone directly above the head when text and voice overlap.
			global_position+=camera.global_basis.y*hunter.voice_icon.pixel_size*(hunter.voice_icon.texture.get_height()+12.)
		# Keep the text legible nearby, then let it shrink with distance.
		var depth=camera.global_basis.z.dot(camera.global_position-global_position)
		sprite.pixel_size=clampf(depth*tan(deg_to_rad(camera.fov*.5)),.01,12.)/360.
