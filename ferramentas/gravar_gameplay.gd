extends SceneTree

# Grava uma partida de verdade no Modo Jogo, para o GIF da apresentação. Um
# "piloto" aperta as mesmas ações que o teclado (left/right/up/down, atacar,
# interagir) e se guia pelo A* da própria sala, então a raposa contorna as
# árvores como um jogador faria:
#
#   godot --path . --resolution 1280x720 --write-movie /tmp/gameplay.avi \
#         --fixed-fps 30 -s res://ferramentas/gravar_gameplay.gd
#
# O roteiro: sai da entrada pela saída que leva mais fundo; em cada sala pega a
# arma do chão (se houver), enfrenta os inimigos um a um e segue para a saída
# mais funda. Para depois de limpar SALAS_JOGADAS salas com inimigos.
# Os instantes de cada passo saem no terminal, para recortar o GIF.

const FPS = 30
const SEMENTE = 31
const DURACAO_MAX = 120.0
const SALAS_JOGADAS = 3
const ALCANCE_GOLPE = 26.0 # um pouco menos que o alcance da arma inicial
const ACOES = ["left", "right", "up", "down"]

var _raiz: Node
var _quadro := 0
var _iniciou := false
var _salas_limpas := 0
var _sala_id := -1
var _pegou_arma := false
var _rota := PackedVector2Array()
var _alvo_rota := Vector2.INF
var _recalculo := 0.0
var _golpe_solto := true
var _interagir_solto := true
var _fim := -1.0
var _ultima_marca := ""

func _initialize():
	seed(SEMENTE)
	_raiz = load("res://main.tscn").instantiate()
	_raiz.quantidade_salas = 8
	get_root().add_child(_raiz)

func _segundos() -> float:
	return _quadro / float(FPS)

func _marca(texto: String):
	if texto == _ultima_marca:
		return
	_ultima_marca = texto
	print("[%6.1f s] %s" % [_segundos(), texto])

func _soltar_tudo():
	for a in ACOES + ["atacar", "interagir"]:
		Input.action_release(a)

# Aperta as setas na direção de `dir`, como um controle analógico.
func _andar(dir: Vector2):
	var d := dir.normalized() if dir.length() > 0.01 else Vector2.ZERO
	_apertar("right", max(0.0, d.x))
	_apertar("left", max(0.0, -d.x))
	_apertar("down", max(0.0, d.y))
	_apertar("up", max(0.0, -d.y))

func _apertar(acao: String, forca: float):
	if forca > 0.05:
		Input.action_press(acao, forca)
	else:
		Input.action_release(acao)

# Toque rápido: aperta num quadro e solta no seguinte, para o just_pressed.
func _tocar(acao: String, solto: bool) -> bool:
	if solto:
		Input.action_press(acao)
		return false
	Input.action_release(acao)
	return true

# Caminha até `destino` pela rota do A* da sala (refeita a cada 0,25 s).
func _ir_para(destino: Vector2):
	var jogador: Node2D = _raiz.mapa.player_instance
	var pos := jogador.position
	_recalculo -= 1.0 / FPS
	if _recalculo <= 0.0 or destino.distance_to(_alvo_rota) > 12.0 or _rota.size() < 2:
		_rota = Navegabilidade.calcular_rota_astar(_raiz.mapa.astar_terrestre, pos, destino)
		_alvo_rota = destino
		_recalculo = 0.25
	while _rota.size() >= 2 and pos.distance_to(_rota[1]) < 5.0:
		_rota.remove_at(0)
	if _rota.size() >= 2:
		_andar(_rota[1] - pos)
	else:
		_andar(destino - pos)

func _vivos(lista: Array) -> Array:
	return lista.filter(func(n): return is_instance_valid(n) and not n.get("morrendo"))

func _mais_perto(lista: Array, pos: Vector2) -> Node2D:
	var melhor: Node2D = null
	for n in lista:
		if melhor == null or pos.distance_to(n.position) < pos.distance_to(melhor.position):
			melhor = n
	return melhor

# A saída que leva a uma sala mais funda (como faria quem quer chegar ao chefe).
func _saida_mais_funda() -> Node2D:
	var sala = _raiz.sala_atual
	for s in _raiz.mapa._saidas_instanciadas:
		if not is_instance_valid(s) or s.direcao == "FIM":
			continue
		var viz = _raiz.grafo.get_sala_vizinha(sala, s.direcao)
		if viz and viz.profundidade > sala.profundidade:
			return s
	return null

func _process(_delta: float) -> bool:
	_quadro += 1
	if _segundos() > DURACAO_MAX:
		_marca("tempo máximo")
		return true
	if _fim > 0.0:
		_soltar_tudo()
		return _segundos() >= _fim

	if not _iniciou:
		if _quadro == 20:
			for n in _raiz.get_children():
				if n is MenuInicial:
					n._selecao = 0
					n._confirmar()
			_iniciou = true
			_marca("menu: Modo Jogo")
		return false
	if not _raiz._em_partida or _raiz._ocupado or _raiz.mapa.player_instance == null:
		_soltar_tudo()
		return false

	var sala = _raiz.sala_atual
	if sala.id != _sala_id:
		_sala_id = sala.id
		_pegou_arma = false
		_rota = PackedVector2Array()
		_marca("sala %d (profundidade %d)" % [sala.id, sala.profundidade])

	var jogador: Node2D = _raiz.mapa.player_instance
	var pos := jogador.position
	var ent = _raiz.mapa.entidades

	# 1. A arma do chão, antes da briga.
	var armas := _vivos(ent._armas)
	if not _pegou_arma and not armas.is_empty():
		var arma := _mais_perto(armas, pos)
		if pos.distance_to(arma.position) < 12.0:
			_andar(Vector2.ZERO)
			_interagir_solto = _tocar("interagir", _interagir_solto)
			if _interagir_solto:
				_pegou_arma = true
				_marca("pegou a arma")
		else:
			_ir_para(arma.position)
			_marca("indo pegar a arma")
		return false

	# 2. Os inimigos, o mais perto primeiro.
	var inimigos := _vivos(ent._inimigos)
	if not inimigos.is_empty():
		var alvo := _mais_perto(inimigos, pos)
		var d := pos.distance_to(alvo.position)
		if d < ALCANCE_GOLPE:
			# Encosta de leve na direção do alvo, para o golpe sair virado para ele.
			_andar((alvo.position - pos) * 0.3)
			_golpe_solto = _tocar("atacar", _golpe_solto)
		else:
			_ir_para(alvo.position)
		_marca("enfrentando %d inimigo(s)" % inimigos.size())
		return false

	if sala.profundidade > 0 and _ultima_marca.begins_with("enfrentando"):
		_salas_limpas += 1
		_marca("sala limpa (%d)" % _salas_limpas)
		if _salas_limpas >= SALAS_JOGADAS:
			_fim = _segundos() + 1.5
			return false

	# 3. A saída mais funda.
	var saida := _saida_mais_funda()
	if saida == null:
		_marca("sem saída mais funda")
		_fim = _segundos() + 1.0
		return false
	_ir_para(saida.position)
	_marca("indo para a saída %s" % saida.direcao)
	return false
