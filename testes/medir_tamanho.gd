extends SceneTree

# Mede como o tempo de geração cresce com o tamanho da sala (pedido na banca:
# "se dobrar as dimensões, o tempo quadruplica?").
#
# A sala do jogo tem 40x25 células. Aqui a mesma sala (clareira, retângulo,
# quatro saídas, 15 candidatos) é gerada em seis tamanhos, de metade a quatro
# vezes cada dimensão, e o tempo é comparado com a área. Cada etapa do gerador
# (o ruído, a vegetação, a busca em largura da navegabilidade e a contagem da
# aptidão) percorre a grade célula a célula, então a expectativa é que o tempo
# cresça com a área, e não com o lado: dobrar as duas dimensões deve
# quadruplicar o tempo.
#
# Só o tempo importa aqui. Os limites de árvores e pedras da aptidão foram
# pensados para 40x25, então a nota de uma sala maior não é comparável.
#
# Não é um teste: imprime o relatório e o grava em resultado_tamanho.txt.
#
# Como rodar:
#   godot --headless --path . -s res://testes/medir_tamanho.gd

const SAIDA = "res://testes/resultado_tamanho.txt"
const BASE := Vector2i(40, 25)
const FATORES := [0.5, 1.0, 1.5, 2.0, 3.0, 4.0]
const SALAS := 30
const PORTAS := {"N": true, "S": true, "E": true, "W": true}

func _initialize():
	var k := PCGCore.total_candidatos()
	var r: Array[String] = []
	r.append("TEMPO DE GERAÇÃO CONFORME O TAMANHO DA SALA")
	r.append("")
	r.append("%d salas por tamanho, %d candidatos cada (clareira, retângulo, quatro saídas)" % [SALAS, k])
	r.append("")
	r.append("  tamanho   células   área/base   tempo médio   desvio   tempo/área-base   µs por célula")
	var linhas := []
	var base_ms := 0.0
	for f in FATORES:
		var w: int = int(round(BASE.x * f))
		var h: int = int(round(BASE.y * f))
		var tempos: Array[float] = []
		for s in range(SALAS):
			seed(9000 + s)
			var t0 := Time.get_ticks_usec()
			var pcg := PCGCore.new(w, h, PORTAS, false, Formas.RETANGULO, Biomas.BASE)
			for i in range(k):
				pcg.gerar_e_avaliar_candidato()
			tempos.append((Time.get_ticks_usec() - t0) / 1000.0)
		if f == 1.0:
			base_ms = _media(tempos)
		linhas.append([w, h, tempos])
	for l in linhas:
		var w: int = l[0]
		var h: int = l[1]
		var media := _media(l[2])
		var area := float(w * h) / float(BASE.x * BASE.y)
		r.append("  %3dx%-3d   %6d   %8.2fx   %8.1f ms   %5.1f   %13.2fx   %8.2f" % [
			w, h, w * h, area, media, _desvio(l[2]), media / base_ms,
			1000.0 * media / (w * h * k)])
	r.append("")
	r.append("tempo/área-base: quantas vezes mais lento que a sala 40x25. Se o tempo")
	r.append("cresce com a área, essa coluna acompanha a coluna área/base, e o custo por")
	r.append("célula (última coluna) fica parecido em todos os tamanhos.")

	var texto := "\n".join(r)
	print(texto)
	var arq := FileAccess.open(SAIDA, FileAccess.WRITE)
	arq.store_string(texto + "\n")
	arq.close()
	quit()

func _media(v: Array) -> float:
	var t := 0.0
	for x in v:
		t += x
	return t / max(v.size(), 1)

func _desvio(v: Array) -> float:
	if v.size() < 2:
		return 0.0
	var m := _media(v)
	var q := 0.0
	for x in v:
		q += (x - m) * (x - m)
	return sqrt(q / (v.size() - 1))
