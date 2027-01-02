extends RefCounted

const PATH="res://models/flight/strike.film"
const FPS=24
const COUNT=526
var file:FileAccess
var offsets=PackedInt32Array()
var texture:ImageTexture
var frame=-1

func open()->bool:
	file=FileAccess.open(PATH,FileAccess.READ)
	if not file or file.get_buffer(4).get_string_from_ascii()!="FH24" or file.get_32()!=COUNT:
		return false
	offsets=file.get_buffer(4*(COUNT+1)).to_int32_array()
	if offsets.size()!=COUNT+1 or offsets[-1]!=file.get_length():
		return false
	if offsets[0]!=8+4*(COUNT+1):return false
	for i in COUNT:
		if offsets[i]>=offsets[i+1]:return false
	return seek(0.)

func seek(seconds:float)->bool:
	var index=clampi(floori(seconds*FPS),0,COUNT-1)
	if frame==index:return true
	file.seek(offsets[index])
	var image=Image.new()
	if image.load_jpg_from_buffer(file.get_buffer(offsets[index+1]-offsets[index]))!=OK:
		return false
	if texture==null:
		texture=ImageTexture.create_from_image(image)
	elif texture.get_size()!=Vector2(image.get_size()):
		return false
	else:
		texture.update(image)
	frame=index
	return true
