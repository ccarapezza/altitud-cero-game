extends Node3D
## Costa y pista comparten las dimensiones de las superficies de contacto.
func build(field: RunwayProfile) -> void:
	var l := field.length_m
	var w := field.width_m
	var h := field.elevation_m
	var margin := field.shoulder_m
	var center := Vector3(l*.5,h,0.)
	StageParts.box(self,center-Vector3.UP*h,Vector3(l+margin*2.,h*2.,margin*2.),Color("615f43"))
	StageParts.box(self,center,Vector3(l,.09,w),Color("363d40"))
	StageParts.box(self,center+Vector3(0,0,115),Vector3(l,.06,25),Color("444a49"))
	var pale := Color("e5dfc5")
	for s in [-1,1]:
		StageParts.box(self,center+Vector3(0,.078,w*.475*s),Vector3(l,.04,.62),pale)
		for i in int(l/85.):
			StageParts.box(self,Vector3(i*85.+25.,h+.34,w*.51*s),Vector3(1.6,.66,1.2),Color("fff5cd"),true)
		for end in [0.,l]:
			var sign_x := 1. if end == 0. else -1.
			for i in 6:
				StageParts.box(self,Vector3(end+sign_x*50,h+.08,(4.+i*4)*s),Vector3(53.,.05,2.1),pale)
			StageParts.box(self,Vector3(end+sign_x*300,h+.08,12.*s),Vector3(49.,.05,8.),pale)
			for i in 5:
				StageParts.box(self,Vector3(end-sign_x*(i+1)*85.,h+1.,s*12.),Vector3(2.,1.7,4.),Color("ecbe87"),true)
	for i in range(140,int(l)-140,78):
		StageParts.box(self,Vector3(i,h+.08,0.),Vector3(39.,.05,1.15),pale)
	for i in 9:
		var depot := Vector3(520.+i*167.,h+6.,205.)
		StageParts.box(self,depot,Vector3(104,12,60),Color("717b75"))
		StageParts.box(self,depot+Vector3.UP*6,Vector3(108,1.8,64),Color("424e52"))
		StageParts.box(self,depot-Vector3.BACK*30.,Vector3(62,9,1),Color("202d32"))
	var tower := Vector3(l*.55,h+14.,161.)
	StageParts.box(self,tower,Vector3(9,28,9),Color("c0bbaa"))
	StageParts.box(self,tower+Vector3.UP*14.,Vector3(15,6,15),Color("2c454e"))
	StageParts.box(self,tower+Vector3.UP*18.,Vector3(17,1,17),Color("cf623e"))
