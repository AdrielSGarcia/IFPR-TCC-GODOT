class_name MenuPausa
extends CanvasLayer

# Menu de pausa, aberto com Esc durante a partida. Mostra o resumo da sala atual
# e oferece retomar, regerar a sala, gerar outra masmorra, trocar de modo ou
# voltar à tela inicial. Fica na camada 7 e só emite sinais; quem executa cada
# ação é o Main.
#
# Trocar de modo e voltar à tela inicial encerram a masmorra: o mapa é
# desmontado e a próxima partida começa do zero, com personagem novo. Não dá
# para trocar de modo no meio de uma masmorra porque o Modo Observador mostra a
# geração acontecendo, e uma sala já gerada não teria nada a mostrar.

signal continuar_solicitado
signal alternar_modo_solicitado
signal opcoes_solicitado
signal regerar_sala_solicitado
signal nova_masmorra_solicitada
signal menu_inicial_solicitado
signal sair_solicitado

const COR_TITULO := Color(1.0, 0.86, 0.52)
const COR_ITEM := Color(0.90, 0.94, 0.90)
const COR_FRACO := Color(0.58, 0.67, 0.62)
const COR_VEU := Color(0.02, 0.04, 0.04, 0.72)

const ACOES := [
	"continuar",
	"alternar_modo",
	"opcoes",
	"regerar",
	"nova_masmorra",
	"menu_inicial",
	"sair",
]

var _aberto: bool = false
var _selecao: int = 0
var _raiz: Control
var _rotulo_resumo: Label
var _itens: Array[Label] = []
var _fonte: Font
var _modo_observador_atual: bool = false

func _ready():
	name = "MenuPausa"
	layer = 7
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fonte = load("res://arte/BoldPixels.ttf")
	_montar()
	visible = false

func esta_aberto() -> bool:
	return _aberto

func abrir(sala: GrafoSalas.SalaDungeon, visitadas: int, total: int,
		modo_obs: bool):
	_modo_observador_atual = modo_obs
	_selecao = 0
	_aberto = true
	visible = true

	if sala != null:
		var bioma_txt := Biomas.nome_legivel(sala.bioma)
		var forma_txt := Formas.nome_legivel(sala.forma)
		var linha_base := "Sala %d/%d  ·  Profundidade %d  ·  %s  ·  %s" % [
			visitadas, total, sala.profundidade, bioma_txt, forma_txt]
		_rotulo_resumo.text = linha_base
	else:
		_rotulo_resumo.text = ""

	_pintar()
	_raiz.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_raiz, "modulate:a", 1.0, 0.15)

func fechar():
	if not _aberto:
		return
	_aberto = false
	visible = false

func _montar():
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_raiz)

	var veu := ColorRect.new()
	veu.color = COR_VEU
	veu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(veu)

	var larg := 460.0
	var alt := 418.0
	var card := Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -larg / 2.0
	card.offset_right = larg / 2.0
	card.offset_top = -alt / 2.0
	card.offset_bottom = alt / 2.0
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.03, 0.05, 0.05, 0.92)
	estilo.border_color = Color(1.0, 0.86, 0.52, 0.30)
	estilo.set_border_width_all(2)
	estilo.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", estilo)
	_raiz.add_child(card)

	var titulo := _criar_label(28, COR_TITULO)
	titulo.text = "PAUSA"
	titulo.position = Vector2(20, 16)
	titulo.size = Vector2(larg - 40, 32)
	card.add_child(titulo)

	_rotulo_resumo = _criar_label(12, COR_FRACO)
	_rotulo_resumo.position = Vector2(20, 50)
	_rotulo_resumo.size = Vector2(larg - 40, 36)
	card.add_child(_rotulo_resumo)

	for i in range(ACOES.size()):
		var lbl := _criar_label(18, COR_ITEM)
		lbl.position = Vector2(24, 94 + i * 35)
		lbl.size = Vector2(larg - 48, 30)
		lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		lbl.mouse_entered.connect(_on_item_hover.bind(i))
		lbl.gui_input.connect(_on_item_gui_input.bind(i))
		card.add_child(lbl)
		_itens.append(lbl)

	var dica := _criar_label(12, COR_FRACO)
	dica.position = Vector2(20, alt - 28)
	dica.size = Vector2(larg - 40, 20)
	dica.text = "W/S: escolher    Enter: confirmar    Esc: retomar"
	card.add_child(dica)

func _texto_acao(acao: String) -> String:
	match acao:
		"continuar":
			return "CONTINUAR PARTIDA"
		"alternar_modo":
			return "ENCERRAR E RECOMEÇAR NO MODO JOGO" if _modo_observador_atual else "ENCERRAR E RECOMEÇAR NO MODO OBSERVADOR"
		"opcoes":
			return "OPÇÕES DE TELA (F11)"
		"regerar":
			return "REGERAR SALA ATUAL (R)"
		"nova_masmorra":
			return "GERAR NOVA MASMORRA"
		"menu_inicial":
			return "ENCERRAR E VOLTAR À TELA INICIAL"
		"sair":
			return "SAIR DO JOGO"
	return acao

func _pintar():
	for i in range(_itens.size()):
		var escolhido: bool = (i == _selecao)
		var txt := _texto_acao(ACOES[i])
		_itens[i].text = ("> %s <" % txt) if escolhido else txt
		_itens[i].add_theme_color_override("font_color",
			COR_TITULO if escolhido else COR_ITEM)
		_itens[i].add_theme_font_size_override("font_size", 20 if escolhido else 18)

func _on_item_hover(indice: int):
	if _aberto and _selecao != indice:
		_selecao = indice
		_pintar()

func _on_item_gui_input(evento: InputEvent, indice: int):
	if not _aberto:
		return
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		_selecao = indice
		_confirmar()

func _input(evento: InputEvent):
	if not _aberto or not (evento is InputEventKey) or not evento.pressed or evento.echo:
		return

	var tecla: int = evento.keycode
	if tecla == KEY_W or tecla == KEY_UP:
		_selecao = (_selecao - 1 + ACOES.size()) % ACOES.size()
		_pintar()
		get_viewport().set_input_as_handled()
	elif tecla == KEY_S or tecla == KEY_DOWN:
		_selecao = (_selecao + 1) % ACOES.size()
		_pintar()
		get_viewport().set_input_as_handled()
	elif tecla == KEY_ENTER or tecla == KEY_KP_ENTER or tecla == KEY_SPACE:
		_confirmar()
		get_viewport().set_input_as_handled()
	elif tecla == KEY_ESCAPE:
		fechar()
		continuar_solicitado.emit()
		get_viewport().set_input_as_handled()

func _confirmar():
	var acao: String = ACOES[_selecao]
	fechar()
	match acao:
		"continuar":
			continuar_solicitado.emit()
		"alternar_modo":
			alternar_modo_solicitado.emit()
		"opcoes":
			opcoes_solicitado.emit()
		"regerar":
			regerar_sala_solicitado.emit()
		"nova_masmorra":
			nova_masmorra_solicitada.emit()
		"menu_inicial":
			menu_inicial_solicitado.emit()
		"sair":
			sair_solicitado.emit()

func _criar_label(tamanho: int, cor: Color) -> Label:
	var rotulo := Label.new()
	if _fonte:
		rotulo.add_theme_font_override("font", _fonte)
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	rotulo.add_theme_constant_override("shadow_offset_x", 1)
	rotulo.add_theme_constant_override("shadow_offset_y", 1)
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rotulo
