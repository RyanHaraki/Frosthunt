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

# Keep three independent JPEGs in flight. Only the main thread touches the
# pack file and GPU texture. Late frames never hold up the soundtrack.
const LOOKAHEAD=3
class Decode:
	var image=Image.new()
	var task:int
	var error=OK
	func unpack(bytes:PackedByteArray):
		error=image.load_jpg_from_buffer(bytes)

var pending={}

func present(seconds:float)->bool:
	var target=clampi(floori(seconds*FPS),0,COUNT-1)
	var best=frame
	var ready:Image
	for index in pending.keys():
		var job:Decode=pending[index]
		if not WorkerThreadPool.is_task_completed(job.task):continue
		if index>target:continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		pending.erase(index)
		if job.error!=OK:return false
		if index>best:
			best=index
			ready=job.image
	if ready:
		if ready.get_size()!=Vector2i(texture.get_size()):return false
		texture.update(ready)
		frame=best
	for index in range(maxi(target,frame+1),mini(COUNT,target+LOOKAHEAD+1)):
		if pending.size()>=LOOKAHEAD:break
		if pending.has(index):continue
		file.seek(offsets[index])
		var bytes=file.get_buffer(offsets[index+1]-offsets[index])
		var job=Decode.new()
		job.task=WorkerThreadPool.add_task(job.unpack.bind(bytes))
		pending[index]=job
	return true

func _notification(what):
	if what==NOTIFICATION_PREDELETE:
		for job in pending.values():
			WorkerThreadPool.wait_for_task_completion(job.task)
