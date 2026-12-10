extends SceneTree

# Teste de caracterização do gerador. Confere que, com a mesma semente, saem
# as mesmas salas, a mesma linha do tempo do Modo Observador, as mesmas
# entidades e o mesmo grafo de masmorra: 40 sementes, 240 impressões digitais
# comparadas com referencia_geracao.txt. Serve para refatorar com segurança;
# foi com ele que o PCGCore virou oito módulos (outubro de 2026) sem mudar
# nenhuma sala.
#
# Regrave a referência (--gravar) só quando o comportamento mudar de propósito,
# por exemplo um peso da aptidão, uma regra de plantio ou um perfil de inimigo.
#
# Como rodar:
#   godot --headless --path . -s res://testes/caracterizacao.gd
#   godot --headless --path . -s res://testes/caracterizacao.gd -- --gravar

const REFERENCIA = "res://testes/referencia_geracao.txt"

## Configurações de saída alternadas entre as sementes, para cobrir salas com
## duas, três e quatro saídas.
const PORTAS = [
	{"N": true, "S": true, "E": false, "W": false},
	{"N": false, "S": true, "E": true, "W": true},
	{"N": true, "S": false, "E": true, "W": false},
	{"N": true, "S": true, "E": true, "W": true},
]

func _impressao(x) -> String:
	return var_to_str(x).md5_text().substr(0, 12)

func _gerar_linhas() -> Array:
	var linhas := []
	for s in range(1, 41):
		var portas = PORTAS[s % 4]

		seed(s)
		var dados = PCGCore.new(40, 25, portas).generate()
		linhas.append("%02d sala      %s" % [s, _impressao(
			[dados["matriz"], dados["matriz_topo"], dados["posicoes_portas"]])])

		var m := MatrizSala.de_dados(40, 25, portas, dados)
		linhas.append("%02d espaco    %s" % [s, _impressao([
			Navegabilidade.validar(m), Navegabilidade.mapa_de_bloqueio(m),
			Corredores.celulas_protegidas(m).keys()])])

		# O planejamento de entidades, em três profundidades.
		var entrada := Vector2i(20, 12)
		var planos := []
		for prof in [1, 3, 6]:
			var inimigos = Planejamento.planejar_inimigos(m, 5, entrada, prof)
			var itens = Planejamento.planejar_itens(m, 2, entrada, inimigos, prof)
			var armas = Planejamento.planejar_armas(m, 1, entrada, inimigos, prof)
			planos.append([inimigos, itens, armas])
		linhas.append("%02d entidades %s" % [s, _impressao(planos)])

		# Candidato com a linha do tempo gravada, como no Modo Observador.
		seed(s + 1000)
		var c = PCGCore.new(40, 25, portas, true).gerar_e_avaliar_candidato()
		linhas.append("%02d candidato %s  aptidao=%s" % [s, _impressao(
			[c["matriz"], c["matriz_topo"], c["navegabilidade"], c["eventos"]]), str(c["fitness"])])
		var meio = MatrizSala.reproduzir_eventos(c["eventos"], c["eventos"].size() / 2, 40, 25)
		linhas.append("%02d replay    %s  eventos=%d" % [s, _impressao(meio), c["eventos"].size()])

		seed(s + 2000)
		var g := GrafoSalas.new()
		g.gerar_layout_masmorra(12)
		var salas := []
		for sala in g.lista_salas:
			salas.append([sala.id, sala.coord_grid, sala.profundidade, sala.eh_final, sala.portas])
		linhas.append("%02d grafo     %s" % [s, _impressao(salas)])
	return linhas

func _initialize():
	var linhas := _gerar_linhas()
	var texto := "\n".join(linhas) + "\n"

	if "--gravar" in OS.get_cmdline_user_args():
		var f := FileAccess.open(REFERENCIA, FileAccess.WRITE)
		f.store_string(texto)
		f.close()
		print("Referência regravada: %d impressões digitais." % linhas.size())
		quit(0)
		return

	var esperado := FileAccess.get_file_as_string(REFERENCIA).split("\n", false)
	var divergencias := 0
	for i in range(linhas.size()):
		if i >= esperado.size() or linhas[i] != esperado[i]:
			divergencias += 1
			if divergencias <= 10:
				print("DIVERGE  esperado: %s" % (esperado[i] if i < esperado.size() else "(nada)"))
				print("         obtido:   %s" % linhas[i])

	if divergencias == 0:
		print("OK: %d de %d impressões digitais idênticas à referência." % [linhas.size(), linhas.size()])
	else:
		print("FALHOU: %d de %d impressões digitais divergem da referência." % [divergencias, linhas.size()])
	quit(0 if divergencias == 0 else 1)
