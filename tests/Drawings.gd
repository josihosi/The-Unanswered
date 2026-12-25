extends RefCounted
## Synthetic drawing inputs. These are independent data fixtures, never
## templates available to the game, the provider, or its instructions.
static func p(parent: int, role: String, shape: String, w: int, h: int, x: int, y: int,
		ink: int, options := {}) -> Dictionary:
	return {"parent":parent,"role":role,"shape":shape,"w":w,"h":h,"x":x,"y":y,"ink":ink,
		"turn":0,"pivot":4,"socket":4,"z":0,"mirror":"none","pose":"still","travel":0,
		"swing":0,"phase":0}.merged(options,true)

static func rig(parts: Array, palette: String, motion: String, socket: int, at: Vector2i, size := 32) -> Dictionary:
	return {"size":size,"scale":150,"palette":palette,"period":24,"stride":16,"motion":motion,"parts":parts,
		"sockets":[{"name":"emit","part":socket,"x":at.x,"y":at.y}]}

static func wool() -> Dictionary:
	var limbs := {"z":-1,"pose":"stride","travel":1,"swing":1,"mirror":"part"}
	return rig([
		p(0,"body","ellipse",18,14,-2,0,2,{"pose":"breathe","travel":1}),
		p(1,"limb","capsule",3,7,5,7,0,limbs),
		p(1,"limb","capsule",3,7,3,8,1,limbs.merged({"phase":2},true)),
		p(1,"tail","ellipse",5,5,-9,-1,3,{"pose":"sway","travel":1}),
		p(1,"shell","ellipse",7,8,-5,-3,3),
		p(1,"shell","ellipse",8,9,0,-4,3),
		p(1,"shell","ellipse",7,8,5,-3,3),
		p(1,"ornament","ellipse",7,6,0,2,3),
		p(1,"head","ellipse",8,9,10,-1,0,{"pose":"extend","travel":1}),
		p(9,"limb","ellipse",5,3,-4,-2,1,{"turn":14}),
		p(9,"eye","ellipse",3,3,1,-1,3,{"pose":"blink"}),
		p(9,"crest","ellipse",7,5,-1,-5,3),
		p(9,"appendage","crescent",5,6,-4,-4,0,{"turn":12}),
		p(9,"ornament","rectangle",2,1,2,2,2)
	],"ice","walk",4,Vector2i(-1,0))

static func silk() -> Dictionary:
	var parts := [
		p(0,"body","ellipse",11,12,0,2,1,{"pose":"breathe","travel":1}),
		p(1,"shell","diamond",7,7,0,1,2,{"pose":"rotate","swing":1}),
		p(2,"ornament","diamond",3,3,0,0,0),
		p(1,"head","ellipse",10,7,0,-7,0),
		p(4,"eye","ellipse",3,3,2,0,3,{"pose":"blink","mirror":"part"}),
		p(1,"tail","taper",5,4,0,7,3,{"turn":4,"pose":"extend","travel":1})]
	for i in 4:
		var arm := p(1,"limb","capsule",8,2,6,-6+i*3,2,{"z":-1,"turn":[14,15,1,2][i],
			"pose":"stride","phase":i,"travel":1,"mirror":"tree"})
		parts.append(arm)
		parts.append(p(parts.size(),"limb","taper",5,2,5,0,1,{"z":-1,"turn":[15,1,15,1][i],
			"pose":"stride","phase":(i+2)%4,"swing":1}))
	return rig(parts,"amber","crawl",6,Vector2i(0,2))

static func wings() -> Dictionary:
	return rig([
		p(0,"body","ellipse",8,9,0,0,1,{"pose":"breathe","travel":1}),
		p(1,"head","ellipse",10,8,0,-2,0,{"pose":"extend","travel":1}),
		p(2,"crest","triangle",7,5,4,-5,2,{"turn":12,"mirror":"part"}),
		p(2,"eye","rectangle",2,2,2,0,3,{"mirror":"part","pose":"blink"}),
		p(2,"ornament","wedge",3,2,1,5,3,{"turn":4,"mirror":"part"}),
		p(1,"wing","wedge",13,10,8,-1,2,{"z":-2,"turn":14,"mirror":"tree","pose":"flap","swing":1,"travel":1}),
		p(6,"wing","wedge",8,7,-2,4,1,{"z":-1,"turn":3}),
		p(6,"wing","wedge",6,5,3,3,1,{"z":-1,"turn":3}),
		p(1,"tail","wedge",5,6,0,6,2,{"turn":4,"pose":"sway","travel":1})],
		"violet","fly",2,Vector2i(0,4))

static func shell() -> Dictionary:
	return rig([
		p(0,"body","ellipse",18,8,-2,3,1,{"pose":"breathe","travel":1}),
		p(1,"limb","capsule",4,6,6,4,2,{"mirror":"part","pose":"stride","travel":1,"z":-1}),
		p(1,"head","ellipse",7,7,11,-2,2,{"pose":"extend","travel":1}),
		p(3,"eye","rectangle",2,2,1,-1,0,{"pose":"blink"}),
		p(1,"shell","ellipse",18,14,0,-4,0),
		p(5,"ornament","diamond",9,10,0,-1,1),
		p(6,"ornament","diamond",4,6,0,-1,3,{"pose":"rotate","swing":1}),
		p(5,"ornament","ellipse",4,6,6,-1,1,{"turn":15,"mirror":"part"}),
		p(5,"shell","capsule",21,3,0,4,2),
		p(1,"tail","taper",5,3,-10,0,2,{"turn":8,"z":-1})],
		"jade","walk",3,Vector2i(2,0))

static func seabird() -> Dictionary:
	return rig([
		p(0,"body","ellipse",15,7,-3,1,2,{"pose":"breathe","travel":1}),
		p(1,"tail","taper",8,4,-8,0,1,{"turn":8,"pose":"sway","travel":1}),
		p(1,"appendage","capsule",3,10,7,-3,3,{"turn":1,"pose":"extend","travel":1}),
		p(3,"head","ellipse",8,6,1,-4,3),
		p(4,"appendage","taper",7,3,5,0,2),
		p(4,"eye","ellipse",2,2,1,0,0,{"pose":"blink"}),
		p(4,"crest","taper",7,3,-5,0,1,{"turn":8}),
		p(1,"wing","wedge",14,9,0,-4,1,{"turn":10,"pose":"flap","swing":1,"travel":2}),
		p(8,"ornament","line",8,1,0,-1,2),
		p(1,"limb","line",2,10,-3,6,1,{"turn":2,"z":-1,"pose":"sway","swing":1}),
		p(1,"limb","line",2,10,0,6,1,{"turn":1,"z":-1,"pose":"sway","swing":1,"phase":2})],
		"violet","fly",5,Vector2i(2,0))

static func mist() -> Dictionary:
	return rig([
		p(0,"body","ellipse",17,9,0,2,1,{"pose":"breathe","travel":1}),
		p(1,"effect","ellipse",8,8,7,-2,1,{"mirror":"part"}),
		p(1,"effect","ellipse",13,11,-1,-5,2),
		p(1,"effect","ellipse",10,6,0,0,2),
		p(1,"effect","ellipse",5,3,1,-3,1),
		p(1,"effect","diamond",3,3,-8,-9,3),
		p(1,"effect","diamond",2,2,8,-8,2)],
		"jade","still",1,Vector2i.ZERO,24)

static func flare() -> Dictionary:
	return rig([
		p(0,"body","ellipse",11,10,0,2,1,{"pose":"breathe","travel":1}),
		p(1,"effect","triangle",13,9,0,-5,1,{"turn":12}),
		p(1,"effect","triangle",7,5,-4,-2,2,{"turn":11}),
		p(1,"effect","triangle",9,6,3,-3,2,{"turn":13}),
		p(1,"effect","diamond",7,10,0,0,3)],
		"amber","still",1,Vector2i.ZERO,24)

static func sword() -> Dictionary:
	var result := rig([
		p(0,"body","rectangle",15,5,2,0,2),
		p(1,"ornament","wedge",5,5,9,0,3),
		p(1,"ornament","line",14,1,1,-2,3),
		p(1,"limb","rectangle",6,3,-10,0,0),
		p(1,"ornament","capsule",3,13,-8,0,1),
		p(1,"ornament","diamond",5,5,-8,0,3),
		p(4,"ornament","diamond",4,4,-3,0,1)],"ice","still",4,Vector2i.ZERO)
	result.sockets[0].name = "grip"
	return result

static func dial() -> Dictionary:
	return rig([
		p(0,"body","ellipse",17,17,0,0,1,{"pose":"breathe","travel":1}),
		p(1,"shell","ellipse",14,14,0,0,0),
		p(1,"ornament","arc",13,13,0,0,2),
		p(1,"ornament","line",1,6,0,-3,3),
		p(1,"ornament","line",5,1,2,1,3,{"turn":1}),
		p(1,"ornament","diamond",4,4,0,0,2)],"amber","still",1,Vector2i.ZERO,24)

static func chime() -> Dictionary:
	return rig([
		p(0,"body","ellipse",14,15,0,-1,2,{"pose":"breathe","travel":1}),
		p(1,"crest","arc",8,8,0,-6,1,{"z":-1}),
		p(1,"ornament","capsule",4,8,-3,-1,3),
		p(1,"limb","ellipse",6,6,0,8,1,{"pose":"extend","travel":3,"z":-1}),
		p(1,"shell","capsule",20,4,0,5,2),
		p(5,"ornament","line",18,1,0,0,3)],"amber","still",4,Vector2i(0,2))

static func sprout() -> Dictionary:
	return rig([
		p(0,"body","capsule",4,16,0,2,1,{"pose":"breathe","travel":1}),
		p(1,"limb","wedge",11,6,5,3,2,{"turn":14,"mirror":"part","pose":"sway","travel":1}),
		p(1,"appendage","taper",10,3,4,7,1,{"turn":1,"mirror":"part"}),
		p(1,"head","ellipse",14,12,0,-8,2,{"pose":"extend","travel":2}),
		p(4,"eye","ellipse",7,7,0,0,0,{"pose":"blink"}),
		p(5,"ornament","ellipse",2,3,1,0,3),
		p(4,"crest","triangle",6,5,4,-5,1,{"turn":13,"mirror":"part","z":-1})],
		"jade","still",5,Vector2i.ZERO)

static func lamp() -> Dictionary:
	return rig([
		p(0,"body","rectangle",13,15,0,1,1,{"pose":"breathe","travel":1}),
		p(1,"crest","arc",11,12,0,-7,2),
		p(1,"shell","capsule",20,4,0,-7,0),
		p(1,"ornament","line",20,2,0,8,2),
		p(1,"head","ellipse",15,15,0,0,0),
		p(5,"eye","crescent",13,13,0,0,2,{"pose":"extend","travel":2}),
		p(5,"ornament","diamond",4,6,2,0,3)],"violet","still",5,Vector2i.ZERO)

static func spirit() -> Dictionary:
	return rig([
		p(0,"body","ellipse",14,13,0,0,1,{"pose":"breathe","travel":1}),
		p(1,"head","ellipse",15,11,2,-4,2,{"pose":"extend","travel":1}),
		p(2,"crest","wedge",11,8,5,-6,1,{"turn":13,"mirror":"part","z":-1}),
		p(2,"eye","line",3,2,4,0,0,{"turn":15,"mirror":"part","pose":"blink"}),
		p(2,"ornament","diamond",7,6,0,2,3),
		p(2,"ornament","ellipse",3,2,0,1,0),
		p(1,"tail","taper",9,7,-8,3,2,{"turn":10,"pose":"sway","swing":1,"z":-1}),
		p(7,"ornament","wedge",4,6,5,0,3),
		p(1,"limb","capsule",4,7,4,6,0,{"mirror":"part","pose":"stride","travel":2,"z":-1})],
		"amber","walk",2,Vector2i(0,2))

static func tide() -> Dictionary:
	var parts := [
		p(0,"body","ellipse",19,13,0,-5,1,{"pose":"breathe","travel":1}),
		p(1,"shell","arc",16,11,0,-1,2),
		p(1,"eye","ellipse",3,3,4,1,0,{"mirror":"part","pose":"blink"}),
		p(1,"ornament","diamond",3,4,-4,-4,3)]
	for i in 3:
		parts.append(p(1,"limb","capsule",3,9,1+3*i,7,2,{"turn":15 if i==2 else 0,
			"mirror":"tree","pose":"extend","travel":1,"z":-1}))
		parts.append(p(parts.size(),"appendage","taper",6,2,0,5,2 if i!=1 else 3,
			{"turn":[5,3,5][i],"pose":"sway","swing":1,"phase":i}))
	return rig(parts,"violet","bank",1,Vector2i(0,3))

static func singer() -> Dictionary:
	return rig([
		p(0,"body","ellipse",17,12,0,1,1,{"pose":"breathe","travel":1}),
		p(1,"limb","ellipse",9,8,8,3,1,{"mirror":"part","pose":"stride","travel":1,"z":-1}),
		p(1,"limb","capsule",7,3,7,7,2,{"mirror":"part","z":-1}),
		p(1,"head","ellipse",19,10,0,-3,2),
		p(4,"eye","ellipse",7,7,6,-4,3,{"mirror":"tree","pose":"blink"}),
		p(5,"ornament","ellipse",3,4,0,0,0),
		p(1,"shell","ellipse",10,7,0,3,3,{"pose":"extend","travel":2}),
		p(4,"ornament","capsule",9,2,0,1,0)],"jade","walk",7,Vector2i(0,2))

static func glass() -> Dictionary:
	return rig([
		p(0,"body","ellipse",14,18,0,-2,1,{"pose":"breathe","travel":1}),
		p(1,"ornament","ellipse",10,14,0,0,2),
		p(1,"ornament","rectangle",3,8,-2,-2,3,{"turn":2}),
		p(1,"eye","ellipse",4,3,1,2,0,{"pose":"blink"}),
		p(1,"limb","capsule",4,8,0,11,1,{"z":-1}),
		p(1,"ornament","diamond",6,6,0,13,2)],"violet","still",4,Vector2i.ZERO)

static func crescent() -> Dictionary:
	return rig([
		p(0,"body","crescent",18,18,1,0,2,{"pose":"breathe","travel":1}),
		p(1,"ornament","diamond",4,7,5,0,3,{"pose":"rotate","swing":1}),
		p(1,"ornament","ellipse",5,4,-6,0,1),
		p(1,"ornament","ellipse",3,3,-3,5,3)],"violet","bank",2,Vector2i.ZERO,24)

static func hook() -> Dictionary:
	return rig([
		p(0,"body","capsule",5,9,4,0,1,{"pose":"breathe","travel":1}),
		p(1,"limb","taper",13,5,-5,-5,2,{"turn":10}),
		p(1,"limb","taper",13,5,-5,5,2,{"turn":6}),
		p(1,"ornament","diamond",6,6,0,0,3)],"ice","bank",4,Vector2i.ZERO,24)

static func beetle() -> Dictionary:
	return rig([
		p(0,"body","ellipse",16,17,-2,0,0,{"pose":"breathe","travel":1}),
		p(1,"head","ellipse",9,11,8,0,1,{"pose":"extend","travel":1}),
		p(2,"eye","ellipse",3,3,2,-2,3),
		p(2,"eye","ellipse",3,3,2,2,3),
		p(1,"limb","capsule",3,10,5,-7,1,{"turn":2,"mirror":"part","z":-1,"pose":"stride","travel":1}),
		p(1,"limb","capsule",3,10,5,7,1,{"turn":14,"mirror":"part","z":-1,"pose":"stride","travel":1,"phase":2}),
		p(1,"shell","ellipse",14,7,0,-4,2),
		p(1,"shell","ellipse",14,7,0,4,1),
		p(1,"ornament","arc",7,10,-2,0,3,{"turn":12})],
		"jade","crawl",2,Vector2i(4,0))

static func ghost() -> Dictionary:
	return rig([
		p(0,"body","ellipse",13,14,0,-1,1,{"pose":"breathe","travel":1}),
		p(1,"head","ellipse",11,9,0,-2,2,{"pose":"extend","travel":1}),
		p(2,"eye","ellipse",2,4,2,0,0,{"pose":"blink","mirror":"part"}),
		p(1,"tail","taper",9,5,4,5,1,{"turn":5,"mirror":"part","pose":"sway","swing":1}),
		p(1,"ornament","diamond",3,6,0,3,3)],"ice","fly",5,Vector2i.ZERO,24)
