class_name Ambiente
extends RefCounted

# A atmosfera da sala, tudo o que não é conteúdo de jogo: a sombra das bordas,
# a luz coada pelas copas, pólen, folhas caindo, vaga-lumes na orla, a
# aparência de cada bioma e o tom de cor por profundidade. O GeradorMapa chama
# garantir() a cada desenho de sala. Nada aqui influencia a geração; sem este
# arquivo as salas sairiam iguais, só mais feias.
#
# O clima é a única parte que carrega informação: como todas as salas saem do
# mesmo gerador, elas se parecem, e a cor ajuda o jogador a sentir quanto já
# desceu na masmorra (Seção 5.3 do artigo).
#
# Os nós são criados uma vez e reaproveitados, porque o tamanho da sala não
# muda. Antes de mudar algum z_index, leia a pilha de camadas no GeradorMapa.

var _gerador: GeradorMapa

func _init(gerador: GeradorMapa):
	_gerador = gerador

## Cria o que ainda não existe. Chamado a cada desenho de sala.
func garantir():
	# Religa tudo só depois de esconder(). Fazer isso a cada sala reacenderia as
	# partículas que o bioma atual desligou (quantidade zero).
	if _bioma_aplicado == "":
		_mostrar(true)
	_garantir_sombra_das_bordas()
	_garantir_luz_coada()
	_garantir_polen()
	_garantir_folhas()
	_garantir_vagalumes()
	_aplicar_bioma()

## Some com tudo: a masmorra foi encerrada e não há sala para ambientar. O
## próximo garantir() devolve os efeitos, e o bioma é reaplicado do zero.
func esconder():
	_mostrar(false)
	_bioma_aplicado = ""
	if _clima != null and is_instance_valid(_clima):
		_clima.color = Color.WHITE

func _mostrar(visivel: bool):
	for n in [_sombra_bordas, _polen, _folhas, _vagalumes]:
		if n != null and is_instance_valid(n):
			n.visible = visivel
	for c in _luz_coada:
		if is_instance_valid(c):
			c.visible = visivel

func _tamanho_do_mapa() -> Vector2:
	var ts: Vector2i = _gerador.layer_base.tile_set.tile_size
	return Vector2(_gerador.width * ts.x, _gerador.height * ts.y)

# --- Sombra das bordas ---
# O corte reto da sala contra o fundo denuncia o recorte. Antes ele era
# escondido por um anel de árvores fora do mapa, mais de duzentos nós de enfeite
# que ainda pareciam cerca-viva. Agora a borda escurece num único sprite, que
# sugere que a mata continua além da sala.

## Quanto a penumbra avança para dentro da área jogável, em pixels. Já foi 82;
## com valores grandes ela engolia árvores e escurecia as quinas das salas em
## L, T e cruz.
const SOMBRA_ENTRADA := 28.0
## Quanto a penumbra se estende para fora da sala, em pixels.
const SOMBRA_SAIDA := 64.0
const SOMBRA_FORCA := 0.34
const COR_SOMBRA := Color(0.04, 0.10, 0.08)
const COR_COPA_BORDA := Color(0.08, 0.18, 0.12)
const COR_COPA_LUZ := Color(0.12, 0.24, 0.16)
const ESCALA_SOMBRA := 4

var _sombra_bordas: Sprite2D = null
## Uma textura por forma de sala, calculada na primeira vez e reaproveitada.
var _texturas_sombra: Dictionary = {}

## A penumbra segue o contorno da forma da sala, fraca o bastante
## (SOMBRA_FORCA) para não esconder a falésia.
func _garantir_sombra_das_bordas():
	var forma: String = _gerador.forma_atual
	if not _texturas_sombra.has(forma):
		_texturas_sombra[forma] = _textura_sombra(forma)

	if _sombra_bordas == null or not is_instance_valid(_sombra_bordas):
		var margem := int(ceil(SOMBRA_SAIDA))
		_sombra_bordas = Sprite2D.new()
		_sombra_bordas.name = "SombraBordas"
		_sombra_bordas.texture = _texturas_sombra[forma]
		_sombra_bordas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_sombra_bordas.centered = false
		_sombra_bordas.scale = Vector2(ESCALA_SOMBRA, ESCALA_SOMBRA)
		_sombra_bordas.position = Vector2(-margem, -margem)
		_sombra_bordas.z_index = 10
		_sombra_bordas.visible = true
		_gerador.add_child(_sombra_bordas)

	_sombra_bordas.texture = _texturas_sombra[forma]

func _textura_sombra(forma: String) -> Texture2D:
	var ts: Vector2i = _gerador.layer_base.tile_set.tile_size
	var margem := int(ceil(SOMBRA_SAIDA))
	var mapa := Rect2(Vector2(margem, margem), Vector2(_gerador.width * ts.x, _gerador.height * ts.y))
	var lado := Vector2i(mapa.size) + Vector2i(margem * 2, margem * 2)
	var reduzido := Vector2i(
		int(ceil(lado.x / float(ESCALA_SOMBRA))),
		int(ceil(lado.y / float(ESCALA_SOMBRA))))
	var img := Image.create(reduzido.x, reduzido.y, false, Image.FORMAT_RGBA8)

	var cortes_px: Array[Rect2] = []
	for c in Formas.cortes(forma, _gerador.width, _gerador.height):
		cortes_px.append(Rect2(
			mapa.position + Vector2(c.position.x * ts.x, c.position.y * ts.y),
			Vector2(c.size.x * ts.x, c.size.y * ts.y)
		))

	for x in range(reduzido.x):
		for y in range(reduzido.y):
			var p := (Vector2(x, y) + Vector2(0.5, 0.5)) * float(ESCALA_SOMBRA)
			var dist_borda := -_distancia_para_fora_de(p, mapa)
			for c in cortes_px:
				dist_borda = min(dist_borda, _distancia_para_fora_de(p, c))

			# Leve ondulação para a borda não sair reta.
			var ondulacao := sin(p.x * 0.045 + p.y * 0.03) * 3.5 + cos(p.y * 0.055 - p.x * 0.02) * 2.5
			var d := dist_borda + ondulacao
			if d >= SOMBRA_ENTRADA or d <= -SOMBRA_SAIDA:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
				continue

			var t_interno := clampf(1.0 - (d / SOMBRA_ENTRADA), 0.0, 1.0) if d >= 0.0 else 1.0
			var t_externo := clampf(1.0 - ((-d) / SOMBRA_SAIDA), 0.0, 1.0) if d < 0.0 else 1.0
			# Smoothstep para dentro, queda quadrática para fora.
			var intensidade := (t_interno * t_interno * (3.0 - 2.0 * t_interno)) * (t_externo * (2.0 - t_externo))
			var alfa := intensidade * SOMBRA_FORCA
			var cor := COR_COPA_BORDA.lerp(COR_SOMBRA, clampf(intensidade, 0.0, 1.0))
			img.set_pixel(x, y, Color(cor.r, cor.g, cor.b, alfa))

	return ImageTexture.create_from_image(img)

# Distância com sinal até um retângulo: positiva fora, negativa dentro. Os
# cantos são arredondados para não formar quinas escuras duras.
static func _distancia_para_fora_de(p: Vector2, r: Rect2) -> float:
	var raio_canto := 20.0
	var ri := r.grow(-raio_canto)
	var dx: float = max(ri.position.x - p.x, 0.0, p.x - ri.end.x)
	var dy: float = max(ri.position.y - p.y, 0.0, p.y - ri.end.y)
	if dx > 0.0 or dy > 0.0:
		return sqrt(dx * dx + dy * dy) - raio_canto
	return -min(min(p.x - ri.position.x, ri.end.x - p.x), min(p.y - ri.position.y, ri.end.y - p.y)) - raio_canto

# --- Luz coada pelas copas ---
# Duas camadas da mesma textura de manchas, uma escura e outra aditiva, que
# deslizam em sentidos e velocidades diferentes.
const LUZ_COADA_Z := -1
const LUZ_COADA_LADO := 160
const LUZ_COADA_MANCHAS := 26

const LUZ_COADA_CAMADAS := [
	{
		"cor": Color(0.06, 0.14, 0.08, 0.07),
		"aditiva": false,
		"escala": 1.0,
		"sentido": Vector2(1.0, 0.45),
		"periodo": 26.0,
	},
	{
		"cor": Color(1.0, 0.94, 0.68, 0.08),
		"aditiva": true,
		"escala": 1.6,
		"sentido": Vector2(-0.7, 1.0),
		"periodo": 41.0,
	},
]

var _luz_coada: Array[Sprite2D] = []

func _garantir_luz_coada():
	var mapa := _tamanho_do_mapa()

	if _luz_coada.is_empty():
		var textura := _textura_manchas_de_luz()
		for i in range(LUZ_COADA_CAMADAS.size()):
			var def: Dictionary = LUZ_COADA_CAMADAS[i]
			var camada := Sprite2D.new()
			camada.name = "LuzCoada%d" % i
			camada.texture = textura
			camada.centered = false
			# Região maior que a textura, com repetição: uma imagem pequena
			# cobre o mapa, e mover a origem da região faz a rolagem sem mover
			# o nó.
			camada.region_enabled = true
			camada.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
			camada.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			camada.modulate = def["cor"]
			if def["aditiva"]:
				var material := CanvasItemMaterial.new()
				material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
				camada.material = material
			camada.z_index = LUZ_COADA_Z
			camada.scale = Vector2.ONE * float(def["escala"])
			_gerador.add_child(camada)
			_luz_coada.append(camada)

			# O trajeto do tween é exatamente um período do padrão, então o
			# salto de volta ao reiniciar o laço não aparece.
			var passo := float(LUZ_COADA_LADO)
			var sentido: Vector2 = def["sentido"]
			var giro := _gerador.create_tween().set_loops()
			giro.tween_method(
				func(t: float): camada.region_rect.position = sentido * passo * t,
				0.0, 1.0, float(def["periodo"]))

	for i in range(_luz_coada.size()):
		# A região está no espaço da textura, antes da escala do nó; dividir
		# pela escala faz as duas camadas cobrirem o mapa inteiro.
		_luz_coada[i].region_rect.size = mapa / _luz_coada[i].scale

## Campo de manchas suaves que se repete sem emenda: as distâncias são medidas
## num toro, então uma mancha que sai por uma borda reaparece na oposta.
func _textura_manchas_de_luz() -> Texture2D:
	var lado := LUZ_COADA_LADO
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	# Semente fixa: o padrão de luz faz parte da arte, não da geração. Variá-lo
	# por sala faria a iluminação mudar de repente a cada troca de tela.
	rng.seed = 20240917

	var manchas := []
	for i in range(LUZ_COADA_MANCHAS):
		manchas.append({
			"c": Vector2(rng.randf() * lado, rng.randf() * lado),
			"r": rng.randf_range(lado * 0.09, lado * 0.26),
		})

	for x in range(lado):
		for y in range(lado):
			var p := Vector2(x + 0.5, y + 0.5)
			var a := 0.0
			for m in manchas:
				var d := Vector2(
					min(abs(p.x - m["c"].x), lado - abs(p.x - m["c"].x)),
					min(abs(p.y - m["c"].y), lado - abs(p.y - m["c"].y))
				).length()
				a = max(a, pow(clamp(1.0 - d / m["r"], 0.0, 1.0), 2.0))
			img.set_pixel(x, y, Color(1, 1, 1, a))

	return ImageTexture.create_from_image(img)

# --- Pólen ---
# Partículas lentas para o cenário não ficar parado quando o jogador para. Em
# z=9, abaixo da sombra das bordas, para escurecer perto da mata.
const POLEN_QUANTIDADE := 34
const POLEN_VIDA := 7.0
const POLEN_COR := Color(1.0, 0.97, 0.78, 0.58)

var _polen: CPUParticles2D = null

func _garantir_polen():
	var mapa := _tamanho_do_mapa()

	if _polen == null or not is_instance_valid(_polen):
		_polen = CPUParticles2D.new()
		_polen.name = "PolenAmbiente"
		_polen.amount = POLEN_QUANTIDADE
		_polen.lifetime = POLEN_VIDA
		_polen.preprocess = POLEN_VIDA # já começa com o ar povoado
		_polen.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_polen.texture = Efeitos._textura_poeira()
		_polen.color = POLEN_COR
		# Deriva lenta para cima: pólen flutua em vez de cair.
		_polen.direction = Vector2(0.35, -1)
		_polen.spread = 35.0
		_polen.gravity = Vector2(2.0, -3.0)
		_polen.initial_velocity_min = 4.0
		_polen.initial_velocity_max = 11.0
		_polen.scale_amount_min = 0.10
		_polen.scale_amount_max = 0.22
		_polen.z_index = 9
		_gerador.add_child(_polen)

	_polen.emission_rect_extents = mapa * 0.5
	_polen.position = mapa * 0.5

# --- Folhas caindo ---
# Poucas e girando. O pólen já preenche o ar; com folha demais parece ventania.
# No inverno a mesma partícula vira neve.
const FOLHAS_QUANTIDADE := 11
const FOLHAS_VIDA := 9.0

## Cores da rampa das folhas: nascer, cheia, madura, morrer. As pontas são
## transparentes, senão as folhas surgem e somem no meio do ar.
const FOLHAS_CORES := [Color(0.72, 0.62, 0.24, 0.0), Color(0.78, 0.66, 0.26, 0.85),
	Color(0.52, 0.60, 0.24, 0.75), Color(0.42, 0.55, 0.22, 0.0)]

var _folhas: CPUParticles2D = null

func _configurar_como_folhas(cores: Array):
	_folhas.texture = Efeitos.textura_folha()
	# Queda lenta e enviesada, como folha planando.
	_folhas.direction = Vector2(-0.5, 1)
	_folhas.spread = 22.0
	_folhas.gravity = Vector2(-3.0, 6.0)
	_folhas.initial_velocity_min = 5.0
	_folhas.initial_velocity_max = 14.0
	# Sem o giro, a folha parece só mais uma partícula.
	_folhas.angle_min = 0.0
	_folhas.angle_max = 360.0
	_folhas.angular_velocity_min = -55.0
	_folhas.angular_velocity_max = 55.0
	_folhas.scale_amount_min = 0.45
	_folhas.scale_amount_max = 0.80
	_folhas.color_ramp = _rampa(cores)

# A mesma partícula, reconfigurada como floco de neve: redonda, sem giro,
# caindo quase reta e mais devagar.
func _configurar_como_neve():
	_folhas.texture = Efeitos._textura_poeira()
	_folhas.direction = Vector2(-0.15, 1)
	_folhas.spread = 12.0
	_folhas.gravity = Vector2(-0.8, 4.0)
	_folhas.initial_velocity_min = 4.0
	_folhas.initial_velocity_max = 9.0
	_folhas.angle_min = 0.0
	_folhas.angle_max = 0.0
	_folhas.angular_velocity_min = 0.0
	_folhas.angular_velocity_max = 0.0
	_folhas.scale_amount_min = 0.10
	_folhas.scale_amount_max = 0.22
	_folhas.color_ramp = _rampa([Color(1, 1, 1, 0.0), Color(1, 1, 1, 0.85),
		Color(0.92, 0.96, 1.0, 0.8), Color(0.92, 0.96, 1.0, 0.0)])

static func _rampa(cores: Array) -> Gradient:
	var rampa := Gradient.new()
	rampa.set_color(0, cores[0])
	rampa.set_color(1, cores[3])
	rampa.add_point(0.18, cores[1])
	rampa.add_point(0.72, cores[2])
	return rampa

func _garantir_folhas():
	var mapa := _tamanho_do_mapa()

	if _folhas == null or not is_instance_valid(_folhas):
		_folhas = CPUParticles2D.new()
		_folhas.name = "FolhasAmbiente"
		_folhas.amount = FOLHAS_QUANTIDADE
		_folhas.lifetime = FOLHAS_VIDA
		_folhas.preprocess = FOLHAS_VIDA
		_folhas.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
		_folhas.texture = Efeitos.textura_folha()
		_folhas.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_configurar_como_folhas(FOLHAS_CORES)
		_folhas.z_index = 9
		_gerador.add_child(_folhas)

	_folhas.emission_rect_extents = mapa * 0.5
	_folhas.position = mapa * 0.5

# --- Vaga-lumes na orla ---
# Pontos de luz piscando na faixa escura da borda. Vieram depois da sombra das
# bordas, que tinha deixado a orla como uma moldura escura e parada. Em z=11,
# acima da sombra, para aparecerem justamente nela.
const VAGALUMES_QUANTIDADE := 26
const VAGALUMES_VIDA := 5.5
const VAGALUMES_COR := Color(0.78, 1.0, 0.52)
## Largura da faixa, a partir da borda, em que podem nascer, para não invadirem
## o meio da sala.
const VAGALUMES_FAIXA := 74.0
const VAGALUMES_PONTOS := 220

var _vagalumes: CPUParticles2D = null

func _garantir_vagalumes():
	var mapa := _tamanho_do_mapa()

	if _vagalumes == null or not is_instance_valid(_vagalumes):
		_vagalumes = CPUParticles2D.new()
		_vagalumes.name = "VagalumesAmbiente"
		_vagalumes.amount = VAGALUMES_QUANTIDADE
		_vagalumes.lifetime = VAGALUMES_VIDA
		_vagalumes.preprocess = VAGALUMES_VIDA
		_vagalumes.emission_shape = CPUParticles2D.EMISSION_SHAPE_POINTS
		_vagalumes.texture = Efeitos._textura_poeira()
		_vagalumes.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		# Espalhamento de 180°: vagam sem rumo, ao contrário de uma fagulha.
		_vagalumes.direction = Vector2(0, -1)
		_vagalumes.spread = 180.0
		_vagalumes.gravity = Vector2(1.5, -2.0)
		_vagalumes.initial_velocity_min = 3.0
		_vagalumes.initial_velocity_max = 10.0
		_vagalumes.scale_amount_min = 0.09
		_vagalumes.scale_amount_max = 0.17
		# Acende e apaga duas vezes ao longo da vida. Com brilho constante
		# pareceriam poeira luminosa.
		var rampa := Gradient.new()
		rampa.set_color(0, Color(VAGALUMES_COR.r, VAGALUMES_COR.g, VAGALUMES_COR.b, 0.0))
		rampa.set_color(1, Color(VAGALUMES_COR.r, VAGALUMES_COR.g, VAGALUMES_COR.b, 0.0))
		rampa.add_point(0.20, Color(VAGALUMES_COR.r, VAGALUMES_COR.g, VAGALUMES_COR.b, 0.95))
		rampa.add_point(0.38, Color(VAGALUMES_COR.r, VAGALUMES_COR.g, VAGALUMES_COR.b, 0.05))
		rampa.add_point(0.62, Color(VAGALUMES_COR.r, VAGALUMES_COR.g, VAGALUMES_COR.b, 0.85))
		rampa.add_point(0.82, Color(VAGALUMES_COR.r, VAGALUMES_COR.g, VAGALUMES_COR.b, 0.05))
		_vagalumes.color_ramp = rampa
		var material := CanvasItemMaterial.new()
		material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_vagalumes.material = material
		_vagalumes.z_index = 11
		_gerador.add_child(_vagalumes)

	_vagalumes.emission_points = _pontos_da_orla(mapa)
	_vagalumes.position = Vector2.ZERO

## Pontos aleatórios (semente fixa) a até VAGALUMES_FAIXA da borda do mapa.
func _pontos_da_orla(mapa: Vector2) -> PackedVector2Array:
	var pontos := PackedVector2Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 99137

	var tentativas := 0
	while pontos.size() < VAGALUMES_PONTOS and tentativas < VAGALUMES_PONTOS * 12:
		tentativas += 1
		var p := Vector2(rng.randf() * mapa.x, rng.randf() * mapa.y)
		var ate_borda: float = min(min(p.x, mapa.x - p.x), min(p.y, mapa.y - p.y))
		if ate_borda <= VAGALUMES_FAIXA:
			pontos.append(p)
	return pontos

# --- Aparência do bioma ---
# Os parâmetros de geração de cada bioma estão em pcg/biomas.gd. Aqui fica só o
# que se vê: as folhas de arte (recoloridas por ferramentas/montar_biomas.py) e
# as partículas. O que um bioma não define fica como na clareira.
const APARENCIA := {
	"clareira": {},
	"outono": {
		"folhas": 30,
		"cores_folhas": [Color(0.93, 0.48, 0.18, 0.0), Color(0.95, 0.50, 0.20, 0.9),
			Color(0.80, 0.26, 0.15, 0.8), Color(0.70, 0.22, 0.12, 0.0)],
		"cor_polen": Color(1.0, 0.86, 0.58, 0.5),
	},
	"inverno": { "neve": true, "folhas": 70, "polen": 0, "vagalumes": 0 },
	"seco": {
		"folhas": 4,
		"cores_folhas": [Color(0.68, 0.60, 0.30, 0.0), Color(0.72, 0.62, 0.32, 0.8),
			Color(0.58, 0.46, 0.26, 0.7), Color(0.50, 0.40, 0.22, 0.0)],
		# O pólen do cerrado é poeira: mais grosso, cor de terra.
		"polen": 52, "cor_polen": Color(0.92, 0.78, 0.56, 0.5),
		"vagalumes": 0,
	},
	"pantano": {
		"cores_folhas": [Color(0.30, 0.45, 0.30, 0.0), Color(0.34, 0.50, 0.32, 0.8),
			Color(0.22, 0.38, 0.28, 0.7), Color(0.18, 0.30, 0.24, 0.0)],
		"cor_polen": Color(0.72, 0.95, 0.72, 0.42),
		"vagalumes": 46,
	},
}

var _bioma_aplicado: String = ""

func _aplicar_bioma():
	var bioma: String = _gerador.bioma_atual
	if bioma == _bioma_aplicado:
		return
	_bioma_aplicado = bioma
	var a: Dictionary = APARENCIA.get(bioma, {})

	# Trocar a textura da fonte troca o chão das três camadas de uma vez, porque
	# elas compartilham o mesmo TileSet.
	var pasta := "" if bioma == Biomas.BASE else "res://arte/biomas/%s/" % bioma
	var fonte := _gerador.layer_base.tile_set.get_source(Autotile.FONTE) as TileSetAtlasSource
	fonte.texture = load("res://arte/terreno.png" if pasta == "" else pasta + "terreno.png")
	_gerador.decoracoes.textura = Decoracoes.TEXTURA_VEGETACAO if pasta == "" else pasta + "vegetacao.png"

	# Partículas. CPUParticles2D não aceita amount zero, então zero esconde o nó.
	_quantidade(_polen, a.get("polen", POLEN_QUANTIDADE))
	_polen.color = a.get("cor_polen", POLEN_COR)
	if a.get("neve", false):
		_configurar_como_neve()
	else:
		_configurar_como_folhas(a.get("cores_folhas", FOLHAS_CORES))
	_quantidade(_folhas, a.get("folhas", FOLHAS_QUANTIDADE))
	_quantidade(_vagalumes, a.get("vagalumes", VAGALUMES_QUANTIDADE))

static func _quantidade(p: CPUParticles2D, n: int):
	p.visible = n > 0
	if n > 0 and p.amount != n:
		p.amount = n

# --- Clima por profundidade ---
# Um CanvasModulate tinge a camada inteira (chão, vegetação, entidades,
# partículas, sombra) sem que nenhum nó precise saber do clima. A HUD, a
# cortina e o menu ficam em CanvasLayers próprios e não são tingidos, para a
# interface continuar legível no fundo da masmorra.
const CLIMA_ENTRADA := Color(1.0, 0.98, 0.92)
const CLIMA_FUNDO := Color(0.72, 0.82, 1.0)
const CLIMA_FINAL := Color(1.0, 0.78, 0.72)
## Profundidade usada para normalizar quando o grafo ainda não informou a sua.
const PROFUNDIDADE_DE_REFERENCIA := 6.0

var _clima: CanvasModulate = null

func aplicar_clima(sala: GrafoSalas.SalaDungeon, profundidade_maxima: int):
	if _clima == null or not is_instance_valid(_clima):
		_clima = CanvasModulate.new()
		_clima.name = "ClimaDaSala"
		_gerador.add_child(_clima)

	_clima.color = cor_do_clima(sala.profundidade, sala.eh_final, profundidade_maxima)

## A cor de uma sala, normalizada pela profundidade real da masmorra. Com um
## teto fixo, uma masmorra curta terminaria no tom da entrada e uma longa
## chegaria ao azul máximo na metade.
static func cor_do_clima(profundidade: int, eh_final: bool, profundidade_maxima: int) -> Color:
	if eh_final:
		return CLIMA_FINAL
	var teto: float = max(1.0, float(profundidade_maxima) if profundidade_maxima > 0 \
		else PROFUNDIDADE_DE_REFERENCIA)
	var t: float = clamp(float(profundidade) / teto, 0.0, 1.0)
	return CLIMA_ENTRADA.lerp(CLIMA_FUNDO, t)
