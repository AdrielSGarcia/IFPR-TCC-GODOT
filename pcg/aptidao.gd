class_name Aptidao
extends RefCounted

# Dá a nota de um candidato; o PCGCore gera quinze e fica com o de maior nota.
# Tudo o que o gerador "prefere" se decide aqui: mudar um peso abaixo muda o
# tipo de sala que sobrevive.
#
# Restrições rígidas (Seção 2.2.2 do artigo) marcam falhas que tornam o mapa
# injogável; a pena é tão grande que nenhum bônus compensa. As flexíveis somam
# ou subtraem pouco e só ajustam o equilíbrio.
#
# Efeito medido de alguns pesos (120 salas por linha; dá para ver na tela pelo
# Modo Observador):
#
#   Configuração                      Árvores por sala   Saídas trancadas
#   como está                         7,0  (6 a 8)       0 / 120
#   BONUS_POR_ARVORE = -15.0          3,3  (3 a 5)       0 / 120
#   PENA_SAIDA_INALCANCAVEL = 0.0     7,0  (6 a 8)       0 / 120
#   MAX_ARVORES = 30                  7,0  (6 a 8)       0 / 120
#
# As duas últimas linhas não mudam nada, e isso ensina alguma coisa. Zerar a
# pena da saída trancada não faz aparecer sala trancada porque o Corredores já
# impede o problema na geração; a restrição rígida fica como rede de segurança.
# Subir o teto de árvores não produz florestas porque o Terreno não consegue
# plantar mais de ~8 numa sala de 40x25 (chance de 20% por célula e 8 células
# de distância mínima). A aptidão só escolhe entre o que o gerador produz; para
# ter mais árvores, mexa no Terreno.

# --- Restrições rígidas ---
## Alguma saída não é alcançável a partir das outras.
const PENA_SAIDA_INALCANCAVEL = 5000.0
## Abaixo desta cobertura (%), parte do espaço caminhável ficou isolada...
const COBERTURA_MINIMA = 95.0
## ...e cada ponto percentual que falta custa isto.
const PENA_POR_PONTO_DE_COBERTURA = 20.0
## Pedra ou arbusto no meio da terra, sem grama por perto: entupiria o caminho.
const PENA_ENTULHO_ISOLADO = 200.0
## Clareira sem árvores suficientes. É rígida porque uma sala pelada desfaz a
## leitura de "clareira na mata" de que o jogo depende. Os limites de população
## valem para o retângulo; nas outras formas são escalados pela área jogável.
const MIN_ARVORES = 3
const PENA_POUCAS_ARVORES = 1000.0

# --- Restrições flexíveis ---
## Teto populacional: acima disto, cada árvore a mais custa.
const MAX_ARVORES = 8
const PENA_POR_ARVORE_EXCEDENTE = 50.0
## Dentro da faixa [MIN_ARVORES, MAX_ARVORES], cada árvore soma isto.
const BONUS_POR_ARVORE = 15.0
const MAX_ENTULHO = 12
const PENA_POR_ENTULHO_EXCEDENTE = 20.0
const BONUS_POR_ENTULHO = 2.0

## Devolve um dicionário com:
##   nota            o que o laço Gerar-e-Testar compara
##   navegabilidade  sai junto porque é o cálculo mais caro da avaliação, e o
##                   Modo Observador o exibe sem precisar refazê-lo
##   viavel          se o candidato cumpriu todas as restrições rígidas
##   violacoes       quais restrições rígidas ele violou, por nome
##
## As duas últimas não entram na nota; servem para medir a taxa de convergência
## (Seção 4.5 do artigo) em testes/medir_convergencia.gd.
static func avaliar(m: MatrizSala) -> Dictionary:
	var nota = 0.0
	var violacoes: Array[String] = []

	var cobertura_min: float = Biomas.parametro(m.bioma, "COBERTURA_MINIMA", COBERTURA_MINIMA)
	var bonus_arvore: float = Biomas.parametro(m.bioma, "BONUS_POR_ARVORE", BONUS_POR_ARVORE)

	# Rígida: saídas e cobertura.
	var nav = Navegabilidade.validar(m)
	var pena_portas := 0.0
	var pena_cobertura := 0.0
	if not nav["portas_ok"]:
		pena_portas = PENA_SAIDA_INALCANCAVEL
		nota -= pena_portas
		violacoes.append("saida_inalcancavel")
	elif nav["cobertura"] < cobertura_min:
		pena_cobertura = (cobertura_min - nav["cobertura"]) * PENA_POR_PONTO_DE_COBERTURA
		nota -= pena_cobertura
		violacoes.append("cobertura_baixa")

	# Os limites de população são densidades e acompanham a área que a forma
	# deixa jogável. Com contagens fixas, "no mínimo 3 árvores" reprovava 73% das
	# salas em cruz, que têm só 42% da área e onde mal cabem duas. No retângulo
	# a fração é 1. Os limites base vêm do bioma: no cerrado se quer uma
	# clareira quase sem árvore, e o mínimo padrão a reprovaria.
	var fracao := Formas.fracao_jogavel(m.forma, m.width, m.height)
	var base_min: int = Biomas.parametro(m.bioma, "MIN_ARVORES", MIN_ARVORES)
	var base_max: int = Biomas.parametro(m.bioma, "MAX_ARVORES", MAX_ARVORES)
	var base_entulho: int = Biomas.parametro(m.bioma, "MAX_ENTULHO", MAX_ENTULHO)
	var min_arvores: int = max(1, int(round(base_min * fracao)))
	var max_arvores: int = max(min_arvores, int(round(base_max * fracao)))
	var max_entulho: int = int(round(base_entulho * fracao))

	# Contagem dos objetos, e a rígida do entulho isolado.
	var qtd_arvores = 0
	var qtd_entulho = 0
	var qtd_entulho_isolado = 0
	var entulho_isolado := false
	for x in range(m.width):
		for y in range(m.height):
			if m.grid_topo[x][y] == MatrizSala.ARVORE:
				qtd_arvores += 1
			if m.grid_topo[x][y] in MatrizSala.ENTULHO:
				qtd_entulho += 1
				if m.grid[x][y] == MatrizSala.TERRA and not m.tem_grama_por_perto(x, y):
					nota -= PENA_ENTULHO_ISOLADO
					qtd_entulho_isolado += 1
					entulho_isolado = true
	if entulho_isolado:
		violacoes.append("entulho_isolado")
	var pena_entulho_isolado: float = float(qtd_entulho_isolado) * PENA_ENTULHO_ISOLADO

	# Árvores: rígida abaixo do mínimo, flexível acima do teto, bônus no meio.
	var parcela_arvores := 0.0
	if qtd_arvores < min_arvores:
		parcela_arvores = -PENA_POUCAS_ARVORES
		nota -= PENA_POUCAS_ARVORES
		violacoes.append("poucas_arvores")
	elif qtd_arvores > max_arvores:
		parcela_arvores = -float(qtd_arvores - max_arvores) * PENA_POR_ARVORE_EXCEDENTE
		nota -= (qtd_arvores - max_arvores) * PENA_POR_ARVORE_EXCEDENTE
	else:
		parcela_arvores = float(qtd_arvores) * bonus_arvore
		nota += qtd_arvores * bonus_arvore

	# Entulho: flexível dos dois lados.
	var parcela_entulho := 0.0
	if qtd_entulho > max_entulho:
		parcela_entulho = -float(qtd_entulho - max_entulho) * PENA_POR_ENTULHO_EXCEDENTE
		nota -= (qtd_entulho - max_entulho) * PENA_POR_ENTULHO_EXCEDENTE
	else:
		parcela_entulho = float(qtd_entulho) * BONUS_POR_ENTULHO
		nota += qtd_entulho * BONUS_POR_ENTULHO

	return {
		"nota": nota,
		"navegabilidade": nav,
		"viavel": violacoes.is_empty(),
		"violacoes": violacoes,
		"detalhes": {
			"arvores": qtd_arvores,
			"min_arvores": min_arvores,
			"max_arvores": max_arvores,
			"entulho": qtd_entulho,
			"max_entulho": max_entulho,
			"parcela_arvores": parcela_arvores,
			"parcela_entulho": parcela_entulho,
			"pena_portas": pena_portas,
			"pena_cobertura": pena_cobertura,
			"qtd_entulho_isolado": qtd_entulho_isolado,
			"pena_entulho_isolado": pena_entulho_isolado,
			"bonus_por_arvore": bonus_arvore,
			"cobertura_min": cobertura_min,
			"fracao_forma": fracao,
		},
	}

## Monta o texto com a decomposição de F(M) que o Modo Observador exibe.
static func formatar_equacao(det: Dictionary, nota: float) -> String:
	if det.is_empty():
		return "F(M) = %.1f" % nota
	var n_arv: int = int(det.get("arvores", 0))
	var min_a: int = int(det.get("min_arvores", MIN_ARVORES))
	var max_a: int = int(det.get("max_arvores", MAX_ARVORES))
	var p_arv: float = float(det.get("parcela_arvores", 0.0))
	var w_arv: float = float(det.get("bonus_por_arvore", BONUS_POR_ARVORE))

	var txt_arv := ""
	if n_arv < min_a:
		txt_arv = "%+.1f [rígida: %d<%d árv.]" % [p_arv, n_arv, min_a]
	elif n_arv > max_a:
		txt_arv = "%+.1f [exced.: %d>%d árv.]" % [p_arv, n_arv, max_a]
	else:
		txt_arv = "%+.1f [%d×%+.0f árv.]" % [p_arv, n_arv, w_arv]

	var n_ent: int = int(det.get("entulho", 0))
	var max_e: int = int(det.get("max_entulho", MAX_ENTULHO))
	var p_ent: float = float(det.get("parcela_entulho", 0.0))
	var txt_ent := ""
	if n_ent > max_e:
		txt_ent = "%+.1f [exced.: %d>%d ent.]" % [p_ent, n_ent, max_e]
	else:
		txt_ent = "%+.1f [%d×%+.0f ent.]" % [p_ent, n_ent, BONUS_POR_ENTULHO]

	var penas_rigidas: Array[String] = []
	var p_portas: float = float(det.get("pena_portas", 0.0))
	var p_cob: float = float(det.get("pena_cobertura", 0.0))
	var p_iso: float = float(det.get("pena_entulho_isolado", 0.0))
	var n_iso: int = int(det.get("qtd_entulho_isolado", 0))
	if p_portas > 0.0:
		penas_rigidas.append("-%.0f [porta trancada]" % p_portas)
	if p_cob > 0.0:
		penas_rigidas.append("-%.1f [cobertura]" % p_cob)
	if p_iso > 0.0:
		penas_rigidas.append("-%.0f [%d ent. isol.]" % [p_iso, n_iso])

	var sufixo_rigidas := ("  " + "  ".join(penas_rigidas)) if not penas_rigidas.is_empty() else "  -0.0 [rígidas]"
	return "F(M) = %s  %s%s  =  %.1f" % [txt_arv, txt_ent, sufixo_rigidas, nota]


