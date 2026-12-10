class_name Planejamento
extends RefCounted

# Decide onde nasce cada inimigo, frasco e arma de uma sala já gerada, e com
# que atributos. Devolve listas de dicionários (posição, tipo, atributos); quem
# chama estas funções e transforma o plano em nós da cena é o EntidadesDaSala.
#
# Uma célula só é elegível se for caminhável, alcançável a partir da entrada,
# fora do corredor das saídas e visível (não fica sob a arte de uma árvore ou
# pedra). Uma entidade que falhe em qualquer um desses pontos não existe para o
# jogador. Cada tipo acrescenta as suas distâncias mínimas.
#
# Os sorteios acontecem todos aqui, nesta ordem: embaralhar as células, sortear
# o tipo pelo peso da profundidade (ver Perfis) e aplicar a mutação aos
# atributos. O inimigo instanciado depois não sorteia mais nada.

## Nenhum inimigo a menos disto da entrada: nada de emboscada ao chegar.
const DIST_MIN_DA_ENTRADA = 7
## Distância mínima entre dois inimigos, para não formarem um muro.
const DIST_MIN_ENTRE_INIMIGOS = 4
## Frascos e armas podem ficar mais perto da entrada que os inimigos.
const DIST_MIN_ITEM_DA_ENTRADA = 4
## A poção não nasce colada em quem ela deveria ajudar a enfrentar.
const DIST_MIN_ITEM_INIMIGO = 3
const DIST_MIN_ENTRE_ITENS = 5

# --- Sorteios ---
## Sorteia uma chave da tabela com peso que varia com a profundidade.
## Inimigos, itens e armas usam esta mesma função (antes eram três cópias).
static func sortear_tipo(tabela: Dictionary, profundidade: int, padrao: String) -> String:
	var total := 0.0
	var pesos := {}
	for chave in tabela:
		var t = tabela[chave]
		var peso: float = max(0.0, t["peso_base"] + t["peso_por_profundidade"] * profundidade)
		pesos[chave] = peso
		total += peso
	if total <= 0.0:
		return padrao

	var sorteio := randf() * total
	for chave in pesos:
		sorteio -= pesos[chave]
		if sorteio <= 0.0:
			return chave
	return padrao

## Valor-base deslocado aleatoriamente em até ±teto.
static func mutar(base: float, teto: float = Perfis.MUTACAO_MAX) -> float:
	return base * (1.0 + randf_range(-teto, teto))

# --- Células elegíveis ---
# As quatro condições do cabeçalho. A ordem de varredura (coluna, depois linha)
# importa, porque o embaralhamento seguinte depende dela.
static func _celulas_elegiveis(m: MatrizSala, entrada: Vector2i) -> Array[Vector2i]:
	var bloqueado = Navegabilidade.mapa_de_bloqueio(m)
	var protegidas = Corredores.celulas_protegidas(m)
	var alcancavel := Navegabilidade.alcancaveis_de(m, entrada, bloqueado)

	var elegiveis: Array[Vector2i] = []
	for x in range(2, m.width - 2):
		for y in range(2, m.height - 2):
			var c := Vector2i(x, y)
			if bloqueado[x][y] or protegidas.has(c) or not alcancavel.has(c):
				continue
			if m.celula_sob_decoracao(x, y):
				continue
			elegiveis.append(c)
	return elegiveis

static func _longe_de_todos(c: Vector2i, outros: Array, distancia: float) -> bool:
	for o in outros:
		if Vector2(c).distance_to(Vector2(o["pos"])) < distancia:
			return false
	return true

# --- Planos ---
## Plano de inimigos da sala. Atributo final =
##     base do GDD  x  perfil do tipo  x  mutação estocástica
static func planejar_inimigos(m: MatrizSala, quantidade: int, entrada: Vector2i,
		profundidade: int = 1) -> Array:
	if quantidade <= 0:
		return []

	var candidatas: Array[Vector2i] = []
	for c in _celulas_elegiveis(m, entrada):
		if Vector2(c).distance_to(Vector2(entrada)) >= DIST_MIN_DA_ENTRADA:
			candidatas.append(c)
	candidatas.shuffle()

	var plano: Array = []
	for c in candidatas:
		if plano.size() >= quantidade:
			break
		if not _longe_de_todos(c, plano, DIST_MIN_ENTRE_INIMIGOS):
			continue
		var tipo := sortear_tipo(Perfis.TIPOS_INIMIGO, profundidade, "comum")
		var perfil = Perfis.TIPOS_INIMIGO[tipo]
		plano.append({
			"pos": c,
			"tipo": tipo,
			"vida": mutar(Perfis.INIMIGO_BASE["vida"] * perfil["vida"]),
			"dano": mutar(Perfis.INIMIGO_BASE["dano"] * perfil["dano"]),
			"velocidade": mutar(Perfis.INIMIGO_BASE["velocidade"] * perfil["velocidade"]),
			# A percepção não varia, porque marca o tipo: o lobo cruza a
			# clareira atrás do jogador, o goblin quase não o nota.
			"percepcao": perfil["percepcao"]
		})
	return plano

## Plano de frascos, evitando a entrada e os inimigos já planejados.
static func planejar_itens(m: MatrizSala, quantidade: int, entrada: Vector2i,
		inimigos: Array, profundidade: int = 0) -> Array:
	if quantidade <= 0:
		return []

	var candidatas: Array[Vector2i] = []
	for c in _celulas_elegiveis(m, entrada):
		if Vector2(c).distance_to(Vector2(entrada)) < DIST_MIN_ITEM_DA_ENTRADA:
			continue
		if _longe_de_todos(c, inimigos, DIST_MIN_ITEM_INIMIGO):
			candidatas.append(c)
	candidatas.shuffle()

	var plano: Array = []
	for c in candidatas:
		if plano.size() >= quantidade:
			break
		if not _longe_de_todos(c, plano, DIST_MIN_ENTRE_ITENS):
			continue
		var tipo := sortear_tipo(Perfis.TIPOS_ITEM, profundidade, "cura")
		var perfil = Perfis.TIPOS_ITEM[tipo]
		plano.append({
			"pos": c,
			"tipo": tipo,
			"valor": mutar(perfil["base"], Perfis.MUTACAO_ITEM),
		})
	return plano

## Plano de armas largadas no mapa. Usa o plano de frascos para as posições,
## já que as restrições são as mesmas.
## O plano de frascos também sorteia tipo e valor de frasco para cada posição,
## e aqui eles são descartados. Ficou assim porque tirar esses sorteios mudaria
## as armas geradas a partir de cada semente.
static func planejar_armas(m: MatrizSala, quantidade: int, entrada: Vector2i,
		ocupadas: Array, profundidade: int = 0) -> Array:
	if quantidade <= 0:
		return []

	var posicoes := planejar_itens(m, quantidade, entrada, ocupadas, profundidade)
	var armas: Array = []
	for p in posicoes:
		# Tipo antes do desgaste, em linhas separadas, para a ordem dos
		# sorteios não depender da avaliação do dicionário.
		var tipo := sortear_tipo(Perfis.TIPOS_ARMA, profundidade, "espada")
		# Duas espadas nunca são iguais: o desgaste varia ±10% em torno de 1.
		var desgaste := mutar(1.0, Perfis.MUTACAO_ITEM)
		armas.append({ "pos": p["pos"], "tipo": tipo, "desgaste": desgaste })
	return armas
