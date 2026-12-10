class_name Terreno
extends RefCounted

# Gera um candidato a sala: preenche a MatrizSala do zero, sempre nesta ordem:
#
#   1. Ruído e limiar: Simplex fatiado em grama e terra (Seção 2.3.1); em
#      seguida a forma, cujos cantos cortados viram mata (ver Formas)
#   2. Obstáculos: manchas de mato denso, longe das saídas
#   3. Trilhas: terra aberta diante de cada saída (ver Corredores)
#   4. Vegetação: árvores e entulho, agrupados por outros dois ruídos
#   5. Detalhes: folhas no chão, por passeio aleatório
#
# Não avalia o resultado; quem dá a nota é a Aptidao, e quem escolhe entre os
# quinze candidatos é o PCGCore.
#
# São três ruídos Simplex. Com um só, as árvores sorteadas pela grama ficariam
# espalhadas uniformemente; um segundo ruído, de frequência maior, marca onde
# elas podem nascer, e assim se agrupam em bosques (a ideia de Schaal citada no
# artigo). O terceiro faz o mesmo com pedras e arbustos. Frequência menor dá
# manchas maiores e mais contínuas; limiar maior dá menos grama.

# --- 1. Ruído e limiar ---
const FREQUENCIA_TERRENO = 0.04
## Acima deste valor do ruído a célula vira grama; abaixo, terra.
const LIMIAR_GRAMA = 0.0

# --- 4. Vegetação ---
const FREQUENCIA_ARVORES = 0.15
const FREQUENCIA_ENTULHO = 0.1
## Árvores só nascem onde o ruído de árvores passa deste valor.
const LIMIAR_ARVORES = 0.0
## Pedras e arbustos só nascem onde o ruído de entulho passa deste valor.
const LIMIAR_ENTULHO = 0.2
## Chance de plantar, em cada célula elegível. Sem ela, todo bosque viraria
## uma floresta fechada.
const CHANCE_ARVORE = 0.20
const CHANCE_ENTULHO = 0.15
## Distância mínima entre dois objetos do mesmo tipo, em células.
const DIST_MIN_ENTRE_ARVORES = 8.0
const DIST_MIN_ENTRE_ENTULHO = 4.0
## Área ocupada pela arte de cada objeto, em células (largura, altura).
const TAMANHO_ARVORE = Vector2i(4, 6)
const TAMANHO_ENTULHO = Vector2i(2, 2)

# --- 2. Obstáculos ---
## Quantas manchas de mato denso cada candidato recebe, sorteado no intervalo.
const OBSTACULOS_MIN = 0
const OBSTACULOS_MAX = 2

# --- 5. Detalhes ---
const TRILHAS_DE_FOLHAS = 16
const PASSOS_POR_TRILHA = 9

# Todo parâmetro acima passa por aqui, porque o bioma da sala pode ajustá-lo
# (ver Biomas). Na clareira nada é ajustado e volta a própria constante.
static func _p(m: MatrizSala, nome: String, padrao):
	return Biomas.parametro(m.bioma, nome, padrao)

## Gera um candidato completo dentro de m, apagando o que houvesse antes.
static func gerar(m: MatrizSala):
	m.grid.clear()
	m.grid_topo.clear()

	var ruido_terreno = FastNoiseLite.new()
	ruido_terreno.seed = randi()
	ruido_terreno.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ruido_terreno.frequency = _p(m, "FREQUENCIA_TERRENO", FREQUENCIA_TERRENO)

	var ruido_arvores = FastNoiseLite.new()
	ruido_arvores.seed = randi() + 100
	ruido_arvores.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ruido_arvores.frequency = _p(m, "FREQUENCIA_ARVORES", FREQUENCIA_ARVORES)

	var ruido_entulho = FastNoiseLite.new()
	ruido_entulho.seed = randi() + 200
	ruido_entulho.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ruido_entulho.frequency = _p(m, "FREQUENCIA_ENTULHO", FREQUENCIA_ENTULHO)

	m.grid.resize(m.width)
	m.grid_topo.resize(m.width)
	m.eventos.clear()

	_fatiar_ruido(m, ruido_terreno)
	_aplicar_forma(m)
	_espalhar_obstaculos(m)
	Corredores.abrir_trilha_das_saidas(m)
	_plantar_vegetacao(m, ruido_arvores, ruido_entulho)
	_espalhar_folhas(m)

# --- 1. Ruído e limiar ---
# A moldura de duas células é sempre grama (a borda sólida da sala); só os vãos
# das saídas a atravessam, como terra.
static func _fatiar_ruido(m: MatrizSala, ruido: FastNoiseLite):
	var celulas_porta = Corredores.calcular_celulas_de_porta(m)
	var limiar: float = _p(m, "LIMIAR_GRAMA", LIMIAR_GRAMA)

	for x in range(m.width):
		m.grid[x] = []
		m.grid_topo[x] = []
		m.grid[x].resize(m.height)
		m.grid_topo[x].resize(m.height)
		var coluna: Array = [] # células desta coluna, para a linha do tempo

		for y in range(m.height):
			m.grid_topo[x][y] = MatrizSala.VAZIO

			if celulas_porta.has(Vector2i(x, y)):
				m.grid[x][y] = MatrizSala.TERRA # vão da saída: sempre transponível
				coluna.append({ "pos": Vector2i(x, y), "valor": MatrizSala.TERRA })
				continue

			if x <= 1 or x >= m.width - 2 or y <= 1 or y >= m.height - 2:
				m.grid[x][y] = MatrizSala.GRAMA
				coluna.append({ "pos": Vector2i(x, y), "valor": MatrizSala.GRAMA })
				continue

			if ruido.get_noise_2d(x, y) > limiar:
				m.grid[x][y] = MatrizSala.GRAMA
			else:
				m.grid[x][y] = MatrizSala.TERRA
			coluna.append({ "pos": Vector2i(x, y), "valor": m.grid[x][y] })

		# Uma coluna por passo: revela o fatiamento do ruído sem gerar mil passos.
		m.registrar("Ruído e Limiar", "Coluna %d: Simplex fatiado em grama/terra" % x, "base", coluna)

# --- 1b. A forma ---
# Os cantos cortados viram mata fechada e também ficam reservados: o mato
# bloqueia o caminho, e a reserva impede que a copa de uma árvore vizinha se
# estenda por cima do corte. Nada é sorteado; no retângulo, nada muda.
#
# Cada célula é conferida contra o corredor protegido das saídas. Com as
# medidas de Formas isso não acontece, mas se o tamanho da sala ou do corte
# mudar, é a forma que cede, e a saída continua aberta.
static func _aplicar_forma(m: MatrizSala):
	var cortes := Formas.cortes(m.forma, m.width, m.height)
	if cortes.is_empty():
		return
	var protegidas := Corredores.celulas_protegidas(m)
	for r in cortes:
		var celulas: Array = []
		for x in range(r.position.x, r.end.x):
			for y in range(r.position.y, r.end.y):
				if protegidas.has(Vector2i(x, y)):
					push_warning("Formas: corte de %s invadiria o corredor de uma saída em (%d, %d)" % [m.forma, x, y])
					continue
				m.grid[x][y] = MatrizSala.MATO
				m.grid_topo[x][y] = MatrizSala.RESERVADA
				celulas.append({ "pos": Vector2i(x, y), "valor": MatrizSala.MATO })
		m.registrar("Forma da Sala",
			"%s: canto (%d, %d) a (%d, %d) vira mata fechada" % [
				Formas.nome_legivel(m.forma), r.position.x, r.position.y, r.end.x - 1, r.end.y - 1],
			"base", celulas)

# --- 2. Obstáculos ---
# Zero a duas manchas circulares, só no meio da grama (nunca encostadas na
# terra) e nunca dentro do corredor das saídas.
static func _espalhar_obstaculos(m: MatrizSala):
	var quantidade = randi_range(_p(m, "OBSTACULOS_MIN", OBSTACULOS_MIN), _p(m, "OBSTACULOS_MAX", OBSTACULOS_MAX))
	for i in range(quantidade):
		var rx = randi_range(5, m.width - 6)
		var ry = randi_range(5, m.height - 6)

		if m.grid[rx][ry] == MatrizSala.GRAMA:
			var local_seguro = true
			for bx in range(-3, 4):
				for by in range(-3, 4):
					if m.grid[rx + bx][ry + by] == MatrizSala.TERRA:
						local_seguro = false

			if local_seguro:
				var raio = randi_range(3, 4)
				var protegidas := Corredores.celulas_protegidas(m)
				var celulas: Array = []
				for x in range(-raio, raio + 1):
					for y in range(-raio, raio + 1):
						# O randf deixa a borda irregular: cada célula testa um raio
						# um pouco diferente.
						if Vector2(x, y).length() <= raio - (randf() * 1.0):
							var alvo := Vector2i(rx + x, ry + y)
							if protegidas.has(alvo):
								continue # o obstáculo não pode entupir uma saída
							m.grid[alvo.x][alvo.y] = MatrizSala.MATO
							celulas.append({ "pos": alvo, "valor": MatrizSala.MATO })
				m.registrar("Lagos", "Lago de raio %d em (%d, %d)" % [raio, rx, ry], "base", celulas)

# --- 4. Vegetação ---
static func _plantar_vegetacao(m: MatrizSala, ruido_arvores: FastNoiseLite,
		ruido_entulho: FastNoiseLite):
	var arvores_plantadas: Array[Vector2] = []
	var entulho_plantado: Array[Vector2] = []
	var protegidas := Corredores.celulas_protegidas(m)
	var limiar_arvores: float = _p(m, "LIMIAR_ARVORES", LIMIAR_ARVORES)
	var chance_arvore: float = _p(m, "CHANCE_ARVORE", CHANCE_ARVORE)
	var dist_arvores: float = _p(m, "DIST_MIN_ENTRE_ARVORES", DIST_MIN_ENTRE_ARVORES)
	var limiar_entulho: float = _p(m, "LIMIAR_ENTULHO", LIMIAR_ENTULHO)
	var chance_entulho: float = _p(m, "CHANCE_ENTULHO", CHANCE_ENTULHO)
	var dist_entulho: float = _p(m, "DIST_MIN_ENTRE_ENTULHO", DIST_MIN_ENTRE_ENTULHO)

	# Árvores, só no interior. Plantadas na moldura, a copa crescia por cima
	# dela, como se a árvore brotasse da parede.
	for x in range(2, m.width - 5):
		for y in range(2, m.height - 7):
			if m.grid[x][y] == MatrizSala.GRAMA and ruido_arvores.get_noise_2d(x, y) > limiar_arvores:
				if randf() < chance_arvore:
					var muito_perto = false
					for pos in arvores_plantadas:
						if Vector2(x, y).distance_to(pos) < dist_arvores:
							muito_perto = true
							break
					if not muito_perto and _area_livre(m, x, y, TAMANHO_ARVORE) \
							and not Corredores.solido_invade(x, y, MatrizSala.ARVORE, protegidas):
						_marcar_area(m, x, y, TAMANHO_ARVORE, MatrizSala.ARVORE)
						arvores_plantadas.append(Vector2(x, y))

	# Pedras e arbustos, também só no interior e encostados na grama; no meio
	# da terra entupiriam o caminho.
	for x in range(2, m.width - 3):
		for y in range(2, m.height - 3):
			if m.grid[x][y] in [MatrizSala.TERRA, MatrizSala.GRAMA] \
					and m.grid_topo[x][y] == MatrizSala.VAZIO:
				if ruido_entulho.get_noise_2d(x, y) > limiar_entulho:
					var muito_perto = false
					for pos in entulho_plantado:
						if Vector2(x, y).distance_to(pos) < dist_entulho:
							muito_perto = true
							break

					# A ordem destas condições importa: o randf só é sorteado se a
					# primeira passar. Trocá-la mudaria as salas de cada semente.
					if not muito_perto and randf() < chance_entulho \
							and _area_livre(m, x, y, TAMANHO_ENTULHO):
						if m.tem_grama_por_perto(x, y):
							var eh_pedra = (randf() > 0.5)
							var id = [MatrizSala.PEDRA_A, MatrizSala.PEDRA_B].pick_random() if eh_pedra \
								else [MatrizSala.ARBUSTO_A, MatrizSala.ARBUSTO_B].pick_random()
							if Corredores.solido_invade(x, y, id, protegidas):
								continue
							_marcar_area(m, x, y, TAMANHO_ENTULHO, id)
							entulho_plantado.append(Vector2(x, y))

# --- 5. Detalhes ---
# Passeio aleatório: cada trilha parte de uma célula sorteada e anda alguns
# passos, deixando folhas onde houver grama livre.
static func _espalhar_folhas(m: MatrizSala):
	for i in range(_p(m, "TRILHAS_DE_FOLHAS", TRILHAS_DE_FOLHAS)):
		var atual = Vector2i(randi_range(2, m.width - 3), randi_range(2, m.height - 3))
		var trilha: Array = []
		for passo in range(PASSOS_POR_TRILHA):
			if m.grid[atual.x][atual.y] == MatrizSala.GRAMA \
					and m.grid_topo[atual.x][atual.y] == MatrizSala.VAZIO:
				m.grid_topo[atual.x][atual.y] = MatrizSala.FOLHAS_NO_CHAO
				trilha.append({ "pos": atual, "valor": MatrizSala.FOLHAS_NO_CHAO })
			atual += [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)].pick_random()
			atual.x = clamp(atual.x, 2, m.width - 3)
			atual.y = clamp(atual.y, 2, m.height - 3)
		m.registrar("Detalhes de Chão", "Trilha de folhas (passeio aleatório)", "topo", trilha)

# --- Reserva de espaço ---
static func _area_livre(m: MatrizSala, x0: int, y0: int, tam: Vector2i) -> bool:
	for i in range(tam.x):
		for j in range(tam.y):
			if m.grid_topo[x0 + i][y0 + j] != MatrizSala.VAZIO:
				return false
			if m.grid[x0 + i][y0 + j] == MatrizSala.MATO:
				return false
	# Margem de 1 célula em volta dos lagos (MATO que não é corte da forma), para
	# troncos, pedras e arbustos não ficarem sobre a borda da água.
	var ix_min: int = maxi(0, x0 - 1)
	var ix_max: int = mini(m.width, x0 + tam.x + 1)
	var jy_min: int = maxi(0, y0 - 1)
	var jy_max: int = mini(m.height, y0 + tam.y + 1)
	for ix in range(ix_min, ix_max):
		for jy in range(jy_min, jy_max):
			if m.grid[ix][jy] == MatrizSala.MATO and m.grid_topo[ix][jy] != MatrizSala.RESERVADA:
				return false
	return true

# Grava o objeto na célula de origem e reserva as demais células da sua arte.
# A reserva impede que uma pedra nasça sobre a copa de uma árvore (Seção 5.2 do
# artigo) e que uma arma nasça escondida sob ela.
static func _marcar_area(m: MatrizSala, x0: int, y0: int, tam: Vector2i, id: int):
	m.grid_topo[x0][y0] = id
	var celulas: Array = [{ "pos": Vector2i(x0, y0), "valor": id }]
	for i in range(tam.x):
		for j in range(tam.y):
			if i == 0 and j == 0:
				continue
			m.grid_topo[x0 + i][y0 + j] = MatrizSala.RESERVADA
			celulas.append({ "pos": Vector2i(x0 + i, y0 + j), "valor": MatrizSala.RESERVADA })

	# Um objeto por passo na linha do tempo, com X, Y e tipo.
	m.registrar(
		"Vegetação e Entulho",
		"%s em (%d, %d) — reserva de %dx%d tiles" % [
			MatrizSala.NOMES_DECORACAO.get(id, "Objeto"), x0, y0, tam.x, tam.y],
		"topo", celulas, tam)
