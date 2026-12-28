extends Node3D
## Silueta de exploración para el primer plano general de la previa.
func _ready() -> void:
	var gray := Color("62747e")
	var white := Color("d3d5cf")
	var glass := Color("263d4a")
	StageParts.box(self,Vector3.ZERO,Vector3(19.,2.5,2.44),gray)
	StageParts.box(self,Vector3(1.,1.03,0.),Vector3(17.,.73,2.53),white)
	StageParts.box(self,Vector3(8.5,1.2,0.),Vector3(3.,1.18,2.34),glass)
	StageParts.box(self,Vector3(10.17,.06,0.),Vector3(2.,1.9,2.),glass)
	StageParts.box(self,Vector3(-10.,.63,0.),Vector3(6.,1.43,1.47),gray)
	StageParts.box(self,Vector3(-10.,1.34,0.),Vector3(2.7,.29,10.),gray)
	StageParts.box(self,Vector3(-10.4,2.53,0.),Vector3(2.6,4.81,.39),gray).rotation.z = .32
	StageParts.box(self,Vector3(-14.,.62,0.),Vector3(5.,.66,.67),white)
	StageParts.box(self,Vector3(3.8,-1.57,0.),Vector3(3.78,1.35,2.59),glass)
	for side in [-1,1]:
		var wing := StageParts.box(self,Vector3(1,0,7.95*side),Vector3(3.33,.47,15.9),gray)
		wing.rotation.x = -.047*side
		wing.rotation.y = -.09*side
		for span in [4.,9.,15.6]:
			var pod := Vector3(1.7,.045*span,span*side)
			StageParts.box(self,pod,Vector3(5.7,1.79 if span==4. else .92,1.28),gray)
			if span==4.:
				var hub := pod+Vector3.RIGHT*3.
				for i in 4:
					StageParts.box(self,hub,Vector3(.08,4.04,.11),glass).rotation.x = i*PI*.25
				StageParts.box(self,hub,Vector3(.79,.61,.61),white)
	StageParts.block_letter(self,Vector3(5.,.11,1.23),"2-P-112",.012,white)
	StageParts.block_letter(self,Vector3(-5.,.11,1.23),"ARMADA",.012,white)
