extends SceneTree

# Captura salas do jogo com forma e bioma escolhidos, para as figuras do artigo,
# do manual e dos slides. Precisa da janela (não roda em --headless):
#   godot --path . --resolution 1280x720 -s res://ferramentas/capturar_salas.gd
# Depois: python3 ferramentas/montar_figuras_salas.py
#
# As formas usam os nomes do Formas.CANTOS_CORTADOS ("L_NE", "T_S"...). Passar
# só a família ("L", "T") não corta nada, e a sala sai retângulo: foi esse o
# erro das figuras antigas.
#
# Todas as capturas usam a mesma semente, então o terreno de fundo é parecido e
# a diferença entre as imagens é só a forma (ou só o bioma).

const SAIDA = "res://Latex/slides/img/capturas/"
const SEMENTE = 2026
const CAPTURAS = [
	["forma_retangulo", "retangulo", "clareira"],
	["forma_L_NE", "L_NE", "clareira"],
	["forma_T_S", "T_S", "clareira"],
	["forma_cruz", "cruz", "clareira"],
	["bioma_clareira", "retangulo", "clareira"],
	["bioma_outono", "retangulo", "outono"],
	["bioma_inverno", "retangulo", "inverno"],
	["bioma_seco", "retangulo", "seco"],
	["bioma_pantano", "retangulo", "pantano"],
]

var _raiz: Node
var _indice := -1
var _espera := 0

func _initialize():
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAIDA))
	seed(SEMENTE)
	_raiz = load("res://main.tscn").instantiate()
	get_root().add_child(_raiz)

func _pronta() -> bool:
	return _raiz._em_partida and not _raiz._ocupado and not _raiz.mapa.esta_gerando()

func _process(_delta: float) -> bool:
	_espera -= 1
	if _espera > 0:
		return false
	if _indice == -1:
		# Menu: modo normal (sem o Observador).
		for n in _raiz.get_children():
			if n is MenuInicial:
				n._selecao = 0
				n._confirmar()
				_indice = 0
				_espera = 60
		return false
	if not _pronta():
		return false
	if _indice >= CAPTURAS.size() * 3:
		print("capturas gravadas em ", SAIDA)
		return true

	var c = CAPTURAS[_indice / 3]
	match _indice % 3:
		0:
			# Regera a sala atual com a forma e o bioma pedidos. A profundidade 3
			# garante inimigos, item e arma na sala, como numa sala do meio do jogo.
			var sala = _raiz.sala_atual
			sala.forma = c[1]
			sala.bioma = c[2]
			sala.profundidade = 3
			seed(SEMENTE)
			_raiz._regerar_sala_atual()
			_espera = 10
		1:
			_enquadrar()
			_espera = 20 # a câmera e a luz assentarem
		2:
			var img := get_root().get_texture().get_image()
			img.save_png(ProjectSettings.globalize_path(SAIDA + c[0] + ".png"))
			print("capturada: ", c[0], " (", Formas.nome_legivel(c[1]), ", ", c[2], ")")
			_espera = 5
	_indice += 1
	return false

# A câmera do jogador mostra só um pedaço da sala; para a figura, a sala
# inteira, sem a HUD.
func _enquadrar():
	_raiz._esconder_hud(true)
	var jogador: Node2D = _raiz.mapa.player_instance
	var cam: Camera2D = jogador.get_node("Camera2D")
	var centro := Vector2(_raiz.mapa.width, _raiz.mapa.height) * 8.0
	jogador.global_position = centro
	cam.position_smoothing_enabled = false
	cam.zoom = Vector2(1.45, 1.45)
	cam.global_position = centro
	cam.force_update_scroll()
