class_name FlightAudio
extends Node
## La turbina responde al gas. El aire depende del movimiento aunque se corte el motor.

var engine := AudioStreamPlayer.new()
var wind := AudioStreamPlayer.new()
var surf := AudioStreamPlayer.new()

func _ready() -> void:
	engine.stream = preload("res://assets/audio/aire.ogg")
	wind.stream = preload("res://assets/audio/viento.ogg")
	surf.stream = preload("res://assets/audio/rociones.ogg")
	for layer: AudioStreamPlayer in [engine, wind, surf]:
		layer.volume_db = -30
		add_child(layer)
		layer.play()
	surf.volume_db = -80.

func mix_flight(plane: Aircraft, camera: FlightCamera, dt: float, surface_rush: float, speaking := false, weather := 0.0) -> void:
	var muffle := (7.0 if speaking else 0.0) + (4.0 if camera.is_cockpit() else 0.0)
	var power := plane.jet.spool if plane.jet else plane.throttle
	var speed := smoothstep(plane.tuning.speed_min, plane.tuning.speed_max, plane.speed)
	var low := 1.0 - smoothstep(10.0, 160.0, plane.altitude_m())
	var load := smoothstep(1.0, 12.0, absf(plane.g_load()))
	var volume := -10.0 + power * 7.5 - muffle - (10.0 if plane.is_flameout() else 0.0)
	engine.volume_db = move_toward(engine.volume_db, volume, dt * 40.0)
	engine.pitch_scale = (.68 + power * .59 + .1 * speed) * (plane.jet.profile.engine_pitch if plane.jet else 1.)
	var rush := -22.0 + 15.0 * speed + low * 5.0 + load * 4.0 + weather * 2.0 - muffle
	wind.volume_db = move_toward(wind.volume_db, rush, dt * 36.0)
	wind.pitch_scale = lerpf(wind.pitch_scale, .67 + .60 * speed + .16 * load, 1.0 - exp(-dt * 6.0))
	var spray := lerpf(db_to_linear(surf.volume_db), surface_rush * surface_rush * db_to_linear(-5.-muffle), 1.-exp(-dt*12.))
	surf.volume_db = linear_to_db(maxf(.0001,spray))
	surf.pitch_scale = .79 + .37*speed + .08*surface_rush

func pause_streams(paused: bool) -> void:
	engine.stream_paused = paused
	wind.stream_paused = paused
	surf.stream_paused = paused

func stop() -> void:
	engine.stop()
	wind.stop()
	surf.stop()
