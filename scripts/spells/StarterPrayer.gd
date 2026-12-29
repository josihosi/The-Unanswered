extends RefCounted
## Hand-authored free prayer, never presented as a provider response.
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
const IDS:=["sunshard","moonring","thorn_wisp"]
const COMPANIONS:=["rain_bead","knell"]
const Balance:=preload("res://scripts/spells/SpellBalancer.gd")
const Evidence:=preload("res://scripts/spells/SpellEvidence.gd")

static func compile(id:="sunshard") -> Dictionary:
	if id=="moonring": return Compiler.compile(_moonring())
	if id=="thorn_wisp": return Compiler.compile(_wisp())
	if id=="rain_bead": return Compiler.compile(_rain_bead())
	if id=="knell": return Compiler.compile(_knell())
	if id!="sunshard": return {"code":"UNKNOWN_STARTER"}
	return _sunshard()

static func admitted(id:="sunshard") -> Dictionary:
	var check:=compile(id)
	if not check.has("spell"): return check
	var proof:=Balance.new().evaluate(check.spell)
	if proof.get("samples",0)!=12 or proof.get("id","")!=check.spell.data.mechanics or not Evidence.payoff(proof): return {"code":"STARTER_UNPROVEN","report":proof}
	if id in COMPANIONS:
		var feature:="slow" if id=="rain_bead" else "displacement"
		if proof.get("damage",0)!=0 or check.spell.data.bounds.damage!=0 or proof.get(feature,0)<=0:
			return {"code":"COMPANION_UNPROVEN","report":proof}
	elif proof.get("damage",0)<=0: return {"code":"STARTER_UNPROVEN","report":proof}
	return check.merged({"report":proof})

static func _sunshard() -> Dictionary:
	var s:=Compiler.blank()
	s.cast={"trigger":"auto","cooldown":72,"requires_target":true}
	s.drawings=[{"size":16,"scale":100,"palette":"gold","period":24,"stride":16,"motion":"still","sockets":[],"parts":[{"parent":0,"role":"body","shape":"diamond","w":12,"h":8,"x":0,"y":0,"turn":0,"pivot":4,"socket":4,"z":0,"ink":2,"mirror":"none","pose":"still","travel":0,"swing":0,"phase":0}]}]
	s.bodies=[{"kind":"shot","life":60,"art":1,"shape":{"kind":"disk","radius":5},"path":{"kind":"line","speed":600},"loss":"expire","track":0}]
	s.payloads=[{"recipient":"enemy","element":"neutral","scale":100,"extra":0,"share":0,"neighbors":0,"group":0,"leech":0,"bank":0,"effects":[{"kind":"damage","amount":12}]}]
	s.rules=[rule(0,"cast",{"kind":"self"},[{"kind":"create","body":1,"at":"source","frame":"world","heading":"nearest","offset":0,"angle":0,"count":1,"spread":0,"exclude":false}]),rule(1,"contact",{"kind":"subject"},[{"kind":"apply","payload":1,"origin":"source"},{"kind":"retire","ref":"source"}])]
	s.style={"trail":"ribbon","sound":"chime","emphasis":"motion","fit":"direct","omissions":[]}
	return Compiler.compile(s)

# Moonring: a short expanding ring carried by the pilgrim, able to
# touch several enemies, unlike Sunshard's single ranged projectile.
static func _moonring() -> Dictionary:
	var s:=Compiler.blank()
	s.cast={"trigger":"auto","cooldown":114,"requires_target":true}
	s.drawings=[{"size":32,"scale":100,"palette":"violet","period":24,"stride":16,"motion":"still","sockets":[],"parts":[
		_part(0,"body","ellipse",18,18,0,0,2),
		_part(1,"ornament","diamond",8,15,0,0,3)]}]
	s.bodies=[{"kind":"zone","life":36,"art":1,"shape":{"kind":"annulus","start":8,"end":128,"width":10},"path":{"kind":"fixed"},"loss":"expire","track":0}]
	s.payloads=[_packet(7)]
	var contact:=rule(1,"enter",{"kind":"subject"},[{"kind":"apply","payload":1,"origin":"source"}])
	contact.quota=3
	contact.each=3
	contact.policy="once"
	# Use the existing verified owner-near predicate instead of burning
	# the full close-range cooldown on distant threats.
	var launch:=rule(0,"cast",{"kind":"self"},[_create("owner","radial")])
	launch.condition="foe_near"
	s.rules=[launch,contact]
	s.style={"trail":"ribbon","sound":"chime","emphasis":"motion","fit":"direct","omissions":[]}
	return s

# Thorn Wisp: explicitly invoked, independent creature delivery. The
# little winged actor searches and pursues rather than flying a straight shot.
static func _wisp() -> Dictionary:
	var s:=Compiler.blank()
	s.cast={"trigger":"invoke","cooldown":102,"requires_target":true}
	var wing:=_part(1,"wing","wedge",11,10,0,-7,2)
	wing.merge({"pose":"flap","travel":1,"swing":1,"z":-1,"turn":11},true)
	var other:=wing.duplicate(true)
	other.merge({"y":7,"turn":5,"phase":2,"ink":1},true)
	s.drawings=[{"size":32,"scale":100,"palette":"jade","period":24,"stride":16,"motion":"fly","sockets":[],"parts":[
		_part(0,"body","ellipse",13,11,0,0,2),_part(1,"eye","ellipse",3,3,4,-1,3),wing,other]}]
	s.bodies=[{"kind":"actor","life":96,"art":1,"shape":{"kind":"disk","radius":10},"path":{"kind":"seek","speed":300,"turn":540,"reach":360},"loss":"expire","track":0}]
	s.payloads=[_packet(16)]
	s.rules=[rule(0,"cast",{"kind":"self"},[_create("world","nearest")]),rule(1,"contact",{"kind":"subject"},[{"kind":"apply","payload":1,"origin":"source"},{"kind":"retire","ref":"source"}])]
	s.style={"trail":"ribbon","sound":"chime","emphasis":"motion","fit":"direct","omissions":[]}
	return s

# Hand-authored utility offerings. Neither deals damage or replaces
# the first real attack, and the proof must demonstrate the actual effect.
static func _rain_bead() -> Dictionary:
	var s:=Compiler.blank()
	s.cast={"trigger":"auto","cooldown":72,"requires_target":true}
	s.drawings=[{"size":16,"scale":100,"palette":"ice","period":24,"stride":16,"motion":"still","sockets":[],"parts":[
		_part(0,"body","ellipse",8,12,0,0,2),
		_part(1,"ornament","ellipse",3,5,-2,-2,3)]}]
	## A fast, zero-damage leading control bead has its own travel identity.
	s.bodies=[{"kind":"shot","life":60,"art":1,"shape":{"kind":"disk","radius":5},"path":{"kind":"line","speed":900},"loss":"expire","track":0}]
	s.payloads=[_packet(1)]
	s.payloads[0].effects=[{"kind":"slow","amount":30,"duration":48}]
	s.payloads[0].element="water"
	s.rules=[rule(0,"cast",{"kind":"self"},[_create("world","nearest")]),rule(1,"contact",{"kind":"subject"},[{"kind":"apply","payload":1,"origin":"source"},{"kind":"retire","ref":"source"}])]
	s.style={"trail":"ribbon","sound":"chime","emphasis":"motion","fit":"direct","omissions":[]}
	return s

static func _knell() -> Dictionary:
	var s:=Compiler.blank()
	s.cast={"trigger":"auto","cooldown":102,"requires_target":true}
	s.drawings=[{"size":32,"scale":100,"palette":"copper","period":24,"stride":16,"motion":"still","sockets":[],"parts":[
		_part(0,"body","ellipse",16,18,0,0,2),
		_part(1,"ornament","diamond",6,12,0,5,3),
		_part(1,"ornament","rectangle",18,3,0,6,1)]}]
	s.bodies=[{"kind":"zone","life":24,"art":1,"shape":{"kind":"annulus","start":8,"end":96,"width":10},"path":{"kind":"fixed"},"loss":"expire","track":0}]
	s.payloads=[_packet(1)]
	s.payloads[0].effects=[{"kind":"push","amount":30}]
	var contact:=rule(1,"enter",{"kind":"subject"},[{"kind":"apply","payload":1,"origin":"owner"}])
	contact.quota=2
	contact.each=2
	contact.policy="once"
	s.rules=[rule(0,"cast",{"kind":"self"},[_create("owner","radial")]),contact]
	s.style={"trail":"ribbon","sound":"chime","emphasis":"motion","fit":"direct","omissions":[]}
	return s

static func _create(frame:String,heading:String)->Dictionary:
	return {"kind":"create","body":1,"at":"source","frame":frame,"heading":heading,"offset":0,"angle":0,"count":1,"spread":0,"exclude":false}

static func _packet(amount:int)->Dictionary:
	return {"recipient":"enemy","element":"neutral","scale":100,"extra":0,"share":0,"neighbors":0,"group":0,"leech":0,"bank":0,"effects":[{"kind":"damage","amount":amount}]}

static func _part(parent:int,role:String,shape:String,w:int,h:int,x:int,y:int,ink:int)->Dictionary:
	return {"parent":parent,"role":role,"shape":shape,"w":w,"h":h,"x":x,"y":y,"turn":0,"pivot":4,"socket":4,"z":0,"ink":ink,"mirror":"none","pose":"still","travel":0,"swing":0,"phase":0}

static func rule(source:int,event:String,selector:Dictionary,actions:Array)->Dictionary:
	return {"source":source,"event":event,"at":0,"tests":[],"select":selector,"delay":0,"repeat":1,"gap":0,"each":1,"quota":1,"policy":"event","rehit":0,"actions":actions}
