extends Node3D


func _ready() -> void:
	var arena := ArenaBuilder.new()
	arena.name = "ArenaBuilder"
	add_child(arena)

	var player := PlayerController.new()
	player.name = "Player"
	player.position = Vector3(0.0, TerrainMath.get_height(0.0, 0.0), 0.0)
	add_child(player)

	var controls := TabletControls.new()
	controls.name = "TabletControls"
	add_child(controls)

	controls.move_changed.connect(player.set_move_input)
	controls.jump_pressed.connect(player.trigger_jump)
