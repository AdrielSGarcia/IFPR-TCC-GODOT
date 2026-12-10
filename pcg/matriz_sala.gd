class_name MatrizSala
extends RefCounted

# O modelo de dados de uma sala, do ponto de vista do gerador: duas matrizes
# de números e as posições das saídas, nada visual. Os outros módulos de pcg/
# recebem uma MatrizSala e leem e escrevem nela.
#
#   grid       o chão: terra, grama ou mato denso
#   grid_topo  o que está por cima: árvores, arbustos, pedras, folhas. Um objeto
#              grande ocupa várias células; só a do canto superior esquerdo
#              guarda o tipo, e as demais recebem RESERVADA.
#
# As constantes abaixo são o vocabulário da matriz: quando outro módulo compara
# uma célula com ARVORE ou RESERVADA, é aqui que se vê o que significa.

# --- Vocabulário do chão (grid) ---
const TERRA := 0
const GRAMA := 1
## Obstáculo intransponível. Começou como "água" (daí os lagos em Terreno) e hoje
## é desenhado como mato denso, porque o pacote de arte não tem água.
const MATO := 2

# --- Vocabulário do que está por cima (grid_topo) ---
const VAZIO := -1
## Célula coberta pela arte de um objeto cuja origem está em outra célula.
## É a "Reserva de Espaço" da Seção 5.2 do artigo: transponível, mas ocupada.
const RESERVADA := -2
const ARVORE := 10
const ARBUSTO_A := 11
const PEDRA_A := 12
const PEDRA_B := 13
const ARBUSTO_B := 14
const ENTULHO := [ARBUSTO_A, PEDRA_A, PEDRA_B, ARBUSTO_B]
## Detalhe raso no chão, só visual: não bloqueia nem oculta. Apesar do nome
## (de uma versão antiga da arte), o Autotile o desenha como flores e tufos.
const FOLHAS_NO_CHAO := 15

const NOMES_DECORACAO = {
	ARVORE: "Árvore", ARBUSTO_A: "Arbusto", PEDRA_A: "Pedra",
	PEDRA_B: "Pedra", ARBUSTO_B: "Arbusto",
}

# --- Geometria dos objetos ---
## Lado do tile do tileset, para converter pixels em células.
const TILE_PX = 16

## Parte sólida de cada objeto, em pixels a partir do canto superior esquerdo
## da arte: o tronco da árvore, o pé da pedra ou do arbusto. A copa é
## atravessável. Fica no modelo de dados porque é regra de jogo (a
## Navegabilidade a consulta e o GeradorMapa monta a colisão com ela). Fica em
## pixels porque o tronco não cabe na grade de 16 px; arredondada para tiles,
## a caixa barrava o jogador no vazio.
const SOLIDOS = {
	# A altura vai até a linha do pé (y=88 na arte, onde o Y-Sort ancora). Antes
	# parava em y=77, e numa faixa a raposa ficava abaixo do tronco mas era
	# desenhada atrás da árvore, como se entrasse por baixo dela.
	ARVORE: Rect2i(20, 64, 24, 26),
	ARBUSTO_A: Rect2i(4, 16, 24, 12),
	PEDRA_A: Rect2i(4, 16, 24, 12),
	PEDRA_B: Rect2i(4, 16, 24, 12),
	ARBUSTO_B: Rect2i(4, 16, 24, 12),
}

# --- Estado ---
var width: int
var height: int
var grid: Array = []
var grid_topo: Array = []

## Que lados da sala precisam de saída. Vem do GrafoSalas.
var config_portas: Dictionary = {"N": false, "S": false, "E": false, "W": false}
## Contorno da sala (ver Formas). Também vem do GrafoSalas.
var forma: String = Formas.RETANGULO
## Bioma da sala: ajusta os parâmetros do Terreno e da Aptidao (ver Biomas).
var bioma: String = Biomas.BASE
## Célula mais externa de cada saída aberta: {"N": Vector2i, ...}.
var posicoes_portas: Dictionary = {}

# --- Linha do tempo da construção ---
# Cada evento é um lote de escritas de célula, rotulado pela fase que o gerou.
# Reproduzir os eventos 0..n sobre matrizes vazias dá o mapa naquele instante,
# e assim o Modo Observador pode avançar e voltar.
# Formato: { fase, desc, camada: "base"|"topo", celulas: [{pos, valor}], tam }
var eventos: Array = []
## Gravar a linha do tempo mais que dobra o custo da geração, e só o Modo
## Observador a consome. No modo jogo ela fica desligada.
var registrar_eventos: bool = false

func _init(w: int, h: int, portas: Dictionary = {}):
	width = w
	height = h
	if not portas.is_empty():
		config_portas = portas

## Monta a matriz de uma sala já gerada a partir de SalaDungeon.dados_mapa. O
## Planejamento usa isso para ler o mapa pronto sem gerar nada.
static func de_dados(w: int, h: int, portas: Dictionary, dados: Dictionary) -> MatrizSala:
	var m := MatrizSala.new(w, h, portas)
	m.grid = dados["matriz"]
	m.grid_topo = dados["matriz_topo"]
	m.posicoes_portas = dados["posicoes_portas"]
	return m

func registrar(fase: String, desc: String, camada: String, celulas: Array, tam := Vector2i.ONE):
	if not registrar_eventos or celulas.is_empty():
		return
	eventos.append({
		"fase": fase,
		"desc": desc,
		"camada": camada,
		"celulas": celulas,
		"tam": tam
	})

## Reconstrói as duas matrizes depois dos primeiros `quantos` eventos; para
## voltar na linha do tempo, basta reproduzir menos.
static func reproduzir_eventos(eventos_lista: Array, quantos: int, w: int, h: int) -> Dictionary:
	var g: Array = []
	var gt: Array = []
	g.resize(w)
	gt.resize(w)
	for x in range(w):
		g[x] = []
		gt[x] = []
		g[x].resize(h)
		gt[x].resize(h)
		for y in range(h):
			# Começa em terra nua para o limiar "pintar" a grama coluna a
			# coluna, com mudança visível a cada passo.
			g[x][y] = TERRA
			gt[x][y] = VAZIO

	for i in range(min(quantos, eventos_lista.size())):
		var ev = eventos_lista[i]
		var destino = g if ev["camada"] == "base" else gt
		for c in ev["celulas"]:
			var p: Vector2i = c["pos"]
			if p.x >= 0 and p.x < w and p.y >= 0 and p.y < h:
				destino[p.x][p.y] = c["valor"]

	return { "matriz": g, "matriz_topo": gt }

# --- Consultas ---
## Tiles cobertos pela parte sólida de um objeto, para o bloqueio e as regras
## de posicionamento, que trabalham em grade.
static func solido_em_tiles(id: int) -> Rect2i:
	var r: Rect2i = SOLIDOS[id]
	var x0: int = int(floor(r.position.x / float(TILE_PX)))
	var y0: int = int(floor(r.position.y / float(TILE_PX)))
	var x1: int = int(floor((r.position.x + r.size.x - 1) / float(TILE_PX)))
	var y1: int = int(floor((r.position.y + r.size.y - 1) / float(TILE_PX)))
	return Rect2i(x0, y0, x1 - x0 + 1, y1 - y0 + 1)

## Verdadeiro quando a célula está sob o desenho de uma decoração, copa
## incluída. Difere do mapa de bloqueio de propósito: andar sob a borda da copa
## é o efeito que o Y-Sort dá, mas um frasco sorteado sob a folhagem ficaria
## escondido, e o jogador não procura o que não vê.
func celula_sob_decoracao(x: int, y: int) -> bool:
	if x < 0 or x >= width or y < 0 or y >= height:
		return false
	var t: int = grid_topo[x][y]
	return t == RESERVADA or SOLIDOS.has(t)

## Diz se há grama (ou mato) no bloco 4x4 que começa uma célula acima e à
## esquerda de (cx, cy). Impede pedras e arbustos no meio da terra, onde
## entupiriam o caminho.
## Havia duas cópias desta função (limite inferior >= 0 numa, > 0 na outra).
## Como ela só é chamada da coluna e linha 2 em diante, davam o mesmo
## resultado, e o teste de caracterização confirmou que unificar não mudou
## nenhuma sala.
func tem_grama_por_perto(cx: int, cy: int) -> bool:
	for i in range(-1, 3):
		for j in range(-1, 3):
			var nx = cx + i
			var ny = cy + j
			if nx >= 0 and nx < width and ny >= 0 and ny < height:
				if grid[nx][ny] == GRAMA or grid[nx][ny] == MATO:
					return true
	return false
