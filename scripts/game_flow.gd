extends Node
## Troca de cenas centralizada: um único resultado e uma partida nova a cada tentativa.

enum State { MENU, PLAYING, GAME_OVER, VICTORY }

const MAIN_MENU := "res://scenes/menus/main_menu.tscn"
const CREDITS_MENU := "res://scenes/menus/credits.tscn"
const GAME_SCENE := "res://scenes/generated_floor.tscn"
const GAME_OVER_MENU := "res://scenes/menus/game_over.tscn"
const VICTORY_MENU := "res://scenes/menus/victory.tscn"

var state: State = State.MENU
var transition_pending: bool = false
var result_floor: int = 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func start_game() -> void:
	result_floor = 1
	transition_to(GAME_SCENE, State.PLAYING)


func open_credits() -> void:
	transition_to(CREDITS_MENU, State.MENU)


func return_to_main() -> void:
	transition_to(MAIN_MENU, State.MENU)


func game_over(floor_number: int = 1) -> void:
	if transition_pending or state in [State.GAME_OVER, State.VICTORY]:
		return
	result_floor = floor_number
	transition_to(GAME_OVER_MENU, State.GAME_OVER)


func victory(floor_number: int) -> void:
	if transition_pending or state in [State.GAME_OVER, State.VICTORY]:
		return
	result_floor = floor_number
	transition_to(VICTORY_MENU, State.VICTORY)


func transition_to(path: String, next_state: State) -> void:
	if transition_pending:
		return
	transition_pending = true
	state = next_state
	# Interrompe o combate já no hit final; a troca ocorre fora da atualização física.
	get_tree().paused = true
	change_scene.call_deferred(path)


func change_scene(path: String) -> void:
	get_tree().paused = false
	var error := get_tree().change_scene_to_file(path)
	transition_pending = false
	if error != OK:
		push_error("Falha ao abrir a cena %s: %s" % [path, error_string(error)])
