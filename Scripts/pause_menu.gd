extends CanvasLayer

@export_file("*.tscn") var main_menu_scene: String

var resume_button: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 10
	visible = false
	
	var fondo := ColorRect.new()
	fondo.color = Color(0,0,0,0.7)
	add_child(fondo)
	fondo.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var centro := CenterContainer.new()
	add_child(centro)
	centro.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	
	var caja := VBoxContainer.new()
	centro.add_child(caja)
	
	resume_button = crear_boton(caja, "Reanudar", reanudar)
	crear_boton(caja, "Volver al menu", volver_al_menu)
	crear_boton(caja, "Salir del juego", get_tree().quit)
	
func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if visible:
		reanudar()
	elif not get_tree().paused:
		var player := get_tree().get_first_node_in_group("player") as Player
		if player != null and player.is_dead:
			return
		pausar()
	get_viewport().set_input_as_handled()
func pausar() -> void:
	visible = true
	get_tree().paused = true
	resume_button.grab_focus()

func volver_al_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file("res://Escenas/main_menu.tscn")

func reanudar() -> void:
	visible = false
	get_tree().paused = false

func crear_boton(padre: Node, texto: String, accion: Callable) -> Button:
	var boton := Button.new()
	boton.text = texto
	boton.custom_minimum_size = Vector2(220, 40)
	boton.pressed.connect(accion)
	padre.add_child(boton)
	return boton
