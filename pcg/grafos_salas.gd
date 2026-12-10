class_name GrafoSalas
extends RefCounted

# A topologia da masmorra: quantas salas existem, como se ligam e a que
# distância cada uma fica da entrada. Para este módulo uma sala é só um vértice
# com quatro portas possíveis e uma profundidade; o conteúdo é do PCGCore. O
# Main o chama uma vez por partida, em iniciar_masmorra(), antes de gerar
# qualquer sala, e guarda o grafo até o fim.
#
# Comece por gerar_layout_masmorra(), que mostra as etapas numeradas; depois
# _calcular_profundidades() (busca em largura) e _definir_sala_final().
#
# A profundidade governa a progressão: dela saem a quantidade de inimigos, os
# pesos de sorteio de itens e armas, a sala final e a paleta da clareira (ver
# Ambiente.cor_do_clima). RAMO_MIN/MAX e FRACAO_TRONCO mudam o tamanho dos
# trechos; PESO_BIFURCACAO decide se a masmorra sai linear ou estrelada.

const DIRECOES = {
	"N": Vector2i(0, -1),
	"S": Vector2i(0, 1),
	"E": Vector2i(1, 0),
	"W": Vector2i(-1, 0)
}
const PORTA_INVERSA = {"N": "S", "S": "N", "E": "W", "W": "E"}

# Uma sala do grafo, sem nada do seu conteúdo visual.
class SalaDungeon:
	var id: int
	var coord_grid: Vector2i # (0,0) é a entrada; (0,-1), a sala ao norte dela
	var portas: Dictionary = {"N": false, "S": false, "E": false, "W": false}
	
	# Resultado do PCGCore guardado, para a sala ser a mesma quando o
	# jogador voltar.
	var dados_mapa: Dictionary = {}

	# Distância em salas até a entrada; quanto maior, mais inimigos.
	var profundidade: int = 0

	# A sala que encerra a masmorra. Só uma por grafo, sempre a mais funda.
	var eh_final: bool = false

	# Plano de inimigos (null enquanto não planejado). Encolhe a cada inimigo
	# derrotado, e assim uma sala limpa continua limpa.
	var inimigos = null

	# Itens, com a mesma lógica: o coletado sai da lista e não reaparece.
	var itens = null

	# Armas no chão. Esta lista também cresce: ao trocar de arma, a que o
	# jogador carregava entra aqui.
	var armas = null

	# Ramo a que a sala pertence: 0 é o tronco que sai da entrada, e cada
	# ramo lateral recebe o próximo número. O bioma é escolhido por ramo.
	var ramo: int = 0

	# Contorno da sala: retângulo, L, T ou cruz (ver Formas).
	var forma: String = Formas.RETANGULO

	# Paleta e parâmetros de geração da sala (ver Biomas).
	var bioma: String = "clareira"

	func _init(_id: int, _coord: Vector2i):
		id = _id
		coord_grid = _coord

# --- Grafo ---

var lista_salas: Array[SalaDungeon] = []
var mapa_coords: Dictionary = {} # coordenada -> sala

## Sala que encerra a masmorra. Preenchida por _definir_sala_final().
var sala_final: SalaDungeon = null

# --- Layout da masmorra ---
# O layout cresce em ramos, como uma árvore. A versão anterior sorteava uma sala
# existente e colava outra num lado qualquer; com muitas salas o resultado
# virava um bloco compacto, tudo vizinho de tudo, sem trajeto a percorrer.
# Agora cada ramo anda vários passos, de preferência em linha reta (daí os
# corredores longos), e só então outro ramo brota de um ponto já construído
# (daí as bifurcações).
## Passos de um ramo lateral (o tronco inicial é mais longo, ver o cálculo).
const RAMO_MIN := 3
const RAMO_MAX := 7
## Chance de um passo seguir na direção do anterior. É alta para esticar os
## ramos, que de outro modo serpenteiam em volta da origem.
const CHANCE_SEGUIR_RETO := 0.62
## Fração das salas gasta no tronco que sai da entrada.
const FRACAO_TRONCO := 0.45
## Peso extra das salas de passagem (duas ou mais conexões) no sorteio de onde
## brota o próximo ramo. Favorecer as pontas só esticava a corrente e deixava a
## masmorra linear; brotar do meio de um trecho é que cria bifurcação.
const PESO_BIFURCACAO := 4

func gerar_layout_masmorra(qtd_salas: int):
	lista_salas.clear()
	mapa_coords.clear()
	sala_final = null

	var cota: int = max(1, qtd_salas)

	# 1. Sala inicial em (0,0)
	var sala_inicial = SalaDungeon.new(0, Vector2i(0, 0))
	_adicionar_sala(sala_inicial)

	# 2. Tronco: o percurso principal a partir da entrada
	_crescer_ramo(sala_inicial, int(cota * FRACAO_TRONCO), cota, 0)

	# 3. Ramos laterais até fechar a cota
	var proximo_ramo := 1
	while lista_salas.size() < cota:
		var base = _sortear_base_de_ramo()
		if base == null:
			break # nenhuma sala tem lado livre: o grid fechou
		_crescer_ramo(base, randi_range(RAMO_MIN, RAMO_MAX), cota, proximo_ramo)
		proximo_ramo += 1

	_calcular_profundidades()
	_definir_sala_final()

	# 4. Forma de cada sala, sorteada só com o layout pronto para que a mesma
	#    semente continue produzindo a mesma masmorra.
	_atribuir_formas()

	# 5. Bioma de cada ramo, pelo mesmo motivo sorteado só no fim.
	_atribuir_biomas()

# Caminha até `passos` salas a partir de `origem`, abrindo as saídas no
# caminho. Devolve a última sala criada (a ponta do ramo).
func _crescer_ramo(origem: SalaDungeon, passos: int, cota: int, ramo: int) -> SalaDungeon:
	var atual := origem
	var anterior := ""

	for i in range(passos):
		if lista_salas.size() >= cota:
			break
		var direcao := _sortear_direcao(atual, anterior)
		if direcao == "":
			break # sala cercada: o ramo termina aqui

		var nova = SalaDungeon.new(lista_salas.size(), atual.coord_grid + DIRECOES[direcao])
		nova.ramo = ramo
		_adicionar_sala(nova)
		atual.portas[direcao] = true
		nova.portas[PORTA_INVERSA[direcao]] = true

		anterior = direcao
		atual = nova

	return atual

# Direção livre a partir de `sala`, preferindo continuar na direção do passo
# anterior. Devolve "" se a sala estiver cercada.
func _sortear_direcao(sala: SalaDungeon, preferida: String) -> String:
	var livres: Array[String] = []
	for direcao in DIRECOES:
		if not mapa_coords.has(sala.coord_grid + DIRECOES[direcao]):
			livres.append(direcao)

	if livres.is_empty():
		return ""
	if preferida != "" and livres.has(preferida) and randf() < CHANCE_SEGUIR_RETO:
		return preferida
	return livres.pick_random()

# Onde brotar o próximo ramo. Só entram salas com algum lado livre, para o
# sorteio nunca devolver um ponto sem saída e o laço sempre progredir.
func _sortear_base_de_ramo() -> SalaDungeon:
	var urna: Array[SalaDungeon] = []
	for sala in lista_salas:
		var livres := 0
		var conexoes := 0
		for direcao in DIRECOES:
			if mapa_coords.has(sala.coord_grid + DIRECOES[direcao]):
				pass
			else:
				livres += 1
			if sala.portas[direcao]:
				conexoes += 1
		if livres == 0:
			continue
		# Salas de passagem entram várias vezes na urna, porque delas sai um
		# ramo lateral de verdade.
		var peso: int = PESO_BIFURCACAO if conexoes >= 2 else 1
		for k in range(peso):
			urna.append(sala)

	if urna.is_empty():
		return null
	return urna.pick_random()

# A sala final é a mais funda do grafo. Empate vai para a que tem menos
# conexões: um beco sem saída encerra melhor do que uma sala de passagem.
func _definir_sala_final():
	sala_final = null
	for sala in lista_salas:
		sala.eh_final = false
	if lista_salas.size() <= 1:
		return

	var melhor: SalaDungeon = null
	for sala in lista_salas:
		if sala.id == 0:
			continue # a entrada nunca é o fim
		if melhor == null \
			or sala.profundidade > melhor.profundidade \
			or (sala.profundidade == melhor.profundidade \
				and contar_conexoes(sala) < contar_conexoes(melhor)):
			melhor = sala

	if melhor != null:
		melhor.eh_final = true
		sala_final = melhor

# A entrada é sempre retângulo: é a primeira impressão do jogo e serve de
# referência para as outras formas.
func _atribuir_formas():
	for sala in lista_salas:
		sala.forma = Formas.RETANGULO if sala.id == 0 else Formas.sortear()

# O tronco é sempre clareira; cada ramo lateral recebe um dos outros biomas.
# A ordem é embaralhada uma vez e percorrida em ciclo, para os biomas se
# revezarem: quatro ramos mostram os quatro, sem repetir um por azar.
func _atribuir_biomas():
	var ordem := Biomas.LATERAIS.duplicate()
	ordem.shuffle()
	for sala in lista_salas:
		sala.bioma = Biomas.BASE if sala.ramo == 0 else ordem[(sala.ramo - 1) % ordem.size()]

## Quantas saídas a sala tem abertas.
func contar_conexoes(sala: SalaDungeon) -> int:
	var total := 0
	for direcao in DIRECOES:
		if sala.portas[direcao]:
			total += 1
	return total

# Busca em largura sobre o grafo, a partir da sala inicial. A profundidade
# resultante é a métrica de progressão da masmorra.
func _calcular_profundidades():
	if lista_salas.is_empty():
		return
	for sala in lista_salas:
		sala.profundidade = -1
	lista_salas[0].profundidade = 0

	var fila := [lista_salas[0]]
	while fila.size() > 0:
		var atual: SalaDungeon = fila.pop_front()
		for direcao in DIRECOES:
			if not atual.portas[direcao]:
				continue
			var viz = get_sala_vizinha(atual, direcao)
			if viz != null and viz.profundidade == -1:
				viz.profundidade = atual.profundidade + 1
				fila.append(viz)

## Profundidade máxima da masmorra, para mostrar o progresso ao jogador.
func profundidade_maxima() -> int:
	var maior := 0
	for sala in lista_salas:
		maior = max(maior, sala.profundidade)
	return maior

func _adicionar_sala(sala: SalaDungeon):
	lista_salas.append(sala)
	mapa_coords[sala.coord_grid] = sala

# Sala pelo id, ou null.
func get_sala(id: int) -> SalaDungeon:
	if id >= 0 and id < lista_salas.size():
		return lista_salas[id]
	return null

# Sala vizinha na direção dada (N/S/E/W), ou null se não houver.
func get_sala_vizinha(sala: SalaDungeon, direcao: String) -> SalaDungeon:
	var vizinho_coord = sala.coord_grid + DIRECOES[direcao]
	return mapa_coords.get(vizinho_coord)
