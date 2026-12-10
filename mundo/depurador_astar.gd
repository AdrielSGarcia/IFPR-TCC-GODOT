class_name DepuradorAStar
extends Node2D

# Sobreposição didática que desenha, sobre a sala, o grafo A* usado pelos
# inimigos. Liga com F2 durante a partida (desativado, rotas e custos, só
# rotas).
#
# Os custos w do grafo aparecem por cor: terra batida (0,85) em verde, margem
# de obstáculo (1,65 de lado, 1,35 na diagonal) em âmbar, água rasa (2,40 para terrestres, 1,00 para
# anfíbios) em ciano e obstáculo sólido em vermelho. As rotas de cada inimigo
# até o jogador saem em dourado para os terrestres e em ciano para voadores e
# anfíbios, que usam o grafo sem penalidade na água.

enum Modo {
	DESATIVADO = 0,
	ROTAS_E_CUSTOS = 1,
	APENAS_ROTAS = 2,
}

static var modo_atual: int = Modo.DESATIVADO

var _mapa: GeradorMapa
var _fonte: Font

func _init(mapa: GeradorMapa = null):
	_mapa = mapa
	name = "DepuradorAStar"
	z_index = 78
	z_as_relative = false

func _ready():
	_fonte = load("res://arte/BoldPixels.ttf")
	_sincronizar_estado()

func definir_modo(novo_modo: int):
	modo_atual = posmod(novo_modo, 3)
	_sincronizar_estado()

func alternar_modo() -> int:
	definir_modo(modo_atual + 1)
	return modo_atual

static func nome_do_modo(m: int = modo_atual) -> String:
	match m:
		Modo.ROTAS_E_CUSTOS:
			return "Rotas A* + Mapa de Custos (w)"
		Modo.APENAS_ROTAS:
			return "Apenas Rotas A* dos Inimigos"
		_:
			return "Desativado (F2 para exibir)"

func _sincronizar_estado():
	visible = (modo_atual != Modo.DESATIVADO)
	set_process(visible)
	queue_redraw()

func _process(_delta: float):
	if visible:
		queue_redraw()

func _draw():
	if modo_atual == Modo.DESATIVADO or _mapa == null or not is_instance_valid(_mapa):
		return
	var grade: AStarGrid2D = _mapa.astar_terrestre
	var m: MatrizSala = _mapa.matriz_atual
	if grade == null or m == null:
		return

	var tam: Vector2 = grade.cell_size
	var cortes: Array[Rect2i] = Formas.cortes(_mapa.forma_atual, m.width, m.height)

	# 1. Custos do terreno, só no modo completo.
	if modo_atual == Modo.ROTAS_E_CUSTOS:
		for x in range(1, m.width - 1):
			for y in range(1, m.height - 1):
				var cel := Vector2i(x, y)
				var em_corte := false
				for r in cortes:
					if r.has_point(cel):
						em_corte = true
						break
				if em_corte:
					continue

				var ret := Rect2(Vector2(x * tam.x + 1.0, y * tam.y + 1.0), tam - Vector2(2.0, 2.0))
				if grade.is_point_solid(cel):
					draw_rect(ret, Color(0.95, 0.22, 0.22, 0.28), true)
					draw_rect(ret, Color(1.0, 0.35, 0.35, 0.55), false, 1.0)
				else:
					var peso: float = grade.get_point_weight_scale(cel)
					if peso >= 2.0:
						# Água rasa (w = 2.4)
						draw_rect(ret, Color(0.15, 0.78, 0.98, 0.22), true)
						draw_rect(ret, Color(0.40, 0.92, 1.0, 0.50), false, 1.0)
					elif peso > 1.15:
						# Margem de obstáculo (w = 1.35)
						draw_rect(ret, Color(0.98, 0.76, 0.20, 0.14), true)
					elif peso < 0.95:
						# Trilha de terra rápida (w = 0.85)
						draw_rect(ret, Color(0.35, 0.92, 0.48, 0.12), true)

	# 2. Rota atual de cada inimigo vivo.
	var inimigos := get_tree().get_nodes_in_group("inimigos")
	for nodo in inimigos:
		if not is_instance_valid(nodo) or not (nodo is Inimigo):
			continue
		var ini: Inimigo = nodo as Inimigo
		if ini.morrendo or ini.caminho_astar.size() < 2:
			continue

		var livre_agua: bool = ini.ignora_agua_no_astar()
		var cor_linha := Color(0.38, 0.92, 1.0, 0.88) if livre_agua else Color(1.0, 0.84, 0.28, 0.88)
		var cor_no := Color(0.75, 0.98, 1.0, 0.95) if livre_agua else Color(1.0, 0.95, 0.55, 0.95)

		# Começa na posição do inimigo; o nó 0 do caminho é a célula onde ele já está.
		var pts := PackedVector2Array()
		pts.append(ini.position)
		for idx in range(1, ini.caminho_astar.size()):
			pts.append(ini.caminho_astar[idx])

		if pts.size() >= 2:
			draw_polyline(pts, Color(0, 0, 0, 0.55), 3.0)
			draw_polyline(pts, cor_linha, 1.6)
			for idx in range(1, pts.size()):
				var raio_ponto: float = 2.6 if idx == pts.size() - 1 else 1.7
				draw_circle(pts[idx], raio_ponto, cor_no)

			if _fonte != null:
				var passos: int = max(1, ini.caminho_astar.size() - 1)
				var tag_grafo := "w_agua=1.0" if livre_agua else "w_agua=2.4"
				var txt := "A*: %d nós (%s)" % [passos, tag_grafo]
				var pos_txt := ini.position + Vector2(-28, -20)
				draw_string(_fonte, pos_txt + Vector2(1, 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color(0, 0, 0, 0.85))
				draw_string(_fonte, pos_txt, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 8, cor_no)
