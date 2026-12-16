extends SceneTree
## Run with godot --headless --path examples -s res://guard/test_guard.gd
func key(code:Key, down:bool) -> void:
	var e:=InputEventKey.new()
	e.keycode=code
	e.pressed=down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _initialize() -> void:
	await process_frame
	var arena=load("res://guard/arena.tscn").instantiate()
	root.add_child(arena)
	arena.set_process(false)
	var failed:=false
	var outcomes:={"auto":[5,0,1],"exposed":[0,5,0],"mixed":[2,4,0],"held":[5,1,0]}
	for hz in [30,60,120]:
		for mode in outcomes:
			arena.reset()
			arena.auto=mode=="auto"
			key(KEY_SPACE,mode=="held")
			for frame in int(hz*arena.CYCLE):
				if mode=="mixed" and frame in [int(1.8*hz),int(3.65*hz)]:
					key(KEY_SPACE,frame==int(1.8*hz))
				arena.step_scene(float(frame)/hz,1./hz)
			var result:=[arena.strikes,arena.damage,arena.misses]
			print(hz," ",mode," blocks/damage/evades ",result)
			failed=failed or result!=outcomes[mode]
	key(KEY_SPACE,false)
	arena.reset()
	key(KEY_S,true)
	for frame in 60:
		arena.step_scene(frame/60.,1./60.)
	key(KEY_S,false)
	failed=failed or arena.player.position.z<1. or arena.player.position.z>1.49
	failed=failed or not is_equal_approx(arena.contact(Vector3(0,0,1),Vector3(0,0,0)),.66)
	failed=failed or is_finite(arena.contact(Vector3(1.2,0,1),Vector3(1.2,0,-1)))
	quit(1 if failed else 0)
