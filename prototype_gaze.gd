extends Area3D

var gaze_text: String = ""


func configure(text: String) -> void:
	gaze_text = text


func get_gaze_text() -> String:
	return gaze_text
