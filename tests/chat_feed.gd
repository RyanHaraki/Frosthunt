extends SceneTree

const Chat=preload("res://scripts/ui/hunt_chat.gd")

func _initialize():
	run.call_deferred()

func check_latest(feed, count):
	for i in range(3):
		var line=feed.get_child(i-3)
		assert(line.text=="Scout   "+str(count-3+i))
		assert(line.modulate.a==1. and line.self_modulate.a==1.)
		assert(line.get_theme_color("font_color")==Color.WHITE)
		assert(line.get_theme_constant("outline_size")>0)
		var outline=line.get_theme_color("font_outline_color")
		assert(outline.a>0. and outline.get_luminance()<.3)
	return true

func run():
	create_timer(12.).timeout.connect(func():quit(1))
	var chats={4:Chat.new(),12:Chat.new()}
	for count in chats:
		var chat=chats[count]
		root.add_child(chat)
		for i in count:
			chat.post("Scout",str(i))
	await create_timer(.3).timeout
	for count in chats:
		var feed=chats[count].feed
		assert(check_latest(feed,count))
		assert(feed.get_child_count()>=4)
		var older=feed.get_child(-4)
		assert(older.text=="Scout   "+str(count-4))
		var alpha=older.modulate.a*older.self_modulate.a
		assert(alpha>0. and alpha<1.)
	await create_timer(.9).timeout
	for count in chats:
		var feed=chats[count].feed
		assert(feed.get_child_count()==3)
		assert(check_latest(feed,count))
	await create_timer(6.6).timeout
	for count in chats:
		assert(check_latest(chats[count].feed,count))
	await create_timer(.9).timeout
	for chat in chats.values():
		assert(chat.feed.get_child_count()==0)
	print("Chat feed passed")
	quit()
