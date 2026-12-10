extends Node2D
class_name Saida

# Passagem para a sala seguinte. A saída é a própria abertura no bosque (antes
# era uma porta de madeira, que não combinava com o mato): o PCG abre uma trilha
# de terra até o vão em Corredores.abrir_trilha_das_saidas(), e este nó só põe a
# luz que marca a passagem e o gatilho de proximidade. O GeradorMapa cria uma
# por vão; quem troca de tela é o Main, ao receber `atravessada`.
#
# Na sala final a saída recebe exige_sala_limpa e só libera quando não sobra
# ninguém no grupo "inimigos", ou seja, quando o chefe cai.

## Lado da sala atual em que fica a saída (N/S/E/W), ou "FIM" na sala final,
## onde ela encerra a masmorra.
@export var direcao: String = "N"
## Multiplicador do tamanho da luz; bem maior na saída final.
@export var escala_luz: float = 1.0
## Raio de disparo. A saída final usa um raio maior.
@export var raio: float = RAIO_PROXIMIDADE
## Quando verdadeiro, só libera depois que a sala estiver sem inimigos.
@export var exige_sala_limpa: bool = false

signal atravessada(direcao: String)

## Raio padrão de disparo, em pixels. Alcança o brilho na entrada do vão sem
## obrigar o jogador a se espremer contra a quina.
const RAIO_PROXIMIDADE := 15.0
## Luz quente, como a claridade da clareira vizinha passando pela sombra do
## bosque.
const COR_LUZ := Color(1.0, 0.86, 0.55)
## Luz fria da passagem trancada. Mudar a cor funciona melhor que reduzir o
## brilho: luz fraca parece distante, luz azul parece "ainda não".
const COR_TRANCADA := Color(0.42, 0.62, 1.0)
## Quanto o brilho recua para dentro da sala, para não ficar metade fora.
const RECUO_LUZ := 7.0
const PERIODO_PULSO := 1.7
## Halo largo e fraco atrás do núcleo, para a saída ser vista de longe. Só com
## o núcleo ela sumia no escuro a poucos tiles de distância.
const ESCALA_HALO := 3.2
const ALFA_HALO := 0.34

const ADENTRO := {
	"N": Vector2(0, 1), "S": Vector2(0, -1),
	"E": Vector2(-1, 0), "W": Vector2(1, 0)
}

# Cada saída dispara uma vez só. A troca de sala recria as saídas, e um segundo
# disparo pendente cairia na sala nova.
var _ja_disparou: bool = false
var _liberada: bool = false
var _tempo_armar: float = 0.28
var _aguardando_saida_inicial: bool = false
var _brilho: Sprite2D
var _halo: Sprite2D
var _area: Area2D
# Tamanho de referência do brilho. O pulso multiplica este valor; senão a
# escala da saída final seria sobrescrita no primeiro passo da animação.
var _porte: float = 1.0

func _ready():
	var adentro: Vector2 = ADENTRO.get(direcao, Vector2.ZERO)

	_porte = escala_luz
	_liberada = not exige_sala_limpa

	_halo = Sprite2D.new()
	_halo.texture = _textura_luz()
	_halo.modulate = _cor_atual(ALFA_HALO)
	_halo.position = adentro * RECUO_LUZ
	_halo.scale = Vector2(_porte * ESCALA_HALO, _porte * ESCALA_HALO)
	var mat_halo := CanvasItemMaterial.new()
	mat_halo.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_halo.material = mat_halo
	_halo.z_index = 11
	add_child(_halo)

	_brilho = Sprite2D.new()
	_brilho.texture = _textura_luz()
	_brilho.modulate = _cor_atual(0.75)
	_brilho.position = adentro * RECUO_LUZ
	_brilho.scale = Vector2(_porte, _porte)
	# Modo aditivo: a luz clareia a sombra da borda em vez de desenhar um disco
	# por cima dela.
	var material := CanvasItemMaterial.new()
	material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_brilho.material = material
	# Acima da sombra das bordas (z=10), que senão apagaria a luz.
	_brilho.z_index = 11
	add_child(_brilho)

	_area = Area2D.new()
	_area.collision_layer = 16
	_area.collision_mask = 1
	var forma := CollisionShape2D.new()
	var circulo := CircleShape2D.new()
	circulo.radius = raio
	forma.shape = circulo
	_area.add_child(forma)
	add_child(_area)
	_area.body_entered.connect(_ao_aproximar)
	_area.body_exited.connect(_ao_afastar)

	_pulsar()

func _cor_atual(alfa: float) -> Color:
	var c: Color = COR_LUZ if _liberada else COR_TRANCADA
	return Color(c.r, c.g, c.b, alfa)

# Só a saída final observa a sala. As outras já nascem liberadas e só esperam
# o pequeno intervalo depois do carregamento.
func _process(delta: float):
	if _tempo_armar > 0.0:
		_tempo_armar = maxf(0.0, _tempo_armar - delta)
	if _liberada:
		return
	for i in get_tree().get_nodes_in_group("inimigos"):
		if is_instance_valid(i):
			return
	_liberar()

func _liberar():
	_liberada = true
	_brilho.modulate = _cor_atual(_brilho.modulate.a)
	_halo.modulate = _cor_atual(_halo.modulate.a)

	# O estouro de luz é o único aviso de que o caminho abriu, e costuma
	# acontecer longe de onde o jogador está olhando.
	var abertura := create_tween()
	abertura.tween_property(_brilho, "scale", Vector2(_porte * 2.2, _porte * 2.2), 0.22) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	abertura.tween_callback(_pulsar)

	# Se o jogador já estava em cima quando o último inimigo caiu, não vem outro
	# body_entered, então a sobreposição é conferida aqui.
	for corpo in _area.get_overlapping_bodies():
		_ao_aproximar(corpo)

# Pulso lento da luz. Parada, ela parecia um adesivo no chão; pulsando, chama
# o olho mesmo no canto da tela.
func _pulsar():
	var brilho := create_tween().set_loops()
	brilho.tween_property(_brilho, "modulate:a", 0.95, PERIODO_PULSO / 2.0) \
		.set_trans(Tween.TRANS_SINE)
	brilho.tween_property(_brilho, "modulate:a", 0.55, PERIODO_PULSO / 2.0) \
		.set_trans(Tween.TRANS_SINE)

	var respiro := create_tween().set_loops()
	respiro.tween_property(_halo, "modulate:a", ALFA_HALO * 1.5, PERIODO_PULSO / 2.0) \
		.set_trans(Tween.TRANS_SINE)
	respiro.tween_property(_halo, "modulate:a", ALFA_HALO * 0.6, PERIODO_PULSO / 2.0) \
		.set_trans(Tween.TRANS_SINE)

	var porte := create_tween().set_loops()
	porte.tween_property(_brilho, "scale", Vector2(_porte * 1.12, _porte * 1.12),
		PERIODO_PULSO / 2.0).set_trans(Tween.TRANS_SINE)
	porte.tween_property(_brilho, "scale", Vector2(_porte * 0.94, _porte * 0.94),
		PERIODO_PULSO / 2.0).set_trans(Tween.TRANS_SINE)

func _ao_afastar(corpo: Node):
	if corpo.is_in_group("jogador"):
		_aguardando_saida_inicial = false

func _ao_aproximar(corpo: Node):
	if _ja_disparou or not corpo.is_in_group("jogador"):
		return
	if _tempo_armar > 0.0:
		# Se o jogador nasceu em cima da saída, ele precisa sair dela antes de
		# poder dispará-la.
		_aguardando_saida_inicial = true
		return
	if _aguardando_saida_inicial or not _liberada:
		return
	_ja_disparou = true

	# Clarão curto: a passagem responde antes de a cortina fechar.
	var clarao := create_tween()
	clarao.tween_property(_brilho, "modulate:a", 1.0, 0.10)
	clarao.parallel().tween_property(_brilho, "scale",
		Vector2(_porte * 1.5, _porte * 1.5), 0.10)

	# Adiado: a próxima sala cria corpos de colisão, e a engine não deixa mexer
	# na física durante o tratamento de colisões, de onde esta chamada vem.
	atravessada.emit.call_deferred(direcao)

# Disco de luz com queda suave. Com degradê linear ficava parecendo plástico;
# o expoente 2.2 concentra o brilho no meio e dissolve a borda. A textura é
# gerada uma vez e compartilhada por todas as saídas.
static var _cache_luz: Texture2D = null

static func _textura_luz() -> Texture2D:
	if _cache_luz != null:
		return _cache_luz

	var lado := 64
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var centro := Vector2(lado / 2.0, lado / 2.0)
	for x in range(lado):
		for y in range(lado):
			var d: float = Vector2(x + 0.5, y + 0.5).distance_to(centro) / (lado / 2.0)
			var a: float = pow(clamp(1.0 - d, 0.0, 1.0), 2.2)
			img.set_pixel(x, y, Color(1, 1, 1, a))

	_cache_luz = ImageTexture.create_from_image(img)
	return _cache_luz
