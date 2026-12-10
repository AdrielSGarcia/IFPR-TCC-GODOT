extends SceneTree
# Mede salas geradas com sementes fixas. Quem chama é o rodar.py, numa cópia
# do projeto; não rode direto. Argumentos, depois de --:
#   <saida.json> <prefixo_png> [bioma] [forma] [salas] [selecao]
# selecao: "melhor" (o jogo), "primeiro_viavel" ou "ultimo" (sem seleção).
const W := 40
const H := 25
const PORTAS := {"N": true, "S": true, "E": true, "W": true}

func _initialize():
	var a := OS.get_cmdline_user_args()
	var saida: String = a[0]
	var png: String = a[1]
	var bioma: String = a[2] if a.size() > 2 else "clareira"
	var forma: String = a[3] if a.size() > 3 else "retangulo"
	var salas: int = int(a[4]) if a.size() > 4 else 60
	var selecao: String = a[5] if a.size() > 5 else "melhor"
	var k := PCGCore.total_candidatos()
	var soma := {"terra": 0.0, "grama": 0.0, "agua": 0.0, "arv": 0.0, "ent": 0.0, "folhas": 0.0,
		"nota": 0.0, "viaveis": 0.0, "vencedor_viavel": 0.0, "ms": 0.0, "cobertura": 0.0,
		"portas_bloqueadas": 0.0, "min_arv": 999.0, "max_arv": 0.0}
	var viol := {}
	# Nota e tempo de cada sala, para o desvio padrão (pedido na banca: mostrar
	# se a curva da nota satura de fato ou se a média esconde muita variação).
	var notas: Array[float] = []
	var tempos: Array[float] = []
	for s in range(salas):
		seed(5000 + s)
		var t0 := Time.get_ticks_usec()
		var pcg := PCGCore.new(W, H, PORTAS, false, forma, bioma)
		var melhor := {}
		var nota_m := -INF
		for i in range(k):
			var c := pcg.gerar_e_avaliar_candidato()
			if c["viavel"]:
				soma["viaveis"] += 1
			for v in c["violacoes"]:
				viol[v] = viol.get(v, 0) + 1
			if not c["navegabilidade"]["portas_ok"]:
				soma["portas_bloqueadas"] += 1
			match selecao:
				"melhor":
					if c["fitness"] > nota_m:
						nota_m = c["fitness"]; melhor = c
				"primeiro_viavel":
					if melhor.is_empty() or (c["viavel"] and not melhor["viavel"]):
						nota_m = c["fitness"]; melhor = c
				"ultimo":
					nota_m = c["fitness"]; melhor = c
		var ms_sala := (Time.get_ticks_usec() - t0) / 1000.0
		soma["ms"] += ms_sala
		soma["nota"] += nota_m
		notas.append(nota_m)
		tempos.append(ms_sala)
		if melhor["viavel"]: soma["vencedor_viavel"] += 1
		var det: Dictionary = melhor["detalhes"]
		soma["arv"] += det["arvores"]; soma["ent"] += det["entulho"]
		soma["min_arv"] = min(soma["min_arv"], det["arvores"]); soma["max_arv"] = max(soma["max_arv"], det["arvores"])
		soma["cobertura"] += melhor["navegabilidade"]["cobertura"]
		var g: Array = melhor["matriz"]; var t: Array = melhor["matriz_topo"]
		var n := 0; var te := 0; var gr := 0; var ag := 0; var fo := 0
		for x in range(2, W - 2):
			for y in range(2, H - 2):
				if g[x][y] == MatrizSala.MATO and t[x][y] == MatrizSala.RESERVADA:
					continue # corte da forma
				n += 1
				match g[x][y]:
					MatrizSala.TERRA: te += 1
					MatrizSala.GRAMA: gr += 1
					MatrizSala.MATO: ag += 1
				if t[x][y] == MatrizSala.FOLHAS_NO_CHAO: fo += 1
		soma["terra"] += 100.0 * te / n; soma["grama"] += 100.0 * gr / n; soma["agua"] += 100.0 * ag / n
		soma["folhas"] += fo
		if s < 3:
			_desenhar(g, t).save_png("%s_%d.png" % [png, s])
	var r := {}
	for c in soma:
		r[c] = soma[c] if c in ["min_arv", "max_arv"] else soma[c] / salas
	r["viaveis"] = 100.0 * soma["viaveis"] / (salas * k)
	r["vencedor_viavel"] = 100.0 * soma["vencedor_viavel"] / salas
	r["portas_bloqueadas"] = 100.0 * soma["portas_bloqueadas"] / (salas * k)
	r["violacoes"] = viol
	r["nota_dp"] = _desvio(notas)
	r["ms_dp"] = _desvio(tempos)
	r["nota_min"] = notas.min()
	r["nota_max"] = notas.max()
	# A média sem as salas que ficaram inviáveis: com 1 candidato, a pena de
	# -1000 de umas poucas salas domina a média e o desvio.
	var viaveis_notas := notas.filter(func(n): return n > -500.0)
	r["nota_viaveis"] = _media(viaveis_notas)
	r["nota_viaveis_dp"] = _desvio(viaveis_notas)
	r["k"] = k; r["salas"] = salas
	var f := FileAccess.open(saida, FileAccess.WRITE)
	f.store_string(JSON.stringify(r))
	f.close()
	quit()

# Desvio padrão amostral (n - 1).
func _desvio(v: Array) -> float:
	if v.size() < 2:
		return 0.0
	var m := _media(v)
	var q := 0.0
	for x in v:
		q += (x - m) * (x - m)
	return sqrt(q / (v.size() - 1))

func _media(v: Array) -> float:
	if v.is_empty():
		return 0.0
	var t := 0.0
	for x in v:
		t += x
	return t / v.size()

const C := 8
func _desenhar(g: Array, t: Array) -> Image:
	var img := Image.create(W * C, H * C, false, Image.FORMAT_RGB8)
	for x in range(W):
		for y in range(H):
			var cor := Color("#2f6b2a")
			match g[x][y]:
				MatrizSala.TERRA: cor = Color("#c49a5a")
				MatrizSala.GRAMA: cor = Color("#6fae48")
				MatrizSala.MATO:
					cor = Color("#16241a") if t[x][y] == MatrizSala.RESERVADA else Color("#3d7fc4")
			if x < 2 or y < 2 or x >= W - 2 or y >= H - 2:
				cor = Color("#16241a") if g[x][y] != MatrizSala.TERRA else Color("#c49a5a")
			if t[x][y] == MatrizSala.FOLHAS_NO_CHAO:
				cor = Color("#d58a3a")
			img.fill_rect(Rect2i(x * C, y * C, C, C), cor)
	# Objetos numa segunda passada, por cima do chão.
	for x in range(W):
		for y in range(H):
			if t[x][y] == MatrizSala.ARVORE:
				img.fill_rect(Rect2i(x * C + 2, y * C, C * 4 - 4, C * 4), Color("#1d4a1b"))
				img.fill_rect(Rect2i(x * C, y * C + 4, C * 4, C * 3), Color("#1d4a1b"))
				img.fill_rect(Rect2i(x * C + C + 4, y * C + C * 4, C + 0, C * 2 - 2), Color("#5b3a1e"))
			elif t[x][y] in MatrizSala.ENTULHO:
				var pedra: bool = t[x][y] in [MatrizSala.PEDRA_A, MatrizSala.PEDRA_B]
				img.fill_rect(Rect2i(x * C + 1, y * C + 1, C * 2 - 2, C * 2 - 2), Color("#9a9a9a") if pedra else Color("#2e7a2a"))
	return img
