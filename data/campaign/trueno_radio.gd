extends Resource
## Diálogo dramatizado y curva de amplitud de la voz limpia.

const LINES := {
	"llamada": {
		"speaker": "torre", "line": "Trueno, de Torre. ¿Me escuchás?",
		"audio": preload("res://assets/audio/radio/llamada.ogg"),
		"levels": "00000034668757731039941499663100000001564102442369621111000000000",
	},
	"respuesta": {
		"speaker": "piloto", "line": "Acá Trueno. Te escucho. Estamos sobre el agua.",
		"audio": preload("res://assets/audio/radio/respuesta.ogg"),
		"levels": "0000014325982145568985442100000002642013521335521000000010003896685201365489659998635521000000000",
	},
	"informe": {
		"speaker": "torre", "line": "Trueno, ¿lo ves claro?",
		"audio": preload("res://assets/audio/radio/informe.ogg"),
		"levels": "000000226998766310001467831002489859831000000000",
	},
	"repetir": {
		"speaker": "piloto", "line": "Un segundo. Está abriendo.",
		"audio": preload("res://assets/audio/radio/repetir.ogg"),
		"levels": "000001585112698753234521000000010004899974334797543366310000000000",
	},
	"confirmar": {
		"speaker": "torre", "line": "Trueno, ¿qué ves ahora?",
		"audio": preload("res://assets/audio/radio/confirmar.ogg"),
		"levels": "0000001235899864101479974113676435421000000000",
	},
	"duda": {
		"speaker": "piloto", "line": "Torre, no puedo confirmarlo. Volvemos.",
		"audio": preload("res://assets/audio/radio/duda.ogg"),
		"levels": "000000245333100002441137996224310000221223566322221000000014998999546521000000000000000",
	},
	"mercante": {
		"speaker": "piloto", "line": "Es un mercante. Volvemos juntos.",
		"audio": preload("res://assets/audio/radio/mercante.ogg"),
		"levels": "0000002211243346993138977520233100000000389799767532223443124310000000000000",
	},
	"recibido": {
		"speaker": "torre", "line": "Recibido, Trueno. Los esperamos.",
		"audio": preload("res://assets/audio/radio/recibido.ogg"),
		"levels": "000001453111234479999410223798434210000000258422420266798644521111110000000000",
	},
}
