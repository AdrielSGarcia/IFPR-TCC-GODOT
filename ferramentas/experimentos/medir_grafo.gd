extends SceneTree
# Mede masmorras inteiras (o grafo de salas) com sementes fixas. Quem chama é
# o rodar.py. Argumentos, depois de --: <saida.json> <prefixo_png> [salas] [masmorras]
func _initialize():
	var a := OS.get_cmdline_user_args()
	var salas: int = int(a[2]) if a.size() > 2 else 14
	var n: int = int(a[3]) if a.size() > 3 else 300
	var s := {"salas": 0.0, "prof": 0.0, "pontas": 0.0, "bifurc": 0.0, "ramos": 0.0, "largura": 0.0, "altura": 0.0, "dist_final": 0.0}
	for i in range(n):
		seed(9000 + i)
		var g := GrafoSalas.new()
		g.gerar_layout_masmorra(salas)
		var mn := Vector2i(999, 999); var mx := Vector2i(-999, -999)
		var ramos := {}
		for sala in g.lista_salas:
			var c := g.contar_conexoes(sala)
			if c == 1: s["pontas"] += 1
			if c >= 3: s["bifurc"] += 1
			mn = Vector2i(min(mn.x, sala.coord_grid.x), min(mn.y, sala.coord_grid.y))
			mx = Vector2i(max(mx.x, sala.coord_grid.x), max(mx.y, sala.coord_grid.y))
			ramos[sala.ramo] = true
		s["salas"] += g.lista_salas.size()
		s["prof"] += g.profundidade_maxima()
		s["ramos"] += ramos.size()
		s["largura"] += mx.x - mn.x + 1; s["altura"] += mx.y - mn.y + 1
		if i < 3:
			_desenhar(g, mn, mx).save_png("%s_%d.png" % [a[1], i])
	var r := {}
	for k in s: r[k] = s[k] / n
	var f := FileAccess.open(a[0], FileAccess.WRITE); f.store_string(JSON.stringify(r)); f.close()
	quit()

const C := 22
func _desenhar(g: GrafoSalas, mn: Vector2i, mx: Vector2i) -> Image:
	var tam := (mx - mn + Vector2i.ONE) * C * 2
	var img := Image.create(max(tam.x, 1), max(tam.y, 1), false, Image.FORMAT_RGB8)
	img.fill(Color("#10160f"))
	var pm: int = max(1, g.profundidade_maxima())
	for sala in g.lista_salas:
		var p := (sala.coord_grid - mn) * C * 2 + Vector2i(C / 2, C / 2)
		var centro := p + Vector2i(C / 2, C / 2)
		for d in ["E", "S"]:
			if sala.portas[d]:
				var off := Vector2i(C * 2, 0) if d == "E" else Vector2i(0, C * 2)
				var r := Rect2i(centro, Vector2i(off.x + 2, off.y + 2)) if d == "E" else Rect2i(centro, Vector2i(2, off.y))
				img.fill_rect(Rect2i(centro.x - 1, centro.y - 1, (off.x if off.x > 0 else 2), (off.y if off.y > 0 else 2)), Color("#7a8a70"))
	for sala in g.lista_salas:
		var p := (sala.coord_grid - mn) * C * 2 + Vector2i(C / 2, C / 2)
		var t := float(sala.profundidade) / pm
		var cor := Color("#e8c35a").lerp(Color("#3c6fd0"), t)
		if sala.id == 0: cor = Color("#ffffff")
		if sala.eh_final: cor = Color("#e04848")
		img.fill_rect(Rect2i(p, Vector2i(C, C)), cor)
	return img
