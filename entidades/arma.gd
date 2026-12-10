extends Area2D
class_name ArmaNoChao

# Arma no chão, flutuando de leve, recolhida com a tecla de interação. O
# EntidadesDaSala a cria a partir de Planejamento.planejar_armas().
#
# Pegar uma arma é uma troca: ao recolher, emite `recolhida(arma, substituta)`
# com a arma que o jogador carregava, e o EntidadesDaSala a põe no chão no mesmo
# lugar. Assim o jogador escolhe em vez de acumular, e por isso nenhuma arma é
# melhor que as outras em tudo (ver Perfis.TIPOS_ARMA).

## Emitido quando o jogador recolhe esta arma. `substituta` é a arma que ele
## carregava e que fica no chão no lugar desta; vazio se ele estava desarmado.
signal recolhida(arma: ArmaNoChao, substituta: Dictionary)

@export var tipo: String = "espada"
## Multiplicador de ±10% sorteado na geração, para que duas espadas não
## sejam iguais.
@export var desgaste: float = 1.0

## Tamanho de cada ícone na folha arte/armas_icones.png.
const LADO_ICONE := 32

const RAIO_COLETA := 18.0
const PERIODO_FLUTUACAO := 1.9
const ALTURA_FLUTUACAO := 2.5

var _jogador_perto: Node2D = null
var _tempo: float = 0.0
var _sprite: Sprite2D
var _aviso: Label
var _recolhida: bool = false

func _ready():
	add_to_group("armas")
	_montar()
	body_entered.connect(_ao_entrar)
	body_exited.connect(_ao_sair)

func _montar():
	var perfil = Perfis.TIPOS_ARMA.get(tipo, Perfis.TIPOS_ARMA["espada"])
	var idx: int = int(perfil.get("icone_idx", 1))

	var atlas := AtlasTexture.new()
	atlas.atlas = load("res://arte/armas_icones.png")
	atlas.region = Rect2(idx * LADO_ICONE, 0, LADO_ICONE, LADO_ICONE)

	# A sombra é irmã do sprite, e não filha, para ficar parada no chão e
	# deixar a flutuação visível.
	add_child(Efeitos.sombra_de_chao(16.0, 0.30, Vector2(0, 6)))

	_sprite = Sprite2D.new()
	_sprite.texture = atlas
	_sprite.modulate = perfil["cor"]
	add_child(_sprite)

	var forma := CollisionShape2D.new()
	var circulo := CircleShape2D.new()
	circulo.radius = RAIO_COLETA
	forma.shape = circulo
	add_child(forma)

	_aviso = Label.new()
	_aviso.add_theme_font_size_override("font_size", 9)
	_aviso.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	_aviso.add_theme_constant_override("shadow_offset_x", 1)
	_aviso.add_theme_constant_override("shadow_offset_y", 1)
	_aviso.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aviso.position = Vector2(-75, -32)
	_aviso.size = Vector2(150, 14)
	# z_index da faixa de interface, para o aviso não ficar atrás de árvores.
	_aviso.z_index = 90
	_aviso.visible = false
	add_child(_aviso)

## Atributos que a arma concede, já com o desgaste aplicado ao dano.
func atributos() -> Dictionary:
	var perfil = Perfis.TIPOS_ARMA.get(tipo, Perfis.TIPOS_ARMA["espada"])
	return {
		"tipo": tipo,
		"desgaste": desgaste,
		"nome": perfil["nome"],
		"cor": perfil["cor"],
		"folha": perfil.get("folha", "res://arte/arma_espada.png"),
		"dano": perfil["dano"] * desgaste,
		"alcance": perfil["alcance"],
		"recarga": perfil["recarga"],
		"largura": perfil["largura"],
	}

func _process(delta: float):
	_tempo += delta
	# A flutuação destaca a arma da decoração parada; sem ela, a arma se perdia
	# no meio da vegetação.
	_sprite.position.y = sin(_tempo * TAU / PERIODO_FLUTUACAO) * ALTURA_FLUTUACAO

	if _jogador_perto == null or _recolhida:
		return

	_aviso.visible = true
	_aviso.text = "E: %s" % _texto_da_troca()

	if Input.is_action_just_pressed("interagir"):
		_recolher()

# O aviso mostra as diferenças em relação à arma atual, inclusive as perdas.
# Só as duas maiores entram, porque uma linha mais longa atravessava a tela e
# ninguém a lia.
const MAX_DIFERENCAS := 2

func _texto_da_troca() -> String:
	var meus = atributos()
	if _jogador_perto == null or not _jogador_perto.tem_arma():
		return "pegar %s" % meus["nome"]

	var atuais = _jogador_perto.arma_equipada
	var difs: Array = []
	for par in [["dano", "dano"], ["alcance", "alc"]]:
		var campo: String = par[0]
		var d: float = (meus[campo] / max(0.001, atuais[campo]) - 1.0) * 100.0
		if abs(d) >= 5.0:
			difs.append({ "texto": "%s %+d%%" % [par[1], int(round(d))], "peso": abs(d) })

	# A comparação usa a cadência (golpes por segundo, o inverso da recarga).
	# Para uma arma 3x mais lenta, a razão das recargas dava "-209%", que não
	# quer dizer nada; pela cadência dá "-68%", o que o jogador perde de fato.
	var dc: float = (atuais["recarga"] / max(0.001, meus["recarga"]) - 1.0) * 100.0
	if abs(dc) >= 5.0:
		difs.append({ "texto": "cad %+d%%" % int(round(dc)), "peso": abs(dc) })

	if difs.is_empty():
		return "trocar por %s" % meus["nome"]
	difs.sort_custom(func(a, b): return a["peso"] > b["peso"])
	var partes: Array[String] = []
	for i in range(min(MAX_DIFERENCAS, difs.size())):
		partes.append(difs[i]["texto"])
	return "trocar por %s (%s)" % [meus["nome"], " ".join(partes)]

func _recolher():
	if _recolhida:
		return
	_recolhida = true

	var substituta: Dictionary = {}
	if _jogador_perto.tem_arma():
		substituta = _jogador_perto.arma_equipada.duplicate(true)
	var meus := atributos()
	_jogador_perto.equipar_arma(meus)

	Efeitos.impacto(get_parent(), global_position, meus["cor"])
	Efeitos.aviso(get_parent(), global_position, meus["nome"], meus["cor"])

	recolhida.emit(self, substituta)
	queue_free()

func _ao_entrar(corpo: Node):
	if corpo.is_in_group("jogador"):
		_jogador_perto = corpo

func _ao_sair(corpo: Node):
	if corpo == _jogador_perto:
		_jogador_perto = null
		_aviso.visible = false
