extends HBoxContainer


func _ready() -> void:
	$Slider.value = Oil.level
	$Label.text = "Robo-Gore: " + Oil.LEVELS[Oil.level]
	$Slider.value_changed.connect(func(value: float):
		Oil.level = int(value)
		$Label.text = "Robo-Gore: " + Oil.LEVELS[Oil.level]
		GameManager.save_settings())
