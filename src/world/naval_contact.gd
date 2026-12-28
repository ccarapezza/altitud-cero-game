extends Node3D
## Ficha de la carta. El contacto genérico carece de identificación.
## Escala local en metros, proa en +X. No participa de la resolución.
func _ready() -> void:
	var paint := Color("7d3930")
	StageParts.box(self,Vector3(0,3,0),Vector3(110,6,14),paint)
	StageParts.box(self,Vector3(0,10,0),Vector3(68,8,12),paint)
	StageParts.box(self,Vector3(19,17,0),Vector3(14,7,11),paint)
	StageParts.box(self,Vector3(3,22,0),Vector3(3,20,3),paint)
	StageParts.box(self,Vector3(3,31,0),Vector3(6,3,9),paint)
	StageParts.box(self,Vector3(-17,18,0),Vector3(9,10,8),paint)
	for side in [-1,1]:
		var tip := StageParts.box(self,Vector3(60,3,side*3),Vector3(16,6,7),paint)
		tip.rotation.y = .27*side
