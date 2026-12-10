extends SceneTree

# Grava uma sessão do Modo Observador para os GIFs da apresentação. Usa o
# Movie Maker da Godot, que grava quadro a quadro em tempo fixo, então a
# gravação sai igual em qualquer máquina:
#
#   godot --path . --resolution 1280x720 --write-movie /tmp/demo.avi \
#         --fixed-fps 30 -s res://ferramentas/gravar_demo.gd
#
# A sessão: abre o Modo Observador, passa rápido (Enter) pelas duas primeiras
# salas e observa por inteiro a terceira, que tem inimigos, item e arma:
# a disputa, a construção e as entidades. Depois aproxima a raposa de um
# inimigo e liga as rotas do A* (F2) enquanto ele a persegue.
# Os instantes de cada passo saem no terminal, para recortar os GIFs depois.

const FPS = 30
const DURACAO_MAX = 300.0 # segundos de gravação
const SALA_OBSERVADA = 3 # as anteriores passam rápido

var _raiz: Node
var _quadro := 0
var _etapa := 0
var _espera := 0.0
var _sala := 1
var _deu_play := false # a construção (etapa 2) começa pausada em cada sala
var _fim_linha := -1.0 # quando a linha do tempo chegou ao fim
var _ultimo_enter := 0.0
var _alvo: Node2D
var _trocas := 0

# Leva a raposa à célula livre com a rota mais longa até o inimigo, para o
# A* ter de contornar troncos, pedras e água.
func _mover_raposa():
	if not is_instance_valid(_alvo):
		return
	var grade: AStarGrid2D = _raiz.mapa.astar_terrestre
	var tam: Vector2 = grade.cell_size
	var origem := Vector2i(_alvo.position / tam)
	var melhor := Vector2i(-1, -1)
	var maior := 0.0
	for n in range(250):
		var c := Vector2i(randi_range(2, _raiz.mapa.width - 3), randi_range(2, _raiz.mapa.height - 3))
		if grade.is_point_solid(c) or grade.is_point_solid(origem):
			continue
		var rota := grade.get_point_path(origem, c)
		var reta := (Vector2(c - origem) * tam).length()
		if rota.size() < 2 or reta < 140.0 or reta > 300.0:
			continue
		var comp := 0.0
		for k in range(1, rota.size()):
			comp += rota[k].distance_to(rota[k - 1])
		if comp > maior:
			maior = comp
			melhor = c
	if melhor.x >= 0:
		_raiz.mapa.player_instance.position = Vector2(melhor) * tam + tam * 0.5
		_marca("raposa vai para %s (rota de %d px)" % [melhor, maior])

func _initialize():
	seed(4242)
	_raiz = load("res://main.tscn").instantiate()
	_raiz.quantidade_salas = 10
	get_root().add_child(_raiz)

func _segundos() -> float:
	return _quadro / float(FPS)

func _tecla(codigo: Key):
	for apertada in [true, false]:
		var e := InputEventKey.new()
		e.keycode = codigo
		e.physical_keycode = codigo
		e.pressed = apertada
		Input.parse_input_event(e)

func _marca(texto: String):
	print("[%6.1f s] %s" % [_segundos(), texto])

func _pronta() -> bool:
	return _raiz._em_partida and not _raiz._ocupado and not _raiz.mapa.esta_gerando() \
		and not _raiz.mapa.observador.gerando

# Atravessa a saída que leva a uma sala mais funda.
func _avancar():
	var sala = _raiz.sala_atual
	for d in sala.portas:
		if not sala.portas[d]:
			continue
		var viz = _raiz.grafo.get_sala_vizinha(sala, d)
		if viz and viz.profundidade > sala.profundidade:
			_sala += 1
			_deu_play = false
			_marca("atravessando a saída %s para a sala %d (profundidade %d)" % [d, _sala, viz.profundidade])
			_raiz._on_saida_atravessada(d)
			return
	_marca("nenhuma saída para uma sala mais funda")

func _process(_delta: float) -> bool:
	_quadro += 1
	var obs = _raiz.mapa.observador if _raiz.mapa else null
	var observada := _sala == SALA_OBSERVADA

	if obs and obs.gerando and _etapa == 1:
		if not observada:
			# Passa rápido: Enter pula a etapa, conclui a linha do tempo e confirma.
			if _segundos() - _ultimo_enter > 0.3:
				_tecla(KEY_ENTER)
				_ultimo_enter = _segundos()
		else:
			if not obs._eventos.is_empty() and not _deu_play and is_zero_approx(obs._velocidade):
				_tecla(KEY_SPACE)
				_tecla(KEY_3)
				_deu_play = true
				_marca("construção passo a passo (velocidade 2x)")
			if not obs._eventos.is_empty() and obs._ponteiro >= obs._eventos.size():
				if _fim_linha < 0:
					_fim_linha = _segundos()
				elif _segundos() - _fim_linha > 1.5:
					_raiz.mapa.velocidade_observador = 1.1 # entidades devagar, para ler
					_tecla(KEY_ENTER)
					_fim_linha = -1.0
					_marca("fim da construção; entidades")

	match _etapa:
		0:
			if _quadro == 20:
				_raiz.mapa.iniciar_pausado = false
				_raiz.mapa.velocidade_observador = 0.35
				for n in _raiz.get_children():
					if n is MenuInicial:
						n._selecao = 1
						n._confirmar()
				_marca("menu: Modo Observador; sala 1")
				_etapa = 1
		1:
			if _pronta():
				if observada:
					_raiz.mapa.velocidade_observador = 0.35
					_marca("sala %d pronta" % _sala)
					_espera = _segundos() + 1.5
					_etapa = 2
				elif _segundos() - _ultimo_enter > 1.0:
					_avancar()
		2:
			if _segundos() >= _espera:
				var inimigos: Array = _raiz.mapa.entidades._inimigos.filter(func(i): return is_instance_valid(i))
				if inimigos.is_empty():
					_marca("sala sem inimigos")
					return true
				var alvo: Node2D = inimigos[0]
				_alvo = alvo
				for i in inimigos:
					i._ativar_alerta()
				_mover_raposa()
				_tecla(KEY_F2)
				_marca("inimigos em alerta; F2: rotas e custos do A*")
				_trocas = 0
				_espera = _segundos() + 2.2
				_etapa = 3
		3:
			# A raposa muda de lugar: o A* recalcula a rota na hora.
			if _segundos() >= _espera:
				_trocas += 1
				if _trocas >= 5:
					_marca("fim")
					return true
				_mover_raposa()
				_espera = _segundos() + 2.2
	if _segundos() > DURACAO_MAX:
		_marca("tempo máximo")
		return true
	return false
