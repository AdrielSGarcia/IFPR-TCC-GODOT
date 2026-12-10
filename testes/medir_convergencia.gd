extends SceneTree

# Mede a taxa de convergência do gerador (Seção 4.4 do artigo): quantos
# candidatos do Terreno cumprem todas as restrições rígidas da Aptidao e, nos
# que falham, qual restrição foi violada. Daí saem:
#
#   taxa de aprovação   proporção de candidatos viáveis (p)
#   convergência        proporção de salas cujo candidato retido é viável,
#                       com o orçamento de CANDIDATOS_PADRAO candidatos
#
# Como os candidatos são independentes, a medição é comparada com a previsão
# 1 - (1 - p)^k, a chance de ao menos um entre k ser viável. Não é um teste:
# imprime o relatório e o grava em resultado_convergencia.txt. Com as sementes
# fixas, o resultado só muda se o gerador mudar.
#
# Como rodar:
#   godot --headless --path . -s res://testes/medir_convergencia.gd

const SALAS = 400
const SAIDA = "res://testes/resultado_convergencia.txt"
const PORTAS = [
	{"N": true, "S": true, "E": false, "W": false},
	{"N": false, "S": true, "E": true, "W": true},
	{"N": true, "S": false, "E": true, "W": false},
	{"N": true, "S": true, "E": true, "W": true},
]
const ORCAMENTOS = [1, 2, 3, 5, 10, 15]

func _initialize():
	var k: int = PCGCore.CANDIDATOS_PADRAO
	var candidatos := 0
	var viaveis := 0
	var violacoes := {}
	var salas_convergiram := 0
	var primeiro_viavel: Array[int] = []   # índice (1..k) do 1º viável, ou 0
	var por_portas := {}                   # n.º de saídas -> [viáveis, candidatos]
	var t0 := Time.get_ticks_usec()

	for s in range(SALAS):
		var portas = PORTAS[s % PORTAS.size()]
		var n_saidas := 0
		for d in portas:
			if portas[d]:
				n_saidas += 1
		if not por_portas.has(n_saidas):
			por_portas[n_saidas] = [0, 0]

		seed(7000 + s)
		var pcg := PCGCore.new(40, 25, portas)
		# A mesma seleção de PCGCore.generate(), candidato a candidato.
		var melhor_nota = -INF
		var melhor_viavel := false
		var primeiro := 0
		for i in range(k):
			var c = pcg.gerar_e_avaliar_candidato()
			candidatos += 1
			por_portas[n_saidas][1] += 1
			if c["viavel"]:
				viaveis += 1
				por_portas[n_saidas][0] += 1
				if primeiro == 0:
					primeiro = i + 1
			for v in c["violacoes"]:
				violacoes[v] = violacoes.get(v, 0) + 1
			if c["fitness"] > melhor_nota:
				melhor_nota = c["fitness"]
				melhor_viavel = c["viavel"]
		primeiro_viavel.append(primeiro)
		if melhor_viavel:
			salas_convergiram += 1

	var segundos := (Time.get_ticks_usec() - t0) / 1000000.0
	var p := float(viaveis) / candidatos
	var ic := _wilson(viaveis, candidatos)

	var r: Array[String] = []
	r.append("TAXA DE CONVERGÊNCIA DO GERADOR")
	r.append("%d salas x %d candidatos = %d candidatos avaliados (%.1f s)" % [SALAS, k, candidatos, segundos])
	r.append("")
	r.append("Taxa de aprovação por candidato")
	r.append("  viáveis: %d de %d  =  %.1f%%   (IC 95%%: %.1f%% a %.1f%%)" % [
		viaveis, candidatos, p * 100.0, ic.x * 100.0, ic.y * 100.0])
	r.append("")
	r.append("Restrições rígidas violadas (um candidato pode violar mais de uma)")
	var nomes := violacoes.keys()
	nomes.sort_custom(func(a, b): return violacoes[a] > violacoes[b])
	if nomes.is_empty():
		r.append("  nenhuma")
	for v in nomes:
		r.append("  %-20s %5d candidatos  (%.1f%%)" % [v, violacoes[v], 100.0 * violacoes[v] / candidatos])
	r.append("")
	r.append("Convergência por sala, com o orçamento de %d candidatos" % k)
	var ic_sala := _wilson(salas_convergiram, SALAS)
	r.append("  candidato retido viável: %d de %d salas  =  %.2f%%   (IC 95%%: %.2f%% a %.2f%%)" % [
		salas_convergiram, SALAS, 100.0 * salas_convergiram / SALAS, ic_sala.x * 100.0, ic_sala.y * 100.0])
	var soma := 0
	var com_viavel := 0
	var pior := 0
	for i in primeiro_viavel:
		if i > 0:
			soma += i
			com_viavel += 1
			pior = max(pior, i)
	if com_viavel > 0:
		r.append("  candidatos até o 1º viável: média %.2f, pior caso %d" % [float(soma) / com_viavel, pior])
	r.append("")
	r.append("Convergência em função do orçamento: medida x prevista por 1 - (1 - p)^k")
	r.append("    k   medida    prevista")
	for orc in ORCAMENTOS:
		if orc > k:
			continue
		var ok := 0
		for i in primeiro_viavel:
			if i > 0 and i <= orc:
				ok += 1
		r.append("  %3d   %6.2f%%   %6.2f%%" % [orc, 100.0 * ok / SALAS, 100.0 * (1.0 - pow(1.0 - p, orc))])
	r.append("")
	r.append("Taxa de aprovação por número de saídas da sala")
	var chaves := por_portas.keys()
	chaves.sort()
	for n in chaves:
		var vc = por_portas[n]
		r.append("  %d saídas: %.1f%%  (%d de %d)" % [n, 100.0 * vc[0] / vc[1], vc[0], vc[1]])

	var texto := "\n".join(r)
	print(texto)
	var f := FileAccess.open(SAIDA, FileAccess.WRITE)
	f.store_string(texto + "\n")
	f.close()
	quit(0)

## Intervalo de confiança de Wilson (95%) para uma proporção. Mais confiável
## que a aproximação normal perto de 0 ou de 1, como numa taxa de convergência.
func _wilson(sucessos: int, n: int) -> Vector2:
	if n == 0:
		return Vector2.ZERO
	var z := 1.96
	var ph := float(sucessos) / n
	var den := 1.0 + z * z / n
	var centro := (ph + z * z / (2.0 * n)) / den
	var margem := z * sqrt(ph * (1.0 - ph) / n + z * z / (4.0 * n * n)) / den
	return Vector2(max(0.0, centro - margem), min(1.0, centro + margem))
