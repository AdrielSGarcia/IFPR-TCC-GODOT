class_name Decoracoes
extends RefCounted

# Cria um nó para cada árvore, pedra ou arbusto que o Terreno marcou na matriz,
# com o desenho, uma colisão pequena na base e a sombra no chão. Também desenha
# os lagos internos (células de MATO fora dos recortes da forma) com contorno
# arredondado e água animada. O GeradorMapa chama instanciar_todas() a cada sala.
#
# A arte da árvore tem 64x96 px (4x6 tiles), mas o tronco termina em y=74 e o
# resto é raiz rasa e transparência. Com a âncora no fim do sexto tile, a caixa
# de colisão tinha de descer até o vazio, senão o jogador parecia entrar atrás
# da árvore estando na frente. Por isso a âncora fica no pé do tronco e a
# colisão cobre só o tronco: o jogador passa livre pela frente e pelos lados
# da copa.

const TEXTURA_VEGETACAO := "res://Top-down_Tileset_32x32.png"

## Objetos do tileset (Cainos Pixel Art Top Down Basic e Mystic Woods). A variante
## sai da posição da célula, então a mesma semente gera sempre o mesmo desenho.
const VARIANTES_ARVORE := [
	{ "atlas": Vector2i(22, 0), "tam": Vector2i(4, 6) }, # Carvalho frondoso (Mystic Woods)
	{ "atlas": Vector2i(18, 0), "tam": Vector2i(4, 6) }, # Árvore silvestre larga (Cainos 1)
	{ "atlas": Vector2i(14, 0), "tam": Vector2i(4, 6) }, # Árvore silvestre alta (Cainos 2)
]

const VARIANTES_ENTULHO := {
	MatrizSala.ARBUSTO_A: [
		{ "atlas": Vector2i(26, 0), "tam": Vector2i(2, 2) }, # Arbusto redondo
		{ "atlas": Vector2i(26, 4), "tam": Vector2i(2, 2) }, # Arbusto florido (Cainos)
	],
	MatrizSala.ARBUSTO_B: [
		{ "atlas": Vector2i(30, 0), "tam": Vector2i(2, 2) }, # Arbusto largo
		{ "atlas": Vector2i(26, 2), "tam": Vector2i(2, 2) }, # Toco com raízes (Mystic Woods)
		{ "atlas": Vector2i(26, 4), "tam": Vector2i(2, 2) }, # Arbusto florido (Cainos)
	],
	MatrizSala.PEDRA_A: [
		{ "atlas": Vector2i(28, 0), "tam": Vector2i(2, 2) }, # Pedra dupla musgosa
		{ "atlas": Vector2i(28, 4), "tam": Vector2i(2, 2) }, # Monólito rúnico (Cainos)
	],
	MatrizSala.PEDRA_B: [
		{ "atlas": Vector2i(28, 2), "tam": Vector2i(2, 2) }, # Pedra arredondada
		{ "atlas": Vector2i(30, 2), "tam": Vector2i(2, 2) }, # Aglomerado de rochas (Cainos)
		{ "atlas": Vector2i(30, 4), "tam": Vector2i(2, 2) }, # Pilar/Lanterna de pedra (Cainos)
	],
}

## Caixa de colisão em pixels, a partir do canto superior esquerdo da arte. Termina
## na base real do objeto (y=74 nas árvores, y=26 nos objetos 32x32), onde a
## sombra e o Y-Sort se apoiam.
const COLISAO_ARVORE := Rect2(25.0, 64.0, 14.0, 10.0)
const COLISAO_ROCHA := Rect2(9.0, 19.0, 14.0, 7.0)
const COLISAO_ARBUSTO := Rect2(10.0, 20.0, 12.0, 6.0)

## Porte da sombra no chão, como fração da largura da base sólida.
const LARGURA_SOMBRA := 2.1
const OPACIDADE_SOMBRA := 0.32
const RECUO_SOMBRA := 2.0

var _gerador: GeradorMapa
var _instanciadas: Array = []
var _lagos: Array = []
var textura: String = TEXTURA_VEGETACAO
var _shader_agua: Shader = null
var _quadros_ondulacao: SpriteFrames = null

func _init(gerador: GeradorMapa):
	_gerador = gerador

func limpar():
	for d in _instanciadas:
		if is_instance_valid(d):
			_gerador.remove_child(d)
			d.queue_free()
	_instanciadas.clear()
	for l in _lagos:
		if is_instance_valid(l):
			_gerador.remove_child(l)
			l.queue_free()
	_lagos.clear()

func instanciar_todas(grid_topo: Array, w: int, h: int, grid: Array = []):
	for x in range(w):
		for y in range(h):
			var id: int = grid_topo[x][y]
			if id == MatrizSala.ARVORE or VARIANTES_ENTULHO.has(id):
				_instanciar(Vector2i(x, y), id)
	if not grid.is_empty():
		_instanciar_lagos(grid, w, h)

func quantidade() -> int:
	return _instanciadas.size()

func lista() -> Array:
	return _instanciadas

func _escolher_desenho(base_tile: Vector2i, id: int) -> Dictionary:
	var h: int = abs((base_tile.x * 73856093) ^ (base_tile.y * 19349663))
	if id == MatrizSala.ARVORE:
		return VARIANTES_ARVORE[h % VARIANTES_ARVORE.size()]
	var opcoes: Array = VARIANTES_ENTULHO.get(id, VARIANTES_ENTULHO[MatrizSala.ARBUSTO_A])
	return opcoes[h % opcoes.size()]

func _caixa_colisao(id: int) -> Rect2:
	if id == MatrizSala.ARVORE:
		return COLISAO_ARVORE
	if id == MatrizSala.PEDRA_A or id == MatrizSala.PEDRA_B:
		return COLISAO_ROCHA
	return COLISAO_ARBUSTO

# O nó fica na base do objeto, menos os 11 px entre a posição do jogador e a
# sola da colisão dele. Assim o Y-Sort não desenha a árvore por cima do jogador
# quando os pés da raposa estão abaixo da base do tronco.
func _instanciar(base_tile: Vector2i, id: int):
	var def: Dictionary = _escolher_desenho(base_tile, id)
	var ts: Vector2i = _gerador.layer_base.tile_set.tile_size
	var tam_px := Vector2(def["tam"] * ts)
	var col: Rect2 = _caixa_colisao(id)

	var origem_px := Vector2(base_tile.x * ts.x, base_tile.y * ts.y)
	var ancora_local := Vector2(tam_px.x / 2.0, col.position.y + col.size.y - 11.0)

	var no := Node2D.new()
	no.name = "Decoracao_%d_%d" % [base_tile.x, base_tile.y]
	no.position = origem_px + ancora_local
	_gerador.add_child(no)

	var canto := -ancora_local

	var atlas := AtlasTexture.new()
	atlas.atlas = load(textura)
	atlas.region = Rect2(Vector2(def["atlas"] * ts), tam_px)

	var sprite := Sprite2D.new()
	sprite.texture = atlas
	sprite.centered = false
	sprite.offset = canto
	no.add_child(sprite)

	# Só o tronco, ou o pé da pedra ou do arbusto, colide.
	var corpo := StaticBody2D.new()
	var forma := CollisionShape2D.new()
	var retangulo := RectangleShape2D.new()
	retangulo.size = col.size
	forma.shape = retangulo
	forma.position = canto + col.position + col.size / 2.0
	corpo.add_child(forma)
	no.add_child(corpo)

	var pe := canto + Vector2(col.position.x + col.size.x / 2.0, col.position.y + col.size.y)
	var sombra: Sprite2D = Efeitos.sombra_de_chao(
		col.size.x * LARGURA_SOMBRA, OPACIDADE_SOMBRA, pe - Vector2(0, RECUO_SOMBRA))
	no.add_child(sombra)
	no.move_child(sombra, 0)

	_instanciadas.append(no)

# --- Lagos ---
# As células de MATO do interior viram lagos arredondados, com ondas na
# margem, cáustica animada (arte/agua_caustica.png) e anéis de ondulação
# (arte/agua_ondulacao.png). Antes eram quadrados estáticos.
func _instanciar_lagos(grid: Array, w: int, h: int):
	var cortes: Array[Rect2i] = Formas.cortes(_gerador.forma_atual, w, h)
	var visitado := {}

	for x in range(1, w - 1):
		for y in range(1, h - 1):
			var cel := Vector2i(x, y)
			if visitado.has(cel) or grid[x][y] != MatrizSala.MATO:
				continue
			if _em_corte(cel, cortes):
				continue

			# Junta as células conectadas (8 vizinhos) num só lago.
			var grupo: Array[Vector2i] = []
			var fila: Array[Vector2i] = [cel]
			visitado[cel] = true
			while not fila.is_empty():
				var atual: Vector2i = fila.pop_back()
				grupo.append(atual)
				for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
						Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
					var viz: Vector2i = atual + d
					if viz.x >= 1 and viz.x < w - 1 and viz.y >= 1 and viz.y < h - 1:
						if not visitado.has(viz) and grid[viz.x][viz.y] == MatrizSala.MATO and not _em_corte(viz, cortes):
							visitado[viz] = true
							fila.append(viz)

			if grupo.size() >= 1:
				_criar_no_lago(grupo)

func _em_corte(cel: Vector2i, cortes: Array[Rect2i]) -> bool:
	for r in cortes:
		if r.has_point(cel):
			return true
	return false

func _paleta_lago(bioma: String) -> Dictionary:
	match bioma:
		"inverno":
			return {
				"borda": Color(0.38, 0.56, 0.68, 0.95),
				"espuma": Color(0.88, 0.96, 1.00, 0.92),
				"raso": Color(0.36, 0.66, 0.86, 0.96),
				"fundo": Color(0.18, 0.42, 0.68, 0.98),
				"brilho": Color(0.92, 0.98, 1.00, 0.78),
				"folha": Color(0.36, 0.62, 0.64, 0.96),
			}
		"pantano":
			return {
				"borda": Color(0.18, 0.28, 0.18, 0.95),
				"espuma": Color(0.56, 0.76, 0.54, 0.82),
				"raso": Color(0.18, 0.44, 0.34, 0.96),
				"fundo": Color(0.10, 0.28, 0.24, 0.98),
				"brilho": Color(0.64, 0.88, 0.68, 0.65),
				"folha": Color(0.30, 0.58, 0.24, 0.96),
			}
		"seco":
			return {
				"borda": Color(0.46, 0.36, 0.22, 0.95),
				"espuma": Color(0.84, 0.94, 0.92, 0.85),
				"raso": Color(0.20, 0.60, 0.64, 0.96),
				"fundo": Color(0.12, 0.38, 0.48, 0.98),
				"brilho": Color(0.82, 0.98, 0.96, 0.72),
				"folha": Color(0.44, 0.64, 0.26, 0.96),
			}
		"outono":
			return {
				"borda": Color(0.38, 0.26, 0.18, 0.95),
				"espuma": Color(0.86, 0.90, 0.84, 0.84),
				"raso": Color(0.20, 0.52, 0.60, 0.96),
				"fundo": Color(0.11, 0.32, 0.44, 0.98),
				"brilho": Color(0.92, 0.92, 0.76, 0.70),
				"folha": Color(0.72, 0.40, 0.20, 0.96),
			}
		_:
			return {
				"borda": Color(0.20, 0.38, 0.26, 0.95),
				"espuma": Color(0.84, 0.96, 0.98, 0.88),
				"raso": Color(0.20, 0.60, 0.70, 0.96),
				"fundo": Color(0.11, 0.36, 0.52, 0.98),
				"brilho": Color(0.88, 0.98, 1.00, 0.75),
				"folha": Color(0.28, 0.66, 0.30, 0.96),
			}

func _obter_shader_agua() -> Shader:
	if _shader_agua != null:
		return _shader_agua
	_shader_agua = Shader.new()
	_shader_agua.code = """
shader_type canvas_item;

uniform sampler2D tex_caustica : repeat_enable, filter_nearest;
uniform vec2 tam_lago = vec2(64.0, 64.0);
uniform vec4 cor_borda : source_color = vec4(0.20, 0.38, 0.26, 0.95);
uniform vec4 cor_espuma : source_color = vec4(0.84, 0.96, 0.98, 0.88);
uniform vec4 cor_raso : source_color = vec4(0.20, 0.60, 0.70, 0.96);
uniform vec4 cor_fundo : source_color = vec4(0.11, 0.36, 0.52, 0.98);
uniform vec4 cor_brilho : source_color = vec4(0.88, 0.98, 1.00, 0.75);
uniform vec4 cor_folha : source_color = vec4(0.28, 0.66, 0.30, 0.96);

void fragment() {
	vec4 mask = texture(TEXTURE, UV);
	if (mask.a < 0.05) {
		discard;
	}
	// Coordenada quantizada em pixels para manter estética pixel art nítida
	vec2 px = floor(UV * tam_lago);
	float campo = mask.r;

	// Se for vitória-régia (canal G > 0.5), aplica leve balanço na água
	if (mask.g > 0.5) {
		COLOR = cor_folha;
	} else {
		// Ondulação animada na margem do lago
		float onda_margem = sin(TIME * 2.8 + px.x * 0.22 + px.y * 0.18) * 0.035
			+ cos(TIME * 1.9 - px.x * 0.15 + px.y * 0.25) * 0.025;
		float c = campo + onda_margem;

		if (c < 0.34) {
			COLOR = cor_borda;
		} else if (c < 0.41) {
			// Anel de espuma branca animada batendo na margem
			COLOR = mix(cor_raso, cor_espuma, 0.75);
		} else {
			// Duas camadas de cáustica pixel art rolando em direções cruzadas
			vec2 uv1 = (px + floor(vec2(TIME * 5.5, TIME * 3.2))) / 32.0;
			vec2 uv2 = (px + floor(vec2(-TIME * 4.2, TIME * 4.8))) / 32.0;
			vec4 caust1 = texture(tex_caustica, uv1);
			vec4 caust2 = texture(tex_caustica, uv2);
			float lum1 = dot(caust1.rgb, vec3(0.299, 0.587, 0.114));
			float lum2 = dot(caust2.rgb, vec3(0.299, 0.587, 0.114));
			float caust = (lum1 + lum2) * 0.5;

			// Transição suave entre água rasa e água profunda
			float prof = clamp((c - 0.41) / 0.38, 0.0, 1.0);
			vec4 base_agua = mix(cor_raso, cor_fundo, prof);

			// Ondas viajantes horizontais em pixel art
			float crista = sin(px.y * 0.42 - TIME * 3.4 + sin(px.x * 0.20 + TIME * 1.6) * 1.8);
			if (caust > 0.60 || crista > 0.84) {
				COLOR = mix(base_agua, cor_brilho, 0.55);
			} else if (caust > 0.50) {
				COLOR = mix(base_agua, cor_raso, 0.45);
			} else {
				COLOR = base_agua;
			}
		}
	}
}
"""
	return _shader_agua

func _obter_quadros_ondulacao() -> SpriteFrames:
	if _quadros_ondulacao != null:
		return _quadros_ondulacao
	var tex: Texture2D = load("res://arte/agua_ondulacao.png")
	if tex == null:
		return null
	_quadros_ondulacao = SpriteFrames.new()
	_quadros_ondulacao.remove_animation("default")
	_quadros_ondulacao.add_animation("ondular")
	for i in range(4):
		var atlas := AtlasTexture.new()
		atlas.atlas = tex
		atlas.region = Rect2(i * 16, 0, 16, 16)
		_quadros_ondulacao.add_frame("ondular", atlas)
	_quadros_ondulacao.set_animation_speed("ondular", 5.5)
	_quadros_ondulacao.set_animation_loop("ondular", true)
	return _quadros_ondulacao

func _criar_no_lago(celulas: Array[Vector2i]):
	var ts: Vector2i = _gerador.layer_base.tile_set.tile_size
	var min_c := celulas[0]
	var max_c := celulas[0]
	for c in celulas:
		min_c.x = min(min_c.x, c.x)
		min_c.y = min(min_c.y, c.y)
		max_c.x = max(max_c.x, c.x)
		max_c.y = max(max_c.y, c.y)

	var margem_px := 6
	var larg_px: int = (max_c.x - min_c.x + 1) * ts.x + margem_px * 2
	var alt_px: int = (max_c.y - min_c.y + 1) * ts.y + margem_px * 2
	var pal := _paleta_lago(_gerador.bioma_atual)

	var img := Image.create(larg_px, alt_px, false, Image.FORMAT_RGBA8)
	# Metaballs sobre os centros das células. A profundidade vai no canal R, e
	# o shader usa esse valor para as ondas, a espuma e as cáusticas.
	var centros: Array[Vector2] = []
	for c in celulas:
		centros.append(Vector2(
			margem_px + (c.x - min_c.x + 0.5) * ts.x,
			margem_px + (c.y - min_c.y + 0.5) * ts.y
		))

	var raio_cel := float(ts.x) * 0.74
	for x in range(larg_px):
		for y in range(alt_px):
			var p := Vector2(x + 0.5, y + 0.5)
			var campo := 0.0
			for ct in centros:
				var d := p.distance_to(ct)
				if d < raio_cel * 1.65:
					var u: float = clamp(1.0 - d / (raio_cel * 1.45), 0.0, 1.0)
					campo += u * u * (3.0 - 2.0 * u)
			if campo < 0.28:
				continue
			var r_norm: float = clamp(campo, 0.0, 1.0)
			img.set_pixel(x, y, Color(r_norm, 0.0, 0.0, 1.0))

	# Até três vitórias-régias, marcadas no canal G.
	for idx in range(min(3, centros.size())):
		var pos_v: Vector2 = centros[(idx * 3) % centros.size()] + Vector2(3.0, -2.0)
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if dx * dx + dy * dy <= 5 and not (dx == 1 and dy == -1):
					var vx := int(pos_v.x) + dx
					var vy := int(pos_v.y) + dy
					if vx >= 0 and vx < larg_px and vy >= 0 and vy < alt_px:
						var c_at := img.get_pixel(vx, vy)
						if c_at.a > 0.5:
							img.set_pixel(vx, vy, Color(c_at.r, 1.0, 0.0, 1.0))

	var lago := Sprite2D.new()
	lago.name = "Lago_%d_%d" % [min_c.x, min_c.y]
	lago.texture = ImageTexture.create_from_image(img)
	lago.centered = false
	lago.position = Vector2(min_c.x * ts.x - margem_px, min_c.y * ts.y - margem_px)
	lago.z_index = -1

	var mat := ShaderMaterial.new()
	mat.shader = _obter_shader_agua()
	var tex_caust: Texture2D = load("res://arte/agua_caustica.png")
	if tex_caust != null:
		mat.set_shader_parameter("tex_caustica", tex_caust)
	mat.set_shader_parameter("tam_lago", Vector2(larg_px, alt_px))
	mat.set_shader_parameter("cor_borda", pal["borda"])
	mat.set_shader_parameter("cor_espuma", pal["espuma"])
	mat.set_shader_parameter("cor_raso", pal["raso"])
	mat.set_shader_parameter("cor_fundo", pal["fundo"])
	mat.set_shader_parameter("cor_brilho", pal["brilho"])
	mat.set_shader_parameter("cor_folha", pal["folha"])
	lago.material = mat

	# Anéis de ondulação (arte do Ninja Adventure).
	var q_ond := _obter_quadros_ondulacao()
	if q_ond != null:
		var qtd_aneis: int = min(2, centros.size())
		for i in range(qtd_aneis):
			var anel := AnimatedSprite2D.new()
			anel.name = "Ondulacao_%d" % i
			anel.sprite_frames = q_ond
			anel.position = centros[(i * 2 + 1) % centros.size()]
			anel.modulate = Color(pal["espuma"].r, pal["espuma"].g, pal["espuma"].b, 0.65)
			anel.play("ondular")
			anel.frame = (min_c.x + min_c.y + i * 2) % 4
			lago.add_child(anel)

	# A água é rasa e dá para atravessar, mas os terrestres ficam mais lentos
	# e aparecem ondulações nos pés.
	var area_lago := Area2D.new()
	area_lago.name = "AreaLago"
	area_lago.collision_layer = 0
	area_lago.collision_mask = 5 # camada 1 (jogador) + camada 4 (inimigos)
	var circulo_lago := CircleShape2D.new()
	circulo_lago.radius = float(ts.x) * 0.58
	for ct in centros:
		var col_shape := CollisionShape2D.new()
		col_shape.shape = circulo_lago
		col_shape.position = ct
		area_lago.add_child(col_shape)
	area_lago.body_entered.connect(_on_corpo_entrou_lago)
	area_lago.body_exited.connect(_on_corpo_saiu_lago)
	lago.add_child(area_lago)

	_gerador.add_child(lago)
	_lagos.append(lago)

func _on_corpo_entrou_lago(corpo: Node):
	if corpo != null and is_instance_valid(corpo) and corpo.has_method("entrar_na_agua"):
		corpo.entrar_na_agua()

func _on_corpo_saiu_lago(corpo: Node):
	if corpo != null and is_instance_valid(corpo) and corpo.has_method("sair_da_agua"):
		corpo.sair_da_agua()
