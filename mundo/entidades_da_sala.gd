class_name EntidadesDaSala
extends RefCounted

# Cria na cena os inimigos, frascos e armas a partir dos planos do Planejamento
# (listas de posições e atributos), e promove a chefe um inimigo da sala final.
# O GeradorMapa chama os três instanciar_* ao desenhar a sala; no Modo
# Observador cada entidade é narrada e espera a cadência antes da próxima.
#
# Cada plano é sorteado uma vez e guardado na sala (sala.inimigos, sala.itens,
# sala.armas). Inimigos derrotados e frascos coletados saem dele, então uma
# sala limpa continua limpa quando o jogador volta. As armas podem aumentar:
# ao trocar, a arma antiga entra no plano na mesma célula, e o jogador pode
# desfazer a troca.

var _g: GeradorMapa
var _inimigos: Array = []
var _itens: Array = []
var _armas: Array = []

func _init(gerador: GeradorMapa):
	_g = gerador

# Usa remove_child antes de queue_free para não sobrar um quadro com as
# entidades das duas salas ao mesmo tempo.
func _limpar(lista: Array):
	for n in lista:
		if is_instance_valid(n):
			_g.remove_child(n)
			n.queue_free()
	lista.clear()

## Tira de cena tudo o que foi instanciado. Usado ao encerrar a masmorra.
func limpar_tudo():
	_limpar(_inimigos)
	_limpar(_itens)
	_limpar(_armas)

# --- Inimigos ---
func instanciar_inimigos(sala: GrafoSalas.SalaDungeon, entrando_por: String):
	_limpar(_inimigos)
	if _g.cena_inimigo == null:
		return

	if sala.inimigos == null:
		# Reconstrói a matriz dos dados salvos; o planejamento só lê a sala.
		var matriz := MatrizSala.de_dados(_g.width, _g.height, sala.portas, sala.dados_mapa)
		var entrada: Vector2i = _g.tile_de_entrada(sala, entrando_por)
		sala.inimigos = Planejamento.planejar_inimigos(
			matriz, _g.quantidade_de_inimigos(sala), entrada, sala.profundidade)
		if sala.eh_final:
			_promover_chefe(sala.inimigos, entrada)

	var entrada_tile: Vector2i = _g.tile_de_entrada(sala, entrando_por)
	for i in range(sala.inimigos.size()):
		var atributos = sala.inimigos[i]
		var inimigo = _g.cena_inimigo.instantiate()
		_g.add_child(inimigo)
		inimigo.position = _g.layer_base.map_to_local(atributos["pos"])
		inimigo.configurar(atributos)
		inimigo.aplicar_cor_da_mutacao()
		inimigo.alvo = _g.player_instance
		inimigo.morreu.connect(_on_inimigo_morreu.bind(sala, atributos))
		_inimigos.append(inimigo)

		if _g.observador.cadenciando:
			_g.observador.narrar_inimigo(atributos, i + 1, sala.inimigos.size(), entrada_tile)
			await _g.observador.esperar_cadencia()

## Promove a chefe o inimigo mais distante da entrada da clareira final.
##
## Usar um inimigo já planejado mantém para o chefe todas as restrições do
## posicionamento, e como o plano fica guardado o chefe é o mesmo na volta.
func _promover_chefe(plano: Array, entrada: Vector2i):
	if plano.is_empty():
		return

	var escolhido: Dictionary = plano[0]
	for atributos in plano:
		if Vector2(atributos["pos"]).distance_squared_to(Vector2(entrada)) \
			> Vector2(escolhido["pos"]).distance_squared_to(Vector2(entrada)):
			escolhido = atributos

	# Os atributos são recalculados a partir do perfil do brutamontes. Antes eram
	# multiplicados sobre os do inimigo sorteado, e um chefe vindo de Vespa (vida
	# 0,55) nascia com menos de um terço da vida de um vindo de Goblin (vida 1,8).
	# A mutação de ±20% continua sobre essa base, então os chefes variam numa
	# faixa previsível.
	var perfil = Perfis.TIPOS_INIMIGO["brutamontes"]
	var chaves_chefe: Array = Perfis.CHEFES.keys()
	var pos_c: Vector2i = escolhido["pos"]
	var chave_chefe: String = chaves_chefe[posmod(pos_c.x * 7 + pos_c.y * 13, chaves_chefe.size())]
	var perfil_chefe: Dictionary = Perfis.CHEFES[chave_chefe]

	escolhido["tipo"] = "brutamontes"
	escolhido["eh_chefe"] = true
	escolhido["variante_chefe"] = chave_chefe
	escolhido["vida"] = Planejamento.mutar(
		Perfis.INIMIGO_BASE["vida"] * perfil["vida"] * perfil_chefe["vida"])
	escolhido["dano"] = Planejamento.mutar(
		Perfis.INIMIGO_BASE["dano"] * perfil["dano"] * perfil_chefe["dano"])
	escolhido["velocidade"] = Planejamento.mutar(
		Perfis.INIMIGO_BASE["velocidade"] * perfil["velocidade"] * perfil_chefe["velocidade"])
	escolhido["percepcao"] = perfil["percepcao"]

func _on_inimigo_morreu(_inimigo, sala: GrafoSalas.SalaDungeon, atributos: Dictionary):
	if sala.inimigos != null:
		sala.inimigos.erase(atributos)

# --- Frascos ---
func instanciar_itens(sala: GrafoSalas.SalaDungeon, entrando_por: String):
	_limpar(_itens)
	if _g.cena_item_cura == null:
		return

	if sala.itens == null:
		# Só salas com inimigos ganham frasco; sem risco, a cura não tem função.
		var quantidade: int = _g.itens_por_sala if _g.quantidade_de_inimigos(sala) > 0 else 0
		var matriz := MatrizSala.de_dados(_g.width, _g.height, sala.portas, sala.dados_mapa)
		var entrada: Vector2i = _g.tile_de_entrada(sala, entrando_por)
		var inimigos = sala.inimigos if sala.inimigos != null else []
		sala.itens = Planejamento.planejar_itens(
			matriz, quantidade, entrada, inimigos, sala.profundidade)

	for i in range(sala.itens.size()):
		var atributos = sala.itens[i]
		var item = _g.cena_item_cura.instantiate()
		_g.add_child(item)
		item.position = _g.layer_base.map_to_local(atributos["pos"])
		item.configurar(atributos)
		item.coletado.connect(_on_item_coletado.bind(sala, atributos))
		_itens.append(item)

		if _g.observador.cadenciando:
			_g.observador.narrar_item(atributos, i + 1, sala.itens.size(), sala.inimigos)
			await _g.observador.esperar_cadencia()

func _on_item_coletado(_item, sala: GrafoSalas.SalaDungeon, atributos: Dictionary):
	if sala.itens != null:
		sala.itens.erase(atributos)

# --- Armas ---
func instanciar_armas(sala: GrafoSalas.SalaDungeon, entrando_por: String):
	_limpar(_armas)

	if sala.armas == null:
		var matriz := MatrizSala.de_dados(_g.width, _g.height, sala.portas, sala.dados_mapa)
		var entrada: Vector2i = _g.tile_de_entrada(sala, entrando_por)
		# Inimigos e frascos contam como ocupados, para a arma não nascer em cima
		# de um frasco nem colada num inimigo.
		var ocupadas: Array = []
		if sala.inimigos != null:
			ocupadas.append_array(sala.inimigos)
		if sala.itens != null:
			ocupadas.append_array(sala.itens)
		sala.armas = Planejamento.planejar_armas(
			matriz, _g.quantidade_de_armas(sala), entrada, ocupadas, sala.profundidade)

	var entrada_tile: Vector2i = _g.tile_de_entrada(sala, entrando_por)
	for i in range(sala.armas.size()):
		var atributos = sala.armas[i]
		_criar_arma(sala, atributos)
		if _g.observador.cadenciando:
			_g.observador.narrar_arma(atributos, i + 1, sala.armas.size(), entrada_tile)
			await _g.observador.esperar_cadencia()


func _criar_arma(sala: GrafoSalas.SalaDungeon, atributos: Dictionary):
	var arma := ArmaNoChao.new()
	arma.tipo = atributos["tipo"]
	arma.desgaste = atributos["desgaste"]
	_g.add_child(arma)
	arma.position = _g.layer_base.map_to_local(atributos["pos"])
	arma.recolhida.connect(_on_arma_recolhida.bind(sala, atributos))
	_armas.append(arma)

func _on_arma_recolhida(_arma, substituta: Dictionary, sala: GrafoSalas.SalaDungeon,
		atributos: Dictionary):
	if sala.armas == null:
		return
	sala.armas.erase(atributos)
	if substituta.is_empty():
		return

	# A arma que o jogador largou entra no plano da sala, no lugar desta.
	var largada := {
		"pos": atributos["pos"],
		"tipo": substituta["tipo"],
		"desgaste": substituta["desgaste"],
	}
	sala.armas.append(largada)
	_criar_arma(sala, largada)
