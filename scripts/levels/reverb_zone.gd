extends Area3D
class_name ReverbZone

# Bestehende Karten enthalten diese Bereiche. Sie sollen weder Klang noch Kollision beeinflussen.
enum Kind { ROOM, HALL }
@export var kind: Kind = Kind.ROOM


func _ready() -> void:
	collision_layer = 0
	collision_mask = 0
	monitoring = false
	monitorable = false
