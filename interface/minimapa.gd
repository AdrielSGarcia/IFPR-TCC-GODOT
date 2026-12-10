class_name Minimapa
extends CanvasLayer

# O grafo da masmorra visto por quem joga. Cada sala é um quadradinho na sua
# posição do grafo, com a forma real (L, T, cruz) e a cor do bioma; as linhas
# entre elas são as passagens. A sala atual tem contorno branco e um ponto onde
# está o jogador. O Main chama atualizar() a cada troca de sala; entre trocas só
# o ponto se move, redesenhado por relógio. A tecla M liga e desliga.
#
# No Modo Jogo há névoa: as salas visitadas aparecem inteiras, as vizinhas delas
# só em contorno, e o resto fica oculto. No Modo Observador a masmorra inteira
# aparece e cada sala mostra a profundidade calculada pela busca em largura do
# GrafoSalas, o mesmo número que decide inimigos, itens, paleta e sala final.

## Espaço máximo que o grafo ocupa na tela, em pixels.
const LARGURA_MAX := 200.0
const ALTURA_MAX := 170.0
## Lado máximo de uma célula do grafo. Em masmorras pequenas as salas não
## crescem além disto, senão o minimapa vira um mapa.
const CELULA_MAX := 30.0
## Fração da célula que a sala ocupa; o resto é o vão por onde passa a linha.
const PREENCHIMENTO := 0.80
const MARGEM := 12.0
const ACOLCHOAMENTO := 10.0
const ALTURA_LEGENDA := 18.0
## Intervalo de redesenho do ponto do jogador.
const INTERVALO := 0.1

const CORES_BIOMA := {
	"clareira": Color("#5fae3e"),
	"outono": Color("#de7a2e"),
	"inverno": Color("#dde8f1"),
	"seco": Color("#c8b058"),
	"pantano": Color("#2f7d66"),
}
const COR_LINHA := Color(0.85, 0.88, 0.84, 0.55)
const COR_CONTORNO_CONHECIDA := Color(0.80, 0.84, 0.80, 0.45)
const COR_ATUAL := Color(1, 1, 1, 1)
const COR_JOGADOR := Color(1.0, 0.86, 0.45)
const COR_FINAL := Color("#e0453a")
const COR_TEXTO := Color(0.94, 0.96, 0.93)

var _mapa: GeradorMapa
var _grafo: GrafoSalas
var _atual: GrafoSalas.SalaDungeon
var _visitadas: Dictionary = {}

var _painel: Panel
var _desenho: Control
var _legenda: Label
var _fonte: Font
var _celula := 0.0
var _origem := Vector2.ZERO # canto do grafo dentro do desenho
var _minimo := Vector2i.ZERO # menor coordenada de sala do grafo
var _ligado := true
var _escondido := false
var _tempo := 0.0

func _init(mapa: GeradorMapa):
	_mapa = mapa
	name = "Minimapa"
	layer = 2 # junto da HUD, acima da vinheta
	_fonte = load("res://arte/BoldPixels.ttf")
	_montar()

## Recalcula o enquadramento. Chamado a cada troca de sala.
func atualizar(grafo: GrafoSalas, atual: GrafoSalas.SalaDungeon, visitadas: Dictionary):
	_grafo = grafo
	_atual = atual
	_visitadas = visitadas
	_enquadrar()
	_escrever_legenda()
	_desenho.queue_redraw()

func esconder(escondido: bool):
	_escondido = escondido
	_painel.visible = _ligado and not _escondido

func _process(delta: float):
	_tempo += delta
	if _tempo >= INTERVALO:
		_tempo = 0.0
		_desenho.queue_redraw()

func _unhandled_input(evento: InputEvent):
	if evento is InputEventKey and evento.pressed and not evento.echo and evento.keycode == KEY_M:
		_ligado = not _ligado
		_painel.visible = _ligado and not _escondido

# --- Montagem e enquadramento ---
const ALTURA_TOPO := 16.0

var _cabecalho: Label

func _montar():
	_painel = Panel.new()
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.03, 0.05, 0.05, 0.68)
	estilo.border_color = Color(1, 1, 1, 0.12)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(6)
	_painel.add_theme_stylebox_override("panel", estilo)
	_painel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	add_child(_painel)

	_cabecalho = Label.new()
	if _fonte:
		_cabecalho.add_theme_font_override("font", _fonte)
	_cabecalho.add_theme_font_size_override("font_size", 10)
	_cabecalho.add_theme_color_override("font_color", Color(0.62, 0.71, 0.66, 0.85))
	_cabecalho.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_cabecalho.add_theme_constant_override("shadow_offset_x", 1)
	_cabecalho.add_theme_constant_override("shadow_offset_y", 1)
	_cabecalho.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cabecalho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(_cabecalho)

	_desenho = Control.new()
	_desenho.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desenho.position = Vector2(ACOLCHOAMENTO, ACOLCHOAMENTO + ALTURA_TOPO)
	# As salas são pintadas em _desenhar(), ligada ao sinal `draw`.
	_desenho.draw.connect(_desenhar)
	_painel.add_child(_desenho)

	_legenda = Label.new()
	if _fonte:
		_legenda.add_theme_font_override("font", _fonte)
	_legenda.add_theme_font_size_override("font_size", 11)
	_legenda.add_theme_color_override("font_color", COR_TEXTO)
	_legenda.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	_legenda.add_theme_constant_override("shadow_offset_x", 1)
	_legenda.add_theme_constant_override("shadow_offset_y", 1)
	_legenda.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_legenda.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel.add_child(_legenda)

# O tamanho da célula sai só das salas conhecidas. Na primeira versão o
# enquadramento era o grafo todo, e numa masmorra comprida as salas viravam
# pontos mesmo com quase tudo oculto pela névoa. Assim o minimapa começa
# ampliado e vai se afastando com a exploração (no Observador, todas são
# conhecidas).
func _enquadrar():
	if _grafo == null or _grafo.lista_salas.is_empty():
		return
	var conhecidas := _conhecidas()
	var mn := Vector2i(1 << 20, 1 << 20)
	var mx := Vector2i(-(1 << 20), -(1 << 20))
	for s in _grafo.lista_salas:
		if not conhecidas.has(s.id):
			continue
		mn = Vector2i(min(mn.x, s.coord_grid.x), min(mn.y, s.coord_grid.y))
		mx = Vector2i(max(mx.x, s.coord_grid.x), max(mx.y, s.coord_grid.y))
	_minimo = mn
	var colunas := mx.x - mn.x + 1
	var linhas := mx.y - mn.y + 1
	_celula = min(CELULA_MAX, min(LARGURA_MAX / colunas, ALTURA_MAX / linhas))

	var tam_grafo := Vector2(colunas, linhas) * _celula
	var largura: float = max(tam_grafo.x, 168.0) + ACOLCHOAMENTO * 2
	var altura: float = tam_grafo.y + ACOLCHOAMENTO * 2 + ALTURA_TOPO + ALTURA_LEGENDA
	_painel.offset_left = -largura - MARGEM
	_painel.offset_right = -MARGEM
	_painel.offset_top = MARGEM
	_painel.offset_bottom = MARGEM + altura
	_cabecalho.position = Vector2(0, 5)
	_cabecalho.size = Vector2(largura, ALTURA_TOPO)
	_desenho.position = Vector2(ACOLCHOAMENTO, ACOLCHOAMENTO + ALTURA_TOPO)
	_desenho.size = Vector2(largura - ACOLCHOAMENTO * 2, tam_grafo.y)
	# Centraliza o grafo quando ele é mais estreito que o painel.
	_origem = Vector2((_desenho.size.x - tam_grafo.x) / 2.0, 0.0)
	_legenda.position = Vector2(0, ACOLCHOAMENTO + ALTURA_TOPO + tam_grafo.y + 3)
	_legenda.size = Vector2(largura, ALTURA_LEGENDA)

func _escrever_legenda():
	if _atual == null or _grafo == null:
		_legenda.text = ""
		_cabecalho.text = ""
		return
	var forma := Formas.nome_legivel(_atual.forma).split(" (")[0]
	var cor_bioma: Color = CORES_BIOMA.get(_atual.bioma, COR_TEXTO).lightened(0.22)
	_legenda.add_theme_color_override("font_color", cor_bioma)
	_legenda.text = "%s · %s" % [Biomas.nome_legivel(_atual.bioma), forma]

	if _mapa.modo_observador:
		_cabecalho.text = "GRAFO (%d SALAS · PROF. MÁX %d) [M]" % [
			_grafo.lista_salas.size(), _grafo.profundidade_maxima()]
	else:
		_cabecalho.text = "MAPA (%d/%d) [M]" % [
			_visitadas.size(), _grafo.lista_salas.size()]

# --- Desenho ---
func _desenhar():
	if _grafo == null or _celula <= 0.0:
		return
	var revelar_tudo: bool = _mapa.modo_observador
	var conhecidas := _conhecidas()

	# 1. Passagens, por baixo das salas. Só E e S de cada sala, para não desenhar
	#    a mesma ligação duas vezes.
	for s in _grafo.lista_salas:
		for d in ["E", "S"]:
			if not s.portas[d]:
				continue
			var viz = _grafo.get_sala_vizinha(s, d)
			if viz == null:
				continue
			if revelar_tudo or _visitadas.has(s.id) or _visitadas.has(viz.id):
				_desenho.draw_line(_centro(s), _centro(viz), COR_LINHA, 2.0)

	# 2. As salas.
	for s in _grafo.lista_salas:
		if not conhecidas.has(s.id):
			continue
		var r := _retangulo(s)
		if revelar_tudo or _visitadas.has(s.id):
			var cor: Color = CORES_BIOMA.get(s.bioma, Color.GRAY)
			if s != _atual:
				cor = cor.darkened(0.18)
			for faixa in _faixas(r, s.forma):
				_desenho.draw_rect(faixa, cor)
		else:
			_desenho.draw_rect(r, COR_CONTORNO_CONHECIDA, false, 1.0)
		if s.id == 0 and not revelar_tudo:
			# Marca discreta na sala inicial, para orientar a volta.
			_desenho.draw_rect(r.grow(-2.0), Color(1, 1, 1, 0.35), false, 1.0)
		if s.eh_final:
			# No Observador o número da profundidade cobriria o losango, então a
			# sala final é marcada pela borda.
			if revelar_tudo:
				_desenho.draw_rect(r.grow(1.0), COR_FINAL, false, 2.0)
			else:
				_desenhar_marcador_final(r)
		if revelar_tudo and _fonte:
			# O contorno mantém o número legível mesmo maior que a sala e sobre
			# qualquer bioma, da neve ao pântano.
			var texto := str(s.profundidade)
			var corpo := 10
			var tam := _fonte.get_string_size(texto, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo)
			var pos := r.get_center() + Vector2(-tam.x / 2.0, 4)
			_desenho.draw_string_outline(_fonte, pos, texto, HORIZONTAL_ALIGNMENT_LEFT, -1,
				corpo, 3, Color(0.03, 0.05, 0.05))
			_desenho.draw_string(_fonte, pos, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, corpo, COR_TEXTO)

	# 3. Sala atual e jogador por cima de tudo.
	if _atual != null:
		var ra := _retangulo(_atual)
		_desenho.draw_rect(ra.grow(1.5), COR_ATUAL, false, 1.5)
		var jogador = _mapa.player_instance
		if is_instance_valid(jogador):
			var ts: Vector2i = _mapa.layer_base.tile_set.tile_size
			var frac: Vector2 = jogador.position / Vector2(_mapa.width * ts.x, _mapa.height * ts.y)
			frac = frac.clamp(Vector2.ZERO, Vector2.ONE)
			var ponto: Vector2 = ra.position + ra.size * frac
			_desenho.draw_circle(ponto, 2.4, Color(0, 0, 0, 0.6))
			_desenho.draw_circle(ponto, 1.7, COR_JOGADOR)


# Quem aparece: as visitadas e as vizinhas delas. No Observador, todas.
func _conhecidas() -> Dictionary:
	var conhecidas := {}
	for s in _grafo.lista_salas:
		if _mapa.modo_observador or _visitadas.has(s.id):
			conhecidas[s.id] = true
			for d in s.portas:
				if s.portas[d]:
					var viz = _grafo.get_sala_vizinha(s, d)
					if viz:
						conhecidas[viz.id] = true
	return conhecidas

func _centro(s: GrafoSalas.SalaDungeon) -> Vector2:
	return _origem + (Vector2(s.coord_grid - _minimo) + Vector2(0.5, 0.5)) * _celula

# A sala tem a proporção da grade (40x25), não é um quadrado.
func _retangulo(s: GrafoSalas.SalaDungeon) -> Rect2:
	var proporcao := float(_mapa.height) / float(_mapa.width)
	var largura := _celula * PREENCHIMENTO
	var tam := Vector2(largura, largura * proporcao)
	return Rect2(_centro(s) - tam / 2.0, tam)

# Silhueta da sala em retângulos. Tirar cantos de um retângulo sempre deixa três
# faixas (topo, meio e base), cada uma encurtada nas pontas que perderam o
# canto, então três retângulos bastam para qualquer forma.
func _faixas(r: Rect2, forma: String) -> Array[Rect2]:
	var cantos: Array = Formas.CANTOS_CORTADOS.get(forma, [])
	if cantos.is_empty():
		return [r]
	var fx := Formas.FRACAO_LARGURA_CORTE
	var fy := Formas.FRACAO_ALTURA_CORTE
	var cw := r.size.x * fx
	var ch := r.size.y * fy
	var x0 := r.position.x
	var x1 := r.end.x
	var y0 := r.position.y
	var y1 := r.end.y
	var faixas: Array[Rect2] = []
	var topo_ini := x0 + (cw if "NO" in cantos else 0.0)
	var topo_fim := x1 - (cw if "NE" in cantos else 0.0)
	faixas.append(Rect2(topo_ini, y0, topo_fim - topo_ini, ch))
	faixas.append(Rect2(x0, y0 + ch, x1 - x0, (y1 - ch) - (y0 + ch)))
	var base_ini := x0 + (cw if "SO" in cantos else 0.0)
	var base_fim := x1 - (cw if "SE" in cantos else 0.0)
	faixas.append(Rect2(base_ini, y1 - ch, base_fim - base_ini, ch))
	return faixas

func _desenhar_marcador_final(r: Rect2):
	var c := r.get_center()
	var raio := r.size.y * 0.32
	var losango := PackedVector2Array([c + Vector2(0, -raio), c + Vector2(raio, 0),
		c + Vector2(0, raio), c + Vector2(-raio, 0)])
	_desenho.draw_colored_polygon(losango, COR_FINAL)
	_desenho.draw_polyline(losango + PackedVector2Array([losango[0]]), Color(0, 0, 0, 0.6), 1.0)
