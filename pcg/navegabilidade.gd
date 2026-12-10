class_name Navegabilidade
extends RefCounted

# Responde duas perguntas sobre uma MatrizSala pronta: o que bloqueia o
# movimento (mapa_de_bloqueio) e o que é alcançável a partir de um ponto
# (alcancaveis_de). validar() junta as duas e é a restrição rígida mais
# importante da Aptidao: um mapa que tranca uma saída é inválido. O
# Planejamento usa as mesmas funções para só pôr entidades onde o jogador chega.
#
# Para a validação usamos busca em largura, e não A*. O A* diz se há caminho
# entre dois pontos dados; provar que não há ilhas exigiria rodá-lo para cada
# par. A busca em largura dá tudo o que é alcançável numa passada (Seção 2.3.2
# do artigo). O A* aparece mais abaixo, para a perseguição dos inimigos, e no
# GrafoSalas, para a conectividade entre salas.

## Matriz booleana, verdadeira onde o jogador não pode pisar. Só bloqueiam o
## mato denso e a parte sólida das decorações; grama, terra e a copa das
## árvores são caminháveis.
static func mapa_de_bloqueio(m: MatrizSala) -> Array:
	var bloqueado: Array = []
	bloqueado.resize(m.width)
	for x in range(m.width):
		bloqueado[x] = []
		bloqueado[x].resize(m.height)
		for y in range(m.height):
			bloqueado[x][y] = (m.grid[x][y] == MatrizSala.MATO)

	for x in range(m.width):
		for y in range(m.height):
			if MatrizSala.SOLIDOS.has(m.grid_topo[x][y]):
				var r: Rect2i = MatrizSala.solido_em_tiles(m.grid_topo[x][y])
				for i in range(r.size.x):
					for j in range(r.size.y):
						var bx = x + r.position.x + i
						var by = y + r.position.y + j
						if bx >= 0 and bx < m.width and by >= 0 and by < m.height:
							bloqueado[bx][by] = true
	return bloqueado

## Conjunto de todas as células alcançáveis a partir de `origem`, andando nas
## quatro direções sem atravessar células bloqueadas (busca em largura).
static func alcancaveis_de(m: MatrizSala, origem: Vector2i, bloqueado: Array) -> Dictionary:
	var vistos: Dictionary = {}
	if origem.x < 0 or origem.x >= m.width or origem.y < 0 or origem.y >= m.height:
		return vistos
	if bloqueado[origem.x][origem.y]:
		return vistos
	vistos[origem] = true
	var fila := [origem]
	while fila.size() > 0:
		var atual: Vector2i = fila.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var v: Vector2i = atual + d
			if v.x >= 0 and v.x < m.width and v.y >= 0 and v.y < m.height:
				if not bloqueado[v.x][v.y] and not vistos.has(v):
					vistos[v] = true
					fila.append(v)
	return vistos

## Mede a navegabilidade do mapa a partir de uma das saídas:
##   portas_ok  se todas as outras saídas são alcançáveis
##   cobertura  porcentagem do espaço caminhável que é alcançável
## Antes havia aqui uma cópia da busca de alcancaveis_de; o teste de
## caracterização confirmou que unificá-las não mudou nenhuma sala.
static func validar(m: MatrizSala) -> Dictionary:
	var bloqueado = mapa_de_bloqueio(m)

	var origem := Vector2i(-1, -1)
	if not m.posicoes_portas.is_empty():
		origem = m.posicoes_portas.values()[0]
	else:
		for x in range(m.width):
			for y in range(m.height):
				if not bloqueado[x][y]:
					origem = Vector2i(x, y)
					break
			if origem.x != -1:
				break

	if origem.x == -1 or bloqueado[origem.x][origem.y]:
		return { "portas_ok": false, "cobertura": 0.0 }

	var alcancado := alcancaveis_de(m, origem, bloqueado)

	var portas_ok := true
	for direcao in m.posicoes_portas:
		if not alcancado.has(m.posicoes_portas[direcao]):
			portas_ok = false

	var livres := 0
	for x in range(m.width):
		for y in range(m.height):
			if not bloqueado[x][y]:
				livres += 1

	var cobertura := 100.0 * float(alcancado.size()) / float(max(livres, 1))
	return { "portas_ok": portas_ok, "cobertura": cobertura }

# --- Navegação dos inimigos: A* ponderado por terreno ---
# A busca em largura acima valida a sala na geração. Já a perseguição dos
# inimigos, em tempo real, usa A* sobre uma grade com pesos por célula:
#   terra 0,85     trilha aberta, o caminho preferido
#   grama 1,00     o terreno padrão
#   margem 1,35 (encostada na diagonal) ou 1,65 (encostada de lado) em troncos,
#                  pedras e paredes, para o A* contornar com folga
#   água 2,40 para terrestres e 1,00 para voadores: os lagos dão vau, mas quem
#                  anda prefere a margem seca, a não ser que o atalho compense

const PESO_TERRA := 0.85
const PESO_GRAMA := 1.00
const PESO_MARGEM_DIAGONAL := 1.35
const PESO_MARGEM_OBSTACULO := 1.65
const PESO_AGUA_TERRESTRE := 2.40
const PESO_AGUA_ANFIBIO := 1.00

## Monta o AStarGrid2D com heurística Octile, sem cortar quinas na diagonal e
## com os pesos por terreno acima.
static func construir_astar_ponderado(m: MatrizSala, peso_agua: float = PESO_AGUA_TERRESTRE,
		tam_celula: Vector2 = Vector2(16.0, 16.0)) -> AStarGrid2D:
	var grade := AStarGrid2D.new()
	grade.region = Rect2i(0, 0, m.width, m.height)
	grade.cell_size = tam_celula
	grade.offset = tam_celula * 0.5
	grade.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grade.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grade.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grade.update()

	var cortes: Array[Rect2i] = Formas.cortes(m.forma, m.width, m.height)
	var obstaculo_interno: Array = []
	obstaculo_interno.resize(m.width)
	for x in range(m.width):
		obstaculo_interno[x] = []
		obstaculo_interno[x].resize(m.height)
		for y in range(m.height):
			obstaculo_interno[x][y] = false

	# 1. Troncos, pedras e arbustos sólidos.
	for x in range(m.width):
		for y in range(m.height):
			if MatrizSala.SOLIDOS.has(m.grid_topo[x][y]):
				var r: Rect2i = MatrizSala.solido_em_tiles(m.grid_topo[x][y])
				for i in range(r.size.x):
					for j in range(r.size.y):
						var bx: int = x + r.position.x + i
						var by: int = y + r.position.y + j
						if bx >= 0 and bx < m.width and by >= 0 and by < m.height:
							obstaculo_interno[bx][by] = true

	# 2. Células sólidas: borda externa (menos os vãos de saída), cortes da forma
	#    e os obstáculos do passo 1. Os lagos (MATO fora da borda e dos cortes)
	#    ficam transitáveis.
	for x in range(m.width):
		for y in range(m.height):
			var pos := Vector2i(x, y)
			var na_borda: bool = (x == 0 or x == m.width - 1 or y == 0 or y == m.height - 1)
			var em_corte := false
			for rec in cortes:
				if rec.has_point(pos):
					em_corte = true
					break
			var solido_borda: bool = na_borda and m.grid[x][y] != MatrizSala.TERRA
			if em_corte or solido_borda or obstaculo_interno[x][y]:
				grade.set_point_solid(pos, true)

	# 3. Pesos das células transitáveis, mais altos junto a qualquer célula
	#    sólida.
	for x in range(m.width):
		for y in range(m.height):
			var pos := Vector2i(x, y)
			if grade.is_point_solid(pos):
				continue
			var peso: float = PESO_GRAMA
			if m.grid[x][y] == MatrizSala.MATO:
				peso = peso_agua
			elif m.grid[x][y] == MatrizSala.TERRA:
				peso = PESO_TERRA

			if peso < PESO_MARGEM_OBSTACULO:
				var encosta_ortogonal := false
				var encosta_diagonal := false
				for dx in range(-1, 2):
					for dy in range(-1, 2):
						if dx == 0 and dy == 0:
							continue
						var nx: int = x + dx
						var ny: int = y + dy
						if nx >= 0 and nx < m.width and ny >= 0 and ny < m.height:
							if grade.is_point_solid(Vector2i(nx, ny)):
								if abs(dx) + abs(dy) == 1:
									encosta_ortogonal = true
								else:
									encosta_diagonal = true
				if encosta_ortogonal:
					peso = maxf(peso, PESO_MARGEM_OBSTACULO)
				elif encosta_diagonal:
					peso = maxf(peso, PESO_MARGEM_DIAGONAL)

			grade.set_point_weight_scale(pos, peso)

	return grade

## Célula transitável mais próxima, para quando uma entidade ou alvo cai sobre
## um tronco, a borda ou um corte da forma.
static func celula_caminhavel_proxima(grade: AStarGrid2D, cel: Vector2i) -> Vector2i:
	var reg: Rect2i = grade.region
	var c := Vector2i(
		clampi(cel.x, reg.position.x, reg.end.x - 1),
		clampi(cel.y, reg.position.y, reg.end.y - 1)
	)
	if not grade.is_point_solid(c):
		return c
	for raio in range(1, 12):
		var melhor := c
		var menor_d2 := 999999
		for dx in range(-raio, raio + 1):
			for dy in range(-raio, raio + 1):
				var v := Vector2i(c.x + dx, c.y + dy)
				if not reg.has_point(v) or grade.is_point_solid(v):
					continue
				var d2: int = dx * dx + dy * dy
				if d2 < menor_d2:
					menor_d2 = d2
					melhor = v
		if menor_d2 < 999999:
			return melhor
	return c

## Rota pelo A* ponderado, em coordenadas locais do mapa.
static func calcular_rota_astar(grade: AStarGrid2D, origem_px: Vector2, destino_px: Vector2) -> PackedVector2Array:
	if grade == null:
		return PackedVector2Array()
	var tam: Vector2 = grade.cell_size
	var orig_cel := celula_caminhavel_proxima(grade, Vector2i(int(floor(origem_px.x / tam.x)), int(floor(origem_px.y / tam.y))))
	var dest_cel := celula_caminhavel_proxima(grade, Vector2i(int(floor(destino_px.x / tam.x)), int(floor(destino_px.y / tam.y))))
	return grade.get_point_path(orig_cel, dest_cel, true)

