extends Area2D
class_name ItemCura

# Frasco coletável: o Item de Cura do GDD, que também serve para os power-ups.
# A poção vermelha cura; as outras três dão melhorias que duram a masmorra
# inteira (ver Perfis.TIPOS_ITEM). Os quatro tipos usam esta cena e só mudam a
# região do atlas. O GeradorMapa os cria a partir de Planejamento.planejar_itens().
#
# Para coletar é preciso estar sobre o frasco e apertar a tecla de interação,
# para não gastar uma poção sem querer com a vida cheia. Arte: poções do pacote
# Velmora Realms Free (Artisan of Artifacts), ver LICENCA_ASSETS_VelmoraRealms.pdf.

## Quanto o frasco concede. O significado depende do tipo: pontos de vida,
## de vida máxima, de velocidade ou de dano.
@export var valor: float = 25.0
@export var tipo: String = "cura"

signal coletado(item: ItemCura)

const LADO_FRASCO := 16

var _jogador_perto: Node2D = null
var _tempo: float = 0.0

@onready var sprite: Sprite2D = $Sprite2D
@onready var aviso: Label = $Aviso

func configurar(atributos: Dictionary):
	tipo = atributos.get("tipo", tipo)
	# "recuperacao" era o nome antigo; aceito para não quebrar plano em cache.
	valor = atributos.get("valor", atributos.get("recuperacao", valor))

func _ready():
	add_to_group("itens")
	body_entered.connect(_on_entrou)
	body_exited.connect(_on_saiu)
	aviso.visible = false
	# A sombra fica parada enquanto o frasco flutua (ver _process), o que dá a
	# impressão de altura.
	var sombra: Sprite2D = Efeitos.sombra_de_chao(13.0, 0.28, Vector2(0, 5))
	add_child(sombra)
	move_child(sombra, 0)
	_aplicar_arte()

# Cada tipo usa um frasco de outra cor da mesma folha. De longe, antes de ler
# o aviso, a cor é o que o jogador tem para saber o que é.
func _aplicar_arte():
	var perfil = Perfis.TIPOS_ITEM.get(tipo)
	if perfil == null or sprite.texture == null:
		return
	# O AtlasTexture é sub-recurso da cena, compartilhado por todas as
	# instâncias. Sem duplicar, mudar a região trocaria a cor de todos os
	# frascos do mapa.
	var atlas: AtlasTexture = (sprite.texture as AtlasTexture)
	if atlas == null:
		return
	atlas = atlas.duplicate()
	var celula: Vector2i = perfil["atlas"]
	atlas.region = Rect2(celula.x * LADO_FRASCO, celula.y * LADO_FRASCO,
		LADO_FRASCO, LADO_FRASCO)
	sprite.texture = atlas

func _process(delta: float):
	_tempo += delta
	sprite.position.y = -2.0 + sin(_tempo * 3.0) * 1.5

	if _jogador_perto == null:
		return

	var util := _e_util()
	aviso.visible = true
	aviso.text = "E: %s" % _descricao() if util else "vida cheia"

	if util and Input.is_action_just_pressed("interagir"):
		_coletar()

# A cura só vale a pena machucado; as melhorias valem sempre.
func _e_util() -> bool:
	if tipo != "cura":
		return true
	return _jogador_perto.vida < _jogador_perto.vida_max

func _descricao() -> String:
	match tipo:
		"cura": return "curar +%d" % int(valor)
		"vigor": return "vida máxima +%d" % int(valor)
		"ligeireza": return "velocidade +%d" % int(valor)
		"forca": return "dano +%d" % int(valor)
	return "pegar"

func _coletar():
	match tipo:
		"cura":
			_jogador_perto.curar(valor)
		"vigor":
			_jogador_perto.melhorar("vida_max", valor)
		"ligeireza":
			_jogador_perto.melhorar("velocidade", valor)
		"forca":
			_jogador_perto.melhorar("dano", valor)

	var perfil = Perfis.TIPOS_ITEM.get(tipo, {})
	var cor: Color = perfil.get("cor", Color.WHITE)
	Efeitos.impacto(get_parent(), global_position, cor)
	Efeitos.aviso(get_parent(), global_position, "%s +%d" % [
		perfil.get("nome", "?"), int(valor)], cor)

	coletado.emit(self)
	queue_free()

func _on_entrou(corpo: Node):
	if corpo.is_in_group("jogador"):
		_jogador_perto = corpo

func _on_saiu(corpo: Node):
	if corpo == _jogador_perto:
		_jogador_perto = null
		aviso.visible = false
