extends Node

# Efeitos visuais criados em código, sem cenas próprias: número de dano, clarão
# de impacto, poeira, golpes de cada arma e ataques dos inimigos. Também guarda
# as texturas compartilhadas (sombra, folha, poeira), para que dezenas de nós
# por sala não gerem a mesma imagem cada um.
#
# É um autoload ("Efeitos"), o único ponto em que o projeto abre mão de passar
# dependências por parâmetro: todo mundo precisa de retorno visual, e injetá-lo
# em cada construtor acoplaria mais do que resolve.

## Quanto tempo o número de dano fica na tela.
const DURACAO_NUMERO := 0.7
## Quanto ele sobe nesse tempo.
const SUBIDA_NUMERO := 26.0
const DURACAO_IMPACTO := 0.22

# Número de dano subindo a partir da entidade atingida.
func numero_de_dano(origem: Node2D, valor: float, cor: Color = Color.WHITE):
	if origem == null or not is_instance_valid(origem) or origem.get_parent() == null:
		return

	var rotulo := Label.new()
	rotulo.text = "-%d" % int(round(valor))
	rotulo.z_index = 100
	rotulo.add_theme_font_size_override("font_size", 12)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	rotulo.add_theme_constant_override("shadow_offset_x", 1)
	rotulo.add_theme_constant_override("shadow_offset_y", 1)
	# Sem esta linha o rótulo é ordenado pelo Y-Sort e some atrás das entidades.
	rotulo.top_level = true
	rotulo.global_position = origem.global_position + Vector2(-8, -22)
	origem.get_parent().add_child(rotulo)

	# Leve espalhamento horizontal, para dois golpes seguidos não se sobreporem.
	var desvio := randf_range(-6.0, 6.0)
	var tween := rotulo.create_tween()
	tween.set_parallel(true)
	tween.tween_property(rotulo, "global_position",
		rotulo.global_position + Vector2(desvio, -SUBIDA_NUMERO), DURACAO_NUMERO) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(rotulo, "modulate:a", 0.0, DURACAO_NUMERO) \
		.set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(rotulo.queue_free)

# Texto curto subindo a partir de um ponto, usado ao pegar um frasco. Mesma
# mecânica do número de dano.
func aviso(pai: Node, posicao: Vector2, texto: String, cor: Color = Color.WHITE):
	if pai == null or not is_instance_valid(pai):
		return

	var rotulo := Label.new()
	rotulo.text = texto
	rotulo.z_index = 100
	rotulo.add_theme_font_size_override("font_size", 11)
	rotulo.add_theme_color_override("font_color", cor)
	rotulo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	rotulo.add_theme_constant_override("shadow_offset_x", 1)
	rotulo.add_theme_constant_override("shadow_offset_y", 1)
	rotulo.top_level = true
	rotulo.global_position = posicao + Vector2(-24, -20)
	pai.add_child(rotulo)

	var tween := rotulo.create_tween()
	tween.set_parallel(true)
	tween.tween_property(rotulo, "global_position",
		rotulo.global_position + Vector2(0, -22), 0.9).set_ease(Tween.EASE_OUT)
	tween.tween_property(rotulo, "modulate:a", 0.0, 0.9).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(rotulo.queue_free)

# Clarão curto no ponto do impacto.
func impacto(pai: Node, posicao: Vector2, cor: Color = Color(1, 0.95, 0.7, 0.75)):
	if pai == null or not is_instance_valid(pai):
		return

	var marca := Sprite2D.new()
	marca.texture = _textura_impacto()
	marca.modulate = cor
	marca.z_index = 90
	marca.top_level = true
	marca.global_position = posicao
	marca.scale = Vector2(0.25, 0.25)
	marca.rotation = randf_range(0.0, TAU)
	pai.add_child(marca)

	var tween := marca.create_tween()
	tween.set_parallel(true)
	tween.tween_property(marca, "scale", Vector2(0.75, 0.75), DURACAO_IMPACTO) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(marca, "modulate:a", 0.0, DURACAO_IMPACTO)
	tween.chain().tween_callback(marca.queue_free)

# Baforada de poeira no arranque do dash: várias partículas curtas saindo de
# um ponto.
func poeira(pai: Node, posicao: Vector2, direcao: Vector2, quantidade: int = 6):
	if pai == null or not is_instance_valid(pai):
		return

	for i in range(quantidade):
		var grao := Sprite2D.new()
		grao.texture = _textura_poeira()
		grao.modulate = Color(0.86, 0.78, 0.62, 0.55)
		grao.z_index = 80
		grao.top_level = true
		grao.global_position = posicao + Vector2(randf_range(-4, 4), randf_range(-2, 6))
		grao.scale = Vector2(0.16, 0.16)
		pai.add_child(grao)

		# Sai no sentido oposto ao movimento, como poeira levantada.
		var solta: Vector2 = -direcao.rotated(randf_range(-0.7, 0.7)) * randf_range(14.0, 30.0)
		var tween := grao.create_tween()
		tween.set_parallel(true)
		tween.tween_property(grao, "global_position", grao.global_position + solta, 0.32) \
			.set_ease(Tween.EASE_OUT)
		tween.tween_property(grao, "scale", Vector2(0.42, 0.42), 0.32).set_ease(Tween.EASE_OUT)
		tween.tween_property(grao, "modulate:a", 0.0, 0.32)
		tween.chain().tween_callback(grao.queue_free)

# --- Golpes por arma (folhas de FX do Ninja Adventure e rastros em código) ---
# arco_de_golpe é o genérico: uma meia-lua à frente do jogador e dois rastros
# menores atrás. As outras funções dão a cada arma o seu desenho:
#   martelo  arremesso, impacto no chão e onda de choque
#   espada   dois cortes rápidos, levemente deslocados
#   lança    estocada reta com cone de vento
#   machado  giro pesado em volta do corpo
#   adaga    dois cortes cruzados quase simultâneos
#   sabre    arco amplo em meia-lua
func arco_de_golpe(pai: Node, origem: Vector2, direcao: Vector2, alcance: float):
	if pai == null or not is_instance_valid(pai):
		return

	var angulo := direcao.angle()
	_lamina(pai, origem + direcao * (alcance * 0.75), angulo, 1.0, 0.0)
	_lamina(pai, origem + direcao * (alcance * 0.55), angulo, 0.72, 0.035)
	_lamina(pai, origem + direcao * (alcance * 0.38), angulo, 0.48, 0.07)

func corte_espada(pai: Node, origem: Vector2, direcao: Vector2, alcance: float, cor: Color = Color.WHITE):
	if pai == null or not is_instance_valid(pai):
		return
	var angulo := direcao.angle()
	var perp := Vector2(-direcao.y, direcao.x)
	_lamina_custom(pai, origem + direcao * (alcance * 0.78) + perp * 3.0, angulo, 0.95, 0.0, false, cor, 0.12)
	_lamina_custom(pai, origem + direcao * (alcance * 0.55) + perp * 1.5, angulo, 0.68, 0.025, false, cor, 0.12)

func estocada_lanca(pai: Node, origem: Vector2, direcao: Vector2, alcance: float, cor: Color = Color(0.90, 1.00, 0.92)):
	if pai == null or not is_instance_valid(pai):
		return
	var angulo := direcao.angle()
	var perp := Vector2(-direcao.y, direcao.x)
	_tocar_fx_folha(pai, "res://arte/fx_estocada.png", 32, 32, 5, 24.0,
		origem + direcao * (alcance * 0.68), angulo, Vector2(1.35, 1.15), cor)
	for mult_lat in [0.0, -5.0, 5.0]:
		var traco := Sprite2D.new()
		traco.texture = _textura_estocada()
		traco.modulate = Color(cor.r, cor.g, cor.b, 0.95 if mult_lat == 0.0 else 0.58)
		traco.z_index = 95
		traco.top_level = true
		traco.global_position = origem + direcao * 10.0 + perp * mult_lat
		traco.rotation = angulo
		var esc_Comp: float = 1.15 if mult_lat == 0.0 else 0.78
		traco.scale = Vector2(0.35 * esc_Comp, 0.28)
		pai.add_child(traco)

		var tw := traco.create_tween()
		tw.set_parallel(true)
		tw.tween_property(traco, "global_position",
			origem + direcao * (alcance * (0.95 if mult_lat == 0.0 else 0.72)) + perp * (mult_lat * 0.4), 0.14) \
			.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(traco, "scale", Vector2(1.15 * esc_Comp, 0.18), 0.14).set_ease(Tween.EASE_OUT)
		tw.tween_property(traco, "modulate:a", 0.0, 0.16).set_ease(Tween.EASE_IN)
		tw.chain().tween_callback(traco.queue_free)

	impacto(pai, origem + direcao * (alcance * 0.95), cor)

func impacto_martelo(pai: Node, origem: Vector2, direcao: Vector2, alcance: float, cor: Color = Color(1.0, 0.88, 0.68)):
	if pai == null or not is_instance_valid(pai):
		return
	var ponto_impacto: Vector2 = origem + direcao * (alcance * 0.80)
	# O ícone do martelo voa girando até o ponto de impacto.
	var tex_icones: Texture2D = load("res://arte/armas_icones.png")
	if tex_icones != null:
		var atlas := AtlasTexture.new()
		atlas.atlas = tex_icones
		atlas.region = Rect2(5 * 32, 0, 32, 32)
		var proj := Sprite2D.new()
		proj.texture = atlas
		proj.modulate = cor
		proj.z_index = 96
		proj.top_level = true
		proj.global_position = origem + Vector2(0, -10)
		proj.scale = Vector2(1.15, 1.15)
		proj.rotation = direcao.angle() - 1.2
		pai.add_child(proj)

		var tw_p := proj.create_tween()
		tw_p.set_parallel(true)
		tw_p.tween_property(proj, "global_position", ponto_impacto, 0.10) \
			.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw_p.tween_property(proj, "rotation", direcao.angle() + 2.2, 0.10)
		tw_p.chain().tween_property(proj, "modulate:a", 0.0, 0.12)
		tw_p.chain().tween_callback(proj.queue_free)

	# Rochas saltando no ponto de impacto (folha de 14 quadros de 30x30).
	_tocar_fx_folha(pai, "res://arte/fx_impacto_rocha.png", 30, 30, 14, 28.0,
		ponto_impacto, 0.0, Vector2(1.50, 1.50), cor, 0.06)

	# Onda de choque achatada, que só aparece depois que o martelo chega.
	var onda := Sprite2D.new()
	onda.texture = _textura_impacto()
	onda.modulate = Color(cor.r, cor.g, cor.b, 0.0)
	onda.z_index = 88
	onda.top_level = true
	onda.global_position = ponto_impacto
	onda.scale = Vector2(0.3, 0.22)
	pai.add_child(onda)

	var tw_o := onda.create_tween()
	tw_o.tween_interval(0.06)
	tw_o.set_parallel(true)
	tw_o.tween_property(onda, "modulate:a", 0.92, 0.03)
	tw_o.tween_property(onda, "scale", Vector2(2.35, 1.75), 0.28).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw_o.chain().tween_property(onda, "modulate:a", 0.0, 0.10)
	tw_o.chain().tween_callback(onda.queue_free)

	poeira(pai, ponto_impacto, -direcao, 8)

func giro_machado(pai: Node, origem: Vector2, direcao: Vector2, alcance: float, cor: Color = Color(1.0, 0.86, 0.80)):
	if pai == null or not is_instance_valid(pai):
		return
	var angulo := direcao.angle()
	_tocar_fx_folha(pai, "res://arte/fx_giro.png", 32, 32, 4, 18.0,
		origem + direcao * (alcance * 0.45), angulo, Vector2(1.55, 1.55), cor)
	_lamina_custom(pai, origem + direcao * (alcance * 0.65), angulo - 0.45, 1.25, 0.0, false, cor, 0.20)
	_lamina_custom(pai, origem + direcao * (alcance * 0.65), angulo + 0.45, 1.15, 0.05, false, cor, 0.20)
	poeira(pai, origem, direcao, 5)

func rajada_adaga(pai: Node, origem: Vector2, direcao: Vector2, alcance: float, cor: Color = Color(0.85, 0.94, 1.00)):
	if pai == null or not is_instance_valid(pai):
		return
	var angulo := direcao.angle()
	var perp := Vector2(-direcao.y, direcao.x)
	_lamina_custom(pai, origem + direcao * (alcance * 0.72) + perp * 5.0, angulo - 0.2, 0.68, 0.0, false, cor, 0.09)
	_lamina_custom(pai, origem + direcao * (alcance * 0.82) - perp * 5.0, angulo + 0.2, 0.72, 0.055, true, cor, 0.09)
	_tocar_fx_folha(pai, "res://arte/fx_corte_duplo.png", 32, 32, 4, 28.0,
		origem + direcao * (alcance * 0.70), angulo + PI * 0.5, Vector2(0.95, 0.95), cor)

func corte_sabre(pai: Node, origem: Vector2, direcao: Vector2, alcance: float, cor: Color = Color(1.0, 0.92, 0.72)):
	if pai == null or not is_instance_valid(pai):
		return
	var angulo := direcao.angle()
	_tocar_fx_folha(pai, "res://arte/fx_corte_curvo.png", 32, 32, 4, 20.0,
		origem + direcao * (alcance * 0.70), angulo, Vector2(1.35, 1.35), cor)
	_lamina_custom(pai, origem + direcao * (alcance * 0.85), angulo, 1.15, 0.0, false, cor, 0.16)
	_lamina_custom(pai, origem + direcao * (alcance * 0.60), angulo, 0.82, 0.03, false, cor, 0.16)


func _tocar_fx_folha(pai: Node, caminho: String, larg_q: int, alt_q: int, total_q: int,
		fps: float, posicao: Vector2, rotacao: float, escala: Vector2,
		cor: Color = Color.WHITE, atraso: float = 0.0):
	var tex: Texture2D = load(caminho)
	if tex == null:
		return
	var qf := SpriteFrames.new()
	qf.remove_animation("default")
	qf.add_animation("fx")
	for i in range(total_q):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * larg_q, 0, larg_q, alt_q)
		qf.add_frame("fx", atlas)
	qf.set_animation_speed("fx", fps)
	qf.set_animation_loop("fx", false)

	var sp := AnimatedSprite2D.new()
	sp.sprite_frames = qf
	sp.z_index = 94
	sp.top_level = true
	sp.global_position = posicao
	sp.rotation = rotacao
	sp.scale = escala
	sp.modulate = cor
	pai.add_child(sp)

	if atraso > 0.0:
		sp.visible = false
		var tw := sp.create_tween()
		tw.tween_interval(atraso)
		tw.tween_callback(func():
			if is_instance_valid(sp):
				sp.visible = true
				sp.play("fx")
		)
	else:
		sp.play("fx")
	sp.animation_finished.connect(sp.queue_free)

func _lamina_custom(pai: Node, posicao: Vector2, angulo: float, forca: float,
		atraso: float, inverter: bool, cor: Color, duracao: float):
	var corte := Sprite2D.new()
	corte.texture = _textura_corte()
	corte.modulate = Color(cor.r, cor.g, cor.b, 0.0)
	corte.z_index = 95
	corte.top_level = true
	corte.global_position = posicao
	var sinal := -1.0 if inverter else 1.0
	corte.rotation = angulo - 0.50 * sinal
	corte.scale = Vector2(0.42 * forca, 0.30 * forca * sinal)
	pai.add_child(corte)

	var tween := corte.create_tween()
	if atraso > 0.0:
		tween.tween_interval(atraso)
	tween.set_parallel(true)
	tween.tween_property(corte, "modulate:a", 0.92 * min(1.0, forca), 0.04)
	tween.tween_property(corte, "rotation", angulo + 0.55 * sinal, duracao).set_ease(Tween.EASE_OUT)
	tween.tween_property(corte, "scale", Vector2(0.64 * forca, 0.46 * forca * sinal), duracao) \
		.set_ease(Tween.EASE_OUT)
	tween.chain().tween_property(corte, "modulate:a", 0.0, 0.07)
	tween.chain().tween_callback(corte.queue_free)

func _lamina(pai: Node, posicao: Vector2, angulo: float, forca: float, atraso: float):
	_lamina_custom(pai, posicao, angulo, forca, atraso, false, Color(0.85, 0.98, 1.0, 1.0), 0.17)

var _cache_corte: Texture2D = null
var _cache_estocada: Texture2D = null

func _textura_estocada() -> Texture2D:
	if _cache_estocada != null:
		return _cache_estocada
	var larg := 48
	var alt := 16
	var img := Image.create(larg, alt, false, Image.FORMAT_RGBA8)
	for x in range(larg):
		for y in range(alt):
			var u: float = (x + 0.5) / float(larg) # 0 na base, 1 na ponta
			var v: float = abs((y + 0.5) / float(alt) - 0.5) * 2.0
			var largura_cone: float = max(0.05, (1.0 - u * 0.75) * sin(u * PI))
			if v <= largura_cone:
				var a: float = pow(1.0 - v / largura_cone, 0.7) * pow(u, 0.4)
				img.set_pixel(x, y, Color(1, 1, 1, clamp(a, 0.0, 1.0)))
	_cache_estocada = ImageTexture.create_from_image(img)
	return _cache_estocada

# Meia-lua fina: faixa estreita perto da borda de um disco, recortada num setor
# e afinando nas pontas. Sem o afinamento vira um "C" grosso.
func _textura_corte() -> Texture2D:
	if _cache_corte != null:
		return _cache_corte

	var lado := 64
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var centro := Vector2(lado / 2.0, lado / 2.0)
	for x in range(lado):
		for y in range(lado):
			var v := Vector2(x + 0.5, y + 0.5) - centro
			var d: float = v.length() / (lado / 2.0)
			var ang: float = abs(v.angle())
			var setor: float = clamp(1.0 - ang / 0.87, 0.0, 1.0)  # ±50°
			var faixa: float = clamp(1.0 - abs(d - 0.82) * 11.0, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, faixa * pow(setor, 0.7)))
	_cache_corte = ImageTexture.create_from_image(img)
	return _cache_corte

# Poeira: disco macio, cheio no meio e dissolvendo para fora. Antes ela usava a
# textura do impacto, que é um anel, e no chão o anel parecia uma bolha ou um
# objeto solto, não poeira.
var _cache_poeira: Texture2D = null

func _textura_poeira() -> Texture2D:
	if _cache_poeira != null:
		return _cache_poeira

	var lado := 24
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var centro := Vector2(lado / 2.0, lado / 2.0)
	for x in range(lado):
		for y in range(lado):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(centro) / (lado / 2.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(clamp(1.0 - d, 0.0, 1.0), 1.8)))
	_cache_poeira = ImageTexture.create_from_image(img)
	return _cache_poeira

# Textura do impacto: um anel forte na borda e oco no meio, que lê como estalo.
var _cache_impacto: Texture2D = null

func _textura_impacto() -> Texture2D:
	if _cache_impacto != null:
		return _cache_impacto

	var lado := 24
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var centro := Vector2(lado / 2.0, lado / 2.0)
	for x in range(lado):
		for y in range(lado):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(centro) / (lado / 2.0)
			var a: float = clamp(1.0 - abs(d - 0.65) * 3.4, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * (1.0 - d * 0.3)))
	_cache_impacto = ImageTexture.create_from_image(img)
	return _cache_impacto

# --- Texturas de ambiente ---
# Desenhadas uma vez e compartilhadas: gerá-las por nó deixaria lenta a troca
# de sala.

var _cache_sombra_chao: Texture2D = null

## Sombra no chão, usada sob árvores, rochas, inimigos, itens e armas. É uma
## elipse achatada com queda suave; redonda, pareceria uma bola escura.
## Sai branca: quem usa define cor e opacidade no modulate.
func textura_sombra_chao() -> Texture2D:
	if _cache_sombra_chao != null:
		return _cache_sombra_chao

	var larg := 64
	var alt := 32
	var img := Image.create(larg, alt, false, Image.FORMAT_RGBA8)
	var centro := Vector2(larg / 2.0, alt / 2.0)
	for x in range(larg):
		for y in range(alt):
			# Normalizar cada eixo pela sua metade achata o círculo.
			var d := Vector2(
				(x + 0.5 - centro.x) / (larg / 2.0),
				(y + 0.5 - centro.y) / (alt / 2.0)
			).length()
			# Expoente 1.5: miolo cheio antes de dissolver. Com queda linear
			# ficava um halo sem centro.
			img.set_pixel(x, y, Color(1, 1, 1, pow(clamp(1.0 - d, 0.0, 1.0), 1.5)))

	_cache_sombra_chao = ImageTexture.create_from_image(img)
	return _cache_sombra_chao

## Nó de sombra pronto para pendurar num objeto. `largura` em pixels; a altura
## segue a proporção da textura.
## O z_index -1 (relativo ao dono) a põe no plano do LayerTopo: acima do chão e
## abaixo de tudo que o Y-Sort ordena, para nunca cobrir outro objeto.
func sombra_de_chao(largura: float, opacidade: float = 0.30,
		deslocamento: Vector2 = Vector2.ZERO) -> Sprite2D:
	var sombra := Sprite2D.new()
	sombra.name = "SombraChao"
	sombra.texture = textura_sombra_chao()
	sombra.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sombra.modulate = Color(0.04, 0.09, 0.07, opacidade)
	sombra.scale = Vector2(largura / 64.0, largura / 64.0)
	sombra.position = deslocamento
	sombra.z_index = -1
	return sombra

var _cache_folha: Texture2D = null

## Folha solta, para as folhas caindo na clareira. Tem forma de lente (dois
## arcos que se cruzam) para ter ponta; uma elipse pareceria partícula comum.
func textura_folha() -> Texture2D:
	if _cache_folha != null:
		return _cache_folha

	var larg := 16
	var alt := 10
	var img := Image.create(larg, alt, false, Image.FORMAT_RGBA8)
	for x in range(larg):
		for y in range(alt):
			var u: float = (x + 0.5) / larg          # 0..1 ao longo da folha
			var v: float = (y + 0.5) / alt - 0.5     # -0.5..0.5 na largura
			# Meia-largura da lente: zero nas pontas, máxima no meio.
			var meia: float = 0.5 * sin(u * PI)
			var a: float = 0.0
			if meia > 0.001:
				a = pow(clamp(1.0 - abs(v) / meia, 0.0, 1.0), 0.6)
			img.set_pixel(x, y, Color(1, 1, 1, a))

	_cache_folha = ImageTexture.create_from_image(img)
	return _cache_folha

var _cache_anel_agua: Texture2D = null

func _textura_anel_agua() -> Texture2D:
	if _cache_anel_agua != null:
		return _cache_anel_agua
	var larg := 28
	var alt := 16
	var img := Image.create(larg, alt, false, Image.FORMAT_RGBA8)
	var centro := Vector2(larg / 2.0, alt / 2.0)
	for x in range(larg):
		for y in range(alt):
			var d := Vector2(
				(x + 0.5 - centro.x) / (larg / 2.0),
				(y + 0.5 - centro.y) / (alt / 2.0)
			).length()
			# Anel elíptico fino, com pico em d = 0.80.
			if d >= 0.62 and d <= 0.98:
				var pico: float = 1.0 - abs(d - 0.80) / 0.18
				img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clamp(pico, 0.0, 1.0)))
	_cache_anel_agua = ImageTexture.create_from_image(img)
	return _cache_anel_agua

## Anel de ondulação e gotículas ao caminhar sobre água rasa (lagos internos).
func ondulacao_agua(pai: Node, posicao: Vector2, escala_base: float = 1.0):
	if pai == null or not is_instance_valid(pai):
		return
	var anel := Sprite2D.new()
	anel.texture = _textura_anel_agua()
	anel.modulate = Color(0.84, 0.96, 1.0, 0.78)
	anel.z_index = -1
	anel.top_level = true
	anel.global_position = posicao
	anel.scale = Vector2(0.35 * escala_base, 0.35 * escala_base)
	pai.add_child(anel)

	var tw := anel.create_tween()
	tw.set_parallel(true)
	tw.tween_property(anel, "scale", Vector2(1.18 * escala_base, 1.18 * escala_base), 0.42) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(anel, "modulate:a", 0.0, 0.42).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(anel.queue_free)

	for i in range(2):
		var gota := Sprite2D.new()
		gota.texture = _textura_poeira()
		gota.modulate = Color(0.82, 0.96, 1.0, 0.70)
		gota.z_index = 80
		gota.top_level = true
		gota.global_position = posicao + Vector2(randf_range(-4.0, 4.0), randf_range(-2.0, 2.0))
		gota.scale = Vector2(0.11 * escala_base, 0.11 * escala_base)
		pai.add_child(gota)
		var salto := Vector2(randf_range(-10.0, 10.0), randf_range(-10.0, -4.0))
		var tw_g := gota.create_tween()
		tw_g.set_parallel(true)
		tw_g.tween_property(gota, "global_position", gota.global_position + salto, 0.24).set_ease(Tween.EASE_OUT)
		tw_g.tween_property(gota, "modulate:a", 0.0, 0.24)
		tw_g.chain().tween_callback(gota.queue_free)

# --- Ataques dos inimigos e chefes ---
var _cache_pedaco_terra: Texture2D = null

func _textura_pedaco_terra() -> Texture2D:
	if _cache_pedaco_terra != null:
		return _cache_pedaco_terra
	var lado := 10
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var centro := Vector2(4.5, 4.5)
	for x in range(lado):
		for y in range(lado):
			var d: float = (Vector2(x, y) - centro).length()
			# Contorno irregular de torrão, com borda escura.
			var lim: float = 4.2 - 0.6 * abs(sin(float(x * 3 + y * 5)))
			if d <= lim:
				var lum: float = 0.72 if (x + y > 9) else (1.0 if (x + y < 7) else 0.88)
				var borda: bool = d >= lim - 1.05
				if borda:
					img.set_pixel(x, y, Color(0.22, 0.16, 0.12, 1.0))
				else:
					img.set_pixel(x, y, Color(lum, lum * 0.92, lum * 0.80, 1.0))
	_cache_pedaco_terra = ImageTexture.create_from_image(img)
	return _cache_pedaco_terra

## Pedaços de terra ou rocha saltando em arco a partir do ponto de impacto.
func _estilhacos_terra(pai: Node, origem: Vector2, quantidade: int = 6,
		cor: Color = Color(0.76, 0.56, 0.36), alcance_max: float = 24.0, escala_base: float = 1.0):
	if pai == null or not is_instance_valid(pai):
		return
	for i in range(quantidade):
		var pedaco := Sprite2D.new()
		pedaco.texture = _textura_pedaco_terra()
		pedaco.modulate = cor.lightened(randf_range(-0.10, 0.14))
		pedaco.z_index = 92
		pedaco.top_level = true
		pedaco.global_position = origem + Vector2(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0))
		var esc: float = randf_range(0.75, 1.20) * escala_base
		pedaco.scale = Vector2(esc, esc)
		pedaco.rotation = randf_range(0.0, TAU)
		pai.add_child(pedaco)

		var ang: float = (TAU * float(i) / float(max(1, quantidade))) + randf_range(-0.35, 0.35)
		var dist: float = randf_range(alcance_max * 0.45, alcance_max)
		var destino: Vector2 = origem + Vector2(cos(ang), sin(ang) * 0.75) * dist
		var apice: Vector2 = origem.lerp(destino, 0.5) + Vector2(0.0, -randf_range(10.0, 18.0) * escala_base)

		var tw := pedaco.create_tween()
		tw.tween_property(pedaco, "global_position", apice, 0.13).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(pedaco, "rotation", pedaco.rotation + randf_range(-2.6, 2.6), 0.28)
		tw.tween_property(pedaco, "global_position", destino, 0.15).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_interval(0.08)
		tw.tween_property(pedaco, "modulate:a", 0.0, 0.14)
		tw.tween_callback(pedaco.queue_free)

## Efeito de ataque de cada tipo de inimigo; com eh_chefe, o da variante do chefe.
func efeito_ataque_inimigo(pai: Node, origem: Vector2, direcao: Vector2,
		tipo: String, eh_chefe: bool = false, variante_chefe: String = "samurai"):
	if pai == null or not is_instance_valid(pai):
		return
	var dir := direcao.normalized() if direcao.length() > 0.01 else Vector2.DOWN
	var ang := dir.angle()
	var ponto_frente := origem + dir * (22.0 if eh_chefe else 14.0)

	if eh_chefe:
		match variante_chefe:
			"magma":
				# Titã de Magma: pancada no chão com rochas em brasa.
				_tocar_fx_folha(pai, "res://arte/fx_impacto_rocha.png", 30, 30, 14, 28.0,
					ponto_frente, 0.0, Vector2(1.65, 1.65), Color(1.0, 0.62, 0.22))
				_estilhacos_terra(pai, ponto_frente, 8, Color(1.0, 0.52, 0.18), 32.0, 1.25)
				_anel_choque_inimigo(pai, ponto_frente, Color(1.0, 0.48, 0.14, 0.90), 2.2)
				poeira(pai, ponto_frente, -dir, 8)
			"abissal":
				# Devorador Abissal: dois cortes, ciano e violeta.
				_lamina_custom(pai, ponto_frente, ang - 0.30, 1.25, 0.0, false, Color(0.35, 0.88, 1.0), 0.16)
				_lamina_custom(pai, ponto_frente, ang + 0.30, 1.15, 0.04, true, Color(0.55, 0.45, 1.0), 0.16)
				_estilhacos_terra(pai, ponto_frente, 7, Color(0.38, 0.72, 0.92), 28.0, 1.15)
				_anel_choque_inimigo(pai, ponto_frente, Color(0.35, 0.85, 1.0, 0.88), 2.0)
			"campeao":
				# Cervo Ancestral: chifrada verde que levanta torrões.
				_tocar_fx_folha(pai, "res://arte/fx_impacto_rocha.png", 30, 30, 14, 28.0,
					ponto_frente, 0.0, Vector2(1.55, 1.55), Color(0.55, 1.0, 0.72))
				_lamina_custom(pai, ponto_frente, ang, 1.30, 0.0, false, Color(0.48, 1.0, 0.68), 0.15)
				_estilhacos_terra(pai, ponto_frente, 8, Color(0.58, 0.78, 0.44), 30.0, 1.20)
				_anel_choque_inimigo(pai, ponto_frente, Color(0.42, 0.96, 0.64, 0.88), 2.1)
				poeira(pai, ponto_frente, -dir, 7)
			_:
				# Fênix Rubra (padrão): dois cortes de asa e brasas.
				_lamina_custom(pai, ponto_frente, ang - 0.25, 1.30, 0.0, false, Color(1.0, 0.38, 0.24), 0.15)
				_lamina_custom(pai, ponto_frente, ang + 0.25, 1.20, 0.03, true, Color(1.0, 0.86, 0.32), 0.15)
				_tocar_fx_folha(pai, "res://arte/fx_impacto_rocha.png", 30, 30, 14, 30.0,
					ponto_frente, 0.0, Vector2(1.35, 1.35), Color(1.0, 0.72, 0.32))
				_estilhacos_terra(pai, ponto_frente, 7, Color(1.0, 0.64, 0.24), 28.0, 1.15)
				_anel_choque_inimigo(pai, ponto_frente, Color(1.0, 0.45, 0.22, 0.85), 1.9)
		return

	match tipo:
		"brutamontes":
			# Goblin: pancada no chão, como a do martelo.
			_tocar_fx_folha(pai, "res://arte/fx_impacto_rocha.png", 30, 30, 14, 30.0,
				ponto_frente, 0.0, Vector2(1.18, 1.18), Color(0.95, 0.82, 0.62))
			_estilhacos_terra(pai, ponto_frente, 6, Color(0.72, 0.54, 0.36), 22.0, 1.0)
			_anel_choque_inimigo(pai, ponto_frente, Color(0.92, 0.76, 0.48, 0.82), 1.45)
			poeira(pai, ponto_frente, -dir, 5)
		"investidor":
			# Javali: chifrada que levanta torrões.
			_lamina_custom(pai, ponto_frente, ang, 0.90, 0.0, false, Color(1.0, 0.78, 0.45), 0.13)
			_tocar_fx_folha(pai, "res://arte/fx_impacto_rocha.png", 30, 30, 14, 32.0,
				ponto_frente, 0.0, Vector2(1.05, 1.05), Color(0.90, 0.72, 0.50))
			_estilhacos_terra(pai, ponto_frente, 5, Color(0.68, 0.48, 0.32), 20.0, 0.95)
			poeira(pai, origem, -dir, 6)
		"cacador":
			# Lobo: bote com duas garradas.
			var perp := Vector2(-dir.y, dir.x)
			_lamina_custom(pai, ponto_frente + perp * 3.0, ang - 0.28, 0.78, 0.0, false, Color(1.0, 0.92, 0.75), 0.11)
			_lamina_custom(pai, ponto_frente - perp * 3.0, ang + 0.28, 0.78, 0.04, true, Color(1.0, 0.55, 0.42), 0.11)
			_tocar_fx_folha(pai, "res://arte/fx_corte_duplo.png", 32, 32, 4, 28.0,
				ponto_frente, ang + PI * 0.5, Vector2(0.88, 0.88), Color(1.0, 0.86, 0.68))
			_estilhacos_terra(pai, origem, 3, Color(0.66, 0.52, 0.36), 14.0, 0.75)
		"batedor":
			# Vespa: ferroada rápida.
			_tocar_fx_folha(pai, "res://arte/fx_estocada.png", 32, 32, 5, 28.0,
				ponto_frente, ang, Vector2(0.92, 0.82), Color(1.0, 0.92, 0.35))
			impacto(pai, ponto_frente, Color(1.0, 0.90, 0.30, 0.85))
		_:
			# Slime (padrão): esguicho com gotas e anel.
			_anel_choque_inimigo(pai, ponto_frente, Color(0.45, 0.95, 0.52, 0.80), 1.25)
			_estilhacos_terra(pai, ponto_frente, 5, Color(0.42, 0.92, 0.55), 18.0, 0.85)

func _anel_choque_inimigo(pai: Node, pos: Vector2, cor: Color, escala_final: float):
	var onda := Sprite2D.new()
	onda.texture = _textura_impacto()
	onda.modulate = Color(cor.r, cor.g, cor.b, cor.a)
	onda.z_index = 87
	onda.top_level = true
	onda.global_position = pos
	onda.scale = Vector2(0.25, 0.18)
	pai.add_child(onda)

	var tw := onda.create_tween()
	tw.set_parallel(true)
	tw.tween_property(onda, "scale", Vector2(escala_final, escala_final * 0.74), 0.22) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(onda, "modulate:a", 0.0, 0.22).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(onda.queue_free)


