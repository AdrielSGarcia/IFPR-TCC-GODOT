extends SceneTree

# Exporta uma masmorra gerada pelo GrafoSalas para JSON, na ordem em que as
# salas foram criadas, para desenhar a animação da geração dos slides:
#   godot --headless --path . -s res://ferramentas/exportar_masmorra.gd
# Depois: python3 ferramentas/gif_masmorra.py

const SAIDA = "res://Latex/slides/img/masmorra.json"
const SEMENTE = 7
const SALAS = 14 # o padrão do Main (quantidade_salas)

func _initialize():
	seed(SEMENTE)
	var g := GrafoSalas.new()
	g.gerar_layout_masmorra(SALAS)
	var salas := []
	for s in g.lista_salas:
		salas.append({
			"id": s.id, "x": s.coord_grid.x, "y": s.coord_grid.y, "ramo": s.ramo,
			"portas": s.portas, "profundidade": s.profundidade, "final": s.eh_final,
			"conexoes": g.contar_conexoes(s),
		})
	var f := FileAccess.open(SAIDA, FileAccess.WRITE)
	f.store_string(JSON.stringify({"semente": SEMENTE, "salas": salas}, " "))
	f.close()
	print("masmorra com %d salas, profundidade máxima %d" % [salas.size(), g.profundidade_maxima()])
	quit()
