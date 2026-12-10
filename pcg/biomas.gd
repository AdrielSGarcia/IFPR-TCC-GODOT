class_name Biomas
extends RefCounted

# Um bioma é um conjunto de ajustes sobre os parâmetros do Terreno e da
# Aptidao. Não há algoritmo novo: ruído, limiar, plantio e função de aptidão
# são os mesmos; mudam onde o limiar corta, quantas árvores e obstáculos
# aparecem e o que a aptidão considera equilibrado. Comparar salas de biomas
# diferentes no Modo Observador mostra como a variedade vem dos parâmetros.
#
# Cada chave sobrescreve a constante de mesmo nome no Terreno ou na Aptidao; o
# que não aparece fica com o valor padrão, por isso a clareira (o bioma-base) é
# um dicionário vazio. A aparência (cores, arte, partículas) fica em mundo/, no
# Ambiente. O GrafoSalas dá um bioma por ramo: o tronco é sempre clareira e
# cada ramo lateral recebe outro, de modo que a troca de bioma marca a
# passagem de uma região para outra.

const BASE := "clareira"

const AJUSTES := {
	"clareira": {},

	# Mais folhas no chão e bosques um pouco mais cheios.
	"outono": {
		"CHANCE_ARVORE": 0.24,
		"TRILHAS_DE_FOLHAS": 34,
	},

	# A neve (a grama do bioma-base) domina, as trilhas de terra congelada
	# são estreitas e as árvores, esparsas.
	#
	# Baixar só a CHANCE_ARVORE não bastou: com 0,13 saíam 7,4 árvores por
	# sala, mais que na clareira. Como a aptidão dá bônus por árvore, entre
	# quinze candidatos ela escolhia os mais arborizados e desfazia o ajuste.
	# Foi preciso baixar também o teto de árvores que ela aceita.
	"inverno": {
		"LIMIAR_GRAMA": -0.22,
		"CHANCE_ARVORE": 0.13,
		"TRILHAS_DE_FOLHAS": 3,
		"MIN_ARVORES": 2,
		"MAX_ARVORES": 4,
	},

	# Mais terra exposta, em manchas menores; pouca árvore, muita pedra. A
	# aptidão passa a premiar o entulho e aceitar clareiras quase sem árvore.
	"seco": {
		"LIMIAR_GRAMA": 0.24,
		"FREQUENCIA_TERRENO": 0.06,
		"CHANCE_ARVORE": 0.09,
		"LIMIAR_ENTULHO": 0.05,
		"CHANCE_ENTULHO": 0.24,
		"OBSTACULOS_MAX": 0,
		"TRILHAS_DE_FOLHAS": 4,
		"MIN_ARVORES": 1,
		"MAX_ARVORES": 4,
		"MAX_ENTULHO": 20,
	},

	# Musgo por quase tudo e muito mais poças de mato encharcado. É o bioma
	# que mais exige da navegabilidade: mais obstáculos e a mesma exigência
	# de saídas alcançáveis.
	"pantano": {
		"LIMIAR_GRAMA": -0.28,
		"FREQUENCIA_TERRENO": 0.03,
		"OBSTACULOS_MIN": 2,
		"OBSTACULOS_MAX": 5,
		"CHANCE_ARVORE": 0.26,
	},
}

## Biomas que os ramos laterais podem receber.
const LATERAIS := ["outono", "inverno", "seco", "pantano"]

## O valor de `nome` no bioma, ou `padrao` se o bioma não o ajusta.
static func parametro(bioma: String, nome: String, padrao):
	return AJUSTES.get(bioma, {}).get(nome, padrao)

static func nome_legivel(bioma: String) -> String:
	match bioma:
		"clareira": return "Clareira"
		"outono": return "Bosque de outono"
		"inverno": return "Bosque nevado"
		"seco": return "Cerrado seco"
		"pantano": return "Pântano"
	return bioma

