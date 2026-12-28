extends Node3D
## Doble provisional de pie. Pies en y=0, mirada hacia +Z.
var hand: Node3D
var arm: Node3D
var uniform := Color("455643")

func _ready() -> void:
	var skin := Color("be8664")
	StageParts.box(self,Vector3(0,1.14,0),Vector3(.46,.66,.28),uniform)
	for side in [-1,1]:
		StageParts.box(self,Vector3(side*.12,.44,0),Vector3(.19,.88,.21),uniform)
		StageParts.box(self,Vector3(side*.275,1.27,.09),Vector3(.12,.36,.14),uniform).rotation.x = -.4
		arm = StageParts.box(self,Vector3(side*.235,1.075,.28),Vector3(.13,.145,.36),uniform)
		hand = StageParts.box(self,Vector3(side*.23,1.06,.49),Vector3(.106,.104,.15),skin)
	var head := StageParts.box(self,Vector3(0,1.64,.04),Vector3(.22,.298,.235),skin)
	StageParts.box(head,Vector3(0,.135,0),Vector3(.24,.105,.26),Color("332a28"))
	StageParts.box(head,Vector3(0,-.008,.116),Vector3(.041,.079,.056),skin)
	for side in [-1,1]:
		StageParts.box(head,Vector3(side*.055,.02,.12),Vector3(.04,.018,.013),Color("443833"))

func tap(seconds: float) -> void:
	var angle := .41*sin(seconds*TAU/.57) if seconds>0. and seconds<.57 else 0.
	arm.rotation.x = -angle
	arm.position.y = 1.075+.18*sin(angle)
	hand.position.y = 1.06+.38*sin(angle)
