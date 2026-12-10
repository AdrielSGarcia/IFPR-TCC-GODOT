extends SceneTree
# Desenha a mesma sala depois de cada um dos seis passos de Terreno.gerar(),
# reconstruída pela linha do tempo de eventos do Modo Observador
# (MatrizSala.reproduzir_eventos). Gera a figura dos seis passos do artigo.
#   godot --headless --path . -s res://testes/figura_seis_passos.gd [semente]
# Saída: testes/seis_passos/passo_1..6.png

const W := 40
const H := 25
const C := 12
const PASTA := "res://testes/seis_passos"
const FASES := ["Ruído e Limiar", "Forma da Sala", "Lagos", "Trilhas de Saída",
	"Vegetação e Entulho", "Detalhes de Chão"]
const FORMA := "L_NE"

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PASTA))
	var args := OS.get_cmdline_user_args()
	var semente := int(args[0]) if args.size() > 0 else -1
	var portas := { "N": true, "S": true, "E": false, "W": true }
	# Procura a primeira semente em que todas as fases aparecem e o mapa é viável.
	var s := semente if semente >= 0 else 7000
	while true:
		seed(s)
		var core := PCGCore.new(W, H, portas, true, FORMA, Biomas.BASE)
		Corredores.calcular_celulas_de_porta(core.matriz)
		var r := core.gerar_e_avaliar_candidato()
		var ev: Array = r["eventos"]
		var fim := {}
		for i in range(ev.size()):
			fim[ev[i]["fase"]] = i + 1
		var completo := true
		for f in FASES:
			if not fim.has(f):
				completo = false
		# O lago precisa ficar longe do canto recortado, senão os dois se fundem.
		var corte: Rect2i = Formas.cortes(FORMA, W, H)[0].grow(2)
		var celulas_lago := 0
		for e in ev:
			if e["fase"] == "Lagos":
				for c in e["celulas"]:
					celulas_lago += 1
					if corte.has_point(c["pos"]):
						completo = false
		if celulas_lago < 25:
			completo = false
		if (completo and r["viavel"]) or semente >= 0:
			var n := 0
			for f in FASES:
				n += 1
				var q: int = fim.get(f, 0)
				var est := MatrizSala.reproduzir_eventos(ev, q, W, H)
				_desenhar(est["matriz"], est["matriz_topo"], n >= 2).save_png(
					ProjectSettings.globalize_path("%s/passo_%d.png" % [PASTA, n]))
			print("semente %d  nota %.1f  eventos %d" % [s, r["fitness"], ev.size()])
			break
		s += 1
	quit()

func _desenhar(g: Array, t: Array, com_corte: bool) -> Image:
	var corte: Rect2i = Formas.cortes(FORMA, W, H)[0]
	var img := Image.create(W * C, H * C, false, Image.FORMAT_RGB8)
	for x in range(W):
		for y in range(H):
			var cor := Color("#16241a")
			match g[x][y]:
				MatrizSala.TERRA: cor = Color("#c49a5a")
				MatrizSala.GRAMA: cor = Color("#6fae48")
				MatrizSala.MATO: cor = Color("#3d7fc4")
			if (x < 2 or y < 2 or x >= W - 2 or y >= H - 2) and g[x][y] == MatrizSala.GRAMA:
				cor = Color("#16241a")
			if com_corte and corte.has_point(Vector2i(x, y)):
				cor = Color("#16241a")
			img.fill_rect(Rect2i(x * C, y * C, C, C), cor)
	for x in range(W):
		for y in range(H):
			var v = t[x][y]
			if v == MatrizSala.ARVORE:
				img.fill_rect(Rect2i(x * C + 2, y * C, C * 4 - 4, C * 4), Color("#1d4a1b"))
				img.fill_rect(Rect2i(x * C, y * C + 4, C * 4, C * 3), Color("#1d4a1b"))
				img.fill_rect(Rect2i(x * C + C + 4, y * C + C * 4, C, C * 2 - 2), Color("#5b3a1e"))
			elif v in MatrizSala.ENTULHO:
				var pedra: bool = v in [MatrizSala.PEDRA_A, MatrizSala.PEDRA_B]
				img.fill_rect(Rect2i(x * C + 1, y * C + 1, C * 2 - 2, C * 2 - 2), Color("#9a9a9a") if pedra else Color("#2e7a2a"))
			elif v == MatrizSala.FOLHAS_NO_CHAO:
				img.fill_rect(Rect2i(x * C + 3, y * C + 3, C - 6, C - 6), Color("#f2e27a"))
	return img
