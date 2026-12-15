extends Node3D

@export var steam := false
@onready var sound: AudioStreamPlayer3D = get_parent()
@onready var burst: GPUParticles3D = $Steam if steam else $Sparks
@onready var cues := [1.25, 6.75, 7.45] if steam else [0.7, 4.2, 7.7]
var previous := 0.0


func _ready() -> void:
	if steam:
		$Glow.light_color = Color(0.25, 0.8, 1.0)
		$Ring.material_override = load("res://assets/map_materials/neon/glow_cyan.tres")


func _process(_delta: float) -> void:
	# Die Tonspur gibt den Takt vor, auch nach Pause oder Schleifenwechsel.
	var now := sound.get_playback_position()
	if now < previous:
		previous = 0.0
	if crossed_cue(previous, now):
		burst.restart()
		$Glow.light_energy = 3.0
		create_tween().tween_property($Glow, "light_energy", 0.35, 0.5 if steam else 0.22)
	previous = now


func crossed_cue(start: float, end: float) -> bool:
	# Zeitpunkte aus foundry_steam und foundry_press in tools/make_sounds.py.
	for cue in cues:
		if start < cue and cue <= end:
			return true
	return false
