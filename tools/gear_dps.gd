extends SceneTree
# 톱니(LINK-03) 피해 몫: 오브젝트 하나(공격방식 Lv4, 금속 Lv2 [+불·물 Lv1])에 톱니 Lv0·1·3·5를 넣고
# 앞 150의 제자리 과녁(하나 / 7개 무리)에 준 피해/초. 작은 톱니가 다 찰 때까지 30초 돌린 뒤 15초를 잰다.
# 사용: MAPRULE=0 VARY=0 godot --headless --fixed-fps 60 --path . -s tools/gear_dps.gd  (PAT=shot,spray)
var main


func _initialize():
	Meta.map_id = "plain"
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	Meta.rules = 1
	main.run_flow_system._apply_rules()
	var pats: Array = ["shot", "spray", "laser", "iron"]
	if OS.get_environment("PAT") != "":
		pats = Array(OS.get_environment("PAT").split(","))
	for pat in pats:
		for types in [1, 3]:
			for g in ["one", "pack"]:
				var base := 0.0
				var row := []
				for gl in [0, 1, 3, 5]:
					var r: Array = await _run(pat, types, g, gl)
					if gl == 0:
						base = r[0]
					row.append("Lv%d x%.2f(톱니 몫 %d%%)" % [gl, r[0] / base, roundi(r[1] / maxf(r[0], 0.01) * 100.0)])
				print("GEARDPS pat=%s types=%d tgt=%s base=%.1f  %s" % [pat, types, g, base, "  ".join(row)])
	quit()


func _run(pat: String, types: int, tgt: String, gl: int) -> Array:
	seed(7)
	for c in main.towers.get_children(): c.free()
	for c in main.orbs.get_children(): c.free()
	for c in main.zones.get_children(): c.free()
	for c in main.projectiles.get_children(): c.free()
	main.wave = 20
	main.phase = main.Phase.WAVE
	main.wave_active = true
	main.to_spawn = 0
	main.core_hp = 99999
	var c: Vector2 = main.viewport_system.center()
	var tp := c + Vector2(-60, 0)
	main.picked = {"type": "elem", "e": Elem.METAL, "lv": 2}
	main.interaction_system._place_tower(tp, Vector2.LEFT)
	var t: Tower = main.towers.get_child(0)
	if types >= 3:
		t.add(Elem.FIRE, 1)
		t.add(Elem.WATER, 1)
	if pat != "shot":
		t.set_pattern(pat)
	while t.plv < 4:
		t.set_pattern(pat)
	for i in gl:
		t.add_link("gear")
	var spots: Array = [Vector2.ZERO]
	if tgt == "pack":
		for i in 6:
			spots.append(Vector2.from_angle(i * TAU / 6.0) * 35.0)
	for s in spots:
		var o := Orb.new()
		o.main = main
		o.position = tp + Vector2.LEFT * 150.0 + s
		o.from_a = PI
		o.target = o.position
		o.swirl = 0.0
		o.setup(Orb.Kind.NORMAL, 1e9, 0.0)
		main.orbs.add_child(o)
	for f in 60 * 45:
		if f == 60 * 30:
			t.dealt = 0.0
			t.src.clear()
		main.phase = main.Phase.WAVE
		main.wave_active = true
		main.core_hp = 99999
		for o in main.orbs.get_children():
			if o.position.distance_to(o.target) > 1.0:
				o.position = o.target
		await process_frame
	return [t.dealt / 15.0, t.src.get("link:gear", 0.0) / 15.0]
