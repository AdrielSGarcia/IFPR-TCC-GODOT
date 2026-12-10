extends SceneTree

# Mede os números citados no artigo que não saem do medir_convergencia.gd:
#
#   masmorra        tempo para montar o grafo, salas alcançadas pela busca em
#                   largura e quantidade de salas finais
#   navegabilidade  saídas inalcançáveis e área acessível de cada sala, nas
#                   salas de todas as masmorras (com seus biomas e formatos)
#   entidades       inimigos, frascos e armas planejados como no jogo, e
#                   quantos deles caíram sob a copa de uma árvore
#   tempo           geração dos 15 candidatos de cada sala e, em separado, o
#                   custo de construir um candidato e o de dar a nota a ele
#   armas           pares em que uma arma é melhor ou igual a outra em todos
#                   os atributos (dano, alcance, recarga menor, largura)
#   variedade       quanto duas salas de sementes diferentes diferem, célula a
#                   célula (chão ou objeto diferente conta como diferente)
#
# Não é um teste: imprime o relatório e o grava em resultado_artigo.txt. Com as
# sementes fixas, o resultado só muda se o gerador mudar.
#
# Como rodar:
#   godot --headless --path . -s res://testes/medir_artigo.gd

const MASMORRAS = 25
const SALAS_VARIEDADE = 100
const SAIDA = "res://testes/resultado_artigo.txt"

# Cópia dos valores de GeradorMapa. Ele não pode ser criado aqui porque depende
# do autoload Efeitos, que não existe quando o script roda pela linha de
# comando. Se mudar lá, mude aqui.
const W = 40
const H = 25
const QUANTIDADE_SALAS = 14
const INIMIGOS_POR_PROFUNDIDADE = 1
const INIMIGOS_MAXIMO = 5
const ITENS_POR_SALA = 1
const ARMAS_POR_SALA = 1
const PROFUNDIDADE_MINIMA_DE_ARMA = 1
const OFFSET_ENTRADA = {
	"N": Vector2i(0, 3), "S": Vector2i(0, -3),
	"E": Vector2i(-3, 0), "W": Vector2i(3, 0)
}

func _initialize():
	var w: int = W
	var h: int = H

	var salas := 0
	var salas_finais_erradas := 0
	var salas_fora_da_busca := 0
	var saidas_trancadas := 0
	var cobertura_min := 100.0
	var entidades := 0
	var sob_copa := 0
	var ms_grafo := 0.0
	var ms_salas: Array[float] = []

	for n in range(MASMORRAS):
		seed(9000 + n)
		var grafo := GrafoSalas.new()
		var t0 := Time.get_ticks_usec()
		grafo.gerar_layout_masmorra(QUANTIDADE_SALAS)
		ms_grafo += (Time.get_ticks_usec() - t0) / 1000.0

		var finais := 0
		for sala in grafo.lista_salas:
			if sala.profundidade < 0:
				salas_fora_da_busca += 1
			if sala == grafo.sala_final:
				finais += 1
		if finais != 1:
			salas_finais_erradas += 1

		for sala in grafo.lista_salas:
			salas += 1
			t0 = Time.get_ticks_usec()
			sala.dados_mapa = PCGCore.new(w, h, sala.portas, false, sala.forma, sala.bioma).generate()
			ms_salas.append((Time.get_ticks_usec() - t0) / 1000.0)

			var m := MatrizSala.de_dados(w, h, sala.portas, sala.dados_mapa)
			m.forma = sala.forma
			m.bioma = sala.bioma
			var nav := Navegabilidade.validar(m)
			if not nav["portas_ok"]:
				saidas_trancadas += 1
			cobertura_min = min(cobertura_min, nav["cobertura"])

			var entrada := _entrada(grafo, sala, w, h)
			var inimigos := Planejamento.planejar_inimigos(m, _inimigos(sala), entrada, sala.profundidade)
			var q_itens: int = ITENS_POR_SALA if _inimigos(sala) > 0 else 0
			var itens := Planejamento.planejar_itens(m, q_itens, entrada, inimigos, sala.profundidade)
			var ocupadas: Array = inimigos + itens
			var armas := Planejamento.planejar_armas(m, (ARMAS_POR_SALA if sala.profundidade >= PROFUNDIDADE_MINIMA_DE_ARMA else 0), entrada, ocupadas, sala.profundidade)
			for e in inimigos + itens + armas:
				entidades += 1
				if m.celula_sob_decoracao(e["pos"].x, e["pos"].y):
					sob_copa += 1

	var variedade := _variedade(w, h)
	var dominadas := _armas_dominadas()
	var etapas := _tempo_por_etapa(w, h)

	ms_salas.sort()
	var media := 0.0
	for t in ms_salas:
		media += t
	media /= ms_salas.size()

	var r: Array[String] = []
	r.append("NÚMEROS DO ARTIGO")
	r.append("")
	r.append("Masmorra (%d masmorras de %d salas)" % [MASMORRAS, QUANTIDADE_SALAS])
	r.append("  tempo para montar o grafo: %.2f ms em média" % [ms_grafo / MASMORRAS])
	r.append("  salas fora da busca em largura: %d" % salas_fora_da_busca)
	r.append("  masmorras sem exatamente uma sala final: %d" % salas_finais_erradas)
	r.append("")
	r.append("Navegabilidade (%d salas, biomas e formatos da própria masmorra)" % salas)
	r.append("  salas com saída inalcançável: %d" % saidas_trancadas)
	r.append("  menor área acessível: %.1f%%" % cobertura_min)
	r.append("")
	r.append("Tempo de geração de uma sala (15 candidatos, sem o desenho)")
	r.append("  média %.1f ms, mediana %.1f ms, pior caso %.1f ms" % [media, ms_salas[ms_salas.size() / 2], ms_salas[-1]])
	r.append("")
	r.append("Por candidato (%d candidatos de salas retangulares da clareira)" % etapas["n"])
	r.append("  construir (Terreno.gerar): %.2f ms" % etapas["terreno"])
	r.append("  dar a nota (Aptidao.avaliar, com a busca em largura): %.2f ms" % etapas["nota"])
	r.append("")
	r.append("Entidades")
	r.append("  planejadas: %d, sob a copa: %d" % [entidades, sob_copa])
	r.append("")
	r.append("Armas (%d perfis, %d pares ordenados)" % [Perfis.TIPOS_ARMA.size(), Perfis.TIPOS_ARMA.size() * (Perfis.TIPOS_ARMA.size() - 1)])
	r.append("  pares em que uma domina a outra: %d %s" % [dominadas.size(), str(dominadas) if dominadas.size() > 0 else ""])
	r.append("")
	r.append("Variedade (%d salas retangulares da clareira, %d pares)" % [SALAS_VARIEDADE, variedade["pares"]])
	r.append("  células diferentes por par: média %.1f%%, menor %.1f%%" % [variedade["media"], variedade["menor"]])
	r.append("  pares idênticos: %d" % variedade["identicos"])

	var texto := "\n".join(r)
	print(texto)
	var f := FileAccess.open(SAIDA, FileAccess.WRITE)
	f.store_string(texto + "\n")
	f.close()
	quit()

# A entrada é a saída que leva de volta para a sala mais perto do começo,
# como quando o jogador chega andando. Na primeira sala, o centro.
func _entrada(grafo: GrafoSalas, sala, w: int, h: int) -> Vector2i:
	var posicoes: Dictionary = sala.dados_mapa["posicoes_portas"]
	for d in sala.portas:
		if not sala.portas[d]:
			continue
		var viz = grafo.get_sala_vizinha(sala, d)
		if viz != null and viz.profundidade == sala.profundidade - 1 and posicoes.has(d):
			return posicoes[d] + OFFSET_ENTRADA[d]
	return Vector2i(w / 2, h / 2)

func _inimigos(sala) -> int:
	if sala.profundidade <= 0:
		return 0
	return min(sala.profundidade * INIMIGOS_POR_PROFUNDIDADE, INIMIGOS_MAXIMO)

# Uma arma domina outra se não perde em nenhum atributo e ganha em pelo menos um.
func _armas_dominadas() -> Array:
	var tipos := Perfis.TIPOS_ARMA.keys()
	var achados := []
	for a in tipos:
		for b in tipos:
			if a == b:
				continue
			var pa = Perfis.TIPOS_ARMA[a]
			var pb = Perfis.TIPOS_ARMA[b]
			var nao_perde: bool = pa["dano"] >= pb["dano"] and pa["alcance"] >= pb["alcance"] \
				and pa["recarga"] <= pb["recarga"] and pa["largura"] >= pb["largura"]
			var ganha: bool = pa["dano"] > pb["dano"] or pa["alcance"] > pb["alcance"] \
				or pa["recarga"] < pb["recarga"] or pa["largura"] > pb["largura"]
			if nao_perde and ganha:
				achados.append("%s > %s" % [a, b])
	return achados

func _tempo_por_etapa(w: int, h: int) -> Dictionary:
	var portas := {"N": true, "S": true, "E": true, "W": true}
	var terreno := 0
	var nota := 0
	var n := 0
	for s in range(100):
		seed(5000 + s)
		var pcg := PCGCore.new(w, h, portas)
		for i in range(PCGCore.CANDIDATOS_PADRAO):
			var t0 := Time.get_ticks_usec()
			Terreno.gerar(pcg.matriz)
			var t1 := Time.get_ticks_usec()
			Aptidao.avaliar(pcg.matriz)
			nota += Time.get_ticks_usec() - t1
			terreno += t1 - t0
			n += 1
	return {"n": n, "terreno": terreno / 1000.0 / n, "nota": nota / 1000.0 / n}

func _variedade(w: int, h: int) -> Dictionary:
	var portas := {"N": true, "S": true, "E": true, "W": true}
	var salas: Array = []
	for s in range(SALAS_VARIEDADE):
		seed(5000 + s)
		salas.append(PCGCore.new(w, h, portas).generate())

	var soma := 0.0
	var menor := 100.0
	var pares := 0
	var identicos := 0
	for a in range(salas.size()):
		for b in range(a + 1, salas.size()):
			var diferentes := 0
			for x in range(w):
				for y in range(h):
					if salas[a]["matriz"][x][y] != salas[b]["matriz"][x][y] \
							or salas[a]["matriz_topo"][x][y] != salas[b]["matriz_topo"][x][y]:
						diferentes += 1
			var pct := 100.0 * diferentes / (w * h)
			soma += pct
			menor = min(menor, pct)
			pares += 1
			if diferentes == 0:
				identicos += 1
	return {"media": soma / pares, "menor": menor, "pares": pares, "identicos": identicos}
