extends Node2D
class_name GeradorMapa

# Monta a sala na tela. O Main pede uma sala do grafo, este nó chama o PCGCore
# (em pcg/) e desenha o que voltou. O conteúdo é todo decidido em pcg/; aqui
# só se resolve como ele aparece. O trabalho fica dividido em módulos:
#
#   Autotile         pinta as camadas de tiles (máscara de bits, 47 peças)
#   Decoracoes       árvores e pedras como nós, para o Y-Sort
#   Ambiente         sombra, luz coada, partículas e o clima da sala
#   EntidadesDaSala  inimigos, frascos e armas, a partir dos planos
#   ModoObservador   a ferramenta didática, nas suas três etapas
#
# Ficam neste arquivo as saídas, a posição do jogador e as paredes invisíveis
# da borda. Para entender a ordem das coisas, comece por carregar_sala() e
# _desenhar_sala(). Antes de mexer em qualquer z_index, leia a pilha de
# camadas mais abaixo.

@export var width: int = 40
@export var height: int = 25
@export var player_scene: PackedScene
@export var cena_inimigo: PackedScene
@export var cena_item_cura: PackedScene

@export_category("Dificuldade")
## Inimigos na sala inicial (profundidade 0). Zero dá um respiro ao jogador.
@export var inimigos_na_sala_inicial: int = 0
## Quantos inimigos a mais por sala de distância da entrada da masmorra.
@export var inimigos_por_profundidade: int = 1
## Teto para a escalada não virar impossível em masmorras grandes.
@export var inimigos_maximo: int = 5
## Poções de cura por sala com inimigos; é o que permite aguentar a escalada.
@export var itens_por_sala: int = 1
## Armas largadas por sala. Menos frequentes que os frascos: a troca só é uma
## decisão se a oportunidade for rara.
@export var armas_por_sala: int = 1
## Nenhuma arma na entrada: o jogador começa desarmado e encontra a primeira.
@export var profundidade_minima_de_arma: int = 1

@export_category("Modo Observador (Ferramenta Didática)")
@export var modo_observador: bool = false
@export_range(0.05, 2.0, 0.05) var velocidade_observador: float = 0.4
## Começar em pausa, deixando o usuário escolher quando e em que ritmo observar.
@export var iniciar_pausado: bool = true

# Emitido com o lado da sala atual por onde o jogador saiu (N/S/E/W). O Main
# consulta o GrafoSalas para saber aonde isso leva; este nó não conhece o grafo.
signal saida_atravessada(direcao: String)

# --- Pilha de camadas (z_index) ---
# Esta é a referência da ordem de desenho. Quando cada um dos sete arquivos
# escolhia seu z_index por conta própria, surgiram três defeitos: a arma no
# chão em z=1 ficava acima de todas as árvores, como se pendurada nos galhos;
# a lâmina do golpe em z=1 passava por cima da floresta; e a luz coada em z=8
# jogava a sombra da folhagem sobre a própria folhagem.
#
#   -2  chão e bordas do autotile ............ LayerBase, LayerBorda
#   -1  plano do chão ........................ LayerTopo (flores e folhas),
#                                              luz coada, sombras projetadas
#                                              de árvores, inimigos e itens
#    0  mundo, ordenado pelo Y-Sort .......... jogador, inimigos, decorações,
#                                              frascos, armas, lâmina do golpe
#    9  ar da clareira ....................... pólen, folhas caindo
#   10  sombra das bordas ..................... a mata fechada em volta
#   11  luzes que precisam furar a sombra ..... saídas, vaga-lumes
#   80+ interface no mundo .................... avisos de interação, poeira,
#                                              impactos, arcos, números de dano
#
# A regra: todo objeto que está no chão fica no nível 0 e não define z_index;
# quem o ordena é o Y-Sort, pela posição. Só saem do 0 as coisas que não são
# objetos do mundo: o desenho do chão (abaixo), o ar e a iluminação (acima) e
# a interface (bem acima).

# Deslocamento, em tiles, do ponto de chegada em relação ao vão da saída, para
# o jogador nascer alguns passos dentro da sala e não colado na parede.
const OFFSET_ENTRADA = {
	"N": Vector2i(0, 3),
	"S": Vector2i(0, -3),
	"E": Vector2i(-3, 0),
	"W": Vector2i(3, 0)
}

var player_instance: Node2D

## Contorno da sala que está sendo desenhada. A sombra das bordas o segue.
var forma_atual: String = Formas.RETANGULO
## Bioma da sala que está sendo desenhada. Define as folhas de arte e o clima.
var bioma_atual: String = Biomas.BASE

## Profundidade da sala mais distante da masmorra atual, informada pelo Main.
## O Ambiente a usa para que a escala de cor cubra a masmorra inteira.
var profundidade_maxima: int = 0

var decoracoes: Decoracoes
var ambiente: Ambiente
var entidades: EntidadesDaSala
var observador: ModoObservador

var _saidas_instanciadas: Array = []

## Grafos A* ponderados da sala atual: um para inimigos terrestres, que contornam
## lagos quando compensa, e outro para voadores e anfíbios.
var astar_terrestre: AStarGrid2D
var astar_livre: AStarGrid2D
var matriz_atual: MatrizSala

@onready var layer_base: TileMapLayer = $LayerBase
@onready var layer_borda: TileMapLayer = $LayerBorda
@onready var layer_topo: TileMapLayer = $LayerTopo

func _ready():
	decoracoes = Decoracoes.new(self)
	ambiente = Ambiente.new(self)
	entidades = EntidadesDaSala.new(self)
	observador = ModoObservador.new(self)

# Gera o mapa da sala (ou reaproveita sala.dados_mapa, se já foi visitada),
# desenha, cria as saídas e posiciona o jogador. entrando_por é o lado por onde
# ele chega; fica "" na primeira sala.
func carregar_sala(sala: GrafoSalas.SalaDungeon, entrando_por: String = ""):
	if observador.gerando:
		return

	# Precisa vir antes da geração: o Modo Observador desenha cada candidato, e
	# a sombra já tem de seguir o contorno certo.
	forma_atual = sala.forma
	bioma_atual = sala.bioma

	if sala.dados_mapa.is_empty():
		if modo_observador:
			await observador.observar(sala)
		else:
			observador.remover_hud()
			sala.dados_mapa = PCGCore.new(width, height, sala.portas, false, sala.forma, sala.bioma).generate()

	await _desenhar_sala(sala, entrando_por)

	# O observador encerra aqui e não no fim de observar() porque as entidades
	# só nascem em _desenhar_sala, e a câmera panorâmica, a HUD e o tempo lento
	# precisam continuar ativos enquanto elas aparecem.
	if observador.cadenciando:
		if _vazia(sala.inimigos) and _vazia(sala.itens) and _vazia(sala.armas):
			await observador.explicar_sala_sem_entidades(sala)
		observador.encerrar()

func _vazia(plano) -> bool:
	return plano == null or plano.is_empty()

## Desmonta a masmorra inteira (tiles, decorações, entidades, saídas, paredes e
## o personagem), deixando o mundo vazio como antes da primeira partida.
##
## O personagem é removido porque guarda o estado da corrida (arma, melhorias
## dos frascos, vida), e a masmorra nova não deve herdar nada da anterior.
## Recriar o nó volta tudo aos valores iniciais sem precisar zerar campo a campo.
func encerrar_masmorra():
	observador.remover_hud()
	remover_ocupantes()
	decoracoes.limpar()
	var borda = get_node_or_null("WorldBorder")
	if borda:
		remove_child(borda)
		borda.queue_free()
	layer_base.clear()
	layer_borda.clear()
	layer_topo.clear()
	ambiente.esconder()
	if is_instance_valid(player_instance):
		remove_child(player_instance)
		player_instance.queue_free()
	player_instance = null
	matriz_atual = null
	astar_terrestre = null
	astar_livre = null

## Remove inimigos, itens, armas e saídas, deixando o terreno. O Main chama isto
## antes de uma observação, para que os ocupantes da sala anterior não fiquem
## por cima dos candidatos.
func remover_ocupantes():
	entidades.limpar_tudo()
	for s in _saidas_instanciadas:
		if is_instance_valid(s):
			remove_child(s)
			s.queue_free()
	_saidas_instanciadas.clear()

## Verdadeiro enquanto o Modo Observador está exibindo uma geração em curso.
func esta_gerando() -> bool:
	return observador.gerando

func _desenhar_sala(sala: GrafoSalas.SalaDungeon, entrando_por: String):
	var dados = sala.dados_mapa
	matriz_atual = MatrizSala.de_dados(width, height, sala.portas, dados)
	matriz_atual.forma = sala.forma
	matriz_atual.bioma = sala.bioma
	var ts_vec := Vector2(layer_base.tile_set.tile_size) if (layer_base and layer_base.tile_set) else Vector2(16.0, 16.0)
	astar_terrestre = Navegabilidade.construir_astar_ponderado(matriz_atual, Navegabilidade.PESO_AGUA_TERRESTRE, ts_vec)
	astar_livre = Navegabilidade.construir_astar_ponderado(matriz_atual, Navegabilidade.PESO_AGUA_ANFIBIO, ts_vec)

	draw_map_on_screen(dados["matriz"], dados["matriz_topo"])
	ambiente.aplicar_clima(sala, profundidade_maxima)
	# Vindo de outra sala, o jogador é posicionado antes de criar as saídas novas.
	# Senão uma saída na mesma parede (ex.: N -> N) nasceria sobre a posição
	# antiga dele e dispararia outra travessia na hora, pulando a sala.
	if player_instance != null and entrando_por != "":
		_posicionar_jogador(sala, entrando_por)
	_instanciar_saidas(sala)
	criar_bordas_fisicas(sala)
	if player_instance == null or entrando_por == "":
		_posicionar_jogador(sala, entrando_por)
	await entidades.instanciar_inimigos(sala, entrando_por)
	await entidades.instanciar_itens(sala, entrando_por)
	await entidades.instanciar_armas(sala, entrando_por)

func obter_astar(ignora_agua: bool = false) -> AStarGrid2D:
	return astar_livre if ignora_agua else astar_terrestre

## Verifica se um ponto em coordenadas locais da sala cai dentro de um lago interno.
func esta_em_agua(pos_local: Vector2) -> bool:
	if matriz_atual == null or layer_base == null:
		return false
	var cel: Vector2i = layer_base.local_to_map(pos_local)
	if cel.x <= 0 or cel.x >= width - 1 or cel.y <= 0 or cel.y >= height - 1:
		return false
	if matriz_atual.grid[cel.x][cel.y] != MatrizSala.MATO:
		return false
	for rec in Formas.cortes(forma_atual, width, height):
		if rec.has_point(cel):
			return false
	return true


## Desenha o terreno e o cenário. Também é chamada pelo Modo Observador a cada
## passo da linha do tempo, com o mapa parcialmente construído.
func draw_map_on_screen(grid: Array, grid_topo: Array):
	Autotile.desenhar(layer_base, layer_borda, layer_topo, grid, grid_topo, width, height, forma_atual)
	decoracoes.limpar()
	ambiente.garantir()
	decoracoes.instanciar_todas(grid_topo, width, height, grid)

func _unhandled_input(evento: InputEvent):
	observador.tratar_tecla(evento)

# --- Dificuldade ---
# A quantidade de inimigos cresce com a distância da sala até a entrada.
func quantidade_de_inimigos(sala: GrafoSalas.SalaDungeon) -> int:
	if sala.profundidade <= 0:
		return inimigos_na_sala_inicial
	return min(sala.profundidade * inimigos_por_profundidade, inimigos_maximo)

func quantidade_de_armas(sala: GrafoSalas.SalaDungeon) -> int:
	if sala.profundidade < profundidade_minima_de_arma:
		return 0
	return armas_por_sala

# Ponto por onde o jogador chega. Os inimigos nascem a uma distância mínima
# dele, para não emboscar quem acabou de entrar.
func tile_de_entrada(sala: GrafoSalas.SalaDungeon, entrando_por: String) -> Vector2i:
	var posicoes: Dictionary = sala.dados_mapa.get("posicoes_portas", {})
	if entrando_por != "" and posicoes.has(entrando_por):
		return posicoes[entrando_por] + OFFSET_ENTRADA[entrando_por]
	if player_instance:
		return layer_base.local_to_map(player_instance.position)
	return Vector2i(width / 2, height / 2)

# --- Saídas ---
# Cada saída é uma abertura no bosque marcada por uma luz (ver saida.gd), no
# ponto onde a trilha aberta pelo PCG encosta na borda.
func _instanciar_saidas(sala: GrafoSalas.SalaDungeon):
	for s in _saidas_instanciadas:
		# Esta função pode rodar durante o sinal emitido pela própria saída,
		# então sai da árvore agora e libera depois.
		remove_child(s)
		s.queue_free()
	_saidas_instanciadas.clear()

	var posicoes_portas: Dictionary = sala.dados_mapa.get("posicoes_portas", {})
	for direcao in sala.portas.keys():
		if not sala.portas[direcao] or not posicoes_portas.has(direcao):
			continue

		var saida := Saida.new()
		saida.name = "Saida_%s" % direcao
		saida.direcao = direcao
		saida.position = layer_base.map_to_local(posicoes_portas[direcao])
		add_child(saida)
		saida.atravessada.connect(_on_saida_atravessada)
		_saidas_instanciadas.append(saida)

	if sala.eh_final:
		_instanciar_saida_final(sala)

## Objetivo da masmorra: um clarão no meio da última clareira. Começa trancado
## (luz fria) e só abre quando a sala fica sem inimigos; senão bastaria passar
## andando pela sala final.
const ESCALA_LUZ_FINAL := 2.4
const RAIO_SAIDA_FINAL := 22.0

func _instanciar_saida_final(sala: GrafoSalas.SalaDungeon):
	var grid: Array = sala.dados_mapa["matriz"]
	var grid_topo: Array = sala.dados_mapa["matriz_topo"]
	# O centro pode cair num tronco ou numa pedra; usa a mesma busca do spawn
	# do jogador para achar o tile livre mais próximo.
	var centro := _tile_livre_proximo(Vector2i(width / 2, height / 2), grid, grid_topo)

	var fim := Saida.new()
	fim.name = "SaidaFinal"
	fim.direcao = "FIM"
	fim.escala_luz = ESCALA_LUZ_FINAL
	fim.raio = RAIO_SAIDA_FINAL
	fim.exige_sala_limpa = true
	fim.position = layer_base.map_to_local(centro)
	add_child(fim)
	fim.atravessada.connect(_on_saida_atravessada)
	_saidas_instanciadas.append(fim)

func _on_saida_atravessada(direcao: String):
	saida_atravessada.emit(direcao)

# --- Jogador ---
func _posicionar_jogador(sala: GrafoSalas.SalaDungeon, entrando_por: String):
	if player_scene == null:
		return
	if player_instance == null:
		player_instance = player_scene.instantiate()
		add_child(player_instance)

	var grid: Array = sala.dados_mapa["matriz"]
	var grid_topo: Array = sala.dados_mapa["matriz_topo"]
	var posicoes_portas: Dictionary = sala.dados_mapa.get("posicoes_portas", {})
	var pos_tile: Vector2i

	if entrando_por != "" and posicoes_portas.has(entrando_por):
		var porta_tile: Vector2i = posicoes_portas[entrando_por]
		var alvo: Vector2i = porta_tile + OFFSET_ENTRADA[entrando_por]
		# A trilha dos Corredores garante que `alvo` não tem obstáculo nem água,
		# mesmo com copa de árvore (-2) por cima. Só procura outro tile se houver
		# algo sólido, e nunca um colado ao portal de entrada.
		if _tile_caminhavel_corredor(alvo, grid, grid_topo):
			pos_tile = alvo
		else:
			pos_tile = _tile_livre_proximo(alvo, grid, grid_topo, porta_tile)
	else:
		pos_tile = _piso_aleatorio(grid, grid_topo)

	player_instance.position = layer_base.map_to_local(pos_tile)
	player_instance.velocity = Vector2.ZERO
	if player_instance.has_method("_encerrar_esquiva"):
		player_instance._encerrar_esquiva()

func _tile_caminhavel_corredor(pos: Vector2i, grid: Array, grid_topo: Array) -> bool:
	if pos.x < 1 or pos.x >= width - 1 or pos.y < 1 or pos.y >= height - 1:
		return false
	if grid[pos.x][pos.y] in [1, 2]: # grama ou mato/água: a trilha da saída é de terra
		return false
	return grid_topo[pos.x][pos.y] in [-1, -2, 15, 16]

func _piso_aleatorio(grid: Array, grid_topo: Array) -> Vector2i:
	var validos = []
	for x in range(width):
		for y in range(height):
			var pos = Vector2i(x, y)
			if grid[x][y] == 0 and _tile_livre(pos, grid, grid_topo):
				validos.append(pos)
	if validos.is_empty():
		return Vector2i(width / 2, height / 2)
	return validos.pick_random()

# Serve de spawn o tile que não é água nem está ocupado por cenário, incluindo
# a área reservada em volta de cada objeto (marcada com -2).
func _tile_livre(pos: Vector2i, grid: Array, grid_topo: Array) -> bool:
	if pos.x < 0 or pos.x >= width or pos.y < 0 or pos.y >= height:
		return false
	if grid[pos.x][pos.y] == 2: # água
		return false
	return grid_topo[pos.x][pos.y] in [-1, 15, 16]

# Busca em largura a partir do alvo, para o jogador não nascer num tronco, numa
# pedra, na água ou em cima do portal de entrada.
func _tile_livre_proximo(alvo: Vector2i, grid: Array, grid_topo: Array,
		porta_evitar: Vector2i = Vector2i(-999, -999)) -> Vector2i:
	if _tile_livre(alvo, grid, grid_topo) and abs(alvo.x - porta_evitar.x) + abs(alvo.y - porta_evitar.y) >= 2:
		return alvo

	var visitado := {alvo: true}
	var fila := [alvo]
	while fila.size() > 0:
		var atual: Vector2i = fila.pop_front()
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var viz: Vector2i = atual + d
			if visitado.has(viz):
				continue
			visitado[viz] = true
			if viz.x < 0 or viz.x >= width or viz.y < 0 or viz.y >= height:
				continue
			var dist_porta: int = abs(viz.x - porta_evitar.x) + abs(viz.y - porta_evitar.y)
			if _tile_livre(viz, grid, grid_topo) and dist_porta >= 2:
				return viz
			fila.append(viz)

	return alvo # sem alternativa dentro da sala: mantém o alvo original

# --- Colisão das bordas (com vão nas paredes que têm porta) ---
func criar_bordas_fisicas(sala: GrafoSalas.SalaDungeon):
	var antiga = get_node_or_null("WorldBorder")
	if antiga:
		# Antes havia só queue_free(), que é adiado: a borda nova chegava com a
		# velha ainda na árvore, a Godot a renomeava para "@StaticBody2D@..." e
		# na sala seguinte ninguém a achava pelo nome. Depois de dez salas eram
		# seis conjuntos de paredes sobrepostos. Por isso remove_child primeiro.
		remove_child(antiga)
		antiga.queue_free()
	var corpo = StaticBody2D.new()
	corpo.name = "WorldBorder"
	add_child(corpo)

	var ts = layer_base.tile_set.tile_size
	var mw = width * ts.x
	var mh = height * ts.y
	var esp = 20
	var vao = float(max(ts.x, ts.y)) # largura do vão físico da porta, em pixels
	var posicoes_portas: Dictionary = sala.dados_mapa.get("posicoes_portas", {})

	_parede_horizontal(corpo, Rect2(0, -esp, mw, esp), posicoes_portas.get("N"), ts, vao)
	_parede_horizontal(corpo, Rect2(0, mh, mw, esp), posicoes_portas.get("S"), ts, vao)
	_parede_vertical(corpo, Rect2(-esp, 0, esp, mh), posicoes_portas.get("W"), ts, vao)
	_parede_vertical(corpo, Rect2(mw, 0, esp, mh), posicoes_portas.get("E"), ts, vao)

	# As áreas recortadas das formas L, T e cruz ficam sem tiles, então
	# precisam de paredes próprias.
	for r in Formas.cortes(sala.forma, width, height):
		_criar_colisor(corpo, Rect2(Vector2(r.position * ts), Vector2(r.size * ts)))

func _parede_horizontal(corpo: StaticBody2D, rect: Rect2, pos_porta, ts: Vector2i, vao: float):
	if pos_porta == null:
		_criar_colisor(corpo, rect)
		return
	var centro_x = (pos_porta.x + 0.5) * ts.x
	_criar_colisor(corpo, Rect2(rect.position.x, rect.position.y, centro_x - vao / 2.0 - rect.position.x, rect.size.y))
	_criar_colisor(corpo, Rect2(centro_x + vao / 2.0, rect.position.y, (rect.position.x + rect.size.x) - (centro_x + vao / 2.0), rect.size.y))

func _parede_vertical(corpo: StaticBody2D, rect: Rect2, pos_porta, ts: Vector2i, vao: float):
	if pos_porta == null:
		_criar_colisor(corpo, rect)
		return
	var centro_y = (pos_porta.y + 0.5) * ts.y
	_criar_colisor(corpo, Rect2(rect.position.x, rect.position.y, rect.size.x, centro_y - vao / 2.0 - rect.position.y))
	_criar_colisor(corpo, Rect2(rect.position.x, centro_y + vao / 2.0, rect.size.x, (rect.position.y + rect.size.y) - (centro_y + vao / 2.0)))

func _criar_colisor(corpo: StaticBody2D, rect: Rect2):
	if rect.size.x <= 0.5 or rect.size.y <= 0.5:
		return
	var shape = CollisionShape2D.new()
	var rs = RectangleShape2D.new()
	rs.size = rect.size
	shape.shape = rs
	shape.position = rect.position + (rect.size / 2.0)
	corpo.add_child(shape)
