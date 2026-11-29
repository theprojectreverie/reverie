extends Node2D
func _ready() -> void:
 for child in get_children():
  if child is AudioStreamPlayer2D:
   var player := child as AudioStreamPlayer2D
   if player.stream is AudioStreamWAV:
    var wav := player.stream.duplicate() as AudioStreamWAV
    wav.loop_mode=AudioStreamWAV.LOOP_FORWARD
    wav.loop_begin=0
    wav.loop_end=roundi(wav.get_length()*wav.mix_rate)
    player.stream=wav
   player.play()
