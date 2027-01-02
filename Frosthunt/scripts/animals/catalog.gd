extends RefCounted
# Stable bits are part of the lobby and network protocol. Order defines slot ranges.
const ENTRIES=[
	{script=preload("res://scripts/raptors/species.gd"),key=&"utahraptor",bit=1,title="Utahraptor",counts={0:24,4:12,5:20,6:14}},
	{script=preload("res://scripts/paras/species.gd"),key=&"parasaurolophus",bit=2,title="Parasaurolophus",counts={0:12}},
	{script=preload("res://scripts/spino/species.gd"),key=&"spinosaurus",bit=4,title="Spinosaurus",counts={4:1}}
]

static func options(index:int)->Array:
	var result=[]
	for entry in ENTRIES:
		if entry.counts.has(index):
			result.append({key=entry.key,bit=entry.bit,title=entry.title,count=entry.counts[index]})
	return result

static func available(index:int)->int:
	var mask=0
	for item in options(index):mask|=item.bit
	return mask

static func has_choice(index:int)->bool:
	var bits=available(index)
	return (bits & (bits-1))!=0

static func selection(index:int,mask:int)->Array:
	if mask<=0 or mask & ~available(index):return []
	return options(index).filter(func(item):return mask & item.bit)

static func population(index,mask):
	var n=0
	for item in selection(index,mask):n+=item.count
	return n

func create():
	var kinds={}
	for entry in ENTRIES:
		kinds[entry.key]=entry.script.new()
	return kinds
