class_name Formas
extends RefCounted

# O contorno da sala: quais cantos do retângulo de 40x25 viram mata fechada,
# formando um L, um T ou uma cruz. O GrafoSalas sorteia uma forma por sala e o
# Terreno a aplica logo depois do ruído, pondo mato nos cantos e reservando-os.
# Daí em diante o gerador não precisa saber da forma, porque a navegabilidade,
# a aptidão e o planejamento já tratam mato como parede.
#
# Cortamos cantos porque as saídas ficam no centro de cada lado, cada uma com
# seu corredor protegido (ver Corredores), e um corte que encostasse num
# corredor poderia trancar a saída. Os cantos são a região longe de todos os
# centros, então qualquer combinação deles é segura com qualquer combinação de
# saídas. O corte tem o maior tamanho que deixa uma célula de folga antes do
# corredor mais próximo, nos dois eixos.
#
#      retângulo          L (nordeste)        T (norte)          cruz
#   +------------+     +------+.....     ......+----+......  ......+----+......
#   |            |     |      |    :     :     |    |     :  :     |    |     :
#   |            |     |      +----+     +-----+    +-----+  +-----+    +-----+
#   |            |     |           |     |                |  |                |
#   |            |     |           |     |                |  +-----+    +-----+
#   +------------+     +-----------+     +----------------+  :     |    |     :
#                                                            ......+----+......

const RETANGULO := "retangulo"

## Uma forma é um nome + a lista dos cantos cortados.
const CANTOS_CORTADOS := {
	"retangulo": [],
	"L_NE": ["NE"], "L_NO": ["NO"], "L_SE": ["SE"], "L_SO": ["SO"],
	"T_N": ["NO", "NE"], "T_S": ["SO", "SE"], "T_L": ["NE", "SE"], "T_O": ["NO", "SO"],
	"cruz": ["NO", "NE", "SO", "SE"],
}

## Peso de sorteio de cada família de forma. A orientação dentro da família sai
## por igual: L e T têm quatro, cruz e retângulo uma.
const PESOS_FAMILIA := { "retangulo": 3.0, "L": 4.0, "T": 2.0, "cruz": 1.5 }

## Tamanho do corte como fração da sala: 16x9 células em 40x25, o maior que
## ainda deixa uma célula de folga antes dos corredores das saídas.
const FRACAO_LARGURA_CORTE := 0.40
const FRACAO_ALTURA_CORTE := 0.36

## Os retângulos, em células, que viram mata fechada nesta forma.
static func cortes(forma: String, w: int, h: int) -> Array[Rect2i]:
	var cw := int(w * FRACAO_LARGURA_CORTE)
	var ch := int(h * FRACAO_ALTURA_CORTE)
	var origem := {
		"NO": Vector2i(0, 0), "NE": Vector2i(w - cw, 0),
		"SO": Vector2i(0, h - ch), "SE": Vector2i(w - cw, h - ch),
	}
	var r: Array[Rect2i] = []
	for canto in CANTOS_CORTADOS.get(forma, []):
		r.append(Rect2i(origem[canto], Vector2i(cw, ch)))
	return r

## Fração do retângulo que sobra depois dos cortes: 1,0 no retângulo, ~0,86 no
## L, ~0,71 no T, ~0,42 na cruz. A Aptidao a usa para escalar os limites de
## população.
static func fracao_jogavel(forma: String, w: int, h: int) -> float:
	var cortada := 0
	for r in cortes(forma, w, h):
		cortada += r.size.x * r.size.y
	return 1.0 - float(cortada) / float(w * h)

## Sorteia uma forma: primeiro a família, pelo peso, depois a orientação.
static func sortear() -> String:
	var total := 0.0
	for f in PESOS_FAMILIA:
		total += PESOS_FAMILIA[f]
	var s := randf() * total
	var familia := RETANGULO
	for f in PESOS_FAMILIA:
		s -= PESOS_FAMILIA[f]
		if s <= 0.0:
			familia = f
			break
	var opcoes := []
	for nome in CANTOS_CORTADOS:
		if nome == familia or nome.begins_with(familia + "_"):
			opcoes.append(nome)
	return opcoes.pick_random()

## Nome para mostrar ao usuário, no Modo Observador e no minimapa.
static func nome_legivel(forma: String) -> String:
	match forma:
		"retangulo": return "retângulo"
		"cruz": return "cruz"
	var lados := { "N": "norte", "S": "sul", "L": "leste", "O": "oeste",
		"NE": "nordeste", "NO": "noroeste", "SE": "sudeste", "SO": "sudoeste" }
	var partes := forma.split("_")
	if partes[0] == "L":
		return "L (canto %s cortado)" % lados.get(partes[1], partes[1])
	return "T (cantos do %s cortados)" % lados.get(partes[1], partes[1])
