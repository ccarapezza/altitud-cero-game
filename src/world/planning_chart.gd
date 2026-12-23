extends Control
## Croquis de situación para la mesa del hangar. Papel, lápiz y anotaciones.
const INK := Color("#29373a")
const RED := Color("#9b362a")
const COAST := Color("#8a9470")
const MONO := preload("res://assets/fonts/NotoSansMono-Medium.ttf")
const TITLE := preload("res://assets/fonts/NotoSansDisplay-ExtraCondensedBlack.ttf")

var _mission: MissionDef

func _init(mission: MissionDef) -> void:
	_mission = mission

func _land(points: Array) -> void:
	var outline := PackedVector2Array(points)
	draw_colored_polygon(outline,COAST)
	outline.append(outline[0])
	draw_polyline(outline,INK,3.,true)

func _draw() -> void:
	draw_rect(Rect2(0,0,1536,896),Color("#dcd4b5"))
	draw_rect(Rect2(48,121,1440,695),Color("#b8c7bd"))
	for i in 25:
		draw_line(Vector2(48+i*60,121),Vector2(48+i*60,816),Color("#495e5e66"),1.5)
	for i in 12:
		draw_line(Vector2(48,136+i*60),Vector2(1488,136+i*60),Color("#495e5e66"),1.5)
	_land([Vector2(48,121),Vector2(350,121),Vector2(301,191),Vector2(267,203),Vector2(304,263),
		Vector2(278,327),Vector2(317,373),Vector2(368,408),Vector2(285,430),Vector2(358,465),
		Vector2(377,510),Vector2(363,554),Vector2(244,507),Vector2(157,594),Vector2(48,567)])
	_land([Vector2(202,613),Vector2(329,583),Vector2(370,612),Vector2(462,684),
		Vector2(526,702),Vector2(316,726),Vector2(239,691),Vector2(270,663)])
	_land([Vector2(998,405),Vector2(1040,377),Vector2(1118,385),Vector2(1141,351),Vector2(1160,381),
		Vector2(1114,454),Vector2(1068,492),Vector2(1044,461),Vector2(1023,479),Vector2(1044,433)])
	_land([Vector2(1143,433),Vector2(1187,369),Vector2(1213,389),Vector2(1267,332),Vector2(1303,354),
		Vector2(1273,395),Vector2(1327,418),Vector2(1275,444),Vector2(1240,432),Vector2(1197,474),
		Vector2(1233,528),Vector2(1193,509),Vector2(1154,549),Vector2(1127,535),Vector2(1167,466)])
	draw_rect(Rect2(48,121,1440,695),INK,false,4.)
	draw_string(TITLE,Vector2(62,93),_mission.title.to_upper()+"     /     PLAN DE VUELO",HORIZONTAL_ALIGNMENT_LEFT,806,69,INK)
	var unit := _mission.unit.to_upper()+"     "+_mission.date.replace(" 1982"," 82")
	draw_string(MONO,Vector2(880,82),unit,HORIZONTAL_ALIGNMENT_RIGHT,562,30,INK)
	draw_string(MONO,Vector2(66,866),"CROQUIS DE INSTRUCCIÓN   /   SIN ESCALA",HORIZONTAL_ALIGNMENT_LEFT,-1,27,INK)
	var route := PackedVector2Array([Vector2(310,411),Vector2(661,429),Vector2(875,514),Vector2(1167,595),Vector2(704,644),Vector2(310,411)])
	draw_polyline(route,RED,6.,true)
	for i in 4:
		draw_circle(route[i],16.,RED)
		draw_circle(route[i],7.,Color("#f7edd1"))
	for i in 5:
		var p := route[i].lerp(route[i+1],.54)
		var d := (route[i+1]-route[i]).normalized()
		draw_line(p,p-d.rotated(.61)*24,RED,5.)
		draw_line(p,p-d.rotated(-.61)*24,RED,5.)
	for note in [[118,352,_mission.station.to_upper()],[524,376,"REABASTECIMIENTO"],[786,464,"DESCENSO"],
			[994,291,"ISLAS MALVINAS"],[1124,669,"CONTACTO" if _mission.strike else "OBSERVACIÓN"],[626,704,"REGRESO"]]:
		draw_string(MONO,Vector2(note[0],note[1]),note[2],HORIZONTAL_ALIGNMENT_LEFT,-1,31,INK)
	draw_arc(Vector2(1171,593),46.,-.4,6.,38,RED,4.)
	draw_line(Vector2(1395,267),Vector2(1395,197),INK,4.)
	draw_string(TITLE,Vector2(1382,188),"N",HORIZONTAL_ALIGNMENT_LEFT,-1,39,INK)
	draw_colored_polygon(PackedVector2Array([Vector2(1395,195),Vector2(1380,231),Vector2(1395,222),Vector2(1410,231)]),INK)
