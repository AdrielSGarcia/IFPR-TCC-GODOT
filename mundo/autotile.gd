class_name Autotile
extends RefCounted

# Pinta as três camadas de tiles a partir das matrizes da sala: LayerBase (o
# chão de grama, terra ou mato denso), LayerBorda (transições entre grama e
# terra) e LayerTopo (flores e folhas rasas). Quem chama é o GeradorMapa;
# o ponto de entrada é desenhar().
#
# A peça de transição de cada célula de terra sai de uma máscara de bits
# (Seção 5.2 do artigo). Cada um dos oito vizinhos que é grama soma seu bit,
# e o total indexa direto a tabela TRANSICAO, sem um if para cada quina:
#
#        NO=128   N=1   NL=16
#         O=8     [ ]    L=2
#        SO=64    S=4   SL=32
#
# A primeira versão usava só os quatro lados (16 casos), mas assim uma quina
# externa e uma borda reta com um vizinho diagonal de grama davam a mesma
# máscara, e as quinas saíam erradas. Com oito bits há 256 combinações, que
# mascara_blob() reduz a 47: um canto só conta quando os dois lados vizinhos
# a ele também são terra, porque se um deles é grama a peça de borda já
# desenha aquele canto.

# --- Chão ---
# Tileset Pixel Plains (arte/terreno.png), 32x16 tiles de 16 px. A grama é um
# campo contínuo feito para se repetir; percorrê-lo pelo resto da divisão dá
# variação sem emenda nem grade.
const GRAMA_X0 := 24
const GRAMA_LARG := 7
const GRAMA_LINHA := 4 # uma única tonalidade: alternar linhas criava listras
## Mato denso: faz o papel dos antigos lagos (o pacote de arte não tem água).
const TILE_MATO := Vector2i(4, 2)

## A peça de cada máscara, na região (19,7)-(30,10) do tileset. Foi tirada
## amostrando as bordas e os cantos de cada tile da arte. A máscara 0 (terra
## cercada de terra) é o interior puro.
const TRANSICAO := {
	0: Vector2i(28, 9),
	1: Vector2i(29, 7),
	2: Vector2i(30, 9),
	3: Vector2i(30, 7),
	4: Vector2i(28, 10),
	5: Vector2i(21, 10),
	6: Vector2i(30, 10),
	7: Vector2i(22, 10),
	8: Vector2i(27, 8),
	9: Vector2i(27, 7),
	10: Vector2i(19, 8),
	11: Vector2i(19, 7),
	12: Vector2i(27, 10),
	13: Vector2i(20, 10),
	14: Vector2i(19, 9),
	15: Vector2i(29, 8),
	16: Vector2i(25, 8),
	20: Vector2i(25, 10),
	24: Vector2i(23, 8),
	28: Vector2i(20, 9),
	32: Vector2i(25, 9),
	33: Vector2i(25, 7),
	40: Vector2i(23, 9),
	41: Vector2i(20, 7),
	48: Vector2i(30, 8),
	56: Vector2i(20, 8),
	64: Vector2i(24, 9),
	65: Vector2i(24, 7),
	66: Vector2i(26, 9),
	67: Vector2i(22, 7),
	80: Vector2i(29, 9),
	96: Vector2i(29, 10),
	97: Vector2i(21, 7),
	112: Vector2i(23, 7),
	128: Vector2i(24, 8),
	130: Vector2i(26, 8),
	132: Vector2i(24, 10),
	134: Vector2i(22, 9),
	144: Vector2i(28, 7),
	148: Vector2i(21, 9),
	160: Vector2i(28, 8),
	176: Vector2i(23, 10),
	192: Vector2i(27, 9),
	194: Vector2i(22, 8),
	208: Vector2i(26, 10),
	224: Vector2i(26, 7),
	240: Vector2i(21, 8),
}

## Flores (x19-23) e tufos de grama (x24-30), nas linhas 3 e 5 do tileset.
## Os tiles em x2-17 dessas linhas são peças do autotile da grama; usá-los como
## detalhe espalhava manchas verdes pelo chão.
const DETALHES: Array[Vector2i] = [
	Vector2i(19, 3), Vector2i(20, 3), Vector2i(21, 3), Vector2i(22, 3), Vector2i(23, 3),
	Vector2i(19, 5), Vector2i(20, 5), Vector2i(21, 5), Vector2i(22, 5), Vector2i(23, 5),
	Vector2i(24, 3), Vector2i(25, 3), Vector2i(26, 3), Vector2i(27, 3),
	Vector2i(28, 3), Vector2i(29, 3), Vector2i(30, 3),
	Vector2i(24, 5), Vector2i(25, 5), Vector2i(26, 5), Vector2i(27, 5),
	Vector2i(28, 5), Vector2i(29, 5), Vector2i(30, 5),
]

const FONTE := 0 # id da fonte de tiles no TileSet

## Peças nativas de borda de platô/ilha de grama em arte/terreno.png (13..15, 12..14).
const BORDA_ILHA_NO := Vector2i(13, 12)
const BORDA_ILHA_N  := Vector2i(14, 12)
const BORDA_ILHA_NL := Vector2i(15, 12)
const BORDA_ILHA_O  := Vector2i(13, 13)
const BORDA_ILHA_L  := Vector2i(15, 13)
const BORDA_ILHA_SO := Vector2i(13, 14)
const BORDA_ILHA_S  := Vector2i(14, 14)
const BORDA_ILHA_SL := Vector2i(15, 14)

## Pinta as três camadas só na área acessível da sala. Os recortes da forma
## (Formas.cortes) ficam sem tile, contornados por borda de platô de grama.
static func desenhar(base: TileMapLayer, borda: TileMapLayer, topo: TileMapLayer,
		grid: Array, grid_topo: Array, w: int, h: int, forma: String = Formas.RETANGULO):
	base.clear()
	borda.clear()
	topo.clear()

	var cortes: Array[Rect2i] = Formas.cortes(forma, w, h)

	# 1. Chão. Células fora da forma ficam sem tile, e o formato da sala
	#    aparece sem depender de névoa.
	for x in range(w):
		for y in range(h):
			if fora_da_sala(x, y, grid, w, h, cortes):
				continue
			var pos := Vector2i(x, y)
			if grid[x][y] == MatrizSala.TERRA:
				base.set_cell(pos, FONTE, TRANSICAO[0])
			else:
				base.set_cell(pos, FONTE, _tile_borda_ou_padrao(x, y, grid, w, h, cortes, tile_grama(x, y)))

	# 2. Transição entre terra e grama.
	for x in range(w):
		for y in range(h):
			if fora_da_sala(x, y, grid, w, h, cortes):
				continue
			if e_grama(x, y, grid, w, h):
				continue
			var m := mascara_blob(x, y, grid, w, h)
			if m == 0:
				continue # interior puro: já desenhado no chão
			borda.set_cell(Vector2i(x, y), FONTE, TRANSICAO[m])

	# 3. Detalhes rasos.
	for x in range(w):
		for y in range(h):
			if fora_da_sala(x, y, grid, w, h, cortes):
				continue
			var item = grid_topo[x][y]
			if item == MatrizSala.FOLHAS_NO_CHAO or item == 16:
				topo.set_cell(Vector2i(x, y), FONTE, tile_detalhe(x, y))

static func fora_da_sala(x: int, y: int, grid: Array, w: int, h: int, cortes: Array[Rect2i]) -> bool:
	if x < 0 or x >= w or y < 0 or y >= h:
		return true
	if not grid.is_empty() and grid[x][y] == MatrizSala.TERRA:
		return false
	var pt := Vector2i(x, y)
	for r in cortes:
		if r.has_point(pt):
			return true
	return false

static func _tile_borda_ou_padrao(x: int, y: int, grid: Array, w: int, h: int,
		cortes: Array[Rect2i], padrao: Vector2i) -> Vector2i:
	var vn := fora_da_sala(x, y - 1, grid, w, h, cortes)
	var vs := fora_da_sala(x, y + 1, grid, w, h, cortes)
	var vo := fora_da_sala(x - 1, y, grid, w, h, cortes)
	var vl := fora_da_sala(x + 1, y, grid, w, h, cortes)
	if vn and vo:
		return BORDA_ILHA_NO
	if vn and vl:
		return BORDA_ILHA_NL
	if vs and vo:
		return BORDA_ILHA_SO
	if vs and vl:
		return BORDA_ILHA_SL
	if vn:
		return BORDA_ILHA_N
	if vs:
		return BORDA_ILHA_S
	if vo:
		return BORDA_ILHA_O
	if vl:
		return BORDA_ILHA_L
	return padrao

## A máscara do blob para a célula (x, y). Os quatro lados sempre contam; um
## canto só entra quando os dois lados vizinhos a ele são terra.
static func mascara_blob(x: int, y: int, grid: Array, w: int, h: int) -> int:
	var n := e_grama(x, y - 1, grid, w, h)
	var l := e_grama(x + 1, y, grid, w, h)
	var s := e_grama(x, y + 1, grid, w, h)
	var o := e_grama(x - 1, y, grid, w, h)
	var m := 0
	if n: m |= 1
	if l: m |= 2
	if s: m |= 4
	if o: m |= 8
	if not n and not l and e_grama(x + 1, y - 1, grid, w, h): m |= 16
	if not s and not l and e_grama(x + 1, y + 1, grid, w, h): m |= 32
	if not s and not o and e_grama(x - 1, y + 1, grid, w, h): m |= 64
	if not n and not o and e_grama(x - 1, y - 1, grid, w, h): m |= 128
	return m

## GRAMA e MATO contam como cobertura vegetal (sem borda de terra). Fora da sala
## vale a célula da borda mais próxima, para não surgir uma moldura marrom e
## para as trilhas das saídas atravessarem a borda.
static func e_grama(gx: int, gy: int, grid: Array, w: int, h: int) -> bool:
	if w <= 0 or h <= 0 or grid.is_empty():
		return true
	var cx: int = clampi(gx, 0, w - 1)
	var cy: int = clampi(gy, 0, h - 1)
	var valor: int = grid[cx][cy]
	return valor == MatrizSala.GRAMA or valor == MatrizSala.MATO

static func tile_grama(x: int, y: int) -> Vector2i:
	# O índice usa x e y; só com x, a mesma linha se repetiria na vertical.
	return Vector2i(GRAMA_X0 + (posmod(x + y * 3, GRAMA_LARG)), GRAMA_LINHA)

static func tile_detalhe(x: int, y: int) -> Vector2i:
	var h: int = (x * 73856093) ^ (y * 19349663)
	return DETALHES[abs(h) % DETALHES.size()]
