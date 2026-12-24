extends "lib.gd"
func _initialize():
	await prep()
	var c = Vector2(-5.5,-29.0); var yaw = 30.0; var a = ax(yaw)
	# land on the island's near-right shore, boats from lower right
	var d = (a[0]*0.75 - a[1]*0.65).normalized(); var side = d.orthogonal()
	var e = island_edge(c, d); print("edge ", e, " from ", c)
	var ol = await outlaws(9, e - d*5)
	await tick('outlaws')
	freeze()
	fire(e - d*4.5, 1.4); fire(e - d*3.5 + side*7, 0.9); fire(e - d*3.5 - side*7, 0.9)
	for i in 9:
		var p = e - d*(1.4 + (i%3)*0.8) + side*(i-4)*1.5
		ol[i].sprite.global_position = Vector3(p.x, map.generator.surface_at(p), p.y); ol[i].sprite.flip_h = false; ol[i].bar.visible = false; ol[i].zz.visible=false
	await tick('fires')
	for k in 5:
		var off = [0.0, 6.0, -6.0, 3.5, -3.5][k]; var back = [6.0, 8.5, 8.0, 16.0, 15.5][k]
		var b = boat(&"big", e + d*(back+7) + side*off*1.1, -d)
		for i in 5: man(b, i, ["spear","shield","spear","bow","axe"][(i+k)%5])
		go(b, e + d*back + side*off*1.1)
	await tick('boats')
	for i in 3: lamp(Vector3(e.x,0,e.y) + Vector3((side*(i-1)*5 - d*1.5).x, map.generator.surface_at(e - d*2)+1.8, (side*(i-1)*5 - d*1.5).y), 3.0, 8.0)
	light(0.72, 1.6, 0.8)
	await tick('light')
	view(e + d*8, yaw, 27); await frames(100); await shot("c1_attack")
	light(0.90, 2.2, 0.9); await shot("c2_attack_night")
	view(e + d*4.5, yaw, 20); await shot("c3_attack_close")
	quit()
