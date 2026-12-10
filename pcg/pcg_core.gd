class_name PCGCore
extends RefCounted

# O laço Gerar-e-Testar: sorteia quinze candidatos independentes para uma sala
# e fica com o de maior aptidão. O resto do núcleo está em módulos próprios:
#
#   MatrizSala      o modelo de dados (o que cada número da matriz significa)
#   Terreno         gera um candidato (ruído, limiar, vegetação)
#   Aptidao         dá a nota de um candidato
#   Navegabilidade  o que bloqueia e o que é alcançável (busca em largura)
#   Corredores      as saídas e a faixa livre diante delas
#   Formas          o contorno da sala: retângulo, L, T, cruz
#   Biomas          ajustes de parâmetros por região da masmorra
#   Perfis          os números de balanceamento das entidades
#   Planejamento    onde cada entidade nasce, e com que atributos
#   GrafoSalas      quais salas existem e como se ligam (um nível acima)
#
# Nenhum arquivo de pcg/ conhece tiles, sprites, nós da Godot ou a tela; tudo
# sai como números numa matriz, o que permite testar o gerador sem abrir janela.
# Para entender o algoritmo, leia generate() abaixo, depois Terreno.gerar() e
# Aptidao.avaliar().
#
# Isto é Gerar-e-Testar, e não um algoritmo evolutivo: os candidatos não herdam
# nada uns dos outros, não há população, seleção de pais nem cruzamento. O
# melhor fica e os outros catorze são descartados. A justificativa está na
# Seção 4.3 do artigo.

## Quantos candidatos independentes disputam cada sala. Medido sobre 400 salas
## retangulares da clareira com 4 saídas (ferramentas/experimentos/medicoes_tcc.json):
##
##   candidatos   nota média   árvores (mínimo)   custo por sala
##        1          46,3          4,8  (1)            4 ms
##        5         109,3          6,1  (4)           21 ms
##       15         119,8          6,8  (5)           61 ms
##       50         128,6          7,4  (6)          204 ms
##
## O custo cresce em linha reta e o ganho encolhe: de 1 para 5 a nota sobe 63
## pontos; de 15 para 50 sobe 9 pelo triplo do tempo (retorno decrescente da
## busca aleatória), por isso 15. Com 1 candidato aparecem salas com uma única
## árvore, que o Modo Observador mostra sendo barradas quando há mais.
const CANDIDATOS_PADRAO = 15

## Relatório matemático da última execução do laço Gerar-e-Testar (notas,
## trajetória de convergência F*_i, taxa de viabilidade p̂ e decomposição do vencedor).
static var ultimo_relatorio: Dictionary = {}

static func total_candidatos() -> int:
	return CANDIDATOS_PADRAO

static func registrar_relatorio(notas: Array[float], viabilidades: Array[bool],
		melhores_acum: Array[float], vencedor: Dictionary, bioma: String, forma: String):
	var k: int = notas.size()
	var v: int = 0
	for ok in viabilidades:
		if ok:
			v += 1
	var p_hat: float = float(v) / float(max(1, k))
	var prob_conv: float = 1.0 - pow(1.0 - p_hat, float(k))
	var det_v: Dictionary = vencedor.get("detalhes", {})
	var nota_v: float = float(vencedor.get("fitness", 0.0))
	ultimo_relatorio = {
		"total": k,
		"viaveis": v,
		"descartados": max(0, k - 1),
		"taxa_viaveis": p_hat,
		"prob_convergencia": prob_conv,
		"melhor_nota": nota_v,
		"notas": notas,
		"viabilidades": viabilidades,
		"melhores_acumulados": melhores_acum,
		"detalhes_vencedor": det_v,
		"equacao_vencedor": Aptidao.formatar_equacao(det_v, nota_v),
		"bioma": bioma,
		"forma": forma,
	}

## O candidato em construção. Reaproveitado de um candidato para o outro:
## Terreno.gerar() o apaga antes de preenchê-lo de novo.
var matriz: MatrizSala

func _init(w: int, h: int, portas: Dictionary = {}, registrar_eventos: bool = false,
		forma: String = Formas.RETANGULO, bioma: String = Biomas.BASE):
	matriz = MatrizSala.new(w, h, portas)
	matriz.registrar_eventos = registrar_eventos
	matriz.forma = forma
	matriz.bioma = bioma

## Gera a sala: sorteia os candidatos e fica com o melhor.
func generate() -> Dictionary:
	# -INF garante que o primeiro candidato é sempre aceito. Com -9999, quinze
	# candidatos péssimos (saída trancada vale -5000, cada entulho isolado -200)
	# deixavam a sala vazia.
	var melhor_nota = -INF
	var melhor: Dictionary = {}
	var total := total_candidatos()
	var notas: Array[float] = []
	var viabilidades: Array[bool] = []
	var melhores_acum: Array[float] = []

	for i in range(total):
		var candidato = gerar_e_avaliar_candidato()
		var f: float = float(candidato["fitness"])
		notas.append(f)
		viabilidades.append(bool(candidato.get("viavel", true)))

		if f > melhor_nota:
			melhor_nota = f
			melhor = candidato
		melhores_acum.append(float(melhor_nota))

	registrar_relatorio(notas, viabilidades, melhores_acum, melhor, matriz.bioma, matriz.forma)
	print("Gerar-e-Testar concluído (%d candidatos). Melhor aptidão: %.1f" % [total, melhor_nota])
	return {
		"matriz": melhor["matriz"],
		"matriz_topo": melhor["matriz_topo"],
		"posicoes_portas": melhor["posicoes_portas"]
	}

## Gera e avalia um candidato. Fica separado do laço acima para que o Modo
## Observador possa consumir o processo candidato a candidato, na tela.
func gerar_e_avaliar_candidato() -> Dictionary:
	Terreno.gerar(matriz)
	var avaliacao = Aptidao.avaliar(matriz)
	return {
		# Cópias: a matriz é reaproveitada pelo próximo candidato.
		"matriz": matriz.grid.duplicate(true),
		"matriz_topo": matriz.grid_topo.duplicate(true),
		"posicoes_portas": matriz.posicoes_portas.duplicate(true),
		"fitness": avaliacao["nota"],
		"navegabilidade": avaliacao["navegabilidade"],
		"viavel": avaliacao["viavel"],
		"violacoes": avaliacao["violacoes"],
		"detalhes": avaliacao["detalhes"],
		"eventos": matriz.eventos.duplicate(true) if matriz.registrar_eventos else []
	}

