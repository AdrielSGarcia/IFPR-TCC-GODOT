extends SceneTree

# Gera as figuras de ruído e de A* dos slides com o próprio código do jogo:
#   godot --headless --path . -s res://ferramentas/figuras_slides.gd
#
#   ruido_branco.png     um valor sorteado por célula, sem relação com o vizinho
#   ruido_simplex.png    o Simplex Noise com a frequência do Terreno (0,04)
#   ruido_limiar.png     o mesmo Simplex fatiado pelo LIMIAR_GRAMA: terra e grama
#   astar_custos.png     uma sala gerada, com o custo de cada célula para o A*
#                        e a rota entre dois cantos opostos
#
# Tudo na grade de 40 x 25 células de uma sala, ampliada sem suavizar, para
# que cada quadradinho seja uma célula de verdade.

const SAIDA = "res://Latex/slides/img/"
const ESCALA = 16
const W = 40
const H = 25

const TERRA = Color8(217, 164, 65)
const GRAMA = Color8(95, 163, 74)

func _initialize():
	seed(2026)
	_ruidos()
	_astar()
	print("figuras gravadas em ", SAIDA)
	quit()

func _salvar(img: Image, nome: String):
	img.resize(W * ESCALA, H * ESCALA, Image.INTERPOLATE_NEAREST)
	img.save_png(SAIDA + nome)

func _ruidos():
	var branco := Image.create(W, H, false, Image.FORMAT_RGB8)
	var simplex := Image.create(W, H, false, Image.FORMAT_RGB8)
	var limiar := Image.create(W, H, false, Image.FORMAT_RGB8)
	var ruido := FastNoiseLite.new()
	ruido.seed = 7
	ruido.noise_type = FastNoiseLite.TYPE_SIMPLEX
	ruido.frequency = Terreno.FREQUENCIA_TERRENO
	for x in range(W):
		for y in range(H):
			var r := randf()
			branco.set_pixel(x, y, Color(r, r, r))
			var v := ruido.get_noise_2d(x, y) # entre -1 e 1
			var c := (v + 1.0) * 0.5
			simplex.set_pixel(x, y, Color(c, c, c))
			limiar.set_pixel(x, y, GRAMA if v > Terreno.LIMIAR_GRAMA else TERRA)
	_salvar(branco, "ruido_branco_jogo.png")
	_salvar(simplex, "ruido_simplex_jogo.png")
	_salvar(limiar, "ruido_limiar_jogo.png")

func _astar():
	var portas := {"N": false, "S": false, "E": true, "W": true}
	var dados := PCGCore.new(W, H, portas).generate()
	var m := MatrizSala.de_dados(W, H, portas, dados)
	var grade := Navegabilidade.construir_astar_ponderado(m, Navegabilidade.PESO_AGUA_TERRESTRE, Vector2(1, 1))
	# Dois cantos opostos, para a rota precisar contornar os obstáculos.
	var origem := Vector2i(4, H - 4)
	var destino := Vector2i(W - 5, 3)
	var rota := grade.get_id_path(Navegabilidade.celula_caminhavel_proxima(grade, origem),
		Navegabilidade.celula_caminhavel_proxima(grade, destino))

	var img := Image.create(W, H, false, Image.FORMAT_RGB8)
	for x in range(W):
		for y in range(H):
			var p := Vector2i(x, y)
			var cor: Color
			if grade.is_point_solid(p):
				cor = Color8(55, 65, 81) # bloqueado: tronco, pedra, mato
			else:
				var peso := grade.get_point_weight_scale(p)
				if peso >= 2.0:
					cor = Color8(96, 165, 250) # água rasa, cara para quem anda
				elif peso > 1.15:
					cor = Color8(251, 191, 36) # colado a um obstáculo
				elif peso < 0.95:
					cor = TERRA # trilha de terra, a preferida
				else:
					cor = GRAMA
			img.set_pixel(x, y, cor)
	for p in rota:
		img.set_pixel(p.x, p.y, Color8(185, 28, 28))
	_salvar(img, "astar_custos.png")
	print("rota com ", rota.size(), " células")
