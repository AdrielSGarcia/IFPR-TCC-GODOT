extends CharacterBody2D
class_name Inimigo

# Inimigo do GDD ("busca simples em direção ao jogador"), com as variantes de
# Perfis.TIPOS_INIMIGO e os chefes de Perfis.CHEFES. configurar() recebe o
# dicionário que o Planejamento montou (tipo, vida, dano, velocidade, percepção,
# se é chefe), já com base do GDD x perfil do tipo x mutação. O inimigo não
# sorteia nada. Ao cair emite `morreu`, e o GeradorMapa o risca do plano da sala.
#
# A perseguição está em _physics_process() e _calcular_rumo_inteligente(), que
# segue a rota do A* da sala. Arte: pacote "Field Enemies" da CraftPix (ver
# arte/LICENCA_CraftPix.txt), remontado numa grade única em arte/.

# Folhas dos inimigos comuns: 6 quadros de 48x48 por linha, com frente, lado e
# costas desenhados, para que o inimigo encare o jogador sem só espelhar.
const ANIMACOES = {
	"frente":        { "linha": 0, "quadros": 6, "vel": 9.5,  "loop": true },
	"lado":          { "linha": 1, "quadros": 6, "vel": 9.5,  "loop": true },
	"costas":        { "linha": 2, "quadros": 6, "vel": 9.5,  "loop": true },
	"morte":         { "linha": 3, "quadros": 6, "vel": 9.0,  "loop": false },
	"ataque":        { "linha": 4, "quadros": 6, "vel": 12.5, "loop": true },
	"ataque_frente": { "linha": 4, "quadros": 6, "vel": 12.5, "loop": true },
	"ataque_lado":   { "linha": 5, "quadros": 6, "vel": 12.5, "loop": true },
	"ataque_costas": { "linha": 6, "quadros": 6, "vel": 12.5, "loop": true },
	"idle":          { "linha": 7, "quadros": 6, "vel": 6.0,  "loop": true },
}

## Folha de 25 linhas dos chefes, em 8 direções como o jogador: 8 de caminhada,
## 8 de ataque, 1 de morte e 8 de idle.
const ANIMACOES_CHEFE = {
	"andar_down":        { "linha": 0,  "quadros": 6, "vel": 9.5,  "loop": true },
	"andar_up":          { "linha": 1,  "quadros": 6, "vel": 9.5,  "loop": true },
	"andar_left":        { "linha": 2,  "quadros": 6, "vel": 9.5,  "loop": true },
	"andar_right":       { "linha": 3,  "quadros": 6, "vel": 9.5,  "loop": true },
	"andar_down_left":   { "linha": 4,  "quadros": 6, "vel": 9.5,  "loop": true },
	"andar_down_right":  { "linha": 5,  "quadros": 6, "vel": 9.5,  "loop": true },
	"andar_up_left":     { "linha": 6,  "quadros": 6, "vel": 9.5,  "loop": true },
	"andar_up_right":    { "linha": 7,  "quadros": 6, "vel": 9.5,  "loop": true },
	"ataque_down":       { "linha": 8,  "quadros": 6, "vel": 12.0, "loop": true },
	"ataque_up":         { "linha": 9,  "quadros": 6, "vel": 12.0, "loop": true },
	"ataque_left":       { "linha": 10, "quadros": 6, "vel": 12.0, "loop": true },
	"ataque_right":      { "linha": 11, "quadros": 6, "vel": 12.0, "loop": true },
	"ataque_down_left":  { "linha": 12, "quadros": 6, "vel": 12.0, "loop": true },
	"ataque_down_right": { "linha": 13, "quadros": 6, "vel": 12.0, "loop": true },
	"ataque_up_left":    { "linha": 14, "quadros": 6, "vel": 12.0, "loop": true },
	"ataque_up_right":   { "linha": 15, "quadros": 6, "vel": 12.0, "loop": true },
	"morte":             { "linha": 16, "quadros": 6, "vel": 9.0,  "loop": false },
	"idle_down":         { "linha": 17, "quadros": 6, "vel": 6.5,  "loop": true },
	"idle_up":           { "linha": 18, "quadros": 6, "vel": 6.5,  "loop": true },
	"idle_left":         { "linha": 19, "quadros": 6, "vel": 6.5,  "loop": true },
	"idle_right":        { "linha": 20, "quadros": 6, "vel": 6.5,  "loop": true },
	"idle_down_left":    { "linha": 21, "quadros": 6, "vel": 6.5,  "loop": true },
	"idle_down_right":   { "linha": 22, "quadros": 6, "vel": 6.5,  "loop": true },
	"idle_up_left":      { "linha": 23, "quadros": 6, "vel": 6.5,  "loop": true },
	"idle_up_right":     { "linha": 24, "quadros": 6, "vel": 6.5,  "loop": true },
	# Nomes das folhas de 4 direções, para o código comum funcionar com chefes
	"frente":            { "linha": 0,  "quadros": 6, "vel": 9.5,  "loop": true },
	"costas":            { "linha": 1,  "quadros": 6, "vel": 9.5,  "loop": true },
	"lado":              { "linha": 2,  "quadros": 6, "vel": 9.5,  "loop": true },
	"ataque":            { "linha": 8,  "quadros": 6, "vel": 12.0, "loop": true },
	"idle":              { "linha": 17, "quadros": 6, "vel": 6.5,  "loop": true },
}

const SETORES_8: Array[String] = [
	"right", "down_right", "down", "down_left",
	"left", "up_left", "up", "up_right",
]

const LADO_QUADRO = 48
const LADO_QUADRO_CHEFE = 96

# Na cena, collision_mask = 5: colide com o cenário (1) e com outros inimigos
# (4). Sem o bit 4 o bando convergia para um ponto e virava um sprite só.
@export var vida_max: float = 100.0
@export var dano: float = 10.0
@export var velocidade: float = 70.0

## Distância (px) em que o inimigo avista o jogador e começa a perseguir.
@export var raio_percepcao: float = 140.0
## Intervalo mínimo entre dois golpes no jogador.
@export var intervalo_golpe: float = 1.0
## Distância em que ele para de avançar e passa a golpear.
@export var alcance_golpe: float = 20.0
## Duração do golpe, com a animação de ataque visível. Antes o dano saía sem
## nenhum desenho que o anunciasse.
@export var duracao_golpe: float = 0.4
## Quanto tempo ele mantém um desvio depois de esbarrar. Sem isso o lado era
## reescolhido a cada quadro e ele tremia parado na frente do tronco.
@export var tempo_de_desvio: float = 0.28
## Raio em que um inimigo empurra o outro, para o bando não se sobrepor.
@export var raio_separacao: float = 20.0
@export var forca_separacao: float = 0.9
## Chefe da clareira final: mais lento, mais resistente e com arte própria.
@export var eh_chefe: bool = false

signal morreu(inimigo: Inimigo)

var vida: float
var alvo: Node2D
var morrendo: bool = false
var tipo: String = "comum"
var variante_chefe: String = "samurai"

## Depois que o inimigo avista o jogador (ou leva dano), continua perseguindo
## pela sala inteira, mesmo que o jogador se afaste.
var _alerta_ativo: bool = false
var _espera_golpe: float = 0.0
var _piscando: float = 0.0
var _golpeando: float = 0.0
var _vetor_desvio: Vector2 = Vector2.ZERO
var _desvio_ate: float = 0.0
var _tempo_vida: float = 0.0
var _escala_base: float = 1.0
var _recuo_vel: Vector2 = Vector2.ZERO
var _bote_vel: Vector2 = Vector2.ZERO
var _sombra: Sprite2D
var _direcao_8: String = "down"
var _direcao_cardeal: String = "frente"
var _excecao_alvo_registrada: bool = false
var _lentidao_ate: float = 0.0
var _fator_lentidao: float = 1.0
var _lagos_pisados: int = 0
var _espera_ondulacao: float = 0.0
var _recalculo_astar: float = 0.0

## Rota atual no AStarGrid2D ponderado da sala. Pública porque o depurador do
## A* (F2) a desenha.
var caminho_astar: PackedVector2Array = PackedVector2Array()

## Fator de velocidade dos inimigos terrestres em água rasa.
const FATOR_AGUA_TERRESTRE := 0.62

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var forma: CollisionShape2D = $CollisionShape2D

func _ready():
	add_to_group("inimigos")
	if anim.sprite_frames == null:
		var perfil_c: Dictionary = Perfis.CHEFES.get(variante_chefe, Perfis.CHEFE)
		var tex_padrao: String = perfil_c["textura"] if eh_chefe else Perfis.TIPOS_INIMIGO[tipo]["textura"]
		var lado_padrao: int = LADO_QUADRO_CHEFE if eh_chefe else LADO_QUADRO
		_montar_animacoes(tex_padrao, lado_padrao)
	vida = vida_max
	anim.animation_finished.connect(_on_animacao_terminou)
	var porte: float = 1.45 if eh_chefe else 1.0
	_sombra = Efeitos.sombra_de_chao(20.0 * porte, 0.34, Vector2(0, 10))
	add_child(_sombra)
	_encarar(Vector2.DOWN)
	_animar(false)

func configurar(atributos: Dictionary):
	tipo = atributos.get("tipo", tipo)
	eh_chefe = atributos.get("eh_chefe", eh_chefe)
	variante_chefe = atributos.get("variante_chefe", variante_chefe)
	vida_max = atributos.get("vida", vida_max)
	dano = atributos.get("dano", dano)
	velocidade = atributos.get("velocidade", velocidade)
	raio_percepcao *= atributos.get("percepcao", 1.0)
	vida = vida_max
	var perfil_c: Dictionary = Perfis.CHEFES.get(variante_chefe, Perfis.CHEFE)
	var caminho_tex: String = perfil_c["textura"] if eh_chefe else Perfis.TIPOS_INIMIGO[tipo]["textura"]
	var lado: int = LADO_QUADRO_CHEFE if eh_chefe else LADO_QUADRO
	_montar_animacoes(caminho_tex, lado)
	if eh_chefe and _sombra != null:
		remove_child(_sombra)
		_sombra.queue_free()
		_sombra = Efeitos.sombra_de_chao(32.0, 0.40, Vector2(0, 12))
		add_child(_sombra)

# Montado em código para uma só cena servir a todas as variantes e chefes.
func _montar_animacoes(caminho: String, lado_quadro: int = LADO_QUADRO):
	var textura: Texture2D = load(caminho)
	if textura == null:
		return
	var quadros := SpriteFrames.new()
	quadros.remove_animation("default")
	var num_linhas: int = int(textura.get_height() / lado_quadro)
	var usa_8dir: bool = eh_chefe and num_linhas >= 17
	var tabela: Dictionary = ANIMACOES_CHEFE if usa_8dir else ANIMACOES
	for nome in tabela:
		var def = tabela[nome]
		if int(def["linha"]) >= num_linhas:
			continue
		quadros.add_animation(nome)
		for c in range(def["quadros"]):
			var atlas := AtlasTexture.new()
			atlas.atlas = textura
			atlas.region = Rect2(c * lado_quadro, def["linha"] * lado_quadro,
				lado_quadro, lado_quadro)
			quadros.add_frame(nome, atlas)
		quadros.set_animation_speed(nome, def["vel"])
		quadros.set_animation_loop(nome, def["loop"])

	anim.sprite_frames = quadros

func _physics_process(delta: float):
	if morrendo:
		velocity = Vector2.ZERO
		anim.offset = Vector2.ZERO
		anim.rotation = 0.0
		caminho_astar.clear()
		return

	_tempo_vida += delta
	_espera_golpe = max(0.0, _espera_golpe - delta)
	_golpeando = max(0.0, _golpeando - delta)
	_espera_ondulacao = max(0.0, _espera_ondulacao - delta)
	_recalculo_astar = max(0.0, _recalculo_astar - delta)
	_recuo_vel = _recuo_vel.move_toward(Vector2.ZERO, 420.0 * delta)
	_bote_vel = _bote_vel.move_toward(Vector2.ZERO, 380.0 * delta)
	if _lentidao_ate > 0.0:
		_lentidao_ate = max(0.0, _lentidao_ate - delta)
		if _lentidao_ate <= 0.0:
			_fator_lentidao = 1.0
			if _piscando <= 0.0:
				anim.modulate = _cor_de_repouso()

	if _piscando > 0.0:
		_piscando = max(0.0, _piscando - delta)
		anim.modulate = _COR_CLARAO if _piscando > 0.0 else _cor_de_repouso()

	if alvo == null or not is_instance_valid(alvo):
		velocity = _recuo_vel
		caminho_astar.clear()
		move_and_slide()
		_animar(false)
		_aplicar_fluidez_visual(false)
		return

	# Sem esta exceção as caixas do inimigo e do jogador se enganchavam e o
	# inimigo grudava no jogador nas quinas diagonais.
	if not _excecao_alvo_registrada and alvo is PhysicsBody2D:
		add_collision_exception_with(alvo)
		_excecao_alvo_registrada = true

	var para_alvo: Vector2 = alvo.global_position - global_position
	var distancia := para_alvo.length()
	var espaco_pessoal: float = 26.0 if eh_chefe else 17.0
	var repulsao_alvo := Vector2.ZERO
	if distancia > 0.01 and distancia < espaco_pessoal:
		repulsao_alvo = -(para_alvo / distancia) * (espaco_pessoal - distancia) * 6.5

	# O chefe enxerga 35% mais longe.
	var raio_gatilho: float = raio_percepcao * (1.35 if eh_chefe else 1.0)
	if not _alerta_ativo and distancia <= raio_gatilho:
		_ativar_alerta()

	# Durante o golpe ele dá um bote curto, que para ao chegar no espaço pessoal.
	if _golpeando > 0.0:
		if distancia <= espaco_pessoal:
			_bote_vel = Vector2.ZERO
		velocity = _bote_vel + _recuo_vel + repulsao_alvo
		move_and_slide()
		_encarar(para_alvo)
		_definir_animacao(_animacao_ataque_atual())
		_animar(true)
		_aplicar_fluidez_visual(true)
		return

	var na_agua := esta_na_agua()
	var mult_agua: float = 1.0 if ignora_agua_no_astar() else (FATOR_AGUA_TERRESTRE if na_agua else 1.0)

	var rumo := Vector2.ZERO
	if _alerta_ativo and distancia > alcance_golpe:
		rumo = _calcular_rumo_inteligente(para_alvo, distancia)
		var caminho := (rumo * 0.45 + _vetor_desvio * 0.85).normalized() if (_desvio_ate > 0.0 and _vetor_desvio.length() > 0.01) else rumo
		caminho += _separacao() * forca_separacao
		if caminho.length() > 0.01:
			velocity = caminho.normalized() * (velocidade * _fator_lentidao * mult_agua) + _recuo_vel + repulsao_alvo
		else:
			velocity = _recuo_vel + repulsao_alvo
	else:
		if not _alerta_ativo:
			caminho_astar.clear()
		velocity = _recuo_vel + repulsao_alvo

	move_and_slide()
	_atualizar_desvio(delta, rumo)

	# Andando, vira para onde anda; parado, encara o jogador.
	var andando := (velocity - _recuo_vel - repulsao_alvo).length() > 1.0
	if na_agua and andando and not eh_voador() and _espera_ondulacao <= 0.0:
		_espera_ondulacao = 0.24
		Efeitos.ondulacao_agua(get_parent(), global_position + Vector2(0, 8), 1.35 if eh_chefe else 0.90)

	_encarar(velocity if andando else para_alvo)
	_animar(andando)
	_aplicar_fluidez_visual(andando)

	if distancia <= alcance_golpe and _espera_golpe <= 0.0:
		_golpear()

## Centro do colisor. O A* usa este ponto, e não a posição do nó, para que os
## pés não raspem na quina antes de chegar ao centro da célula.
func _pos_navegacao() -> Vector2:
	return position + (forma.position if forma != null else Vector2(0, 5))

## Voadores (Vespa, Fênix Rubra) e anfíbios (Slime, Devorador Abissal) cruzam a
## água sem penalidade de custo no A* nem lentidão física.
func ignora_agua_no_astar() -> bool:
	if eh_chefe:
		return variante_chefe in ["samurai", "abissal"]
	return tipo in ["batedor", "comum"]

func eh_voador() -> bool:
	if eh_chefe:
		return variante_chefe == "samurai"
	return tipo == "batedor"

func entrar_na_agua():
	_lagos_pisados += 1
	if not eh_voador() and _espera_ondulacao <= 0.0:
		_espera_ondulacao = 0.16
		Efeitos.ondulacao_agua(get_parent(), global_position + Vector2(0, 8), 1.35 if eh_chefe else 0.95)

func sair_da_agua():
	_lagos_pisados = max(0, _lagos_pisados - 1)

func esta_na_agua() -> bool:
	if _lagos_pisados > 0:
		return true
	var pai := get_parent()
	if pai != null and pai.has_method("esta_em_agua"):
		return pai.esta_em_agua(position + Vector2(0, 7))
	return false

## Direção de perseguição pelo A* ponderado da sala. Caçadores e investidores
## miram um pouco à frente do jogador, se essa célula for transitável.
func _calcular_rumo_inteligente(para_alvo: Vector2, distancia: float) -> Vector2:
	var pai := get_parent()
	if pai == null or not pai.has_method("obter_astar") or distancia <= 24.0:
		caminho_astar.clear()
		return para_alvo / max(distancia, 0.01)

	var pos_nav := _pos_navegacao()
	if _recalculo_astar <= 0.0 or caminho_astar.size() < 2:
		_recalculo_astar = 0.12
		var grade: AStarGrid2D = pai.obter_astar(ignora_agua_no_astar())
		if grade != null:
			var destino_tatico: Vector2 = alvo.position + Vector2(0, 5)
			if not eh_chefe and tipo in ["cacador", "investidor"] and distancia > 48.0 and alvo is CharacterBody2D:
				var candidato_dest: Vector2 = destino_tatico + (alvo as CharacterBody2D).velocity * 0.22
				var tam: Vector2 = grade.cell_size
				var cel_cand := Vector2i(int(floor(candidato_dest.x / tam.x)), int(floor(candidato_dest.y / tam.y)))
				if grade.region.has_point(cel_cand) and not grade.is_point_solid(cel_cand):
					destino_tatico = candidato_dest
			caminho_astar = Navegabilidade.calcular_rota_astar(grade, pos_nav, destino_tatico)

	# Só descarta o ponto da rota quando o colisor chega a 5,5 px do centro da
	# célula; com folga maior ele cortava as quinas de 90°.
	while caminho_astar.size() >= 2 and pos_nav.distance_to(caminho_astar[1]) < 5.5:
		caminho_astar.remove_at(0)

	if caminho_astar.size() >= 2:
		var wp: Vector2 = caminho_astar[1]
		var dir_wp := wp - pos_nav
		if dir_wp.length() > 0.5:
			return dir_wp.normalized()

	return para_alvo / max(distancia, 0.01)

# Deforma a escala do sprite: respiração quando parado, ginga proporcional à
# velocidade ao andar e um salto ou esticada própria de cada tipo no ataque.
func _aplicar_fluidez_visual(andando: bool):
	if anim == null:
		return
	if _golpeando > 0.0:
		var prog: float = 1.0 - clamp(_golpeando / max(0.01, duracao_golpe), 0.0, 1.0)
		var pulso: float = sin(prog * PI)
		if eh_chefe or tipo == "brutamontes":
			# Salto e achatamento na queda, por volta da metade do golpe
			var arco_salto: float = sin(clamp(prog / 0.55, 0.0, 1.0) * PI) if prog <= 0.55 else 0.0
			var compressao: float = sin(clamp((prog - 0.45) / 0.55, 0.0, 1.0) * PI) if prog > 0.45 else 0.0
			var sx: float = _escala_base * (1.0 - 0.08 * arco_salto + 0.22 * compressao)
			var sy: float = _escala_base * (1.0 + 0.14 * arco_salto - 0.18 * compressao)
			anim.scale = Vector2(sx, sy)
			anim.offset = Vector2(0.0, -7.5 * arco_salto + 2.0 * compressao)
		elif tipo in ["investidor", "cacador"]:
			# Bote baixo, esticando na horizontal
			var sx: float = _escala_base * (1.0 + 0.20 * pulso)
			var sy: float = _escala_base * (1.0 - 0.12 * pulso)
			anim.scale = Vector2(sx, sy)
			anim.offset = Vector2(0.0, -4.2 * pulso)
		else:
			var sx: float = _escala_base * (1.0 + 0.15 * pulso)
			var sy: float = _escala_base * (1.0 - 0.10 * pulso)
			anim.scale = Vector2(sx, sy)
			anim.offset = Vector2(0.0, -2.8 * pulso)
		anim.speed_scale = 1.20
		return
	if andando:
		var fator_vel: float = clamp(velocity.length() / 68.0, 0.75, 1.65)
		anim.speed_scale = fator_vel
		var fase: float = _tempo_vida * 11.0 * fator_vel
		var salto: float = abs(sin(fase))
		var sx: float = _escala_base * (1.0 + 0.05 * cos(fase * 2.0))
		var sy: float = _escala_base * (1.0 - 0.05 * cos(fase * 2.0))
		anim.scale = Vector2(sx, sy)
		anim.offset = Vector2(0.0, -1.8 * salto)
	else:
		anim.speed_scale = 1.0
		var resp: float = sin(_tempo_vida * 3.2)
		anim.scale = Vector2(_escala_base * (1.0 - 0.025 * resp), _escala_base * (1.0 + 0.03 * resp))
		anim.offset = Vector2(0.0, -0.8 * max(0.0, resp))

## Liga a perseguição deste inimigo e dos outros a até 78 px dele.
func _ativar_alerta():
	if _alerta_ativo:
		return
	_alerta_ativo = true
	if not is_inside_tree():
		return
	for outro in get_tree().get_nodes_in_group("inimigos"):
		if outro == self or not is_instance_valid(outro) or not (outro is Inimigo):
			continue
		if global_position.distance_to(outro.global_position) <= 78.0:
			(outro as Inimigo)._alerta_ativo = true

# Golpe por contato. O dano e os efeitos visuais saem perto da metade da
# animação (45% da duração), e só acertam se o jogador ainda estiver perto.
func _golpear():
	_espera_golpe = intervalo_golpe
	_golpeando = duracao_golpe
	var dir_bote := Vector2.DOWN
	if alvo != null and is_instance_valid(alvo):
		dir_bote = (alvo.global_position - global_position).normalized()
		var vel_impulso: float = 130.0 if eh_chefe else (115.0 if tipo in ["investidor", "cacador"] else 85.0)
		_bote_vel = dir_bote * vel_impulso
	_definir_animacao(_animacao_ataque_atual())
	_animar(true)
	await get_tree().create_timer(duracao_golpe * 0.45).timeout
	if morrendo or not is_inside_tree():
		return
	Efeitos.efeito_ataque_inimigo(get_parent(), global_position, dir_bote, tipo, eh_chefe, variante_chefe)
	if alvo == null or not is_instance_valid(alvo):
		return
	if global_position.distance_to(alvo.global_position) > alcance_golpe * 1.65:
		return # o jogador saiu do alcance a tempo
	if alvo.has_method("receber_dano"):
		alvo.receber_dano(dano)

# Empurrão para longe dos inimigos próximos, mais forte quanto mais perto.
func _separacao() -> Vector2:
	var soma := Vector2.ZERO
	for outro in get_tree().get_nodes_in_group("inimigos"):
		if outro == self or not is_instance_valid(outro):
			continue
		var d: Vector2 = global_position - outro.global_position
		var dist := d.length()
		if dist > 0.01 and dist < raio_separacao:
			soma += (d / dist) * (1.0 - dist / raio_separacao)
	return soma

# Ao esbarrar no cenário, desliza pela parede no lado que leva ao jogador,
# afastando-se um pouco da quina, e força o A* a recalcular.
func _atualizar_desvio(delta: float, rumo: Vector2):
	_desvio_ate = max(0.0, _desvio_ate - delta)

	for i in range(get_slide_collision_count()):
		var colisao := get_slide_collision(i)
		if colisao.get_collider() == alvo:
			continue # o jogador não conta como obstáculo
		var normal := colisao.get_normal()
		var tangente := Vector2(-normal.y, normal.x)
		var ref_dir := rumo
		if abs(tangente.dot(ref_dir)) < 0.15 and alvo != null and is_instance_valid(alvo):
			ref_dir = (alvo.global_position - global_position).normalized()
		var dir_tangente := tangente if tangente.dot(ref_dir) >= 0.0 else -tangente
		_vetor_desvio = (dir_tangente + normal * 0.35).normalized()
		_desvio_ate = tempo_de_desvio
		_recalculo_astar = 0.0
		return

	if _desvio_ate <= 0.0:
		_vetor_desvio = Vector2.ZERO

func _tem_anim_8dir() -> bool:
	return eh_chefe and anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation("andar_down")

func _animacao_ataque_atual() -> String:
	if _tem_anim_8dir():
		return "ataque_" + _direcao_8
	var candidato := "ataque_" + _direcao_cardeal
	if anim != null and anim.sprite_frames != null and anim.sprite_frames.has_animation(candidato):
		return candidato
	return "ataque"

# Escolhe a linha da folha: 8 direções nos chefes, frente/costas/lado nos demais.
func _encarar(direcao: Vector2):
	if direcao == Vector2.ZERO:
		return
	var setor: int = int(round(direcao.angle() / (PI / 4.0)))
	_direcao_8 = SETORES_8[posmod(setor, SETORES_8.size())]
	if _tem_anim_8dir():
		anim.flip_h = false
		_definir_animacao("andar_" + _direcao_8)
		return
	if abs(direcao.x) > abs(direcao.y):
		# A arte de perfil olha para a esquerda; para a direita, espelha.
		anim.flip_h = direcao.x > 0.0
		_direcao_cardeal = "lado"
		_definir_animacao("lado")
	else:
		anim.flip_h = false
		_direcao_cardeal = "costas" if direcao.y < 0.0 else "frente"
		_definir_animacao(_direcao_cardeal)

# Só troca a linha; se ela toca ou não, quem decide é _animar().
func _definir_animacao(nome: String):
	if anim.sprite_frames == null or not anim.sprite_frames.has_animation(nome):
		return
	if anim.animation != nome:
		anim.animation = nome
		anim.frame = 0

func _animar(movendo: bool):
	if movendo:
		if not anim.is_playing():
			anim.play()
	else:
		if _tem_anim_8dir():
			anim.flip_h = false
			var nome_idle_8 := "idle_" + _direcao_8
			if anim.sprite_frames.has_animation(nome_idle_8):
				_definir_animacao(nome_idle_8)
			else:
				_definir_animacao("andar_" + _direcao_8)
			if not anim.is_playing():
				anim.play()
		elif not eh_chefe and anim.sprite_frames != null and anim.sprite_frames.has_animation("idle"):
			anim.flip_h = false
			_definir_animacao("idle")
			if not anim.is_playing():
				anim.play()
		elif anim.is_playing():
			anim.pause()
			anim.frame = 0

func aplicar_lentidao(fator: float, duracao: float):
	if morrendo:
		return
	_fator_lentidao = clampf(fator, 0.25, 1.0)
	_lentidao_ate = max(_lentidao_ate, duracao)
	if _piscando <= 0.0 and anim != null:
		anim.modulate = _cor_de_repouso()

func aplicar_empurrao(direcao: Vector2, forca: float):
	if morrendo or direcao == Vector2.ZERO:
		return
	var mult_chefe: float = 0.48 if eh_chefe else 1.0
	_recuo_vel = direcao.normalized() * (forca * mult_chefe)

func receber_dano(valor: float):
	if morrendo:
		return
	_ativar_alerta()
	vida -= valor
	_piscando = 0.12
	if alvo != null and is_instance_valid(alvo):
		var dir_recuo: Vector2 = (global_position - alvo.global_position).normalized()
		var forca_recuo: float = 55.0 if eh_chefe else 115.0
		_recuo_vel = dir_recuo * forca_recuo
	Efeitos.numero_de_dano(self, valor, Color(1, 0.9, 0.4))
	Efeitos.impacto(get_parent(), global_position)
	if vida <= 0.0:
		_iniciar_morte()

# A morte toca a animação própria antes de remover o nó. Enquanto isso o
# inimigo para de perseguir, de golpear e de colidir.
func _iniciar_morte():
	morrendo = true
	velocity = Vector2.ZERO
	forma.set_deferred("disabled", true)
	remove_from_group("inimigos")
	anim.scale = Vector2(_escala_base, _escala_base)
	anim.offset = Vector2.ZERO
	anim.modulate = Color.WHITE
	morreu.emit(self)
	_definir_animacao("morte")
	_animar(true)

func _on_animacao_terminou():
	if morrendo and anim.animation == "morte":
		queue_free()

# A mutação aparece no tamanho do sprite. A cor já identifica o tipo, e como
# modulate é multiplicativo, num sprite colorido ele só conseguiria escurecer.
func _fator_mutacao() -> float:
	var perfil = Perfis.TIPOS_INIMIGO[tipo]
	var esperado: float = Perfis.INIMIGO_BASE["vida"] * perfil["vida"]
	# O chefe tem a vida do goblin vezes a da variante. Comparado só com a do
	# goblin, ele passava sempre do teto, e todo chefe saía do tamanho máximo.
	if eh_chefe:
		esperado *= float(Perfis.CHEFES.get(variante_chefe, Perfis.CHEFE)["vida"])
	var proporcao: float = clamp(vida_max / esperado, 0.8, 1.2)
	return inverse_lerp(0.8, 1.2, proporcao)

## Cor do clarão de dano e porte padrão do chefe.
const _COR_CLARAO := Color(2.5, 2.5, 2.5)
const PORTE_CHEFE := 1.20

func _cor_de_repouso() -> Color:
	if _lentidao_ate > 0.0:
		return Color(0.62, 0.90, 1.00)
	return Color.WHITE

func aplicar_cor_da_mutacao():
	if anim == null:
		return
	var porte: float = 0.9 + 0.32 * (Perfis.TIPOS_INIMIGO[tipo]["vida"] - 0.55)
	var escala: float = porte * lerp(0.9, 1.15, _fator_mutacao())
	if eh_chefe:
		var perfil_c = Perfis.CHEFES.get(variante_chefe, Perfis.CHEFE)
		var porte_c: float = float(perfil_c.get("porte", PORTE_CHEFE))
		escala = porte_c * lerp(0.95, 1.10, _fator_mutacao())
		# O colisor (14x10) não cresce, para o chefe caber nos corredores de 1
		# tile (16x16) do A* e não entalar entre troncos. Só o alcance do golpe
		# acompanha o porte maior.
		forma.scale = Vector2(1.0, 1.0)
		alcance_golpe *= 1.65
	_escala_base = escala
	anim.scale = Vector2(escala, escala)
	anim.modulate = _cor_de_repouso()
