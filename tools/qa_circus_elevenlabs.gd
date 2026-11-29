extends SceneTree
func _initialize() -> void:
 call_deferred("run")
func run() -> void:
 var w := (load("res://scenes/world/act2/zone_02_circus_draft.tscn") as PackedScene).instantiate()
 root.add_child(w)
 await process_frame
 var failures := 0
 for a in w.get_node("CircusAudio").get_children():
  var duration: float = a.stream.get_length()
  var expected := 23.88 if a.name=="CarnivalMusic" else 5.88
  var good: bool = a.playing and a.stream.loop_mode==AudioStreamWAV.LOOP_FORWARD and absf(duration-expected)<0.04
  print("NEW AUDIO ",a.name," length=",duration," playing=",a.playing," loop=",good)
  if not good: failures+=1
 print("AUDIO FAILURES=",failures)
 quit(0 if failures==0 else 1)
