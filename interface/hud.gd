class_name Hud
extends CanvasLayer

# Painel do jogador. No canto superior esquerdo ficam a barra de vida, a sala e
# a profundidade, os contadores de inimigos, frascos e armas, a arma equipada e
# as melhorias; no topo, a barra do chefe (só na sala final); no meio da tela,
# os anúncios de vitória e derrota.
#
# A linha da sala só muda na troca de sala, e o Main a pede com
# atualizar_sala(). Vida, contadores e chefe são atualizados por relógio aqui
# mesmo. Antes o número de inimigos só era recalculado na troca de sala e ficava
# errado assim que um deles morria. Durante a geração no Modo Observador o painel
# some para não competir com a HUD do Observador.

## Barra de vida do pacote MediavelFree. A arte já vinha com o vermelho
## desenhado; fizemos uma versão vazia e o preenchimento virou um retângulo
## controlado por código, para acompanhar a vida.
##
## Uma versão anterior punha a moldura num VBoxContainer junto com o texto. O
## container estica os filhos até a largura do mais largo, então a moldura ia a
## uns 450 px e o preenchimento ficava nos 165 px do trilho: com vida cheia a
## barra parecia pela metade. Por isso o painel é um Panel comum e cada peça tem
## posição própria.
const BARRA_ESCALA := 3.0
const TRILHO := Rect2(3, 2, 55, 8) # medido na arte, em pixels da textura
const BARRA_TAM := Vector2(61, 12) # tamanho da textura, em pixels

const COR_TEXTO := Color(0.94, 0.96, 0.93)
const COR_TEXTO_FRACO := Color(0.62, 0.71, 0.66)
const COR_DESTAQUE := Color(1.0, 0.84, 0.45)
const COR_VIDA_CHEIA := Color("#4aa356")
const COR_VIDA_BAIXA := Color("#c41a2f")

const MARGEM_PAINEL := 12.0
const LARGURA_PAINEL := 268.0
const LARGURA_BARRA_CHEFE := 380.0
const LARGURA_RECARGA := 114.0
const ALTURA_RECARGA := 5.0

## Intervalo entre atualizações dos medidores de texto. As barras de recarga
## acompanham cada quadro para não parecerem engasgadas.
const INTERVALO_MEDIDORES := 0.08

var _mapa: GeradorMapa

var _painel_jogador: Panel
var _preenchimento_vida: ColorRect
var _preenchimento_ataque: ColorRect
var _preenchimento_esquiva: ColorRect
var _rotulo_vida: Label
var _rotulo_sala: Label
var _rotulo_contadores: Label
var _rotulo_arma: Label
var _rotulo_melhorias: Label
var _painel_chefe: Control
var _titulo_chefe: Label
var _preenchimento_chefe: ColorRect
var _anuncio: Label
var _ajuda: Label
var _tempo_medidores: float = 0.0

func _init(mapa: GeradorMapa):
	_mapa = mapa
	name = "HUDJogo"
	layer = 2
	_montar()

func _process(delta: float):
	if _mapa != null and _painel_jogador != null:
		var gerando_obs := _mapa.esta_gerando()
		_painel_jogador.visible = not gerando_obs
		if _ajuda != null:
			_ajuda.visible = not gerando_obs

	_atualizar_barras_recarga()

	_tempo_medidores += delta
	if _tempo_medidores >= INTERVALO_MEDIDORES:
		_tempo_medidores = 0.0
		atualizar_medidores()

func esconder(escondido: bool):
	visible = not escondido

## Recado grande no meio da tela (fim de masmorra ou derrota).
func anunciar(texto: String, cor: Color):
	if _anuncio == null:
		return
	_anuncio.text = texto
	_anuncio.add_theme_color_override("font_color", cor)
	_anuncio.visible = texto != ""

func limpar_anuncio():
	if _anuncio:
		_anuncio.visible = false

## A linha da sala. Chamada pelo Main a cada troca de sala.
func atualizar_sala(sala: GrafoSalas.SalaDungeon, visitadas: int, total: int):
	if _rotulo_sala == null or sala == null:
		return

	var sufixo_modo := "   [OBS]" if (_mapa and _mapa.modo_observador) else ""
	if sala.eh_final:
		_rotulo_sala.text = "CLAREIRA FINAL" + sufixo_modo
		_rotulo_sala.add_theme_color_override("font_color", COR_DESTAQUE)
	else:
		_rotulo_sala.text = "SALA %d / %d    PROF. %d%s" % [
			visitadas, total, sala.profundidade, sufixo_modo]
		_rotulo_sala.add_theme_color_override("font_color",
			COR_DESTAQUE if (_mapa and _mapa.modo_observador) else COR_TEXTO)
	atualizar_medidores()

func _atualizar_barras_recarga():
	if _mapa == null or _preenchimento_ataque == null or _preenchimento_esquiva == null:
		return
	var jogador = _mapa.player_instance
	if not is_instance_valid(jogador):
		return

	var p_atk: float = jogador.progresso_recarga_ataque()
	_preenchimento_ataque.size.x = LARGURA_RECARGA * p_atk
	_preenchimento_ataque.color = Color(0.95, 0.85, 0.45, 0.95) if p_atk >= 0.999 \
		else Color(0.65, 0.58, 0.32, 0.70)

	var p_esq: float = jogador.progresso_recarga_esquiva()
	_preenchimento_esquiva.size.x = LARGURA_RECARGA * p_esq
	_preenchimento_esquiva.color = Color(0.48, 0.86, 0.98, 0.95) if p_esq >= 0.999 \
		else Color(0.32, 0.56, 0.68, 0.70)

## Vida, contadores, arma, melhorias e barra do chefe.
func atualizar_medidores():
	if _preenchimento_vida == null or _mapa == null:
		return

	var jogador = _mapa.player_instance
	var vida := 0.0
	var vida_max := 0.0
	if is_instance_valid(jogador):
		vida = jogador.vida
		vida_max = jogador.vida_max

	var proporcao: float = 0.0 if vida_max <= 0.0 else clamp(vida / vida_max, 0.0, 1.0)
	_preenchimento_vida.size.x = TRILHO.size.x * BARRA_ESCALA * proporcao
	_preenchimento_vida.color = COR_VIDA_BAIXA.lerp(COR_VIDA_CHEIA, proporcao)
	if _mapa.modo_observador:
		_rotulo_vida.text = "INVENCÍVEL"
	else:
		_rotulo_vida.text = "%d / %d" % [int(ceil(vida)), int(vida_max)]

	var vivos := 0
	var chefe = null
	for i in get_tree().get_nodes_in_group("inimigos"):
		if not is_instance_valid(i):
			continue
		vivos += 1
		if i.eh_chefe:
			chefe = i
	var itens := 0
	for i in get_tree().get_nodes_in_group("itens"):
		if is_instance_valid(i):
			itens += 1
	var armas := 0
	for a in get_tree().get_nodes_in_group("armas"):
		if is_instance_valid(a):
			armas += 1
	_rotulo_contadores.text = "INIMIGOS %d   ITENS %d   ARMAS %d" % [vivos, itens, armas]

	if is_instance_valid(jogador) and jogador.tem_arma():
		var arma = jogador.arma_equipada
		var cadencia: float = 1.0 / max(0.05, float(jogador.recarga_efetiva()))
		_rotulo_arma.text = "%s  ·  dano %d  ·  alc %d  ·  %.1f/s" % [
			arma["nome"], int(round(jogador.dano_efetivo())),
			int(round(jogador.alcance_efetivo())), cadencia]
		_rotulo_arma.add_theme_color_override("font_color", arma["cor"])
	else:
		_rotulo_arma.text = "Desarmado  ·  dano %d  ·  alc %d" % [
			int(round(jogador.dano_efetivo())),
			int(round(jogador.alcance_efetivo()))] if is_instance_valid(jogador) else ""
		_rotulo_arma.add_theme_color_override("font_color", COR_TEXTO_FRACO)

	var partes: Array[String] = []
	if is_instance_valid(jogador):
		if jogador.bonus["vida_max"] > 0.0:
			partes.append("VIG +%d" % int(jogador.bonus["vida_max"]))
		if jogador.bonus["velocidade"] > 0.0:
			partes.append("VEL +%d" % int(jogador.bonus["velocidade"]))
		if jogador.bonus["dano"] > 0.0:
			partes.append("DAN +%d" % int(jogador.bonus["dano"]))
	_rotulo_melhorias.text = "  ".join(partes)

	_painel_chefe.visible = (chefe != null and not _mapa.esta_gerando())
	if chefe != null:
		var p: float = clamp(chefe.vida / chefe.vida_max, 0.0, 1.0)
		_preenchimento_chefe.size.x = (LARGURA_BARRA_CHEFE - 6.0) * p
		if _titulo_chefe != null:
			var pc: Dictionary = Perfis.CHEFES.get(chefe.variante_chefe, Perfis.CHEFE)
			_titulo_chefe.text = "%s — CHEFE DA CLAREIRA" % str(pc.get("nome", "Guardião")).to_upper()

# --- Montagem ---
func _montar():
	var barra_px := BARRA_TAM * BARRA_ESCALA
	_painel_jogador = Panel.new()
	_painel_jogador.position = Vector2(MARGEM_PAINEL, MARGEM_PAINEL)
	_painel_jogador.size = Vector2(LARGURA_PAINEL, 12 + barra_px.y + 114)
	_painel_jogador.add_theme_stylebox_override("panel", _estilo_painel())
	_painel_jogador.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_painel_jogador)

	var moldura := TextureRect.new()
	moldura.texture = load("res://arte/barra_vazia.png")
	moldura.stretch_mode = TextureRect.STRETCH_SCALE
	moldura.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	moldura.position = Vector2(12, 12)
	moldura.size = barra_px
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel_jogador.add_child(moldura)

	_preenchimento_vida = ColorRect.new()
	_preenchimento_vida.color = COR_VIDA_CHEIA
	_preenchimento_vida.position = TRILHO.position * BARRA_ESCALA
	_preenchimento_vida.size = TRILHO.size * BARRA_ESCALA
	_preenchimento_vida.mouse_filter = Control.MOUSE_FILTER_IGNORE
	moldura.add_child(_preenchimento_vida)

	_rotulo_vida = _rotulo(13, COR_TEXTO)
	_rotulo_vida.position = Vector2(12, 12)
	_rotulo_vida.size = barra_px
	_rotulo_vida.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rotulo_vida.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_painel_jogador.add_child(_rotulo_vida)

	var y_recarga := 12 + barra_px.y + 6
	_preenchimento_ataque = _criar_indicador_recarga(
		_painel_jogador, Vector2(13, y_recarga), "GOLPE [J]", Color(0.95, 0.85, 0.45))
	_preenchimento_esquiva = _criar_indicador_recarga(
		_painel_jogador, Vector2(13 + LARGURA_RECARGA + 14, y_recarga), "ESQUIVA [Shift]", Color(0.48, 0.86, 0.98))

	_rotulo_sala = _rotulo(15, COR_TEXTO)
	_rotulo_sala.position = Vector2(13, 12 + barra_px.y + 30)
	_painel_jogador.add_child(_rotulo_sala)

	_rotulo_contadores = _rotulo(13, COR_TEXTO_FRACO)
	_rotulo_contadores.position = Vector2(13, 12 + barra_px.y + 51)
	_painel_jogador.add_child(_rotulo_contadores)

	_rotulo_arma = _rotulo(13, COR_TEXTO_FRACO)
	_rotulo_arma.position = Vector2(13, 12 + barra_px.y + 71)
	_painel_jogador.add_child(_rotulo_arma)

	_rotulo_melhorias = _rotulo(13, COR_DESTAQUE)
	_rotulo_melhorias.position = Vector2(13, 12 + barra_px.y + 91)
	_painel_jogador.add_child(_rotulo_melhorias)

	# Barra do chefe, centralizada no topo.
	_painel_chefe = Control.new()
	_painel_chefe.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_painel_chefe.position = Vector2(-LARGURA_BARRA_CHEFE / 2.0, 16)
	_painel_chefe.size = Vector2(LARGURA_BARRA_CHEFE, 44)
	_painel_chefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel_chefe.visible = false
	add_child(_painel_chefe)

	_titulo_chefe = _rotulo(14, COR_DESTAQUE)
	_titulo_chefe.size = Vector2(LARGURA_BARRA_CHEFE, 18)
	_titulo_chefe.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_titulo_chefe.text = "GUARDIÃO ANCIÃO — CHEFE DA CLAREIRA"
	_painel_chefe.add_child(_titulo_chefe)

	var trilho_chefe := Panel.new()
	trilho_chefe.position = Vector2(0, 24)
	trilho_chefe.size = Vector2(LARGURA_BARRA_CHEFE, 16)
	var estilo_trilho := _estilo_painel()
	estilo_trilho.bg_color = Color(0.12, 0.04, 0.05, 0.85)
	estilo_trilho.border_color = Color(0, 0, 0, 0.7)
	estilo_trilho.set_border_width_all(2)
	trilho_chefe.add_theme_stylebox_override("panel", estilo_trilho)
	trilho_chefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_painel_chefe.add_child(trilho_chefe)

	_preenchimento_chefe = ColorRect.new()
	_preenchimento_chefe.color = Color("#c9432f")
	_preenchimento_chefe.position = Vector2(3, 3)
	_preenchimento_chefe.size = Vector2(LARGURA_BARRA_CHEFE - 6, 10)
	_preenchimento_chefe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	trilho_chefe.add_child(_preenchimento_chefe)

	# Anúncios de vitória e derrota.
	_anuncio = _rotulo(22, COR_TEXTO)
	_anuncio.set_anchors_preset(Control.PRESET_FULL_RECT)
	_anuncio.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_anuncio.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_anuncio.visible = false
	add_child(_anuncio)

	# Ajuda de controles no rodapé.
	_ajuda = _rotulo(12, Color(0.68, 0.77, 0.72, 0.78))
	_ajuda.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_ajuda.position = Vector2(MARGEM_PAINEL + 2, -28)
	_ajuda.text = "WASD mover   J atacar   Shift esquivar   E pegar   M mapa   L lab   R regerar   Esc pausa"
	add_child(_ajuda)

func _criar_indicador_recarga(pai: Control, pos: Vector2, texto: String, cor: Color) -> ColorRect:
	var lbl := _rotulo(10, COR_TEXTO_FRACO)
	lbl.position = pos
	lbl.text = texto
	pai.add_child(lbl)

	var fundo := ColorRect.new()
	fundo.color = Color(0.08, 0.11, 0.10, 0.85)
	fundo.position = pos + Vector2(0, 13)
	fundo.size = Vector2(LARGURA_RECARGA, ALTURA_RECARGA)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pai.add_child(fundo)

	var barra := ColorRect.new()
	barra.color = cor
	barra.position = Vector2.ZERO
	barra.size = Vector2(LARGURA_RECARGA, ALTURA_RECARGA)
	barra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fundo.add_child(barra)
	return barra

func _estilo_painel() -> StyleBoxFlat:
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.03, 0.05, 0.05, 0.68)
	estilo.border_color = Color(1, 1, 1, 0.12)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(6)
	return estilo

func _rotulo(tamanho: int, cor: Color) -> Label:
	var rotulo := Label.new()
	var fonte: Font = load("res://arte/BoldPixels.ttf")
	if fonte:
		rotulo.add_theme_font_override("font", fonte)
	rotulo.add_theme_font_size_override("font_size", tamanho)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.85))
	rotulo.add_theme_constant_override("shadow_offset_x", 1)
	rotulo.add_theme_constant_override("shadow_offset_y", 1)
	rotulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rotulo

