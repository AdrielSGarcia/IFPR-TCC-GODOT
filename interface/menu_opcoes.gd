class_name MenuOpcoes
extends CanvasLayer

# Opções de vídeo, aplicadas na hora: modo de exibição (janela, janela sem
# bordas, tela cheia sem bordas, tela cheia exclusiva), resolução (de 1152x648 a
# 3840x2160), proporção de escala e VSync. Também trata o F11, que alterna tela
# cheia em qualquer tela, e grava as preferências em user://opcoes_video.cfg.
# Criado pelo Main (camada 8) e aberto pelo menu inicial ou pela pausa. Em modo
# headless (testes automatizados) não mexe na janela do sistema.

signal fechado

const ARQUIVO_CONFIG := "user://opcoes_video.cfg"

const COR_TITULO := Color(1.0, 0.86, 0.52)
const COR_TEXTO := Color(0.94, 0.96, 0.93)
const COR_FRACO := Color(0.60, 0.69, 0.64)
const COR_VALOR := Color(0.55, 0.90, 0.62)
const COR_VEU := Color(0.02, 0.04, 0.04, 0.78)

const MODOS_TELA := [
	{
		"id": "janela",
		"nome": "Modo Janela",
		"desc": "Janela tradicional com barra de título e bordas, no tamanho da resolução escolhida abaixo.",
	},
	{
		"id": "janela_sem_bordas",
		"nome": "Janela sem Bordas",
		"desc": "Janela sem barra de título nem moldura, centralizada na tela na resolução escolhida abaixo.",
	},
	{
		"id": "tela_cheia_sem_bordas",
		"nome": "Tela Cheia sem Bordas (Borderless)",
		"desc": "Ocupa o monitor inteiro em janela sem bordas (transição instantânea ao alternar com Alt+Tab).",
	},
	{
		"id": "tela_cheia_exclusiva",
		"nome": "Tela Cheia Exclusiva",
		"desc": "Modo tela cheia dedicado do sistema operacional, priorizando desempenho e taxa de atualização.",
	},
]

const RESOLUCOES := [
	{ "tam": Vector2i(1152, 648), "nome": "1152 x 648 (Nativa)" },
	{ "tam": Vector2i(1280, 720), "nome": "1280 x 720 (HD)" },
	{ "tam": Vector2i(1366, 768), "nome": "1366 x 768 (WXGA)" },
	{ "tam": Vector2i(1600, 900), "nome": "1600 x 900 (HD+)" },
	{ "tam": Vector2i(1920, 1080), "nome": "1920 x 1080 (Full HD)" },
	{ "tam": Vector2i(2560, 1440), "nome": "2560 x 1440 (QHD)" },
	{ "tam": Vector2i(3840, 2160), "nome": "3840 x 2160 (4K UHD)" },
]

const ESCALAS := [
	{
		"aspecto": Window.CONTENT_SCALE_ASPECT_EXPAND,
		"nome": "Expandir (preenche toda a tela)",
		"desc": "Adapta a área visível para preencher monitores ultrawide ou 16:10 sem faixas pretas.",
	},
	{
		"aspecto": Window.CONTENT_SCALE_ASPECT_KEEP,
		"nome": "Manter 16:9 (proporção fixa)",
		"desc": "Preserva exatamente o enquadramento 16:9 original, adicionando barras se o monitor tiver outra proporção.",
	},
]

const VSYNC_OPCOES := [
	{
		"modo": DisplayServer.VSYNC_ENABLED,
		"nome": "Ligado (evita cortes na imagem)",
		"desc": "Sincroniza os quadros com a taxa de atualização do monitor.",
	},
	{
		"modo": DisplayServer.VSYNC_DISABLED,
		"nome": "Desligado (taxa de quadros livre)",
		"desc": "Desativa o limite de sincronização vertical para menor latência de entrada.",
	},
]

var _idx_modo: int = 0
var _idx_resolucao: int = 4 # 1920x1080; _ready() volta para 0
var _idx_escala: int = 0
var _idx_vsync: int = 0

var _aberto: bool = false
var _selecao: int = 0
var _raiz: Control
var _linhas_ui: Array[Panel] = []
var _rotulos_nome: Array[Label] = []
var _rotulos_valor: Array[Label] = []
var _rotulo_explicacao: Label
var _rotulo_status: Label
var _fonte: Font

const ITENS_MENU := [
	"modo_tela",
	"resolucao",
	"escala",
	"vsync",
	"acao_aplicar",
	"acao_padrao",
	"acao_fechar",
]

func _ready():
	name = "MenuOpcoes"
	layer = 8
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fonte = load("res://arte/BoldPixels.ttf")
	_idx_resolucao = 0 # 1152x648, a menos que haja preferência gravada
	_montar()
	visible = false
	_carregar_preferencias()

func esta_aberto() -> bool:
	return _aberto

func abrir():
	_aberto = true
	visible = true
	_atualizar_visual()
	_raiz.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(_raiz, "modulate:a", 1.0, 0.16)

func fechar():
	if not _aberto:
		return
	_aberto = false
	visible = false
	fechado.emit()

## F11: alterna entre tela cheia sem bordas e modo janela.
func alternar_tela_cheia_rapido():
	if _idx_modo in [2, 3]:
		_idx_modo = 0
	else:
		_idx_modo = 2
	aplicar_configuracoes()
	_salvar_preferencias()
	if _aberto:
		_atualizar_visual()

func aplicar_configuracoes():
	if DisplayServer.get_name() == "headless":
		return

	var janela := get_window()
	if janela != null:
		janela.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
		janela.content_scale_aspect = ESCALAS[_idx_escala]["aspecto"]
		janela.content_scale_size = Vector2i(1152, 648)

	DisplayServer.window_set_vsync_mode(VSYNC_OPCOES[_idx_vsync]["modo"])

	var modo_id: String = MODOS_TELA[_idx_modo]["id"]
	var res: Vector2i = RESOLUCOES[_idx_resolucao]["tam"]

	match modo_id:
		"janela":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_size(res)
			_centralizar_janela(res)
		"janela_sem_bordas":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_size(res)
			_centralizar_janela(res)
		"tela_cheia_sem_bordas":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		"tela_cheia_exclusiva":
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

func _centralizar_janela(tam_janela: Vector2i):
	var tela := DisplayServer.window_get_current_screen()
	var pos_tela := DisplayServer.screen_get_position(tela)
	var tam_tela := DisplayServer.screen_get_size(tela)
	# Janela do tamanho do monitor ou maior fica no canto superior esquerdo.
	var nova_pos := pos_tela + Vector2i(
		max(0, (tam_tela.x - tam_janela.x) / 2),
		max(0, (tam_tela.y - tam_janela.y) / 2)
	)
	DisplayServer.window_set_position(nova_pos)

func _salvar_preferencias():
	var cfg := ConfigFile.new()
	cfg.set_value("video", "modo_idx", _idx_modo)
	cfg.set_value("video", "resolucao_idx", _idx_resolucao)
	cfg.set_value("video", "escala_idx", _idx_escala)
	cfg.set_value("video", "vsync_idx", _idx_vsync)
	cfg.save(ARQUIVO_CONFIG)

func _carregar_preferencias():
	if DisplayServer.get_name() == "headless":
		return
	var cfg := ConfigFile.new()
	if cfg.load(ARQUIVO_CONFIG) != OK:
		return
	_idx_modo = clampi(int(cfg.get_value("video", "modo_idx", 0)), 0, MODOS_TELA.size() - 1)
	_idx_resolucao = clampi(int(cfg.get_value("video", "resolucao_idx", 0)), 0, RESOLUCOES.size() - 1)
	_idx_escala = clampi(int(cfg.get_value("video", "escala_idx", 0)), 0, ESCALAS.size() - 1)
	_idx_vsync = clampi(int(cfg.get_value("video", "vsync_idx", 0)), 0, VSYNC_OPCOES.size() - 1)
	aplicar_configuracoes()

func restaurar_padroes():
	_idx_modo = 0
	_idx_resolucao = 0
	_idx_escala = 0
	_idx_vsync = 0
	aplicar_configuracoes()
	_salvar_preferencias()
	_atualizar_visual()

func _montar():
	_raiz = Control.new()
	_raiz.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_raiz)

	var veu := ColorRect.new()
	veu.color = COR_VEU
	veu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_raiz.add_child(veu)

	var larg := 640.0
	var alt := 410.0
	var card := Panel.new()
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_left = -larg / 2.0
	card.offset_right = larg / 2.0
	card.offset_top = -alt / 2.0
	card.offset_bottom = alt / 2.0
	var est_card := StyleBoxFlat.new()
	est_card.bg_color = Color(0.03, 0.05, 0.05, 0.94)
	est_card.border_color = Color(1.0, 0.86, 0.52, 0.35)
	est_card.set_border_width_all(2)
	est_card.set_corner_radius_all(8)
	card.add_theme_stylebox_override("panel", est_card)
	_raiz.add_child(card)

	var titulo := _criar_label(24, COR_TITULO)
	titulo.text = "OPÇÕES DE TELA E RESOLUÇÃO"
	titulo.position = Vector2(24, 18)
	titulo.size = Vector2(larg - 48, 28)
	titulo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(titulo)

	_rotulo_status = _criar_label(12, COR_FRACO)
	_rotulo_status.position = Vector2(24, 46)
	_rotulo_status.size = Vector2(larg - 48, 18)
	_rotulo_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	card.add_child(_rotulo_status)

	var y := 76.0
	var alt_linha := 28.0
	for i in range(ITENS_MENU.size()):
		if ITENS_MENU[i] == "acao_aplicar":
			y += 10.0

		var linha := Panel.new()
		linha.position = Vector2(24, y)
		linha.size = Vector2(larg - 48, alt_linha)
		linha.mouse_filter = Control.MOUSE_FILTER_STOP
		linha.mouse_entered.connect(_on_linha_hover.bind(i))
		linha.gui_input.connect(_on_linha_gui_input.bind(i))
		card.add_child(linha)
		_linhas_ui.append(linha)

		var lbl_nome := _criar_label(14, COR_TEXTO)
		lbl_nome.position = Vector2(12, 4)
		lbl_nome.size = Vector2(300, alt_linha - 6)
		linha.add_child(lbl_nome)
		_rotulos_nome.append(lbl_nome)

		var lbl_val := _criar_label(14, COR_VALOR)
		lbl_val.position = Vector2(280, 4)
		lbl_val.size = Vector2(larg - 48 - 292, alt_linha - 6)
		lbl_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		linha.add_child(lbl_val)
		_rotulos_valor.append(lbl_val)

		y += alt_linha + 5.0

	var caixa_exp := Panel.new()
	caixa_exp.position = Vector2(24, alt - 96)
	caixa_exp.size = Vector2(larg - 48, 54)
	var est_exp := StyleBoxFlat.new()
	est_exp.bg_color = Color(0.02, 0.03, 0.03, 0.75)
	est_exp.border_color = Color(1, 1, 1, 0.08)
	est_exp.set_border_width_all(1)
	est_exp.set_corner_radius_all(4)
	caixa_exp.add_theme_stylebox_override("panel", est_exp)
	card.add_child(caixa_exp)

	_rotulo_explicacao = _criar_label(12, COR_TEXTO)
	_rotulo_explicacao.position = Vector2(10, 6)
	_rotulo_explicacao.size = Vector2(larg - 68, 42)
	_rotulo_explicacao.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caixa_exp.add_child(_rotulo_explicacao)

	var rodape := _criar_label(12, COR_FRACO)
	rodape.position = Vector2(24, alt - 32)
	rodape.size = Vector2(larg - 48, 20)
	rodape.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rodape.text = "W/S: navegar    A/D ou ←/→: alterar    Enter: aplicar    F11: tela cheia    Esc: voltar"
	card.add_child(rodape)

func _atualizar_visual():
	if _linhas_ui.is_empty():
		return

	var tam_atual := DisplayServer.window_get_size()
	_rotulo_status.text = "Janela atual no sistema: %d x %d  ·  Atalho global: F11 alterna Tela Cheia" % [
		tam_atual.x, tam_atual.y]

	for i in range(ITENS_MENU.size()):
		var chave: String = ITENS_MENU[i]
		var focado: bool = (i == _selecao)
		var est := StyleBoxFlat.new()
		if focado:
			est.bg_color = Color(0.16, 0.26, 0.20, 0.85)
			est.border_color = COR_TITULO
			est.set_border_width_all(1)
		else:
			est.bg_color = Color(0.05, 0.08, 0.07, 0.45)
		est.set_corner_radius_all(4)
		_linhas_ui[i].add_theme_stylebox_override("panel", est)

		var prefixo := "> " if focado else "  "
		_rotulos_nome[i].add_theme_color_override("font_color",
			COR_TITULO if focado else COR_TEXTO)

		match chave:
			"modo_tela":
				_rotulos_nome[i].text = prefixo + "Modo de Exibição"
				_rotulos_valor[i].text = "◀  %s  ▶" % MODOS_TELA[_idx_modo]["nome"]
				_rotulos_valor[i].add_theme_color_override("font_color", COR_VALOR)
			"resolucao":
				_rotulos_nome[i].text = prefixo + "Resolução da Janela"
				var sufixo_res: String = RESOLUCOES[_idx_resolucao]["nome"]
				if _idx_modo in [2, 3]:
					sufixo_res += " (nativa em tela cheia)"
				_rotulos_valor[i].text = "◀  %s  ▶" % sufixo_res
				_rotulos_valor[i].add_theme_color_override("font_color",
					COR_FRACO if _idx_modo in [2, 3] else COR_VALOR)
			"escala":
				_rotulos_nome[i].text = prefixo + "Proporção na Tela"
				_rotulos_valor[i].text = "◀  %s  ▶" % ESCALAS[_idx_escala]["nome"]
				_rotulos_valor[i].add_theme_color_override("font_color", COR_VALOR)
			"vsync":
				_rotulos_nome[i].text = prefixo + "Sincronização Vertical (VSync)"
				_rotulos_valor[i].text = "◀  %s  ▶" % VSYNC_OPCOES[_idx_vsync]["nome"]
				_rotulos_valor[i].add_theme_color_override("font_color", COR_VALOR)
			"acao_aplicar":
				_rotulos_nome[i].text = prefixo + "✓ APLICAR E SALVAR AGORA"
				_rotulos_valor[i].text = "[ENTER]" if focado else ""
				_rotulos_valor[i].add_theme_color_override("font_color", COR_TITULO)
			"acao_padrao":
				_rotulos_nome[i].text = prefixo + "↺ RESTAURAR JANELA PADRÃO (1152x648)"
				_rotulos_valor[i].text = "[ENTER]" if focado else ""
				_rotulos_valor[i].add_theme_color_override("font_color", COR_TITULO)
			"acao_fechar":
				_rotulos_nome[i].text = prefixo + "✕ VOLTAR (ESC)"
				_rotulos_valor[i].text = "[ENTER]" if focado else ""
				_rotulos_valor[i].add_theme_color_override("font_color", COR_TITULO)

	_rotulo_explicacao.text = _explicacao_do_item(ITENS_MENU[_selecao])

func _explicacao_do_item(chave: String) -> String:
	match chave:
		"modo_tela":
			return MODOS_TELA[_idx_modo]["desc"]
		"resolucao":
			return "Define o tamanho em pixels para os modos Janela e Janela sem Bordas. A cena e a HUD escalam automaticamente sem perder nitidez."
		"escala":
			return ESCALAS[_idx_escala]["desc"]
		"vsync":
			return VSYNC_OPCOES[_idx_vsync]["desc"]
		"acao_aplicar":
			return "Aplica imediatamente a resolução e o modo de tela escolhidos e salva a preferência."
		"acao_padrao":
			return "Volta para o modo Janela em 1152 x 648 com VSync ligado."
		"acao_fechar":
			return "Fecha o menu de opções de tela."
	return ""

func _alterar_valor(delta: int):
	var chave: String = ITENS_MENU[_selecao]
	match chave:
		"modo_tela":
			_idx_modo = (_idx_modo + delta + MODOS_TELA.size()) % MODOS_TELA.size()
		"resolucao":
			_idx_resolucao = (_idx_resolucao + delta + RESOLUCOES.size()) % RESOLUCOES.size()
		"escala":
			_idx_escala = (_idx_escala + delta + ESCALAS.size()) % ESCALAS.size()
		"vsync":
			_idx_vsync = (_idx_vsync + delta + VSYNC_OPCOES.size()) % VSYNC_OPCOES.size()
		_:
			return
	aplicar_configuracoes()
	_salvar_preferencias()
	_atualizar_visual()

func _executar_selecao():
	var chave: String = ITENS_MENU[_selecao]
	match chave:
		"modo_tela", "resolucao", "escala", "vsync":
			_alterar_valor(1)
		"acao_aplicar":
			aplicar_configuracoes()
			_salvar_preferencias()
			_atualizar_visual()
		"acao_padrao":
			restaurar_padroes()
		"acao_fechar":
			fechar()

func _on_linha_hover(indice: int):
	if _aberto and _selecao != indice:
		_selecao = indice
		_atualizar_visual()

func _on_linha_gui_input(evento: InputEvent, indice: int):
	if not _aberto:
		return
	if evento is InputEventMouseButton and evento.pressed:
		_selecao = indice
		if evento.button_index == MOUSE_BUTTON_LEFT:
			_executar_selecao()
		elif evento.button_index == MOUSE_BUTTON_RIGHT:
			_alterar_valor(-1)

func _input(evento: InputEvent):
	if not (evento is InputEventKey) or not evento.pressed or evento.echo:
		return

	# O F11 vale em qualquer tela, com o menu aberto ou não.
	if evento.keycode == KEY_F11:
		alternar_tela_cheia_rapido()
		get_viewport().set_input_as_handled()
		return

	if not _aberto:
		return

	var tecla: int = evento.keycode
	if tecla == KEY_W or tecla == KEY_UP:
		_selecao = (_selecao - 1 + ITENS_MENU.size()) % ITENS_MENU.size()
		_atualizar_visual()
		get_viewport().set_input_as_handled()
	elif tecla == KEY_S or tecla == KEY_DOWN:
		_selecao = (_selecao + 1) % ITENS_MENU.size()
		_atualizar_visual()
		get_viewport().set_input_as_handled()
	elif tecla == KEY_A or tecla == KEY_LEFT:
		_alterar_valor(-1)
		get_viewport().set_input_as_handled()
	elif tecla == KEY_D or tecla == KEY_RIGHT:
		_alterar_valor(1)
		get_viewport().set_input_as_handled()
	elif tecla == KEY_ENTER or tecla == KEY_KP_ENTER or tecla == KEY_SPACE:
		_executar_selecao()
		get_viewport().set_input_as_handled()
	elif tecla == KEY_ESCAPE:
		fechar()
		get_viewport().set_input_as_handled()

func _criar_label(tamanho: int, cor: Color) -> Label:
	var rotulo := Label.new()
	if _fonte:
		rotulo.add_theme_font_override("font", _fonte)
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	rotulo.add_theme_constant_override("shadow_offset_x", 1)
	rotulo.add_theme_constant_override("shadow_offset_y", 1)
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rotulo
