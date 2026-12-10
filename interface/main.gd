extends Node2D

# Topo da cadeia: guarda o estado que atravessa as salas (a masmorra em curso,
# a sala atual, as já visitadas) e conduz o fluxo da partida: menu de abertura,
# troca de sala com a cortina, vitória, derrota, pausa e a tecla R. Não gera
# conteúdo nem desenha o mundo; pede as salas ao GeradorMapa, escuta
# `saida_atravessada` e informa a profundidade máxima do GrafoSalas (usada na
# paleta). Cada camada de tela tem seu módulo em interface/ (Hud, Minimapa,
# FundoParallax, Vinheta, MenuInicial, MenuPausa, MenuOpcoes).
#
# Para começar a ler: _abertura(), iniciar_masmorra(), _carregar_sala() e
# _on_saida_atravessada().
#
# O ciclo de uma partida:
#
#     tela inicial ──escolhe o modo──> masmorra nova ──> salas ...
#          ^                                                │
#          └──── Esc > encerrar ──── morte / vitória ───────┘
#                                    (estas duas geram outra masmorra
#                                     no mesmo modo, sem passar pelo menu)
#
# Nada é gerado antes da escolha do modo. Encerrar uma masmorra, por qualquer
# caminho, desmonta o mundo inteiro, personagem incluído (ver
# GeradorMapa.encerrar_masmorra()), e a partida seguinte começa sem a arma nem
# as melhorias da anterior.
#
# No Modo Jogo a sala é gerada com a cortina fechada e ela abre sobre a sala
# pronta. No Modo Observador a cortina abre antes, porque a geração fica
# esperando o usuário avançar a linha do tempo; com a cortina fechada ele veria
# só uma tela preta, sem saber que havia algo esperando por ele. Isso aconteceu
# duas vezes (na entrada e na troca de sala), por isso os dois casos passam
# agora por _carregar_sala().

@export var quantidade_salas: int = 14

@onready var mapa = $GeradorMapa

var grafo := GrafoSalas.new()
var sala_atual: GrafoSalas.SalaDungeon
var salas_visitadas := {}

var _cortina: ColorRect
var hud: Hud
var minimapa: Minimapa
var menu_pausa: MenuPausa
var menu_opcoes: MenuOpcoes
var depurador_astar: DepuradorAStar
var _opcoes_veio_da_pausa: bool = false

## Verdadeiro enquanto há uma masmorra em curso. Fora dela (na tela inicial)
## o mundo está vazio, e as teclas do jogo não fazem nada.
var _em_partida: bool = false
## Verdadeiro durante uma transição longa (troca de sala, nova masmorra,
## encerramento). Impede que duas comecem ao mesmo tempo.
var _ocupado: bool = false

func _ready():
	randomize()
	if not mapa:
		print("ERRO: O nó GeradorMapa não foi encontrado!")
		return

	mapa.saida_atravessada.connect(_on_saida_atravessada)
	add_child(FundoParallax.new(mapa))
	depurador_astar = DepuradorAStar.new(mapa)
	add_child(depurador_astar)
	add_child(Vinheta.new())
	hud = Hud.new(mapa)
	add_child(hud)
	minimapa = Minimapa.new(mapa)
	add_child(minimapa)

	menu_pausa = MenuPausa.new()
	menu_pausa.continuar_solicitado.connect(_retomar_de_pausa)
	menu_pausa.alternar_modo_solicitado.connect(_recomecar_no_outro_modo)
	menu_pausa.opcoes_solicitado.connect(_abrir_opcoes.bind(true))
	menu_pausa.regerar_sala_solicitado.connect(_regerar_sala_atual)
	menu_pausa.nova_masmorra_solicitada.connect(_nova_masmorra)
	menu_pausa.menu_inicial_solicitado.connect(_voltar_ao_menu_inicial)
	menu_pausa.sair_solicitado.connect(func(): get_tree().quit())
	add_child(menu_pausa)

	menu_opcoes = MenuOpcoes.new()
	menu_opcoes.fechado.connect(_on_opcoes_fechado)
	add_child(menu_opcoes)

	_cortina = _criar_cortina()
	_cortina.color.a = 1.0
	await _abertura()

# --- Abertura ---
# A tela inicial fica sobre o mundo vazio, só com a mata do parallax. Antes a
# sala era gerada por trás do menu, e isso tinha dois defeitos: no Modo
# Observador a primeira geração não aparecia (a sala pronta era descartada) e o
# jogo parecia começar sozinho, com o personagem já na primeira sala.
var _menu: MenuInicial

func _abertura():
	_em_partida = false
	_esconder_hud(true)
	_menu = MenuInicial.new()
	_menu.iniciar.connect(_on_menu_iniciar)
	_menu.opcoes.connect(_abrir_opcoes.bind(false))
	_menu.sair.connect(func(): get_tree().quit())
	add_child(_menu)
	_menu.abrir()
	await _abrir_cortina()

func _on_menu_iniciar(observador: bool):
	if _ocupado:
		return
	mapa.modo_observador = observador
	await _menu.fechar()
	_menu.queue_free()
	_menu = null
	await _fechar_cortina()
	await iniciar_masmorra()

func _esconder_hud(escondido: bool):
	if hud:
		hud.esconder(escondido)
	if minimapa:
		minimapa.esconder(escondido)

# Segura o avatar e os inimigos sem pausar a árvore (a pausa congelaria também
# o parallax e as animações de fundo).
func _congelar_jogador(congelado: bool):
	var jogador = mapa.player_instance
	if is_instance_valid(jogador):
		jogador.set_physics_process(not congelado)
	for inimigo in get_tree().get_nodes_in_group("inimigos"):
		if is_instance_valid(inimigo):
			inimigo.set_physics_process(not congelado)

# --- Ciclo da masmorra ---
## Começa uma masmorra do zero, no modo escolhido. Espera a cortina fechada e
## termina com ela aberta e o jogador livre para andar.
func iniciar_masmorra():
	_ocupado = true
	hud.limpar_anuncio()
	_encerrar_masmorra()

	grafo = GrafoSalas.new()
	grafo.gerar_layout_masmorra(quantidade_salas)
	# A cor de cada sala depende da distância até a entrada; com a maior delas a
	# escala cobre a masmorra inteira.
	mapa.profundidade_maxima = grafo.profundidade_maxima()
	sala_atual = grafo.get_sala(0)
	salas_visitadas[sala_atual.id] = true
	_em_partida = true

	_esconder_hud(false)
	_atualizar_hud()
	await _carregar_sala(sala_atual, "")
	_preparar_jogador()
	_atualizar_hud()
	_congelar_jogador(false)
	_ocupado = false

## Desmonta o que houver no mundo. Não mexe na cortina.
func _encerrar_masmorra():
	mapa.encerrar_masmorra()
	salas_visitadas.clear()
	sala_atual = null
	_em_partida = false

## Gera (ou reaproveita) e desenha uma sala. Recebe a cortina fechada e a
## devolve aberta nos dois modos; só muda o momento em que ela abre.
func _carregar_sala(sala: GrafoSalas.SalaDungeon, entrando_por: String):
	var sera_observada: bool = mapa.modo_observador and sala.dados_mapa.is_empty()
	if not sera_observada:
		await mapa.carregar_sala(sala, entrando_por)
		await _abrir_cortina()
		return

	# Sem await: carregar_sala() desenha o primeiro candidato logo e depois para,
	# esperando a cadência. A cortina abre aí, já por cima do candidato e não da
	# sala anterior.
	mapa.remover_ocupantes()
	mapa.carregar_sala(sala, entrando_por)
	await _abrir_cortina()
	while mapa.esta_gerando():
		await get_tree().process_frame

# O personagem é recriado a cada masmorra, então os sinais são ligados de novo.
func _preparar_jogador():
	var jogador = mapa.player_instance
	if jogador == null:
		return
	# No Modo Observador o avatar é invencível, como combinado no GDD.
	jogador.invencivel = mapa.modo_observador
	if not jogador.morreu.is_connected(_on_jogador_morreu):
		jogador.morreu.connect(_on_jogador_morreu)
		jogador.vida_mudou.connect(func(_a, _b): _atualizar_hud())

func _on_saida_atravessada(direcao: String):
	if _ocupado or mapa.esta_gerando():
		return
	if direcao == "FIM":
		await _concluir_masmorra()
		return

	var vizinha = grafo.get_sala_vizinha(sala_atual, direcao)
	if vizinha == null:
		return # o grafo garante vizinho em toda saída; isto só evita travar

	_ocupado = true
	_congelar_jogador(true)
	if mapa.player_instance:
		mapa.player_instance.velocity = Vector2.ZERO
	# Sem a cortina, a sala sendo desmontada e remontada aparece como um pulo
	# brusco de cenário.
	await _fechar_cortina()
	sala_atual = vizinha
	salas_visitadas[sala_atual.id] = true
	_atualizar_hud()
	await _carregar_sala(sala_atual, GrafoSalas.PORTA_INVERSA[direcao])
	_preparar_jogador()
	_atualizar_hud()
	if not menu_pausa.esta_aberto():
		_congelar_jogador(false)
	_ocupado = false

# O jogador alcançou o clarão da última clareira. Segue o mesmo caminho da
# derrota (cortina, recado, masmorra nova), porque o interesse do protótipo é
# ver o próximo mapa nascer.
func _concluir_masmorra():
	_ocupado = true
	_congelar_jogador(true)
	await _fechar_cortina()
	hud.anunciar("VOCÊ ATRAVESSOU A CLAREIRA FINAL\n\n%d salas percorridas de %d" % [
		salas_visitadas.size(), grafo.lista_salas.size()], Hud.COR_DESTAQUE)
	await get_tree().create_timer(2.2).timeout
	await iniciar_masmorra()

func _on_jogador_morreu():
	if _ocupado:
		return
	_ocupado = true
	_congelar_jogador(true)
	hud.anunciar("VOCÊ FOI DERROTADO\n\nGerando uma nova masmorra...", Hud.COR_VIDA_BAIXA)
	await get_tree().create_timer(1.5).timeout
	await _fechar_cortina()
	await iniciar_masmorra()

# A linha da sala na HUD muda só na troca de sala. Vida, contadores e chefe a
# própria Hud atualiza por relógio.
func _atualizar_hud():
	if hud and sala_atual:
		hud.atualizar_sala(sala_atual, salas_visitadas.size(), grafo.lista_salas.size())
	if minimapa and sala_atual:
		minimapa.atualizar(grafo, sala_atual, salas_visitadas)

# --- Transição entre salas ---
const TEMPO_CORTINA := 0.45
## Tempo com a tela totalmente escura, antes de revelar a sala nova.
const PAUSA_CORTINA := 0.25

func _criar_cortina() -> ColorRect:
	var canvas := CanvasLayer.new()
	canvas.name = "Transicao"
	canvas.layer = 10 # acima do HUD
	var retangulo := ColorRect.new()
	retangulo.name = "Cortina"
	retangulo.color = Color(0, 0, 0, 0)
	retangulo.set_anchors_preset(Control.PRESET_FULL_RECT)
	retangulo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(retangulo)
	add_child(canvas)
	return retangulo

# A cortina usa o relógio real. O Modo Observador controla a velocidade pela
# escala de tempo da engine, que vale zero na pausa; no relógio do jogo, uma
# cortina ainda abrindo quando a geração pausa ficaria parada, meio fechada.
func _tween_da_cortina() -> Tween:
	var tween := create_tween()
	tween.set_ignore_time_scale(true)
	return tween

func _fechar_cortina():
	if _cortina == null or _cortina.color.a >= 1.0:
		return
	var tween := _tween_da_cortina()
	tween.tween_property(_cortina, "color:a", 1.0, TEMPO_CORTINA) \
		.set_ease(Tween.EASE_IN)
	await tween.finished
	# Um instante de tela escura deixa a troca menos abrupta.
	await _tween_da_cortina().tween_interval(PAUSA_CORTINA).finished

func _abrir_cortina():
	if _cortina == null or _cortina.color.a <= 0.0:
		return
	var tween := _tween_da_cortina()
	tween.tween_property(_cortina, "color:a", 0.0, TEMPO_CORTINA) \
		.set_ease(Tween.EASE_OUT)
	await tween.finished

# --- Pausa e ações rápidas ---
func _abrir_pausa():
	if not _em_partida or _ocupado or mapa.esta_gerando():
		return
	_congelar_jogador(true)
	menu_pausa.abrir(sala_atual, salas_visitadas.size(), grafo.lista_salas.size(),
		mapa.modo_observador)

func _retomar_de_pausa():
	_congelar_jogador(false)
	_atualizar_hud()

func _abrir_opcoes(veio_da_pausa: bool = false):
	_opcoes_veio_da_pausa = veio_da_pausa
	_congelar_jogador(true)
	menu_opcoes.abrir()

func _on_opcoes_fechado():
	if _menu != null:
		_menu.reativar()
	elif _opcoes_veio_da_pausa:
		_abrir_pausa()
	else:
		_congelar_jogador(false)

## Encerra a masmorra e gera outra no outro modo. Manter a mesma não serviria:
## no Modo Observador o que se vê é a geração, e as salas prontas não seriam
## geradas de novo.
func _recomecar_no_outro_modo():
	if _ocupado:
		return
	mapa.modo_observador = not mapa.modo_observador
	await _fechar_cortina()
	await iniciar_masmorra()

func _nova_masmorra():
	if _ocupado:
		return
	await _fechar_cortina()
	await iniciar_masmorra()

func _voltar_ao_menu_inicial():
	if _ocupado:
		return
	_ocupado = true
	await _fechar_cortina()
	_encerrar_masmorra()
	hud.limpar_anuncio()
	mapa.modo_observador = false
	_ocupado = false
	await _abertura()

## Gera a sala atual de novo, no mesmo lugar do grafo: mesmas saídas, forma e
## bioma, só o sorteio muda.
func _regerar_sala_atual():
	if not _em_partida or _ocupado or mapa.esta_gerando():
		return
	_ocupado = true
	_congelar_jogador(true)
	await _fechar_cortina()
	sala_atual.dados_mapa = {}
	sala_atual.inimigos = null
	sala_atual.itens = null
	sala_atual.armas = null
	await _carregar_sala(sala_atual, "")
	_atualizar_hud()
	_congelar_jogador(false)
	_ocupado = false

func _unhandled_input(event):
	if _menu != null or not _em_partida:
		return
	if menu_pausa.esta_aberto() or menu_opcoes.esta_aberto():
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return

	match event.keycode:
		KEY_ESCAPE:
			_abrir_pausa()
		KEY_F2:
			if depurador_astar:
				var novo := depurador_astar.alternar_modo()
				if mapa and is_instance_valid(mapa.player_instance):
					Efeitos.aviso(mapa, mapa.player_instance.global_position,
						"A*: " + DepuradorAStar.nome_do_modo(novo), Color(0.55, 0.94, 1.0))
		KEY_R:
			# Ignorada durante uma geração em curso (ver _regerar_sala_atual).
			await _regerar_sala_atual()
