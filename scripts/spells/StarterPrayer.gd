extends RefCounted
## Hand-authored free prayer, never presented as a provider response.
const Compiler := preload("res://scripts/spells/SpellCompiler.gd")
static func compile() -> Dictionary:
	var s:=Compiler.blank()
	s.cast={"trigger":"auto","cooldown":72,"requires_target":true}
	s.drawings=[{"size":16,"scale":100,"palette":"gold","period":24,"stride":16,"motion":"still","sockets":[],"parts":[{"parent":0,"role":"body","shape":"diamond","w":12,"h":8,"x":0,"y":0,"turn":0,"pivot":4,"socket":4,"z":0,"ink":2,"mirror":"none","pose":"still","travel":0,"swing":0,"phase":0}]}]
	s.bodies=[{"kind":"shot","life":60,"art":1,"shape":{"kind":"disk","radius":5},"path":{"kind":"line","speed":600},"loss":"expire","track":0}]
	s.payloads=[{"recipient":"enemy","element":"neutral","scale":100,"extra":0,"share":0,"neighbors":0,"group":0,"leech":0,"bank":0,"effects":[{"kind":"damage","amount":12}]}]
	s.rules=[rule(0,"cast",{"kind":"self"},[{"kind":"create","body":1,"at":"source","frame":"world","heading":"nearest","offset":0,"angle":0,"count":1,"spread":0,"exclude":false}]),rule(1,"contact",{"kind":"subject"},[{"kind":"apply","payload":1,"origin":"source"},{"kind":"retire","ref":"source"}])]
	s.style={"trail":"ribbon","sound":"chime","emphasis":"motion","fit":"direct","omissions":[]}
	return Compiler.compile(s)

static func rule(source:int,event:String,selector:Dictionary,actions:Array)->Dictionary:
	return {"source":source,"event":event,"at":0,"tests":[],"select":selector,"delay":0,"repeat":1,"gap":0,"each":1,"quota":1,"policy":"event","rehit":0,"actions":actions}
