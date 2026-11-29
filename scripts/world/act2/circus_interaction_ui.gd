extends CanvasLayer
@onready var dialogue: DialogueBox = $Dialogue
@onready var action: Button = $Interaction
@onready var player = get_parent().get_node("Player")
@onready var game: Control = $CarnivalGame
@onready var heading: Label = $CarnivalGame/Panel/Stack/Heading
@onready var description: Label = $CarnivalGame/Panel/Stack/Description
@onready var meter: ProgressBar = $CarnivalGame/Panel/Stack/Meter
@onready var hit: Button = $CarnivalGame/Panel/Stack/Hit
@onready var choices: HBoxContainer = $CarnivalGame/Panel/Stack/Choices
@onready var retry: Button = $CarnivalGame/Panel/Stack/Retry
@onready var leave: Button = $CarnivalGame/Panel/Stack/Leave
var owns_pause := false
var mode := ""
var running := false
var phase := 0.0
var rounds := 0
var score := 0
var sequence: Array[int] = []
var entered := 0
var demo_index := 0
var demo_time := 0.0
var showing := false
const SYMBOLS := ["Moon","Star","Rose"]
func _ready() -> void:
 action.pressed.connect(_try_interact)
 dialogue.closed.connect(_on_dialogue_closed)
 EventBus.dialogue_requested.connect(_on_dialogue_requested)
 hit.pressed.connect(_hit)
 retry.pressed.connect(_start_round)
 leave.pressed.connect(_close_game)
 for i in range(3):
  choices.get_child(i).pressed.connect(_choose.bind(i))
 game.hide()
func _exit_tree() -> void:
 if EventBus.dialogue_requested.is_connected(_on_dialogue_requested):
  EventBus.dialogue_requested.disconnect(_on_dialogue_requested)
 if owns_pause and is_instance_valid(player): player.input_enabled=true
func _process(delta: float) -> void:
 var target = player.interaction_component.get_current()
 action.visible = is_instance_valid(target) and player.input_enabled and not dialogue.visible and not game.visible
 if action.visible: action.text = target.prompt + " [E]"
 if not game.visible or not running:return
 if mode=="timing":
  phase=fmod(phase+delta*0.75,2.0)
  meter.value=(1.0-absf(phase-1.0))*100.0
 elif showing:
  demo_time-=delta
  if demo_time<=0:
   if demo_index>=sequence.size():
    showing=false
    description.text="Repeat the sequence using the three buttons."
    _enable_choices(true)
   else:
    description.text="Remember: " + SYMBOLS[sequence[demo_index]]
    demo_index+=1
    demo_time=0.85
func _unhandled_input(event: InputEvent) -> void:
 if game.visible:
  if event.is_action_pressed("ui_cancel"):
   _close_game()
   get_viewport().set_input_as_handled()
  elif mode=="timing" and event.is_action_pressed("interact") and not event.is_echo():
   _hit()
   get_viewport().set_input_as_handled()
  return
 if event.is_action_pressed("interact") and not event.is_echo() and not dialogue.visible and player.input_enabled:
  _try_interact()
  get_viewport().set_input_as_handled()
func _try_interact() -> void:
 if dialogue.visible or game.visible or not player.input_enabled or player.network_recovery_paused:return
 player.interaction_component.refresh_nearest()
 player.try_interact()
func _on_dialogue_requested(id: String) -> void:
 if not id.begins_with("act2_circus_") or dialogue.visible or game.visible or not player.input_enabled:return
 if id=="act2_circus_game_timing" or id=="act2_circus_game_memory":
  mode="timing" if id.ends_with("timing") else "memory"
  owns_pause=true
  player.input_enabled=false
  action.hide()
  game.show()
  _start_round()
  return
 dialogue.open(id)
 if dialogue.visible:
  owns_pause=true
  player.input_enabled=false
  action.hide()
func _on_dialogue_closed(_id: String) -> void:
 _resume()
func _resume() -> void:
 if owns_pause:
  owns_pause=false
  player.input_enabled=true
func _start_round() -> void:
 running=true
 score=0
 rounds=0
 phase=0.0
 retry.hide()
 meter.visible=mode=="timing"
 hit.visible=mode=="timing"
 hit.disabled=false
 choices.visible=mode=="memory"
 if mode=="timing":
  heading.text="Clockwork Bell"
  description.text="Stop the meter between 45 and 55. Three attempts."
  meter.value=0
 else:
  heading.text="Mirror Memory"
  sequence=[randi_range(0,2),randi_range(0,2),randi_range(0,2),randi_range(0,2)]
  entered=0
  demo_index=0
  demo_time=0.1
  showing=true
  _enable_choices(false)
  description.text="Watch carefully..."
func _enable_choices(active: bool) -> void:
 for button in choices.get_children():button.disabled=not active
func _hit() -> void:
 if not running or mode!="timing":return
 rounds+=1
 if meter.value>=45 and meter.value<=55:score+=1
 if rounds>=3:
  _finish("Bells struck: %d / 3. %s"%[score,"Perfect!" if score==3 else "Try again?"])
 else:description.text="Bells struck: %d. Attempt %d of 3."%[score,rounds+1]
func _choose(i: int) -> void:
 if not running or showing or mode!="memory":return
 if i!=sequence[entered]:
  _finish("The mirror clouds over. You recalled %d / 4."%entered)
  return
 entered+=1
 if entered==sequence.size():_finish("Perfect memory! The mirror shines.")
 else:description.text="Correct: %d / 4. Continue."%entered
func _finish(message: String) -> void:
 running=false
 showing=false
 hit.disabled=true
 _enable_choices(false)
 description.text=message
 retry.show()
func _close_game() -> void:
 running=false
 showing=false
 game.hide()
 _resume()
