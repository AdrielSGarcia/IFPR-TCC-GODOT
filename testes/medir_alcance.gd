extends SceneTree

# Três medições que complementam o medir_artigo.gd:
#
#   alcance expressivo  para cada sala das 25 masmorras, a densidade de
#                       obstáculos e a sinuosidade do caminho entre as saídas
#                       (análise de alcance expressivo, Smith e Whitehead 2010).
#                       Grava alcance_expressivo.csv para o gráfico do artigo.
#   linha de base       a diferença célula a célula entre duas salas, comparada
#                       com a diferença entre uma sala e outra embaralhada (a
#                       mesma quantidade de cada tipo de célula, em posições ao
#                       acaso). Se as duas forem parecidas, a métrica só mostra
#                       que as sementes são diferentes.
#   comparação          Passeio do Bêbado e Autômatos Celulares, reimplementados
#                       aqui de forma simples (o código das primeiras versões
#                       não foi guardado), medidos com os mesmos critérios.
#
# Não é um teste: imprime o relatório e o grava em resultado_alcance.txt.
#
# Como rodar:
#   godot --headless --path . -s res://testes/medir_alcance.gd

const MASMORRAS = 25
const QUANTIDADE_SALAS = 14 # mesmo valor de GeradorMapa.quantidade_salas
const W = 40
const H = 25
const SALAS_COMPARACAO = 350
const SAIDA = "res://testes/resultado_alcance.txt"
const CSV = "res://testes/alcance_expressivo.csv"

const DIRECOES = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

func _initialize():
	var r: Array[String] = []
	r.append("ALCANCE EXPRESSIVO, LINHA DE BASE E COMPARAÇÃO")
	r.append("")
	r.append_array(_alcance_expressivo())
	r.append("")
	r.append_array(_linha_de_base())
	r.append("")
	r.append_array(_comparacao())

	var texto := "\n".join(r)
	print(texto)
	var f := FileAccess.open(SAIDA, FileAccess.WRITE)
	f.store_string(texto + "\n")
	f.close()
	quit()

# --- Alcance expressivo ---

func _alcance_expressivo() -> Array[String]:
	var linhas := ["bioma,forma,densidade,terra,sinuosidade"]
	var dens: Array[float] = []
	var sinu: Array[float] = []
	var terra: Array[float] = []
	for n in range(MASMORRAS):
		seed(9000 + n)
		var grafo := GrafoSalas.new()
		grafo.gerar_layout_masmorra(QUANTIDADE_SALAS)
		for sala in grafo.lista_salas:
			var dados := PCGCore.new(W, H, sala.portas, false, sala.forma, sala.bioma).generate()
			var m := MatrizSala.de_dados(W, H, sala.portas, dados)
			m.forma = sala.forma
			m.bioma = sala.bioma
			var bloqueado := Navegabilidade.mapa_de_bloqueio(m)
			var d := _densidade(m, bloqueado)
			var s := _sinuosidade(m.posicoes_portas.values(), bloqueado)
			var t := _terra(m)
			dens.append(d)
			terra.append(t)
			# Sala de uma saída só (ponta de ramo) não tem caminho entre saídas:
			# entra nas outras medidas, mas não na sinuosidade.
			if s >= 0.0:
				sinu.append(s)
			linhas.append("%s,%s,%.4f,%.4f,%s" % [sala.bioma, sala.forma, d, t, ("%.4f" % s) if s >= 0.0 else ""])

	var f := FileAccess.open(CSV, FileAccess.WRITE)
	f.store_string("\n".join(linhas) + "\n")
	f.close()

	return [
		"Alcance expressivo (%d salas, gravadas em %s)" % [dens.size(), CSV],
		"  densidade de obstáculos: %s" % _resumo(dens, 100.0, "%"),
		"  proporção de terra: %s" % _resumo(terra, 100.0, "%"),
		"  sinuosidade do caminho entre saídas (%d salas com duas saídas ou mais): %s" % [sinu.size(), _resumo(sinu, 1.0, "")],
	]

# Fração da área da sala (sem os cantos cortados pela forma) ocupada por algo
# que bloqueia o jogador: troncos, pedras, arbustos e mato.
func _densidade(m: MatrizSala, bloqueado: Array) -> float:
	var cortes := Formas.cortes(m.forma, W, H)
	var area := 0
	var cheias := 0
	for x in range(2, W - 2): # a moldura de duas células é igual em toda sala
		for y in range(2, H - 2):
			var cortada := false
			for c in cortes:
				if c.has_point(Vector2i(x, y)):
					cortada = true
			if cortada:
				continue
			area += 1
			if bloqueado[x][y]:
				cheias += 1
	return float(cheias) / float(max(area, 1))

# Fração da área da sala (sem a moldura e os cortes) que é chão de terra.
func _terra(m: MatrizSala) -> float:
	var cortes := Formas.cortes(m.forma, W, H)
	var area := 0
	var terra := 0
	for x in range(2, W - 2):
		for y in range(2, H - 2):
			var cortada := false
			for c in cortes:
				if c.has_point(Vector2i(x, y)):
					cortada = true
			if cortada:
				continue
			area += 1
			if m.grid[x][y] == MatrizSala.TERRA:
				terra += 1
	return float(terra) / float(max(area, 1))

# Média, para cada par de saídas, do caminho mais curto a pé dividido pela
# distância em linha reta (Manhattan). 1,0 é caminho reto; quanto maior, mais
# voltas. Devolve -1 se a sala tiver menos de duas saídas.
func _sinuosidade(saidas: Array, bloqueado: Array) -> float:
	if saidas.size() < 2:
		return -1.0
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

# Busca em largura que guarda a distância de cada célula até a origem.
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

# --- Linha de base da diferença célula a célula ---

func _linha_de_base() -> Array[String]:
	var portas := {"N": true, "S": true, "E": true, "W": true}
	var salas: Array = []
	for s in range(100):
		seed(5000 + s)
		var dados := PCGCore.new(W, H, portas).generate()
		var celulas: Array = []
		for x in range(W):
			for y in range(H):
				celulas.append([dados["matriz"][x][y], dados["matriz_topo"][x][y]])
		salas.append(celulas)

	seed(1234)
	var real := 0.0
	var acaso := 0.0
	var pares := 0
	for a in range(salas.size()):
		for b in range(a + 1, salas.size()):
			var embaralhada: Array = salas[b].duplicate()
			embaralhada.shuffle()
			real += _diferenca(salas[a], salas[b])
			acaso += _diferenca(salas[a], embaralhada)
			pares += 1
	return [
		"Linha de base da diferença célula a célula (100 salas, %d pares)" % pares,
		"  duas salas geradas:                      %.1f%% das células diferentes" % (real / pares),
		"  sala contra outra embaralhada ao acaso:  %.1f%% das células diferentes" % (acaso / pares),
	]

func _diferenca(a: Array, b: Array) -> float:
	var dif := 0
	for i in range(a.size()):
		if a[i][0] != b[i][0] or a[i][1] != b[i][1]:
			dif += 1
	return 100.0 * dif / a.size()

# --- Comparação com Passeio do Bêbado e Autômatos Celulares ---

func _comparacao() -> Array[String]:
	var r: Array[String] = ["Comparação (%d salas de %dx%d com saída no meio de cada lado, sementes 7000+)" % [SALAS_COMPARACAO, W, H]]
	for metodo in ["bebado", "automato"]:
		var trancadas := 0
		var fragmentadas := 0
		var fora := 0.0
		for s in range(SALAS_COMPARACAO):
			seed(7000 + s)
			var piso: Array = _passeio_do_bebado() if metodo == "bebado" else _automato_celular()
			var res := _medir_piso(piso)
			if not res["saidas_ok"]:
				trancadas += 1
			if res["regioes"] > 1:
				fragmentadas += 1
			fora += res["fora_da_maior"]
		var nome: String = "Passeio do Bêbado" if metodo == "bebado" else "Autômatos Celulares"
		r.append("  %-20s alguma saída fora do piso principal em %5.1f%% das salas; piso partido em mais de uma região em %5.1f%%; em média %4.1f%% do piso fora da maior região" % [
			nome, 100.0 * trancadas / SALAS_COMPARACAO, 100.0 * fragmentadas / SALAS_COMPARACAO, fora / SALAS_COMPARACAO])
	return r

const SAIDAS_FIXAS = [Vector2i(W / 2, 0), Vector2i(W / 2, H - 1), Vector2i(0, H / 2), Vector2i(W - 1, H / 2)]

func _grade(valor: bool) -> Array:
	var g: Array = []
	for x in range(W):
		var col: Array = []
		col.resize(H)
		col.fill(valor)
		g.append(col)
	return g

# Um cursor sai do centro e anda ao acaso, escavando, até abrir 40% da sala.
func _passeio_do_bebado() -> Array:
	var piso := _grade(false)
	var p := Vector2i(W / 2, H / 2)
	var abertas := 0
	var meta := int(0.40 * (W - 2) * (H - 2))
	var passos := 0
	while abertas < meta and passos < 20000:
		if not piso[p.x][p.y]:
			piso[p.x][p.y] = true
			abertas += 1
		var d: Vector2i = DIRECOES[randi() % 4]
		p = Vector2i(clampi(p.x + d.x, 1, W - 2), clampi(p.y + d.y, 1, H - 2))
		passos += 1
	for s in SAIDAS_FIXAS:
		piso[s.x][s.y] = true
	return piso

# Parâmetros de Johnson et al. (2010): metade das células começa como rocha e,
# em 4 iterações, a célula vira rocha se 5 ou mais das 9 células da vizinhança
# (ela incluída) forem rocha.
func _automato_celular() -> Array:
	var piso := _grade(false)
	for x in range(1, W - 1):
		for y in range(1, H - 1):
			piso[x][y] = randf() >= 0.5
	for _i in range(4):
		var novo := _grade(false)
		for x in range(1, W - 1):
			for y in range(1, H - 1):
				var paredes := 0
				for dx in [-1, 0, 1]:
					for dy in [-1, 0, 1]:
						if not piso[x + dx][y + dy]:
							paredes += 1
				novo[x][y] = paredes < 5
		piso = novo
	for s in SAIDAS_FIXAS:
		piso[s.x][s.y] = true
	return piso

# Separa o piso (sem as células das saídas) em regiões ligadas. Uma saída
# conta como ligada se encosta na maior região.
func _medir_piso(piso: Array) -> Dictionary:
	var bloqueado := _grade(false)
	var livres := 0
	for x in range(W):
		for y in range(H):
			bloqueado[x][y] = not piso[x][y] or SAIDAS_FIXAS.has(Vector2i(x, y))
			if not bloqueado[x][y]:
				livres += 1
	var visto := {}
	var regioes := 0
	var maior: Dictionary = {}
	for x in range(W):
		for y in range(H):
			var c := Vector2i(x, y)
			if bloqueado[x][y] or visto.has(c):
				continue
			var reg := _distancias(c, bloqueado)
			regioes += 1
			for k in reg:
				visto[k] = true
			if reg.size() > maior.size():
				maior = reg
	var ok := true
	for s in SAIDAS_FIXAS:
		var encosta := false
		for d in DIRECOES:
			if maior.has(s + d):
				encosta = true
		if not encosta:
			ok = false
	var fora: float = 100.0 * (livres - maior.size()) / max(livres, 1)
	return {"saidas_ok": ok, "regioes": regioes, "fora_da_maior": fora}

func _resumo(v: Array[float], escala: float, unidade: String) -> String:
	var c := v.duplicate()
	c.sort()
	var media := 0.0
	for x in c:
		media += x
	media /= c.size()
	return "mínimo %.2f%s, mediana %.2f%s, média %.2f%s, máximo %.2f%s" % [
		c[0] * escala, unidade, c[c.size() / 2] * escala, unidade, media * escala, unidade, c[-1] * escala, unidade]
