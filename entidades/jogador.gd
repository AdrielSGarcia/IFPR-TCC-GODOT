extends CharacterBody2D

# O avatar do jogador. O GeradorMapa reaproveita o mesmo nó em todas as salas,
# só reposicionando. O jogador não conhece o gerador: recebe dano de quem
# encosta nele e emite `vida_mudou`, que o Main escuta para atualizar a HUD.
#
# Para começar, leia atacar(), que monta a área do golpe com os valores
# efetivos (os de fábrica multiplicados pela arma), e equipar_arma(), que
# devolve a arma anterior para que ela possa ser deixada no chão na troca.

@export var speed: float = 200.0

@export_category("Combate")
@export var vida_max: float = 100.0
## Alcance do golpe corpo a corpo, em pixels (profundidade da área atingida).
@export var alcance_ataque: float = 34.0
@export var dano_ataque: float = 40.0
## Largura da área do golpe. Com o alcance, forma um retângulo à frente do
## avatar, mais previsível de acertar do que um cone.
@export var largura_ataque: float = 30.0
## Folga somada ao alvo, aproximando o raio do corpo do inimigo.
@export var folga_ataque: float = 9.0
## Intervalo mínimo entre golpes.
@export var recarga_ataque: float = 0.35
## Invencibilidade após levar dano (i-frames do GDD).
@export var tempo_invencivel: float = 0.8
## No Modo Observador o avatar não pode morrer, conforme combinado no GDD.
@export var invencivel: bool = false

@export_category("Esquiva (Roll)")
## Multiplicador de velocidade durante o dash. Com 3.4 por 0,10 s o
## deslocamento fica em ~68 px, pouco mais de 4 tiles.
@export var impulso_esquiva: float = 3.4
## Duração do deslocamento rápido.
@export var duracao_esquiva: float = 0.10
## Invencibilidade concedida pela esquiva (os i-frames do GDD).
@export var invencibilidade_esquiva: float = 0.22
## Intervalo entre duas esquivas.
@export var recarga_esquiva: float = 0.45

signal vida_mudou(atual: float, maxima: float)
signal morreu

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D

var last_direction: String = "down"
var vida: float

# Vetor de cada direção desenhada. O golpe e a esquiva usam esta tabela quando
# o jogador está parado, então ela precisa ter as oito direções; uma chave
# faltando derruba a ação com "Invalid access on Dictionary".
const D := 0.70710678 # sqrt(2)/2
const VETOR_DIRECAO = {
	"up": Vector2.UP, "down": Vector2.DOWN,
	"left": Vector2.LEFT, "right": Vector2.RIGHT,
	"up_left": Vector2(-D, -D), "up_right": Vector2(D, -D),
	"down_left": Vector2(-D, D), "down_right": Vector2(D, D),
}

# Arte: raposa de 8 direções (licença em arte/LICENCA_FoxCharacter.txt). As
# folhas são montadas por ferramentas/montar_avatar.py a partir de arte/FoxCharacter/.
const LADO_QUADRO := 32
const LINHA_DIRECAO := {
	"down": 0, "up": 1, "left": 2, "right": 3,
	"down_left": 4, "down_right": 5, "up_left": 6, "up_right": 7,
}
const FOLHAS := {
	"idle":   { "arquivo": "res://arte/avatar_idle.png",   "quadros": 4, "vel": 5.0,  "loop": true },
	"andar":  { "arquivo": "res://arte/avatar_andar.png",  "quadros": 4, "vel": 9.0,  "loop": true },
	"correr": { "arquivo": "res://arte/avatar_correr.png", "quadros": 4, "vel": 16.0, "loop": true },
	"atacar": { "arquivo": "res://arte/avatar_atacar.png", "quadros": 6, "vel": 18.0, "loop": false },
	"dano":   { "arquivo": "res://arte/avatar_dano.png",   "quadros": 3, "vel": 12.0, "loop": false },
	"morte":  { "arquivo": "res://arte/avatar_morte.png",  "quadros": 5, "vel": 8.0,  "loop": false },
}

# --- Arma equipada ---
# O arco da lâmina é uma segunda camada de sprite, sincronizada quadro a quadro
# com a animação de ataque (o pacote de arte já o traz alinhado). Fica num nó
# próprio porque a célula da arma tem 64 px, o dobro da do personagem.
const FOLHA_ARMA := "res://arte/avatar_arma.png"
const LADO_ARMA := 64

## Arma atualmente equipada, no formato devolvido por ArmaNoChao.atributos().
## Vazio quando desarmado; nesse caso o golpe usa os valores de fábrica.
var arma_equipada: Dictionary = {}
var _anim_arma: AnimatedSprite2D = null

## Deslocamento vertical do sprite para a pata encostar no chão. A colisão
## termina em y=+11 do centro e a pata desenhada fica em média em y=+9,6.
## O ajuste é único, e não por quadro, para não achatar o sobe-e-desce da
## caminhada.
const AJUSTE_PE := 1.0

# Setores de 45° na ordem de Vector2.angle(): 0 é a direita e, como o Y cresce
# para baixo, PI/2 é "down".
const SETORES: Array[String] = [
	"right", "down_right", "down", "down_left",
	"left", "up_left", "up", "up_right",
]

# Não há ajuste de pé por direção: nesta folha o pé fica em y=27~28 nas oito
# direções (0,8 px de variação; na folha antiga eram 3,7 px).

# Monta "acao_direcao" (ex.: "andar_left") para cada combinação existente.
func _montar_animacoes():
	var quadros := SpriteFrames.new()
	quadros.remove_animation("default")
	for acao in FOLHAS:
		var def = FOLHAS[acao]
		var textura: Texture2D = load(def["arquivo"])
		if textura == null:
			continue
		for direcao in LINHA_DIRECAO:
			var nome: String = "%s_%s" % [acao, direcao]
			quadros.add_animation(nome)
			for c in range(def["quadros"]):
				var atlas := AtlasTexture.new()
				atlas.atlas = textura
				atlas.region = Rect2(c * LADO_QUADRO,
					LINHA_DIRECAO[direcao] * LADO_QUADRO, LADO_QUADRO, LADO_QUADRO)
				quadros.add_frame(nome, atlas)
			# Velocidade e loop vêm depois dos quadros. Definidos antes, eles se
			# perdiam ao popular a animação e o sprite ficava parado no quadro 0.
			quadros.set_animation_speed(nome, def["vel"])
			quadros.set_animation_loop(nome, def["loop"])
	anim.sprite_frames = quadros
	_montar_camada_da_arma()

# Camada do arco da arma, com os mesmos nomes de direção das animações do
# corpo. A folha muda conforme o tipo de arma equipada.
func _montar_camada_da_arma(caminho_folha: String = FOLHA_ARMA):
	var textura: Texture2D = load(caminho_folha)
	if textura == null:
		textura = load(FOLHA_ARMA)
	if textura == null:
		return

	var quadros := SpriteFrames.new()
	quadros.remove_animation("default")
	var total: int = int(textura.get_width() / LADO_ARMA)
	for direcao in LINHA_DIRECAO:
		var nome: String = "golpe_%s" % direcao
		quadros.add_animation(nome)
		for c in range(total):
			var atlas := AtlasTexture.new()
			atlas.atlas = textura
			atlas.region = Rect2(c * LADO_ARMA,
				LINHA_DIRECAO[direcao] * LADO_ARMA, LADO_ARMA, LADO_ARMA)
			quadros.add_frame(nome, atlas)
		quadros.set_animation_speed(nome, FOLHAS["atacar"]["vel"])
		quadros.set_animation_loop(nome, false)

	if _anim_arma == null:
		_anim_arma = AnimatedSprite2D.new()
		_anim_arma.name = "Arma"
		_anim_arma.visible = false
		add_child(_anim_arma)
	_anim_arma.sprite_frames = quadros
	_anim_arma.offset.y = AJUSTE_PE

var _recarga: float = 0.0
var _invencivel_por: float = 0.0
## Só o dano faz piscar (ver _physics_process).
var _piscando_dano: float = 0.0
## Quanto falta da animação de rolamento, que dura mais que o impulso.
var _rolando: float = 0.0
var _esquivando: float = 0.0
var _recarga_esquiva: float = 0.0
var _direcao_esquiva: Vector2 = Vector2.DOWN
var _clarao_dano: float = 0.0
var _lunge: float = 0.0
var _atacando: float = 0.0
var _sofrendo_dano: float = 0.0
var _lagos_pisados: int = 0
var _espera_ondulacao: float = 0.0

## Multiplicador de velocidade quando o avatar caminha dentro de água rasa.
const FATOR_AGUA := 0.68

const SOMBRA_RAIO := Vector2(7.0, 2.8)
const SOMBRA_COR := Color(0.05, 0.04, 0.07, 0.30)

func _criar_sombra():
	var lado := 32
	var img := Image.create(lado, lado, false, Image.FORMAT_RGBA8)
	var centro := Vector2(lado / 2.0, lado / 2.0)
	for x in range(lado):
		for y in range(lado):
			var v := (Vector2(x + 0.5, y + 0.5) - centro) / SOMBRA_RAIO
			var d: float = v.length()
			if d > 1.0:
				continue
			img.set_pixel(x, y, Color(SOMBRA_COR.r, SOMBRA_COR.g, SOMBRA_COR.b,
				SOMBRA_COR.a * pow(1.0 - d, 0.55)))

	var sombra := Sprite2D.new()
	sombra.name = "Sombra"
	sombra.texture = ImageTexture.create_from_image(img)
	sombra.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sombra.position = Vector2(0, 11)
	sombra.z_index = -1
	add_child(sombra)
	move_child(sombra, 0)

func _ready():
	add_to_group("jogador")
	_criar_sombra()
	_montar_animacoes()
	anim.offset.y = AJUSTE_PE
	vida = vida_max
	vida_mudou.emit(vida, vida_max)

func _physics_process(delta):
	if vida <= 0.0:
		velocity = Vector2.ZERO
		return

	_recarga = max(0.0, _recarga - delta)
	_invencivel_por = max(0.0, _invencivel_por - delta)
	_espera_ondulacao = max(0.0, _espera_ondulacao - delta)

	if _piscando_dano > 0.0:
		_piscando_dano = max(0.0, _piscando_dano - delta)
		anim.modulate.a = 0.4 if int(_piscando_dano * 12.0) % 2 == 0 else 1.0
		if _piscando_dano == 0.0:
			anim.modulate.a = 1.0

	if _clarao_dano > 0.0:
		_clarao_dano = max(0.0, _clarao_dano - delta)
		var t: float = _clarao_dano / 0.18
		anim.modulate.r = 1.0 + t * 1.5
		anim.modulate.g = 1.0 - t * 0.6
		anim.modulate.b = 1.0 - t * 0.6
		if _clarao_dano == 0.0:
			anim.modulate.r = 1.0
			anim.modulate.g = 1.0
			anim.modulate.b = 1.0

	if _lunge > 0.0:
		_lunge = max(0.0, _lunge - delta)

	_atacando = max(0.0, _atacando - delta)
	_sofrendo_dano = max(0.0, _sofrendo_dano - delta)
	_rolando = max(0.0, _rolando - delta)

	if _anim_arma != null and _anim_arma.visible and not _anim_arma.is_playing():
		_anim_arma.visible = false
		_anim_arma.position = Vector2.ZERO
		_anim_arma.rotation = 0.0
		_anim_arma.scale = Vector2.ONE
		_anim_arma.flip_v = false

	_recarga_esquiva = max(0.0, _recarga_esquiva - delta)

	var na_agua := esta_na_agua()
	anim.offset.y = AJUSTE_PE + (1.8 if na_agua else 0.0)

	var direction = Input.get_vector("left", "right", "up", "down")

	if _esquivando > 0.0:
		_esquivando = max(0.0, _esquivando - delta)
		velocity = _direcao_esquiva * speed * impulso_esquiva
		move_and_slide()
		update_animation(_direcao_esquiva)
		return

	var mult_terreno: float = FATOR_AGUA if na_agua else 1.0
	velocity = direction * (speed * mult_terreno)
	move_and_slide()

	if na_agua and direction != Vector2.ZERO and _espera_ondulacao <= 0.0:
		_espera_ondulacao = 0.20
		Efeitos.ondulacao_agua(get_parent(), global_position + Vector2(0, 9), 0.95)

	update_animation(direction)

	if Input.is_action_just_pressed("esquivar"):
		esquivar(direction)
	elif Input.is_action_just_pressed("atacar"):
		atacar()

func entrar_na_agua():
	_lagos_pisados += 1
	if _espera_ondulacao <= 0.0:
		_espera_ondulacao = 0.14
		Efeitos.ondulacao_agua(get_parent(), global_position + Vector2(0, 9), 1.05)

func sair_da_agua():
	_lagos_pisados = max(0, _lagos_pisados - 1)

func esta_na_agua() -> bool:
	if _lagos_pisados > 0:
		return true
	var pai := get_parent()
	if pai != null and pai.has_method("esta_em_agua"):
		return pai.esta_em_agua(position + Vector2(0, 7))
	return false

# --- Esquiva (roll): deslocamento rápido com i-frames, conforme o GDD ---
func esquivar(direcao: Vector2):
	if _recarga_esquiva > 0.0 or _esquivando > 0.0:
		return
	_direcao_esquiva = direcao.normalized() if direcao != Vector2.ZERO else VETOR_DIRECAO[last_direction]
	_esquivando = duracao_esquiva
	_rolando = _duracao_da_animacao("correr")
	_recarga_esquiva = recarga_esquiva
	_invencivel_por = max(_invencivel_por, invencibilidade_esquiva)
	if esta_na_agua():
		Efeitos.ondulacao_agua(get_parent(), global_position + Vector2(0, 8), 1.25)
	else:
		Efeitos.poeira(get_parent(), global_position + Vector2(0, 6), _direcao_esquiva)

func _encerrar_esquiva():
	_esquivando = 0.0
	_rolando = 0.0
	_lagos_pisados = 0

func esta_esquivando() -> bool:
	return _esquivando > 0.0

func progresso_recarga_esquiva() -> float:
	if recarga_esquiva <= 0.0:
		return 1.0
	return clamp(1.0 - _recarga_esquiva / recarga_esquiva, 0.0, 1.0)

func progresso_recarga_ataque() -> float:
	var total := recarga_efetiva()
	if total <= 0.0:
		return 1.0
	return clamp(1.0 - _recarga / total, 0.0, 1.0)


# --- Combate corpo a corpo (os 6 estilos de arma do GDD) ---
func atacar():
	if _recarga > 0.0 or vida <= 0.0:
		return
	var recarga := recarga_efetiva()
	var alcance := alcance_efetivo()
	var largura := largura_efetiva()
	_recarga = recarga

	var entrada := Input.get_vector("left", "right", "up", "down")
	var frente: Vector2 = entrada.normalized() if entrada != Vector2.ZERO \
		else VETOR_DIRECAO[last_direction]

	var tipo_arma: String = str(arma_equipada.get("tipo", ""))
	var cor_arma: Color = arma_equipada.get("cor", Color(0.85, 0.98, 1.0))

	_atacando = _duracao_da_animacao("atacar")
	last_direction = _direcao_de(frente)
	_tocar("atacar")
	_mostrar_golpe_da_arma(tipo_arma, frente)
	_lunge = 0.12
	_disparar_efeito_ataque(tipo_arma, frente, alcance, cor_arma)
	_animar_avanco(frente, tipo_arma)

	if tipo_arma == "adaga":
		# Adaga: dois cortes rápidos consecutivos
		var d_hit: float = dano_efetivo() * 0.56
		_aplicar_dano_area(frente, alcance, largura, tipo_arma, d_hit)
		get_tree().create_timer(0.055).timeout.connect(func():
			if is_instance_valid(self) and vida > 0.0:
				_aplicar_dano_area(frente, alcance * 1.06, largura, tipo_arma, d_hit)
		)
	elif tipo_arma == "martelo":
		# Martelo: o dano sai um pouco depois, quando a cabeça bate no chão
		var dano_m := dano_efetivo()
		get_tree().create_timer(0.06).timeout.connect(func():
			if is_instance_valid(self) and vida > 0.0:
				_aplicar_dano_area(frente, alcance, largura, tipo_arma, dano_m)
		)
	else:
		_aplicar_dano_area(frente, alcance, largura, tipo_arma, dano_efetivo())

func _disparar_efeito_ataque(tipo_arma: String, frente: Vector2, alcance: float, cor: Color):
	match tipo_arma:
		"martelo":
			Efeitos.impacto_martelo(get_parent(), global_position, frente, alcance, cor)
		"espada":
			Efeitos.corte_espada(get_parent(), global_position, frente, alcance, cor)
		"lanca":
			Efeitos.estocada_lanca(get_parent(), global_position, frente, alcance, cor)
		"machado":
			Efeitos.giro_machado(get_parent(), global_position, frente, alcance, cor)
		"adaga":
			Efeitos.rajada_adaga(get_parent(), global_position, frente, alcance, cor)
		"sabre":
			Efeitos.corte_sabre(get_parent(), global_position, frente, alcance, cor)
		_:
			Efeitos.arco_de_golpe(get_parent(), global_position, frente, alcance)

func _aplicar_dano_area(frente: Vector2, alcance: float, largura: float,
		tipo_arma: String, valor_dano: float):
	var lado := Vector2(-frente.y, frente.x)
	var ponto_impacto_martelo := global_position + frente * (alcance * 0.80)
	var raio_martelo := maxf(largura * 0.62, 24.0) + folga_ataque

	for inimigo in get_tree().get_nodes_in_group("inimigos"):
		if not is_instance_valid(inimigo):
			continue
		var delta_pos: Vector2 = inimigo.global_position - global_position
		var acertou := false
		if tipo_arma == "martelo":
			var dist_impacto: float = (inimigo.global_position as Vector2).distance_to(ponto_impacto_martelo)
			var avanco_m: float = delta_pos.dot(frente)
			var desvio_m: float = abs(delta_pos.dot(lado))
			if dist_impacto <= raio_martelo or (avanco_m >= -folga_ataque and avanco_m <= alcance + folga_ataque and desvio_m <= largura * 0.5 + folga_ataque):
				acertou = true
		elif tipo_arma == "machado":
			var avanco_x: float = delta_pos.dot(frente)
			var desvio_x: float = abs(delta_pos.dot(lado))
			if avanco_x >= -folga_ataque * 1.6 and avanco_x <= alcance + folga_ataque and desvio_x <= largura * 0.62 + folga_ataque:
				acertou = true
		else:
			var avanco: float = delta_pos.dot(frente)
			var desvio: float = abs(delta_pos.dot(lado))
			if avanco >= -folga_ataque and avanco <= alcance + folga_ataque and desvio <= largura / 2.0 + folga_ataque:
				acertou = true

		if acertou and inimigo.has_method("receber_dano"):
			inimigo.receber_dano(valor_dano)

func _mostrar_golpe_da_arma(tipo_arma: String = "", frente: Vector2 = Vector2.DOWN):
	if _anim_arma == null or not tem_arma():
		return
	var nome: String = "golpe_%s" % last_direction
	if not _anim_arma.sprite_frames.has_animation(nome):
		return
	_anim_arma.modulate = arma_equipada.get("cor", Color.WHITE)
	_anim_arma.position = Vector2.ZERO
	_anim_arma.rotation = 0.0
	_anim_arma.scale = Vector2.ONE
	_anim_arma.flip_v = false
	_anim_arma.speed_scale = 1.0

	match tipo_arma:
		"espada":
			_anim_arma.speed_scale = 1.35
		"lanca":
			_anim_arma.speed_scale = 1.25
			var tw_l := create_tween()
			tw_l.tween_property(_anim_arma, "position", -frente * 4.0, 0.03)
			tw_l.tween_property(_anim_arma, "position", frente * 10.0, 0.08).set_ease(Tween.EASE_OUT)
			tw_l.tween_property(_anim_arma, "position", Vector2.ZERO, 0.08)
		"martelo":
			_anim_arma.speed_scale = 0.92
			var tw_m := create_tween()
			tw_m.tween_property(_anim_arma, "position", Vector2(0, -8), 0.05).set_ease(Tween.EASE_OUT)
			tw_m.tween_property(_anim_arma, "position", frente * 11.0 + Vector2(0, 3), 0.07).set_ease(Tween.EASE_IN)
			tw_m.tween_property(_anim_arma, "position", Vector2.ZERO, 0.12)
		"machado":
			_anim_arma.speed_scale = 1.08
			_anim_arma.scale = Vector2(1.15, 1.15)
		"adaga":
			_anim_arma.speed_scale = 1.75
		"sabre":
			_anim_arma.speed_scale = 1.25
			_anim_arma.scale = Vector2(1.12, 1.12)

	_anim_arma.visible = true
	_anim_arma.play(nome)

# Movimento do corpo durante o golpe, diferente para cada tipo de arma.
func _animar_avanco(frente: Vector2, tipo_arma: String = ""):
	var origem := Vector2.ZERO
	var perp := Vector2(-frente.y, frente.x)
	var tween := create_tween()
	match tipo_arma:
		"martelo":
			tween.tween_property(anim, "position", origem + frente * 3.0 + Vector2(0, -7.0), 0.06) \
				.set_ease(Tween.EASE_OUT)
			tween.tween_property(anim, "position", origem + frente * 8.5 + Vector2(0, 1.5), 0.06) \
				.set_ease(Tween.EASE_IN)
			tween.tween_property(anim, "position", origem, 0.14).set_ease(Tween.EASE_OUT)
		"lanca":
			tween.tween_property(anim, "position", origem - frente * 3.5, 0.04)
			tween.tween_property(anim, "position", origem + frente * 11.0, 0.07) \
				.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
			tween.tween_property(anim, "position", origem, 0.12).set_ease(Tween.EASE_IN)
		"espada":
			tween.tween_property(anim, "position", origem + frente * 6.0 + perp * 3.0, 0.045) \
				.set_ease(Tween.EASE_OUT)
			tween.tween_property(anim, "position", origem, 0.09).set_ease(Tween.EASE_IN)
		"adaga":
			tween.tween_property(anim, "position", origem + frente * 6.0 + perp * 2.5, 0.04)
			tween.tween_property(anim, "position", origem + frente * 7.5 - perp * 2.5, 0.05)
			tween.tween_property(anim, "position", origem, 0.07)
		"machado":
			tween.tween_property(anim, "position", origem - perp * 3.0 + frente * 3.0, 0.05)
			tween.tween_property(anim, "position", origem + perp * 3.5 + frente * 7.5, 0.08) \
				.set_ease(Tween.EASE_OUT)
			tween.tween_property(anim, "position", origem, 0.13)
		"sabre":
			tween.tween_property(anim, "position", origem + frente * 8.5 + perp * 2.5, 0.06) \
				.set_ease(Tween.EASE_OUT)
			tween.tween_property(anim, "position", origem, 0.12).set_ease(Tween.EASE_IN)
		_:
			tween.tween_property(anim, "position", origem + frente * 5.0, 0.06) \
				.set_ease(Tween.EASE_OUT)
			tween.tween_property(anim, "position", origem, 0.12) \
				.set_ease(Tween.EASE_IN)

func receber_dano(valor: float):
	if invencivel or _invencivel_por > 0.0 or vida <= 0.0:
		return

	vida = max(0.0, vida - valor)
	_invencivel_por = tempo_invencivel
	_piscando_dano = tempo_invencivel
	vida_mudou.emit(vida, vida_max)

	# Clarão vermelho, animação de dano e número subindo.
	_clarao_dano = 0.18
	_sofrendo_dano = _duracao_da_animacao("dano")
	Efeitos.numero_de_dano(self, valor, Color(1, 0.45, 0.4))
	Efeitos.impacto(get_parent(), global_position, Color(1, 0.5, 0.45))

	if vida <= 0.0:
		anim.modulate.a = 1.0
		_tocar("morte")
		morreu.emit()
	else:
		_tocar("dano")

func tem_arma() -> bool:
	return not arma_equipada.is_empty()

## Equipa uma arma (dicionário de ArmaNoChao.atributos()) e devolve a anterior.
func equipar_arma(nova: Dictionary) -> Dictionary:
	var anterior := arma_equipada.duplicate(true) if tem_arma() else {}
	arma_equipada = nova.duplicate(true)
	var folha_nova: String = str(arma_equipada.get("folha", FOLHA_ARMA))
	_montar_camada_da_arma(folha_nova)
	return anterior

## Tira a arma atual e a devolve, para ser posta no chão na troca.
func largar_arma() -> Dictionary:
	var saindo := arma_equipada.duplicate(true) if tem_arma() else {}
	arma_equipada = {}
	return saindo

# Os atributos de combate são os de fábrica multiplicados pelo fator da arma.
# Como só o fator é guardado, trocas sucessivas não acumulam erro e largar a
# arma devolve exatamente os valores de fábrica.
func _fator_arma(campo: String) -> float:
	return float(arma_equipada.get(campo, 1.0)) if tem_arma() else 1.0

func dano_efetivo() -> float:
	return dano_ataque * _fator_arma("dano")

func alcance_efetivo() -> float:
	return alcance_ataque * _fator_arma("alcance")

func largura_efetiva() -> float:
	return largura_ataque * _fator_arma("largura")

func recarga_efetiva() -> float:
	return recarga_ataque * _fator_arma("recarga")

# --- Melhorias (power-ups) ---
var bonus := { "vida_max": 0.0, "velocidade": 0.0, "dano": 0.0 }

func melhorar(atributo: String, quanto: float):
	if not bonus.has(atributo):
		return
	bonus[atributo] += quanto
	match atributo:
		"vida_max":
			vida_max += quanto
			vida += quanto
		"velocidade":
			speed += quanto
		"dano":
			dano_ataque += quanto
	vida_mudou.emit(vida, vida_max)

func curar(valor: float):
	if vida <= 0.0:
		return
	vida = min(vida_max, vida + valor)
	vida_mudou.emit(vida, vida_max)

func update_animation(direction: Vector2):
	if vida <= 0.0:
		_tocar("morte")
		return
	if direction != Vector2.ZERO:
		last_direction = _direcao_de(direction)

	if _atacando > 0.0:
		_tocar("atacar")
		return
	if _rolando > 0.0:
		_tocar("correr")
		return
	if _sofrendo_dano > 0.0:
		_tocar("dano")
		return

	_tocar("andar" if direction != Vector2.ZERO else "idle")

## Duração de uma animação em segundos, lida da própria folha, para que mudar
## quadros ou velocidade não exija acertar um timer à mão.
func _duracao_da_animacao(acao: String) -> float:
	var nome: String = "%s_%s" % [acao, last_direction]
	if anim.sprite_frames == null or not anim.sprite_frames.has_animation(nome):
		return 0.0
	var vel: float = anim.sprite_frames.get_animation_speed(nome)
	if vel <= 0.0:
		return 0.0
	return anim.sprite_frames.get_frame_count(nome) / vel

# Direção desenhada, em oito setores de 45°.
func _direcao_de(direcao: Vector2) -> String:
	var setor: int = int(round(direcao.angle() / (PI / 4.0)))
	return SETORES[posmod(setor, SETORES.size())]

func _tocar(acao: String):
	var nome: String = "%s_%s" % [acao, last_direction]
	if anim.sprite_frames == null or not anim.sprite_frames.has_animation(nome):
		return
	# Animações em loop são reiniciadas se estiverem paradas; sem isso o avatar
	# travava no primeiro quadro. As sem loop (golpe, dano, morte) não, senão
	# ficariam se repetindo para sempre.
	var em_loop: bool = anim.sprite_frames.get_animation_loop(nome)
	if anim.animation != nome or (em_loop and not anim.is_playing()):
		anim.play(nome)
