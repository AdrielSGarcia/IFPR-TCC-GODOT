class_name Corredores
extends RefCounted

# As saídas da sala: abre o vão de cada uma na moldura, traça a trilha de terra
# que leva até ela e define o corredor protegido, a faixa diante da saída onde
# nada sólido pode nascer. O Terreno chama calcular_celulas_de_porta() e
# abrir_trilha_das_saidas() durante a geração; os demais módulos só leem
# celulas_protegidas().
#
# Sem o corredor protegido, ~11% das saídas nasciam com uma pedra, um tronco ou
# água na entrada. Dava para contornar pela grama, mas a saída parecia
# intransponível, o que é defeito de level design. Por isso a faixa é
# consultada pelo Terreno (para não plantar nela), pelo Planejamento (para não
# pôr inimigos nela) e pela própria trilha, que nasce dentro dela.

## Quanto o corredor avança para dentro da sala, em células.
const PROFUNDIDADE_CORREDOR = 5
## Largura do corredor para cada lado do eixo da saída, em células.
const LARGURA_CORREDOR = 2
## A partir de que passo a trilha de terra deixa de ter a largura do vão.
const TRILHA_ALARGA_EM = 2

## Direção que aponta para dentro da sala, a partir de cada saída.
const ADENTRO = {
	"N": Vector2i(0, 1), "S": Vector2i(0, -1),
	"E": Vector2i(-1, 0), "W": Vector2i(1, 0)
}

## Calcula as células da moldura abertas para cada saída e grava em
## m.posicoes_portas a mais externa de cada vão. São duas células por saída,
## uma para cada camada da borda.
static func calcular_celulas_de_porta(m: MatrizSala) -> Dictionary:
	m.posicoes_portas.clear()
	var celulas: Dictionary = {}
	var meio_x = m.width / 2
	var meio_y = m.height / 2

	if m.config_portas.get("N", false):
		celulas[Vector2i(meio_x, 0)] = true
		celulas[Vector2i(meio_x, 1)] = true
		m.posicoes_portas["N"] = Vector2i(meio_x, 0)
	if m.config_portas.get("S", false):
		celulas[Vector2i(meio_x, m.height - 1)] = true
		celulas[Vector2i(meio_x, m.height - 2)] = true
		m.posicoes_portas["S"] = Vector2i(meio_x, m.height - 1)
	if m.config_portas.get("E", false):
		celulas[Vector2i(m.width - 1, meio_y)] = true
		celulas[Vector2i(m.width - 2, meio_y)] = true
		m.posicoes_portas["E"] = Vector2i(m.width - 1, meio_y)
	if m.config_portas.get("W", false):
		celulas[Vector2i(0, meio_y)] = true
		celulas[Vector2i(1, meio_y)] = true
		m.posicoes_portas["W"] = Vector2i(0, meio_y)

	return celulas

## Trilha de terra que sai do vão e entra alguns tiles na sala. Serve de
## sinalização: a grama já é caminhável, mas sem a trilha a abertura some no
## meio do verde. Nasce estreita como o vão e alarga para dentro, como caminho
## gasto. Usa as medidas do corredor protegido para cair sempre na faixa sem
## vegetação, e assim nenhum tronco nasce no meio do caminho.
static func abrir_trilha_das_saidas(m: MatrizSala):
	var abertas: Array = []
	for direcao in m.posicoes_portas:
		var base: Vector2i = m.posicoes_portas[direcao]
		var passo: Vector2i = ADENTRO[direcao]
		var lado := Vector2i(passo.y, passo.x) # perpendicular
		for k in range(PROFUNDIDADE_CORREDOR + 1):
			var largura: int = 0
			if k >= TRILHA_ALARGA_EM:
				# Largura entre 3 e 5 células; fixa, pareceria escavada. O desvio
				# sai da posição (sem randf) para a trilha não mudar a cada
				# redesenho da sala.
				var h: int = abs((base.x * 31) ^ (base.y * 17) ^ (k * 13))
				largura = LARGURA_CORREDOR if h % 3 == 0 else LARGURA_CORREDOR - 1
			for l in range(-largura, largura + 1):
				var c: Vector2i = base + passo * k + lado * l
				if c.x < 0 or c.x >= m.width or c.y < 0 or c.y >= m.height:
					continue
				if m.grid[c.x][c.y] == MatrizSala.TERRA:
					continue # já era terra
				m.grid[c.x][c.y] = MatrizSala.TERRA
				abertas.append({ "pos": c, "valor": MatrizSala.TERRA })
	if not abertas.is_empty():
		m.registrar("Trilhas de Saída",
			"Terra aberta em frente a cada saída", "base", abertas)

## Todas as células do corredor protegido de todas as saídas, como conjunto.
static func celulas_protegidas(m: MatrizSala) -> Dictionary:
	var protegidas: Dictionary = {}
	for direcao in m.posicoes_portas:
		var base: Vector2i = m.posicoes_portas[direcao]
		var passo: Vector2i = ADENTRO[direcao]
		var lado := Vector2i(passo.y, passo.x) # perpendicular
		for k in range(PROFUNDIDADE_CORREDOR + 1):
			for l in range(-LARGURA_CORREDOR, LARGURA_CORREDOR + 1):
				var c: Vector2i = base + passo * k + lado * l
				if c.x >= 0 and c.x < m.width and c.y >= 0 and c.y < m.height:
					protegidas[c] = true
	return protegidas

## Diz se a parte sólida de um objeto em (ox, oy) invadiria o corredor. A copa
## pode cobrir o corredor; o tronco não.
static func solido_invade(ox: int, oy: int, id: int, protegidas: Dictionary) -> bool:
	if not MatrizSala.SOLIDOS.has(id):
		return false
	var r: Rect2i = MatrizSala.solido_em_tiles(id)
	for i in range(r.size.x):
		for j in range(r.size.y):
			if protegidas.has(Vector2i(ox + r.position.x + i, oy + r.position.y + j)):
				return true
	return false
