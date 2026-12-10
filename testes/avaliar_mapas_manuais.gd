extends SceneTree

# Dá a nota da função de aptidão a mapas desenhados à mão (sugestão da banca:
# "faça os mapas mais legais que souber e veja se a nota deles sai alta").
#
# Cada mapa abaixo é descrito por retângulos de terra e de lago e pela posição
# de cada árvore, pedra e arbusto, escolhida à mão. Não há sorteio: o mapa é
# montado direto na MatrizSala, com a mesma moldura e os mesmos vãos de saída do
# gerador, e avaliado pela mesma Aptidao.avaliar() que o jogo usa.
#
# São dez mapas:
#   1 a 7   mapas "bons", com ideias de level design que o gerador não produz
#           sozinho (lago que obriga a contornar, trilha em zigue-zague, etc.)
#   8       as mesmas quantidades do mapa 1, mas com tudo enfileirado nas
#           bordas: um mapa pior, para ver se a nota percebe a diferença
#   9       o terreno do mapa 1 sem nenhuma árvore (deve ser reprovado)
#   10      um lago fechando uma saída (deve ser reprovado)
#
# Além da nota, mede a sinuosidade do caminho entre as saídas, a mesma medida
# do medir_alcance.gd (1,0 é caminho reto).
#
# Não é um teste: imprime o relatório, grava resultado_mapas_manuais.txt e uma
# imagem de cada mapa em testes/mapas_manuais/.
#
# Como rodar:
#   godot --headless --path . -s res://testes/avaliar_mapas_manuais.gd

const W := 40
const H := 25
const SAIDA := "res://testes/resultado_mapas_manuais.txt"
const PASTA_PNG := "res://testes/mapas_manuais"
const TODAS := ["N", "S", "E", "W"]
const DIRECOES := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

# Trilhas em cruz até o centro (usadas por vários mapas).
const CRUZ := [Rect2i(18, 2, 5, 21), Rect2i(2, 10, 36, 5)]

func _mapas() -> Array:
	var anel_arvores := [Vector2i(3, 2), Vector2i(9, 3), Vector2i(27, 2), Vector2i(33, 3),
		Vector2i(4, 15), Vector2i(11, 16), Vector2i(28, 16)]
	var anel_entulho := [Vector2i(14, 3), Vector2i(24, 4), Vector2i(2, 17), Vector2i(35, 17),
		Vector2i(24, 18), Vector2i(16, 19), Vector2i(31, 8), Vector2i(7, 9)]
	var anel_terra := CRUZ + [Rect2i(14, 8, 12, 9)]
	var lago_central_terra := [Rect2i(12, 6, 16, 2), Rect2i(12, 17, 16, 2), Rect2i(12, 6, 2, 13),
		Rect2i(26, 6, 2, 13), Rect2i(18, 2, 5, 4), Rect2i(18, 19, 5, 4), Rect2i(2, 10, 10, 5),
		Rect2i(28, 10, 10, 5)]
	return [
		{"nome": "Clareira com praça central", "tipo": "bom", "portas": TODAS,
			"terra": anel_terra, "lagos": [],
			"arvores": anel_arvores, "entulho": anel_entulho},
		{"nome": "Lago atravessado", "tipo": "bom", "portas": TODAS,
			"terra": [Rect2i(18, 2, 5, 5), Rect2i(2, 11, 36, 4), Rect2i(18, 15, 5, 8)],
			"lagos": [Rect2i(8, 7, 24, 4)],
			"arvores": [Vector2i(2, 2), Vector2i(33, 2), Vector2i(4, 16), Vector2i(10, 16),
				Vector2i(26, 16), Vector2i(32, 16)],
			"entulho": [Vector2i(12, 3), Vector2i(27, 3), Vector2i(14, 17), Vector2i(24, 19),
				Vector2i(36, 19), Vector2i(2, 19)]},
		{"nome": "Trilha em zigue-zague", "tipo": "bom", "portas": ["N", "S"],
			"terra": [Rect2i(18, 2, 5, 5), Rect2i(6, 2, 12, 5), Rect2i(6, 7, 5, 8),
				Rect2i(6, 10, 28, 4), Rect2i(29, 10, 5, 9), Rect2i(18, 17, 16, 5),
				Rect2i(18, 17, 5, 6)],
			"lagos": [Rect2i(12, 7, 26, 2), Rect2i(2, 15, 26, 2)],
			"arvores": [Vector2i(2, 2), Vector2i(34, 9), Vector2i(2, 17), Vector2i(8, 17),
				Vector2i(14, 17), Vector2i(34, 17)],
			"entulho": [Vector2i(25, 3), Vector2i(31, 3), Vector2i(36, 3), Vector2i(2, 9)]},
		{"nome": "Lago central com anel", "tipo": "bom", "portas": TODAS,
			"terra": lago_central_terra, "lagos": [Rect2i(15, 9, 10, 7)],
			"arvores": [Vector2i(2, 2), Vector2i(7, 2), Vector2i(29, 2), Vector2i(34, 2),
				Vector2i(2, 16), Vector2i(7, 16), Vector2i(30, 16)],
			"entulho": [Vector2i(14, 3), Vector2i(24, 3), Vector2i(35, 17), Vector2i(14, 20),
				Vector2i(24, 20), Vector2i(36, 9)]},
		{"nome": "Bosques nos cantos", "tipo": "bom", "portas": TODAS,
			"terra": [Rect2i(10, 6, 20, 13), Rect2i(18, 2, 5, 4), Rect2i(18, 19, 5, 4),
				Rect2i(2, 10, 8, 5), Rect2i(30, 10, 8, 5)], "lagos": [],
			"arvores": [Vector2i(2, 2), Vector2i(6, 2), Vector2i(30, 2), Vector2i(34, 2),
				Vector2i(2, 16), Vector2i(6, 16), Vector2i(30, 16), Vector2i(34, 16)],
			"entulho": [Vector2i(12, 3), Vector2i(15, 3), Vector2i(24, 3), Vector2i(27, 3),
				Vector2i(12, 20), Vector2i(15, 20), Vector2i(24, 20), Vector2i(27, 20),
				Vector2i(3, 9), Vector2i(36, 9), Vector2i(7, 14), Vector2i(32, 14)]},
		{"nome": "Muretas de pedra", "tipo": "bom", "portas": TODAS,
			"terra": CRUZ, "lagos": [],
			"arvores": [Vector2i(2, 2), Vector2i(34, 2), Vector2i(2, 16), Vector2i(34, 16),
				Vector2i(14, 16)],
			"entulho": [Vector2i(6, 8), Vector2i(9, 8), Vector2i(12, 8), Vector2i(26, 8),
				Vector2i(29, 8), Vector2i(32, 8), Vector2i(6, 15), Vector2i(9, 15),
				Vector2i(12, 15), Vector2i(26, 15), Vector2i(29, 15), Vector2i(32, 15)]},
		{"nome": "Curva entre duas saídas", "tipo": "bom", "portas": ["N", "E"],
			"terra": [Rect2i(18, 2, 5, 10), Rect2i(18, 10, 20, 5)],
			"lagos": [Rect2i(24, 3, 8, 5)],
			"arvores": [Vector2i(3, 3), Vector2i(9, 2), Vector2i(3, 14), Vector2i(10, 15),
				Vector2i(24, 16), Vector2i(31, 16), Vector2i(33, 2)],
			"entulho": [Vector2i(14, 5), Vector2i(13, 12), Vector2i(16, 19), Vector2i(36, 18),
				Vector2i(7, 9), Vector2i(29, 9)]},
		{"nome": "Mapa 1 com tudo enfileirado", "tipo": "controle", "portas": TODAS,
			"terra": anel_terra, "lagos": [],
			"arvores": [Vector2i(2, 2), Vector2i(6, 2), Vector2i(10, 2), Vector2i(14, 2),
				Vector2i(23, 2), Vector2i(27, 2), Vector2i(31, 2)],
			"entulho": [Vector2i(2, 20), Vector2i(5, 20), Vector2i(8, 20), Vector2i(11, 20),
				Vector2i(24, 20), Vector2i(27, 20), Vector2i(30, 20), Vector2i(33, 20)]},
		{"nome": "Mapa 1 sem árvores", "tipo": "controle", "portas": TODAS,
			"terra": anel_terra, "lagos": [], "arvores": [], "entulho": anel_entulho},
		{"nome": "Lago fechando a saída sul", "tipo": "controle", "portas": TODAS,
			"terra": lago_central_terra,
			"lagos": [Rect2i(15, 9, 10, 7), Rect2i(16, 19, 9, 6)],
			"lago_na_moldura": true, "manter_porta": "S",
			"arvores": [Vector2i(2, 2), Vector2i(7, 2), Vector2i(29, 2), Vector2i(34, 2),
				Vector2i(2, 16), Vector2i(7, 16), Vector2i(30, 16)],
			"entulho": [Vector2i(14, 3), Vector2i(24, 3), Vector2i(35, 17), Vector2i(36, 9)]},
	]

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA_PNG))
	var r: Array[String] = []
	r.append("MAPAS FEITOS À MÃO, AVALIADOS PELA FUNÇÃO DE APTIDÃO DO JOGO")
	r.append("")
	r.append("  n  mapa                            nota    viável  árvores  entulho  sinuosidade  violações")
	var n := 0
	for d in _mapas():
		n += 1
		var m := _montar(d)
		var avisos := _conferir(m, d)
		var a := Aptidao.avaliar(m)
		var det: Dictionary = a["detalhes"]
		var sinu := _sinuosidade(m)
		r.append("%3d  %-30s %7.1f   %-6s  %5d  %7d     %s     %s" % [
			n, d["nome"], a["nota"], "sim" if a["viavel"] else "não",
			det["arvores"], det["entulho"],
			("%5.2f" % sinu) if sinu >= 0.0 else "  -  ",
			", ".join(a["violacoes"]) if not a["violacoes"].is_empty() else "-"])
		for aviso in avisos:
			r.append("       aviso: " + aviso)
		_desenhar(m).save_png(ProjectSettings.globalize_path("%s/mapa_%02d.png" % [PASTA_PNG, n]))
	r.append("")
	r.append("Para comparar: as salas geradas pelo jogo (400 salas da clareira, retângulo,")
	r.append("quatro saídas, 15 candidatos) têm nota média 119,8, e a nota máxima possível")
	r.append("nessa configuração é 144 (8 árvores x 15 + 12 pedras ou arbustos x 2). A")
	r.append("sinuosidade das salas geradas teve mediana 1,00 e máximo 1,25.")

	var texto := "\n".join(r)
	print(texto)
	var f := FileAccess.open(SAIDA, FileAccess.WRITE)
	f.store_string(texto + "\n")
	f.close()
	quit()

# Monta a matriz do mapa: moldura de grama, vãos das saídas, terra e lagos dos
# retângulos e os objetos nas posições dadas, com a mesma reserva de espaço do
# gerador (Terreno._marcar_area).
func _montar(d: Dictionary) -> MatrizSala:
	var portas := {"N": false, "S": false, "E": false, "W": false}
	for p in d["portas"]:
		portas[p] = true
	var m := MatrizSala.new(W, H, portas)
	m.forma = Formas.RETANGULO
	m.bioma = Biomas.BASE
	var vaos := Corredores.calcular_celulas_de_porta(m)
	m.grid.resize(W)
	m.grid_topo.resize(W)
	for x in range(W):
		m.grid[x] = []
		m.grid_topo[x] = []
		m.grid[x].resize(H)
		m.grid_topo[x].resize(H)
		for y in range(H):
			m.grid[x][y] = MatrizSala.TERRA if vaos.has(Vector2i(x, y)) else MatrizSala.GRAMA
			m.grid_topo[x][y] = MatrizSala.VAZIO
	for ret in d["terra"]:
		_pintar(m, ret, MatrizSala.TERRA, false)
	Corredores.abrir_trilha_das_saidas(m)
	for ret in d["lagos"]:
		_pintar(m, ret, MatrizSala.MATO, d.get("lago_na_moldura", false))
	# O mapa 10 cerca o vão da saída com água, inclusive na moldura; o vão em
	# si continua terra, como em qualquer sala.
	if d.has("manter_porta"):
		var p: Vector2i = m.posicoes_portas[d["manter_porta"]]
		for v in vaos:
			m.grid[v.x][v.y] = MatrizSala.TERRA
	for o in d["arvores"]:
		Terreno._marcar_area(m, o.x, o.y, Terreno.TAMANHO_ARVORE, MatrizSala.ARVORE)
	var i := 0
	for o in d["entulho"]:
		var id: int = [MatrizSala.PEDRA_A, MatrizSala.ARBUSTO_A, MatrizSala.PEDRA_B, MatrizSala.ARBUSTO_B][i % 4]
		Terreno._marcar_area(m, o.x, o.y, Terreno.TAMANHO_ENTULHO, id)
		i += 1
	return m

func _pintar(m: MatrizSala, ret: Rect2i, valor: int, na_moldura: bool):
	var x0 := 0 if na_moldura else 2
	var x1 := W if na_moldura else W - 2
	var y0 := 0 if na_moldura else 2
	var y1 := H if na_moldura else H - 2
	for x in range(max(ret.position.x, x0), min(ret.end.x, x1)):
		for y in range(max(ret.position.y, y0), min(ret.end.y, y1)):
			m.grid[x][y] = valor

# Confere se o desenho respeita as regras que o gerador respeita: objetos sem
# sobreposição, dentro do interior, e troncos sobre a grama.
func _conferir(m: MatrizSala, d: Dictionary) -> Array[String]:
	var avisos: Array[String] = []
	var ocupado := {}
	var objetos := []
	for o in d["arvores"]:
		objetos.append([o, Terreno.TAMANHO_ARVORE, "árvore"])
	for o in d["entulho"]:
		objetos.append([o, Terreno.TAMANHO_ENTULHO, "entulho"])
	for ob in objetos:
		var o: Vector2i = ob[0]
		var t: Vector2i = ob[1]
		if o.x < 2 or o.y < 2 or o.x + t.x > W - 2 or o.y + t.y > H - 2:
			avisos.append("%s em %s sai do interior" % [ob[2], o])
		for i in range(t.x):
			for j in range(t.y):
				var c := o + Vector2i(i, j)
				if ocupado.has(c):
					avisos.append("%s em %s se sobrepõe a %s" % [ob[2], o, ocupado[c]])
					break
				ocupado[c] = "%s em %s" % [ob[2], o]
	for o in d["arvores"]:
		var r := MatrizSala.solido_em_tiles(MatrizSala.ARVORE)
		for i in range(r.size.x):
			for j in range(r.size.y):
				var c: Vector2i = o + r.position + Vector2i(i, j)
				if m.grid[c.x][c.y] != MatrizSala.GRAMA:
					avisos.append("tronco da árvore em %s fora da grama" % o)
	return avisos

# A mesma medida do medir_alcance.gd: média, entre os pares de saídas, do
# caminho mais curto dividido pela distância em linha reta (Manhattan).
func _sinuosidade(m: MatrizSala) -> float:
	var saidas: Array = m.posicoes_portas.values()
	if saidas.size() < 2:
		return -1.0
	var bloqueado := Navegabilidade.mapa_de_bloqueio(m)
	var soma := 0.0
	var pares := 0
	for i in range(saidas.size()):
		var dist := _distancias(saidas[i], bloqueado)
		for j in range(i + 1, saidas.size()):
			var b: Vector2i = saidas[j]
			if not dist.has(b):
				continue
			var reta: int = abs(b.x - saidas[i].x) + abs(b.y - saidas[i].y)
			soma += float(dist[b]) / float(max(reta, 1))
			pares += 1
	return soma / max(pares, 1)

func _distancias(origem: Vector2i, bloqueado: Array) -> Dictionary:
	var dist := {origem: 0}
	var fila := [origem]
	while fila.size() > 0:
		var a: Vector2i = fila.pop_front()
		for d in DIRECOES:
			var v: Vector2i = a + d
			if v.x < 0 or v.x >= W or v.y < 0 or v.y >= H or dist.has(v) or bloqueado[v.x][v.y]:
				continue
			dist[v] = dist[a] + 1
			fila.append(v)
	return dist

# O mesmo esquema de cores das figuras dos experimentos (medir_salas.gd).
const C := 8
func _desenhar(m: MatrizSala) -> Image:
	var g: Array = m.grid
	var t: Array = m.grid_topo
	var img := Image.create(W * C, H * C, false, Image.FORMAT_RGB8)
	for x in range(W):
		for y in range(H):
			var cor := Color("#2f6b2a")
			match g[x][y]:
				MatrizSala.TERRA: cor = Color("#c49a5a")
				MatrizSala.GRAMA: cor = Color("#6fae48")
				MatrizSala.MATO: cor = Color("#3d7fc4")
			if (x < 2 or y < 2 or x >= W - 2 or y >= H - 2) and g[x][y] == MatrizSala.GRAMA:
				cor = Color("#16241a")
			img.fill_rect(Rect2i(x * C, y * C, C, C), cor)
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
