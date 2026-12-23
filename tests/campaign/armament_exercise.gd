extends Campaign
## F6 y la opción del polígono usan la misma configuración y el mismo inicio.
func _ready() -> void:
	super._ready()
	choose.call_deferred(&"weapons")
