class_name Vinheta
extends CanvasLayer

# Escurecimento nas quinas da tela, para o olho cair no centro, onde está a
# raposa. Também disfarça a quina reta do viewport quando a câmera chega perto
# da borda do mapa e o fundo escuro entra em quadro. Não confundir com a sombra
# das bordas do Ambiente: aquela é do mundo, segue a câmera e marca onde a
# clareira acaba; esta é fixa na tela. Fica na camada 1, acima do mundo e abaixo
# da HUD (2), do menu (9) e da cortina (10).

const ALFA := 0.52
const COR := Color(0.01, 0.03, 0.03)
## Onde o escurecimento começa, em fração do raio da tela. Abaixo de uns 0,55 a
## vinheta invade a área jogável e parece um túnel.
const INICIO := 0.62

func _init():
	name = "Vinheta"
	layer = 1

	var moldura := TextureRect.new()
	moldura.texture = _textura()
	moldura.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	# A textura é quadrada; esticada numa tela 16:9 vira uma elipse deitada, que
	# é o formato que queremos.
	moldura.stretch_mode = TextureRect.STRETCH_SCALE
	moldura.set_anchors_preset(Control.PRESET_FULL_RECT)
	moldura.modulate = Color(COR.r, COR.g, COR.b, ALFA)
	# Sem isso a vinheta engoliria os cliques do que estiver embaixo.
	moldura.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(moldura)

func _textura() -> Texture2D:
	var lado := 128
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var centro := Vector2(lado / 2.0, lado / 2.0)
	for x in range(lado):
		for y in range(lado):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(centro) / (lado / 2.0)
			# Zero até INICIO, subindo depois. O expoente deixa a entrada suave e
			# concentra o escuro nas quinas, onde ele não esconde nada.
			var t: float = clamp((d - INICIO) / (1.0 - INICIO), 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, pow(t, 1.9)))
	return ImageTexture.create_from_image(img)
