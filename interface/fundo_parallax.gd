class_name FundoParallax
extends CanvasLayer

# A mata fechada em volta da clareira, o que se vê fora da sala. São três
# camadas de folhagem escura desenhadas em código, cada uma deslizando a uma
# fração diferente do movimento do jogador: a mais distante quase não se move e
# a mais próxima acompanha metade do passo. Essa diferença é que dá profundidade.
#
# É tão escura para que a clareira seja o único lugar iluminado e as saídas os
# únicos pontos de luz lá fora. Uma versão com verdes claros parecia um segundo
# gramado, e não dava para ver onde acabava a área jogável; por isso o contraste
# entre as camadas é bem baixo. Antes o fundo era um céu com nuvens numa
# TextureRect ladrilhada, mas céu não faz sentido visto de cima e a emenda da
# arte aparecia a cada repetição.

const CAMADAS := [
	{ "escala": 0.10, "lado": 256, "manchas": 24, "raio": 78.0, "deriva": 2.0,
	  "cor": Color(0.030, 0.046, 0.036) },
	{ "escala": 0.26, "lado": 256, "manchas": 20, "raio": 54.0, "deriva": 5.0,
	  "cor": Color(0.042, 0.064, 0.048) },
	{ "escala": 0.48, "lado": 256, "manchas": 16, "raio": 36.0, "deriva": 9.0,
	  "cor": Color(0.058, 0.086, 0.062) },
]
## Fundo atrás de todas as camadas, sem luz nenhuma.
const COR_FUNDO := Color(0.013, 0.020, 0.017)

var _mapa: GeradorMapa
var _camadas: Array = []
var _tempo: float = 0.0

func _init(mapa: GeradorMapa):
	_mapa = mapa
	name = "FundoParallax"
	layer = -10 # atrás do mundo inteiro

	var base := ColorRect.new()
	base.color = COR_FUNDO
	base.set_anchors_preset(Control.PRESET_FULL_RECT)
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(base)

	for def in CAMADAS:
		var camada := TextureRect.new()
		camada.texture = _textura_folhagem(def["lado"], def["manchas"], def["raio"], def["cor"])
		camada.stretch_mode = TextureRect.STRETCH_TILE
		camada.mouse_filter = Control.MOUSE_FILTER_IGNORE
		# Sem âncoras: posição e tamanho são calculados a cada quadro, com um
		# ladrilho sobrando em cada borda para o deslocamento não mostrar o fim.
		add_child(camada)
		_camadas.append({
			"no": camada, "escala": float(def["escala"]),
			"lado": float(def["lado"]), "deriva": float(def["deriva"]),
		})

func _process(delta: float):
	if _camadas.is_empty():
		return
	_tempo += delta

	# A referência é o jogador e não a câmera, que é filha dele e some junto na
	# troca de sala; um nó inválido travaria o fundo.
	var foco := Vector2.ZERO
	if is_instance_valid(_mapa) and is_instance_valid(_mapa.player_instance):
		foco = _mapa.player_instance.global_position

	var tela := get_viewport().get_visible_rect().size
	for c in _camadas:
		var lado: float = c["lado"]
		var no: TextureRect = c["no"]
		no.size = tela + Vector2(lado, lado) * 2.0
		# fposmod mantém o deslocamento dentro de um ladrilho; como a textura
		# ladrilha sem costura, a volta ao início não aparece.
		var escala: float = c["escala"]
		var deriva: float = c["deriva"]
		var desloca: Vector2 = -foco * escala + Vector2(_tempo * deriva, 0.0)
		no.position = Vector2(
			fposmod(desloca.x, lado) - lado,
			fposmod(desloca.y, lado) - lado)

## Textura de folhagem que ladrilha sem emenda. Com fposmod ao gravar o pixel, o
## que uma mancha passa de uma borda reaparece na oposta e as cópias encaixam.
## Costurar as bordas depois não funciona.
func _textura_folhagem(lado: int, manchas: int, raio: float, cor: Color) -> Texture2D:
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	img.fill(Color(cor.r, cor.g, cor.b, 0.0))

	var rng := RandomNumberGenerator.new()
	# Semente fixa por camada: o fundo é igual em toda execução, nenhuma camada
	# sai vazia por azar e as capturas ficam comparáveis.
	rng.seed = hash("folhagem_%d_%d" % [lado, manchas])

	for i in range(manchas):
		var centro := Vector2(rng.randf() * lado, rng.randf() * lado)
		var r: float = raio * rng.randf_range(0.6, 1.25)
		# Copas são mais largas que altas; sem achatar, as manchas viram bolhas.
		var achatamento: float = rng.randf_range(0.58, 0.92)
		var alcance_y: int = int(r / achatamento) + 1
		for dx in range(-int(r) - 1, int(r) + 2):
			for dy in range(-alcance_y, alcance_y + 1):
				var d: float = Vector2(dx, dy * achatamento).length() / r
				if d > 1.0:
					continue
				var px: int = int(fposmod(centro.x + dx, lado))
				var py: int = int(fposmod(centro.y + dy, lado))
				var a: float = min(1.0,
					img.get_pixel(px, py).a + pow(1.0 - d, 1.7) * 0.5)
				img.set_pixel(px, py, Color(cor.r, cor.g, cor.b, a))

	return ImageTexture.create_from_image(img)
