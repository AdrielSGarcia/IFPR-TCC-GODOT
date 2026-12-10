extends CanvasLayer
class_name MenuInicial

# Tela de abertura, criada pelo Main em _abertura(). Quando ela aparece nada foi
# gerado ainda, e o fundo é só a mata do FundoParallax. O menu emite
# `iniciar(observador)` e só então o Main gera a masmorra; assim quem escolhe o
# Modo Observador vê a primeira geração, e não uma sala pronta por trás do menu.
# Fica na camada 9 para a cortina de transição (camada 10) passar por cima.

## Emitido quando o jogador confirma. `observador` diz se ele escolheu abrir no
## Modo Observador, a ferramenta didática do TCC.
signal iniciar(observador: bool)
signal opcoes
signal sair

const TITULO := "CLAREIRA"
const SUBTITULO := "geração procedural de cenários"

const COR_TITULO := Color(1.0, 0.86, 0.52)
const COR_ITEM := Color(0.88, 0.92, 0.87)
const COR_ITEM_FRACO := Color(0.55, 0.63, 0.58)
const COR_VEU := Color(0.02, 0.04, 0.04, 0.62)

## Amplitude e período do balanço do título.
const FLUTUA_PX := 5.0
const FLUTUA_S := 2.6

const OPCOES := [
	{ "texto": "COMEÇAR", "acao": "jogar" },
	{ "texto": "MODO OBSERVADOR", "acao": "observar" },
	{ "texto": "OPÇÕES DE TELA", "acao": "opcoes" },
	{ "texto": "SAIR", "acao": "sair" },
]

# CanvasLayer não tem `modulate`, então tudo fica sob um Control raiz e os fades
# mexem na opacidade dele.
var _raiz: Control
var _selecao: int = 0
var _itens: Array[Label] = []
var _titulo: Label
var _dica: Label
var _ativo: bool = false
var _tempo: float = 0.0

func _ready():
	layer = 9
	_montar()
	# Continua respondendo mesmo com a árvore pausada.
	process_mode = Node.PROCESS_MODE_ALWAYS

func _rotulo(tamanho: int, cor: Color) -> Label:
	var rotulo := Label.new()
	var fonte: Font = load("res://arte/BoldPixels.ttf")
	if fonte:
		rotulo.add_theme_font_override("font", fonte)
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	rotulo.add_theme_constant_override("shadow_offset_x", 2)
	rotulo.add_theme_constant_override("shadow_offset_y", 2)
	rotulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rotulo

func _montar():
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_raiz)

	var veu := ColorRect.new()
	veu.color = COR_VEU
	veu.set_anchors_preset(Control.PRESET_FULL_RECT)
	veu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(veu)

	# Ancorado no centro, para acompanhar qualquer resolução.
	var centro := Control.new()
	centro.set_anchors_preset(Control.PRESET_FULL_RECT)
	centro.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_raiz.add_child(centro)

	_titulo = _rotulo(64, COR_TITULO)
	_titulo.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_titulo.offset_left = -300
	_titulo.offset_right = 300
	_titulo.offset_top = 86
	_titulo.text = TITULO
	centro.add_child(_titulo)

	var sub := _rotulo(16, COR_ITEM_FRACO)
	sub.set_anchors_preset(Control.PRESET_CENTER_TOP)
	sub.offset_left = -300
	sub.offset_right = 300
	sub.offset_top = 162
	sub.text = SUBTITULO
	centro.add_child(sub)

	for i in range(OPCOES.size()):
		var item := _rotulo(22, COR_ITEM_FRACO)
		item.set_anchors_preset(Control.PRESET_CENTER)
		item.offset_left = -300
		item.offset_right = 300
		item.offset_top = -12 + i * 36
		item.offset_bottom = 20 + i * 36
		item.mouse_filter = Control.MOUSE_FILTER_STOP
		item.mouse_entered.connect(_on_item_hover.bind(i))
		item.gui_input.connect(_on_item_gui_input.bind(i))
		centro.add_child(item)
		_itens.append(item)

	_dica = _rotulo(13, COR_ITEM_FRACO)
	_dica.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_dica.offset_left = -360
	_dica.offset_right = 360
	_dica.offset_top = -58
	_dica.text = "W / S ou mouse para escolher    ENTER ou clique para confirmar    F11: tela cheia"
	centro.add_child(_dica)

	_pintar()

func _pintar():
	for i in range(_itens.size()):
		var escolhido: bool = i == _selecao
		# O marcador ">" deixa a seleção legível para quem não distingue bem as
		# cores.
		_itens[i].text = ("> %s <" % OPCOES[i]["texto"]) if escolhido else OPCOES[i]["texto"]
		_itens[i].add_theme_color_override("font_color",
			COR_TITULO if escolhido else COR_ITEM)
		_itens[i].add_theme_font_size_override("font_size", 24 if escolhido else 22)

func _on_item_hover(indice: int):
	if _ativo and _selecao != indice:
		_selecao = indice
		_pintar()

func _on_item_gui_input(evento: InputEvent, indice: int):
	if not _ativo:
		return
	if evento is InputEventMouseButton and evento.pressed and evento.button_index == MOUSE_BUTTON_LEFT:
		_selecao = indice
		_pintar()
		_confirmar()

func _process(delta: float):
	if not _ativo:
		return
	_tempo += delta
	# Um balanço leve no título, para a tela não parecer uma imagem parada.
	_titulo.offset_top = 86.0 + sin(_tempo * TAU / FLUTUA_S) * FLUTUA_PX
	_dica.modulate.a = 0.45 + 0.35 * (0.5 + 0.5 * sin(_tempo * 3.0))

## Liga o menu e faz sua entrada.
func abrir():
	visible = true
	_ativo = true
	_tempo = 0.0
	_raiz.modulate.a = 0.0
	var entrada := create_tween()
	entrada.tween_property(_raiz, "modulate:a", 1.0, 0.5)

func reativar():
	visible = true
	_ativo = true
	_pintar()

func fechar():
	_ativo = false
	var saida := create_tween()
	saida.tween_property(_raiz, "modulate:a", 0.0, 0.35)
	await saida.finished
	visible = false

func _input(evento: InputEvent):
	if not _ativo or not (evento is InputEventKey) or not evento.pressed or evento.echo:
		return

	var tecla: int = evento.keycode
	if tecla == KEY_W or tecla == KEY_UP:
		_selecao = (_selecao - 1 + OPCOES.size()) % OPCOES.size()
		_pintar()
		get_viewport().set_input_as_handled()
	elif tecla == KEY_S or tecla == KEY_DOWN:
		_selecao = (_selecao + 1) % OPCOES.size()
		_pintar()
		get_viewport().set_input_as_handled()
	elif tecla == KEY_ENTER or tecla == KEY_KP_ENTER or tecla == KEY_SPACE:
		_confirmar()
		get_viewport().set_input_as_handled()

func _confirmar():
	match OPCOES[_selecao]["acao"]:
		"jogar":
			_ativo = false
			iniciar.emit(false)
		"observar":
			_ativo = false
			iniciar.emit(true)
		"opcoes":
			_ativo = false
			visible = false
			opcoes.emit()
		"sair":
			_ativo = false
			sair.emit()

