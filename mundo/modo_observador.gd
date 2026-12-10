class_name ModoObservador
extends RefCounted

# Modo Observador, a ferramenta didática do trabalho: mostra a geração de uma
# sala acontecendo, em três etapas (Seção 4.4.1 do artigo):
#
#   1. Disputa entre candidatos: os quinze candidatos do Gerar-e-Testar, um a
#      um, com a nota de cada um. A tela só muda quando aparece um melhor.
#   2. Linha do tempo: a construção do vencedor passo a passo, para a frente e
#      para trás.
#   3. Narração das entidades: cada inimigo e frasco entrando em cena, com o
#      sorteio e a restrição que a posição cumpriu.
#
# O GeradorMapa chama observar() no lugar do PCGCore.generate() quando o modo
# está ligado, encerrar() depois de instanciar as entidades, e repassa as
# teclas por tratar_tecla(). Comece a ler por observar().
#
# O tempo é controlado por Engine.time_scale: pausar é pôr a escala em zero, e
# os temporizadores param junto. Se a escala ficar em zero no fim de uma etapa,
# a espera da seguinte nunca termina (já travou assim; ver o fim de observar()).
#
# Não é um nó: cria a HUD e a câmera, mas as pendura no GeradorMapa, para a
# árvore da cena continuar igual à de antes da divisão (o teste de
# caracterização da cena confere isso).

var _g: GeradorMapa

## Verdadeiro enquanto uma observação está em curso.
var gerando: bool = false
## Verdadeiro na terceira etapa, enquanto as entidades entram uma a uma.
var cadenciando: bool = false

var _velocidade: float = 1.0
var _hud: Label = null
var _overlay_mapa: _OverlayMapaObservador = null
var _mostrar_anotacoes_mapa: bool = true

# Estado da linha do tempo.
var _eventos: Array = []
var _ponteiro: int = 0
var _sentido: int = 1 # +1 avança, -1 retrocede
var _encerrada: bool = false
# Verdadeiro enquanto uma tela de explicação espera o Enter do usuário.
var _aguardando_confirmacao: bool = false
# Enter liga isto para concluir a Etapa 1 ou a 3 sem esperar a cadência.
var _pular_etapa: bool = false
var _inimigos_narrados: Array[Vector2i] = []

func _init(gerador: GeradorMapa):
	_g = gerador

# --- Etapa 1: disputa entre candidatos ---
## Gera a sala como o PCGCore.generate(), mas candidato a candidato e na tela.
func observar(sala: GrafoSalas.SalaDungeon):
	gerando = true
	_pular_etapa = false
	_inimigos_narrados.clear()
	_velocidade = 0.0 if _g.iniciar_pausado else 1.0
	Engine.time_scale = _velocidade

	# O último argumento liga a gravação da linha do tempo da construção.
	var pcg = PCGCore.new(_g.width, _g.height, sala.portas, true, sala.forma, sala.bioma)
	var melhor_nota = -INF # o mesmo critério do PCGCore.generate()
	var melhor_candidato: Dictionary = {}
	var hud = _criar_hud()
	var grafico = _criar_grafico_convergencia()
	var overlay = _garantir_overlay_mapa()
	var descartados = 0
	var viaveis = 0
	var total_cand := PCGCore.total_candidatos()
	var area_pct := int(round(Formas.fracao_jogavel(sala.forma, _g.width, _g.height) * 100.0))
	var notas_hist: Array[float] = []
	var viaveis_hist: Array[bool] = []
	var melhores_hist: Array[float] = []
	_ativar_camera_panoramica()

	for i in range(total_cand):
		var candidato = pcg.gerar_e_avaliar_candidato()
		var nav = candidato["navegabilidade"]
		var det: Dictionary = candidato.get("detalhes", {})
		var viavel: bool = candidato.get("viavel", true)
		var violacoes: Array = candidato.get("violacoes", [])
		if viavel:
			viaveis += 1
		var nota_cand: float = float(candidato["fitness"])
		var aceito = nota_cand > melhor_nota

		if aceito:
			melhor_nota = nota_cand
			melhor_candidato = candidato
			_g.draw_map_on_screen(candidato["matriz"], candidato["matriz_topo"])
			overlay.mostrar_etapa_1(
				candidato["matriz"], candidato["matriz_topo"],
				candidato["posicoes_portas"], sala.portas, sala.forma,
				nav, det, i + 1, nota_cand
			)
		else:
			descartados += 1

		notas_hist.append(nota_cand)
		viaveis_hist.append(viavel)
		melhores_hist.append(float(melhor_nota))
		grafico.atualizar_dados(notas_hist, viaveis_hist, melhores_hist, total_cand)

		var p_hat: float = float(viaveis) / float(i + 1)
		var prob_conv: float = (1.0 - pow(1.0 - p_hat, float(total_cand))) * 100.0
		var eq_cand := Aptidao.formatar_equacao(det, nota_cand)
		var eq_melhor := Aptidao.formatar_equacao(melhor_candidato.get("detalhes", {}), float(melhor_nota))

		var status_viavel := "VIÁVEL (todas as restrições rígidas atendidas)" if viavel \
			else ("INVIÁVEL — violou: " + ", ".join(violacoes))
		var linha_objetos := ""
		if not det.is_empty():
			linha_objetos = "Árvores: %d (faixa %d..%d, +15 pts)   Entulho: %d (máx %d, +2 pts)" % [
				det["arvores"], det["min_arvores"], det["max_arvores"],
				det["entulho"], det["max_entulho"]]

		hud.text = "\n".join([
			"MODO OBSERVADOR — Etapa 1/3: Gerar-e-Testar (Decomposição de Aptidão)",
			"Bioma: %s   Forma: %s (%d%% da área)" % [
				Biomas.nome_legivel(sala.bioma), Formas.nome_legivel(sala.forma), area_pct],
			"Candidato %d/%d   |   Viáveis: %d (%d%%)   |   P(≥1 viável em k=%d) = %.2f%%" % [
				i + 1, total_cand, viaveis, int(round(p_hat * 100.0)), total_cand, prob_conv],
			"Decomposição atual:   %s" % eq_cand,
			"Melhor acumulado F*:  %s" % eq_melhor,
			"Portas alcançáveis (BFS): %s   Área navegável: %.1f%% (mín %.0f%%)" % [
				"sim" if nav["portas_ok"] else "NÃO", nav["cobertura"], float(det.get("cobertura_min", 95.0))],
			linha_objetos + "   |   " + status_viavel,
			"-> NOVO MELHOR F*: tela e anotações geométricas atualizadas" if aceito else "-> Descartado: F(M_%d) ≤ F*" % [i + 1],
			"",
			texto_controles() + "   V: anotações   Enter: avançar",
		])
		_ajustar_fundo_hud()
		if not _pular_etapa:
			await esperar_cadencia()

	PCGCore.registrar_relatorio(notas_hist, viaveis_hist, melhores_hist,
		melhor_candidato, sala.bioma, sala.forma)
	sala.dados_mapa = {
		"matriz": melhor_candidato["matriz"],
		"matriz_topo": melhor_candidato["matriz_topo"],
		"posicoes_portas": melhor_candidato["posicoes_portas"]
	}
	_g.draw_map_on_screen(melhor_candidato["matriz"], melhor_candidato["matriz_topo"])
	hud.text += "\n\nFiltragem concluída: 1 aprovado (F* = %.1f), %d descartados." % [
		melhor_nota, descartados]
	_ajustar_fundo_hud()

	var graf_node = _g.get_node_or_null("HUDObservador/Coluna/GraficoConvergencia")
	if graf_node:
		graf_node.queue_free()

	# Etapa 2.
	_pular_etapa = false
	await _percorrer_linha_do_tempo(melhor_candidato["eventos"], hud)

	# Etapa 3: quem a conduz é o EntidadesDaSala, chamando narrar_* e
	# esperar_cadencia(). Quem desmonta tudo é encerrar(), chamado pelo
	# GeradorMapa depois do desenho.
	_hud = hud
	_pular_etapa = false
	cadenciando = true
	# A linha do tempo termina pausada (é assim que para no último passo), com a
	# escala de tempo em zero. Sem religar aqui, esperar_cadencia() travaria
	# para sempre, porque nem o temporizador da espera andaria.
	_velocidade = 1.0
	Engine.time_scale = 1.0

func encerrar():
	cadenciando = false
	_pular_etapa = false
	_inimigos_narrados.clear()
	# Remove a HUD do Observador; sobreposta à do jogo, nenhuma das duas se lê.
	remover_hud()
	_desativar_camera_panoramica()
	Engine.time_scale = 1.0 # devolve o tempo ao normal para o jogo
	gerando = false

# --- Etapa 2: linha do tempo da construção ---
# A cada passo, MatrizSala.reproduzir_eventos() reconstrói o mapa a partir dos
# primeiros n eventos, então retroceder é só reproduzir menos.
func _percorrer_linha_do_tempo(eventos: Array, hud: Label):
	if eventos.is_empty():
		return

	_eventos = eventos
	_ponteiro = 0
	_sentido = 1
	_velocidade = 0.0 # entra pausado no início da linha do tempo
	Engine.time_scale = 0.0
	var barra = _criar_barra_do_tempo()

	_desenhar_estado_do_ponteiro()
	_atualizar_hud_linha_do_tempo(hud, barra)

	# Sai quando o usuário confirma (Enter).
	while not _encerrada:
		if is_zero_approx(_velocidade):
			await _g.get_tree().process_frame
			continue

		await _g.get_tree().create_timer(_g.velocidade_observador).timeout
		var proximo = _ponteiro + _sentido
		if proximo < 0 or proximo > _eventos.size():
			_velocidade = 0.0
			Engine.time_scale = 0.0
		else:
			_ponteiro = proximo
			_desenhar_estado_do_ponteiro()
		_atualizar_hud_linha_do_tempo(hud, barra)

	_eventos = []
	_encerrada = false
	var b = _g.get_node_or_null("HUDObservador/Coluna/BarraTempo")
	if b:
		b.queue_free()

func _desenhar_estado_do_ponteiro():
	var estado = MatrizSala.reproduzir_eventos(_eventos, _ponteiro, _g.width, _g.height)
	_g.draw_map_on_screen(estado["matriz"], estado["matriz_topo"])
	if _overlay_mapa != null and is_instance_valid(_overlay_mapa):
		var ev_atual: Dictionary = _eventos[_ponteiro - 1] if (_ponteiro > 0 and _ponteiro <= _eventos.size()) else {}
		_overlay_mapa.mostrar_etapa_2(estado["matriz"], estado["matriz_topo"], ev_atual, _ponteiro, _eventos.size())

func _criar_barra_do_tempo() -> ProgressBar:
	var coluna = _g.get_node_or_null("HUDObservador/Coluna")
	var barra = ProgressBar.new()
	barra.name = "BarraTempo"
	barra.min_value = 0
	barra.max_value = 1
	barra.custom_minimum_size = Vector2(540, 18)
	barra.show_percentage = false

	var est_fundo := StyleBoxFlat.new()
	est_fundo.bg_color = Color(0.08, 0.12, 0.10, 0.9)
	est_fundo.border_color = Color(1, 1, 1, 0.15)
	est_fundo.set_border_width_all(1)
	est_fundo.set_corner_radius_all(4)
	barra.add_theme_stylebox_override("background", est_fundo)

	var est_preench := StyleBoxFlat.new()
	est_preench.bg_color = Color(0.45, 0.85, 0.55, 0.9)
	est_preench.set_corner_radius_all(4)
	barra.add_theme_stylebox_override("fill", est_preench)

	coluna.add_child(barra) # flui abaixo do texto, sem sobrepor
	return barra

func _formatar_pipeline_fases(fase_atual: String) -> String:
	var etapas := [
		["Ruído e Limiar", "1.Ruído Simplex"],
		["Forma da Sala", "2.Recorte Forma"],
		["Lagos", "3.Lagos/Vau"],
		["Trilhas de Saída", "4.Corredores"],
		["Vegetação e Entulho", "5.Reserva/Sólidos"],
		["Detalhes de Chão", "6.Passeio Folhas"],
	]
	var partes: Array[String] = []
	for item in etapas:
		if fase_atual == item[0]:
			partes.append("【%s】" % item[1])
		else:
			partes.append(item[1])
	return " -> ".join(partes)

func _atualizar_hud_linha_do_tempo(hud: Label, barra: ProgressBar):
	var total = _eventos.size()
	barra.max_value = total
	barra.value = _ponteiro

	var fase := "(mapa vazio)"
	var desc := "Nada construído ainda — pressione Espaço ou → para construir"
	if _ponteiro > 0:
		var ev = _eventos[_ponteiro - 1]
		fase = ev["fase"]
		desc = ev["desc"]

	var estado := "PAUSADO"
	if not is_zero_approx(_velocidade):
		estado = ("avançando" if _sentido > 0 else "RETROCEDENDO") + " %sx" % _num(_velocidade)

	var pct := int(round(100.0 * float(_ponteiro) / float(max(1, total))))
	hud.text = "\n".join([
		"MODO OBSERVADOR — Etapa 2/3: Linha de Tempo Reversível da Construção",
		"Pipeline: " + _formatar_pipeline_fases(fase),
		"Passo %d de %d (%d%%)   [%s]   |   Fase: %s" % [_ponteiro, total, pct, estado, fase],
		"Operação no grid: %s" % desc,
		"Legenda no mapa: [Amarelo] célula escrita no passo · [Verde] área RESERVADA (-2) · [Vermelho] colisor SÓLIDO",
		"",
		"Espaço: play/pausa   ←/→: passo a passo   1-4: velocidade   V: anotações",
		"A: inverter sentido   Home/End: início/fim   Enter: concluir etapa",
	])
	_ajustar_fundo_hud()

func _mover_ponteiro(delta: int):
	if _eventos.is_empty():
		return
	# Passo a passo manual: pausa a reprodução para o usuário examinar.
	definir_velocidade(0.0)
	_ir_para_passo(_ponteiro + delta)

func _ir_para_passo(indice: int):
	if _eventos.is_empty():
		return
	_ponteiro = clamp(indice, 0, _eventos.size())
	_desenhar_estado_do_ponteiro()
	var hud := _g.get_node_or_null("HUDObservador/Coluna/LabelObservador")
	var barra := _g.get_node_or_null("HUDObservador/Coluna/BarraTempo")
	if hud and barra:
		_atualizar_hud_linha_do_tempo(hud, barra)

# --- Etapa 3: narração das entidades ---
# O texto explica por que cada entidade pôde aparecer naquela célula (as
# restrições de posicionamento) e como seus atributos foram sorteados (a
# mutação estocástica). Sem ele, a etapa seria só uma animação.
func narrar_inimigo(atributos: Dictionary, indice: int, total: int, entrada: Vector2i):
	if _hud == null:
		return

	var tipo: String = atributos["tipo"]
	var perfil = Perfis.TIPOS_INIMIGO[tipo]
	var pos: Vector2i = atributos["pos"]
	var dist: float = Vector2(pos).distance_to(Vector2(entrada))

	var chefe: bool = atributos.get("eh_chefe", false)
	var var_chefe: String = atributos.get("variante_chefe", "samurai")
	var perfil_chefe: Dictionary = Perfis.CHEFES.get(var_chefe, Perfis.CHEFE)
	var nome_entidade: String = str(perfil_chefe["nome"]) if chefe else str(perfil["nome"])
	var base_vida: float = Perfis.INIMIGO_BASE["vida"] * perfil["vida"]
	var base_dano: float = Perfis.INIMIGO_BASE["dano"] * perfil["dano"]
	var base_vel: float = Perfis.INIMIGO_BASE["velocidade"] * perfil["velocidade"]
	if chefe:
		base_vida *= perfil_chefe["vida"]
		base_dano *= perfil_chefe["dano"]
		base_vel *= perfil_chefe["velocidade"]

	var rota_astar := PackedVector2Array()
	if _g.astar_terrestre != null:
		var livre_agua: bool = (var_chefe in ["samurai", "abissal"]) if chefe else (tipo in ["batedor", "comum"])
		var grade_ref: AStarGrid2D = _g.obter_astar(livre_agua)
		if grade_ref != null:
			rota_astar = Navegabilidade.calcular_rota_astar(
				grade_ref,
				Vector2(pos.x * 16.0 + 8.0, pos.y * 16.0 + 8.0),
				Vector2(entrada.x * 16.0 + 8.0, entrada.y * 16.0 + 8.0)
			)

	if _overlay_mapa != null and is_instance_valid(_overlay_mapa):
		_overlay_mapa.mostrar_etapa_3_inimigo(
			pos, entrada, _inimigos_narrados, Planejamento.DIST_MIN_DA_ENTRADA,
			Planejamento.DIST_MIN_ENTRE_INIMIGOS, nome_entidade, chefe, rota_astar
		)
	_inimigos_narrados.append(pos)

	_hud.text = "\n".join([
		"MODO OBSERVADOR — Etapa 3/3: Instanciação e Restrições Espaciais",
		"Inimigo %d/%d: %s%s" % [indice, total, nome_entidade, "  [CHEFE]" if chefe else ""],
		"Célula %s, a %.1f tiles da entrada (restrição rígida: d ≥ %d tiles)" % [
			pos, dist, Planejamento.DIST_MIN_DA_ENTRADA],
		("Base de chefe: vida x%.1f, dano x%.2f, velocidade x%.2f" % [
			perfil_chefe["vida"], perfil_chefe["dano"], perfil_chefe["velocidade"]]
			) if chefe else "Perfil do tipo: vida x%.2f, dano x%.2f, velocidade x%.2f" % [
			perfil["vida"], perfil["dano"], perfil["velocidade"]],
		"Atributos após mutação estocástica de ±%d%%:" % int(Perfis.MUTACAO_MAX * 100),
		"   vida %.0f (projeto %.0f, %+.0f%%)   |   dano %.1f (projeto %.1f, %+.0f%%)   |   vel %.0f (projeto %.0f, %+.0f%%)" % [
			atributos["vida"], base_vida, _variacao(atributos["vida"], base_vida),
			atributos["dano"], base_dano, _variacao(atributos["dano"], base_dano),
			atributos["velocidade"], base_vel, _variacao(atributos["velocidade"], base_vel)],
		"Restrições verificadas no mapa: d ≥ %d tiles de outros inimigos, fora do corredor" % Planejamento.DIST_MIN_ENTRE_INIMIGOS,
		"protegido das saídas, célula desbloqueada e conectada à entrada (rota A* de %d nós)." % max(1, rota_astar.size() - 1),
		"",
		texto_controles() + "   V: anotações   Enter: concluir",
	])
	_ajustar_fundo_hud()

func narrar_item(atributos: Dictionary, indice: int, total: int, inimigos):
	if _hud == null:
		return

	var tipo: String = atributos.get("tipo", "cura")
	var perfil = Perfis.TIPOS_ITEM[tipo]
	var pos: Vector2i = atributos["pos"]

	var mais_perto := 999.0
	var pos_inimigos: Array[Vector2i] = []
	for inimigo in inimigos:
		var pi: Vector2i = inimigo["pos"]
		pos_inimigos.append(pi)
		mais_perto = min(mais_perto, Vector2(pos).distance_to(Vector2(pi)))

	if _overlay_mapa != null and is_instance_valid(_overlay_mapa):
		_overlay_mapa.mostrar_etapa_3_item(
			pos, pos_inimigos, Planejamento.DIST_MIN_ITEM_INIMIGO, str(perfil["nome"])
		)

	_hud.text = "\n".join([
		"MODO OBSERVADOR — Etapa 3/3: Instanciação e Restrições Espaciais",
		"Item %d/%d: %s   (Célula %s)" % [indice, total, perfil["nome"], pos],
		"Valor %.0f (projeto %.0f, %+.0f%%) após mutação de ±%d%%" % [
			atributos["valor"], perfil["base"],
			_variacao(atributos["valor"], perfil["base"]), int(Perfis.MUTACAO_ITEM * 100)],
		"Inimigo mais próximo a %.1f tiles (restrição: d ≥ %d tiles, fora de copas)" % [
			mais_perto, Planejamento.DIST_MIN_ITEM_INIMIGO],
		"",
		texto_controles() + "   V: anotações   Enter: concluir",
	])
	_ajustar_fundo_hud()

func narrar_arma(atributos: Dictionary, indice: int, total: int, entrada: Vector2i):
	if _hud == null:
		return

	var tipo: String = atributos.get("tipo", "espada")
	var perfil = Perfis.TIPOS_ARMA.get(tipo, Perfis.TIPOS_ARMA["espada"])
	var pos: Vector2i = atributos["pos"]
	var desgaste: float = atributos.get("desgaste", 1.0)
	var dist: float = Vector2(pos).distance_to(Vector2(entrada))

	if _overlay_mapa != null and is_instance_valid(_overlay_mapa):
		_overlay_mapa.mostrar_etapa_3_arma(
			pos, entrada, Planejamento.DIST_MIN_ITEM_DA_ENTRADA, str(perfil["nome"])
		)

	_hud.text = "\n".join([
		"MODO OBSERVADOR — Etapa 3/3: Instanciação e Restrições Espaciais",
		"Arma %d/%d: %s   (Célula %s, a %.1f tiles da entrada, mín %d)" % [
			indice, total, perfil["nome"], pos, dist, Planejamento.DIST_MIN_ITEM_DA_ENTRADA],
		"Perfil: dano x%.2f · alcance x%.2f · recarga x%.2f" % [
			perfil["dano"], perfil["alcance"], perfil["recarga"]],
		"Desgaste sorteado: x%.2f (%+.0f%% dentro de ±%d%%)" % [
			desgaste, (desgaste - 1.0) * 100.0, int(Perfis.MUTACAO_ITEM * 100)],
		"Restrições: visível (fora de copa RESERVADA), longe de inimigos e de outros itens.",
		"",
		texto_controles() + "   V: anotações   Enter: concluir",
	])
	_ajustar_fundo_hud()

## Etapa 3 numa sala sem entidades: explica o motivo e espera o Enter.
func explicar_sala_sem_entidades(sala: GrafoSalas.SalaDungeon):
	if _hud == null:
		return

	var previstos: int = _g.quantidade_de_inimigos(sala)
	var linhas: Array[String] = ["MODO OBSERVADOR — Etapa 3/3: Instanciação de entidades"]
	if previstos == 0:
		linhas.append("Nenhuma entidade nesta sala — por regra, não por falha:")
		linhas.append("   inimigos: nenhum previsto para a profundidade %d" % sala.profundidade)
		if sala.profundidade == 0:
			linhas.append("      (a entrada é um respiro: inimigos_na_sala_inicial = %d)"
				% _g.inimigos_na_sala_inicial)
		linhas.append("   frascos: só nascem em salas com inimigos")
	else:
		linhas.append("Nenhuma entidade nesta sala:")
		linhas.append("   inimigos: %d previstos, mas nenhuma célula atendeu às restrições" % previstos)
	if _g.quantidade_de_armas(sala) == 0:
		linhas.append("   armas: só a partir da profundidade %d (profundidade_minima_de_arma)"
			% _g.profundidade_minima_de_arma)
	linhas.append("")
	linhas.append("Atravesse uma saída para ver esta etapa numa sala com inimigos.")
	linhas.append("")
	linhas.append("Enter: continuar")
	_hud.text = "\n".join(linhas)
	_ajustar_fundo_hud()

	_aguardando_confirmacao = true
	while _aguardando_confirmacao:
		await _g.get_tree().process_frame

func _variacao(valor: float, base: float) -> float:
	if is_zero_approx(base):
		return 0.0
	return (valor / base - 1.0) * 100.0

# --- Cadência e controles ---
## Aguarda o intervalo entre dois passos. Pausado, cede quadros até o usuário
## dar play, então a pausa vale na hora.
func esperar_cadencia():
	if _pular_etapa:
		return
	while is_zero_approx(_velocidade) and not _pular_etapa:
		await _g.get_tree().process_frame
	if _pular_etapa:
		return
	await _g.get_tree().create_timer(_g.velocidade_observador).timeout

func definir_velocidade(fator: float):
	_velocidade = fator
	Engine.time_scale = fator

	var hud := _g.get_node_or_null("HUDObservador/Coluna/LabelObservador")
	if hud == null:
		return

	var barra := _g.get_node_or_null("HUDObservador/Coluna/BarraTempo")
	if not _eventos.is_empty() and barra:
		# Na linha do tempo a HUD tem outro layout: reescreve por inteiro.
		_atualizar_hud_linha_do_tempo(hud, barra)
	else:
		var linhas := String(hud.text).split("\n")
		linhas[linhas.size() - 1] = texto_controles() + "   V: anotações   Enter: avançar"
		hud.text = "\n".join(linhas)
		_ajustar_fundo_hud()

func tratar_tecla(evento: InputEvent):
	if not gerando or not (evento is InputEventKey) or not evento.pressed or evento.echo:
		return

	match evento.keycode:
		KEY_SPACE:
			definir_velocidade(0.0 if not is_zero_approx(_velocidade) else 1.0)
		KEY_1:
			definir_velocidade(0.5)
		KEY_2:
			definir_velocidade(1.0)
		KEY_3:
			definir_velocidade(2.0)
		KEY_4:
			definir_velocidade(4.0)
		KEY_V:
			_mostrar_anotacoes_mapa = not _mostrar_anotacoes_mapa
			if _overlay_mapa != null and is_instance_valid(_overlay_mapa):
				_overlay_mapa.visible = _mostrar_anotacoes_mapa
		# --- só na linha do tempo ---
		KEY_RIGHT:
			_mover_ponteiro(1)
		KEY_LEFT:
			_mover_ponteiro(-1)
		KEY_A:
			if not _eventos.is_empty():
				_sentido = -_sentido
		KEY_HOME:
			_ir_para_passo(0)
		KEY_END:
			_ir_para_passo(_eventos.size())
		KEY_ENTER, KEY_KP_ENTER:
			if not _eventos.is_empty():
				# Conclui: garante o mapa completo antes de devolver o controle.
				_ir_para_passo(_eventos.size())
				_encerrada = true
			elif _aguardando_confirmacao:
				_aguardando_confirmacao = false
			else:
				_pular_etapa = true
				if is_zero_approx(_velocidade):
					_velocidade = 1.0
					Engine.time_scale = 1.0

func texto_controles() -> String:
	var estado := "PAUSADO"
	if not is_zero_approx(_velocidade):
		estado = _num(_velocidade) + "x"
	return "[%s]  Espaço: pausa/segue   1: 0.5x   2: 1x   3: 2x   4: 4x" % estado

# "2x" em vez de "2.0x", mantendo "0.5x". GDScript não tem o "%g" do C.
func _num(valor: float) -> String:
	var texto := "%.1f" % valor
	return texto.substr(0, texto.length() - 2) if texto.ends_with(".0") else texto

# --- HUD e câmera ---
func _criar_hud() -> Label:
	remover_hud()
	var canvas = CanvasLayer.new()
	canvas.name = "HUDObservador"
	canvas.layer = 3

	var fundo := Panel.new()
	fundo.name = "FundoObservador"
	fundo.position = Vector2(10, 10)
	var estilo := StyleBoxFlat.new()
	estilo.bg_color = Color(0.02, 0.04, 0.04, 0.84)
	estilo.border_color = Color(1.0, 0.86, 0.52, 0.28)
	estilo.set_border_width_all(1)
	estilo.set_corner_radius_all(6)
	fundo.add_theme_stylebox_override("panel", estilo)
	fundo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(fundo)

	# Numa coluna, a barra e o gráfico entram logo abaixo do texto. Com
	# coordenadas fixas eles cobriam as últimas linhas.
	var coluna = VBoxContainer.new()
	coluna.name = "Coluna"
	coluna.position = Vector2(22, 18)
	coluna.add_theme_constant_override("separation", 10)
	canvas.add_child(coluna)

	var label = Label.new()
	label.name = "LabelObservador"
	var fonte: Font = load("res://arte/BoldPixels.ttf")
	if fonte:
		label.add_theme_font_override("font", fonte)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color(0.95, 0.97, 0.94))
	label.add_theme_color_override("font_shadow_color", Color.BLACK)
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	coluna.add_child(label)

	_g.add_child(canvas)
	return label

func _garantir_overlay_mapa() -> _OverlayMapaObservador:
	if _overlay_mapa != null and is_instance_valid(_overlay_mapa):
		_overlay_mapa.visible = _mostrar_anotacoes_mapa
		return _overlay_mapa
	_overlay_mapa = _OverlayMapaObservador.new()
	_overlay_mapa.name = "OverlayMapaObservador"
	_overlay_mapa.visible = _mostrar_anotacoes_mapa
	_g.add_child(_overlay_mapa)
	return _overlay_mapa

func _criar_grafico_convergencia() -> _GraficoConvergencia:
	var coluna = _g.get_node_or_null("HUDObservador/Coluna")
	var graf := _GraficoConvergencia.new()
	graf.name = "GraficoConvergencia"
	graf.custom_minimum_size = Vector2(540, 86)
	coluna.add_child(graf)
	return graf

func _ajustar_fundo_hud():
	var fundo: Panel = _g.get_node_or_null("HUDObservador/FundoObservador")
	var coluna: VBoxContainer = _g.get_node_or_null("HUDObservador/Coluna")
	if fundo == null or coluna == null:
		return
	coluna.reset_size()
	var tam := coluna.get_combined_minimum_size()
	fundo.size = tam + Vector2(26, 18)

func remover_hud():
	_hud = null
	var antigo = _g.get_node_or_null("HUDObservador")
	if antigo:
		_g.remove_child(antigo)
		antigo.queue_free()
	var ov = _g.get_node_or_null("OverlayMapaObservador")
	if ov:
		_g.remove_child(ov)
		ov.queue_free()
	_overlay_mapa = null


# A câmera do jogo é filha do jogador e mostraria só um pedaço do mapa. Esta é
# própria, centrada na sala e afastada o bastante para caber tudo na tela.
func _ativar_camera_panoramica():
	if _g.get_node_or_null("CameraObservador") != null:
		return

	var ts: Vector2i = _g.layer_base.tile_set.tile_size
	var mapa_px := Vector2(_g.width * ts.x, _g.height * ts.y)
	var tela := Vector2(_g.get_viewport().get_visible_rect().size)

	var cam := Camera2D.new()
	cam.name = "CameraObservador"
	cam.position = mapa_px / 2.0
	# Uma folga de 8% evita que a borda do mapa encoste no limite da tela.
	var fator: float = min(tela.x / mapa_px.x, tela.y / mapa_px.y) * 0.92
	cam.zoom = Vector2(fator, fator)
	_g.add_child(cam)
	cam.make_current()

func _desativar_camera_panoramica():
	var cam = _g.get_node_or_null("CameraObservador")
	if cam:
		# Sai da árvore já: senão uma nova observação no mesmo quadro acharia
		# esta câmera ainda viva e não criaria a sua.
		_g.remove_child(cam)
		cam.queue_free()
	# Devolve o controle à câmera do jogador, se ele já existir.
	if _g.player_instance:
		var cam_jogador = _g.player_instance.get_node_or_null("Camera2D")
		if cam_jogador:
			cam_jogador.make_current()


# --- Anotações sobre o mapa (tecla V) ---
# Desenha sobre os tiles o que o texto da HUD explica:
#   Etapa 1  corredores protegidos das saídas, ligação entre as portas e o
#            quanto cada árvore (+15) e entulho (+2) soma na aptidão F(M)
#   Etapa 2  células escritas pelo passo atual, e a área reservada (-2, copa)
#            ao lado da caixa sólida (tronco, pedra) da Seção 5.2 do artigo
#   Etapa 3  círculos de distância mínima (da entrada e entre inimigos) e a
#            rota A* até a entrada
class _OverlayMapaObservador extends Node2D:
	var _etapa: int = 0
	var _fonte: Font = load("res://arte/BoldPixels.ttf")

	# Etapa 1
	var _grid: Array = []
	var _grid_topo: Array = []
	var _portas_pos: Dictionary = {}
	var _portas_cfg: Dictionary = {}
	var _forma: String = Formas.RETANGULO
	var _cand_idx: int = 0
	var _nota_cand: float = 0.0

	# Etapa 2
	var _evento_atual: Dictionary = {}

	# Etapa 3
	var _subtipo_e3: String = ""
	var _pos_entidade: Vector2i = Vector2i.ZERO
	var _pos_entrada: Vector2i = Vector2i.ZERO
	var _outros_inimigos: Array[Vector2i] = []
	var _raio_entrada: float = 7.0
	var _raio_outros: float = 4.0
	var _nome_entidade: String = ""
	var _eh_chefe: bool = false
	var _rota_astar: PackedVector2Array = PackedVector2Array()

	func _init():
		z_index = 76
		z_as_relative = false

	func mostrar_etapa_1(grid: Array, grid_topo: Array, portas_pos: Dictionary,
			portas_cfg: Dictionary, forma: String, _nav: Dictionary, _det: Dictionary,
			cand_idx: int, nota_cand: float):
		_etapa = 1
		_grid = grid
		_grid_topo = grid_topo
		_portas_pos = portas_pos.duplicate()
		_portas_cfg = portas_cfg.duplicate()
		_forma = forma
		_cand_idx = cand_idx
		_nota_cand = nota_cand
		queue_redraw()

	func mostrar_etapa_2(grid: Array, grid_topo: Array, evento_atual: Dictionary,
			_passo: int, _total: int):
		_etapa = 2
		_grid = grid
		_grid_topo = grid_topo
		_evento_atual = evento_atual
		queue_redraw()

	func mostrar_etapa_3_inimigo(pos: Vector2i, entrada: Vector2i,
			outros: Array[Vector2i], r_entrada: float, r_outros: float,
			nome: String, eh_chefe: bool, rota: PackedVector2Array):
		_etapa = 3
		_subtipo_e3 = "inimigo"
		_pos_entidade = pos
		_pos_entrada = entrada
		_outros_inimigos = outros.duplicate()
		_raio_entrada = r_entrada
		_raio_outros = r_outros
		_nome_entidade = nome
		_eh_chefe = eh_chefe
		_rota_astar = rota
		queue_redraw()

	func mostrar_etapa_3_item(pos: Vector2i, inimigos: Array[Vector2i],
			r_min: float, nome: String):
		_etapa = 3
		_subtipo_e3 = "item"
		_pos_entidade = pos
		_outros_inimigos = inimigos.duplicate()
		_raio_outros = r_min
		_nome_entidade = nome
		_rota_astar = PackedVector2Array()
		queue_redraw()

	func mostrar_etapa_3_arma(pos: Vector2i, entrada: Vector2i,
			r_entrada: float, nome: String):
		_etapa = 3
		_subtipo_e3 = "arma"
		_pos_entidade = pos
		_pos_entrada = entrada
		_raio_entrada = r_entrada
		_nome_entidade = nome
		_rota_astar = PackedVector2Array()
		queue_redraw()

	func _centro_px(cel: Vector2i) -> Vector2:
		return Vector2(cel.x * 16.0 + 8.0, cel.y * 16.0 + 8.0)

	func _txt(pos: Vector2, texto: String, cor: Color, tam: int = 9):
		if _fonte == null:
			return
		draw_string(_fonte, pos + Vector2(1, 1), texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, Color(0, 0, 0, 0.88))
		draw_string(_fonte, pos, texto, HORIZONTAL_ALIGNMENT_LEFT, -1, tam, cor)

	func _draw():
		match _etapa:
			1:
				_desenhar_etapa_1()
			2:
				_desenhar_etapa_2()
			3:
				_desenhar_etapa_3()

	func _desenhar_etapa_1():
		if _grid_topo.is_empty():
			return
		var w := _grid_topo.size()
		var h: int = _grid_topo[0].size() if w > 0 else 0

		# Corredores protegidos e ligação entre as portas.
		var m_aux := MatrizSala.new(w, h, _portas_cfg)
		m_aux.posicoes_portas = _portas_pos.duplicate()
		var protegidas := Corredores.celulas_protegidas(m_aux)
		for cel in protegidas:
			var r := Rect2(Vector2(cel.x * 16.0, cel.y * 16.0), Vector2(16.0, 16.0))
			draw_rect(r, Color(0.28, 0.86, 1.0, 0.12), true)

		var lista_portas: Array = _portas_pos.keys()
		if lista_portas.size() >= 2:
			var p0: Vector2 = _centro_px(_portas_pos[lista_portas[0]])
			for k in range(1, lista_portas.size()):
				var pk: Vector2 = _centro_px(_portas_pos[lista_portas[k]])
				draw_line(p0, pk, Color(0.35, 0.95, 1.0, 0.38), 1.5)

		for dir_p in _portas_pos:
			var cp := _centro_px(_portas_pos[dir_p])
			draw_circle(cp, 5.5, Color(0.25, 0.92, 1.0, 0.85))
			_txt(cp + Vector2(-18, -8), "Saída %s" % dir_p, Color(0.75, 0.98, 1.0), 9)

		# Pontos de aptidão de cada objeto.
		for x in range(w):
			for y in range(h):
				var id: int = _grid_topo[x][y]
				if id == MatrizSala.ARVORE:
					var rect_arv := Rect2(Vector2(x * 16.0, y * 16.0), Vector2(4 * 16.0, 6 * 16.0))
					draw_rect(rect_arv, Color(0.35, 0.95, 0.55, 0.32), false, 1.2)
					_txt(rect_arv.position + Vector2(14, 14), "+15", Color(0.55, 1.0, 0.68), 10)
				elif id in MatrizSala.ENTULHO:
					var rect_ent := Rect2(Vector2(x * 16.0, y * 16.0), Vector2(2 * 16.0, 2 * 16.0))
					draw_rect(rect_ent, Color(1.0, 0.84, 0.35, 0.35), false, 1.0)
					_txt(rect_ent.position + Vector2(6, 12), "+2", Color(1.0, 0.90, 0.48), 9)

	func _desenhar_etapa_2():
		if _grid_topo.is_empty():
			return
		var w := _grid_topo.size()
		var h: int = _grid_topo[0].size() if w > 0 else 0

		# Área reservada (verde) e colisor sólido (vermelho) de cada objeto.
		for x in range(w):
			for y in range(h):
				var id: int = _grid_topo[x][y]
				if MatrizSala.SOLIDOS.has(id):
					var tam_tiles := Vector2i(4, 6) if id == MatrizSala.ARVORE else Vector2i(2, 2)
					var rect_res := Rect2(Vector2(x * 16.0, y * 16.0), Vector2(tam_tiles.x * 16.0, tam_tiles.y * 16.0))
					draw_rect(rect_res, Color(0.35, 0.92, 0.52, 0.24), false, 1.0)
					var r_sol: Rect2i = MatrizSala.SOLIDOS[id]
					var rect_sol := Rect2(Vector2(x * 16.0 + r_sol.position.x, y * 16.0 + r_sol.position.y), Vector2(r_sol.size))
					draw_rect(rect_sol, Color(0.95, 0.25, 0.25, 0.30), true)
					draw_rect(rect_sol, Color(1.0, 0.42, 0.42, 0.72), false, 1.2)

		# Células escritas pelo passo atual, em amarelo, com a caixa que as envolve.
		if not _evento_atual.is_empty() and _evento_atual.has("celulas"):
			var celulas: Array = _evento_atual["celulas"]
			var min_x := 9999
			var min_y := 9999
			var max_x := -9999
			var max_y := -9999
			for c in celulas:
				var p: Vector2i = c["pos"]
				min_x = mini(min_x, p.x)
				min_y = mini(min_y, p.y)
				max_x = maxi(max_x, p.x)
				max_y = maxi(max_y, p.y)
				var rc := Rect2(Vector2(p.x * 16.0, p.y * 16.0), Vector2(16.0, 16.0))
				draw_rect(rc, Color(1.0, 0.90, 0.32, 0.22), true)
			if min_x <= max_x:
				var envolvente := Rect2(
					Vector2(min_x * 16.0, min_y * 16.0),
					Vector2((max_x - min_x + 1) * 16.0, (max_y - min_y + 1) * 16.0)
				)
				draw_rect(envolvente, Color(1.0, 0.92, 0.38, 0.95), false, 2.0)
				_txt(envolvente.position + Vector2(2, -4), str(_evento_atual.get("fase", "")), Color(1.0, 0.95, 0.55), 9)

	func _desenhar_etapa_3():
		var pos_px := _centro_px(_pos_entidade)
		var ent_px := _centro_px(_pos_entrada)

		if _subtipo_e3 in ["inimigo", "arma"]:
			# Distância mínima da entrada.
			var r_ent_px := _raio_entrada * 16.0
			draw_arc(ent_px, r_ent_px, 0.0, TAU, 48, Color(0.32, 0.90, 1.0, 0.65), 1.5)
			draw_circle(ent_px, 4.5, Color(0.32, 0.90, 1.0, 0.95))
			_txt(ent_px + Vector2(-28, -10), "Entrada (r_min=%d)" % int(_raio_entrada), Color(0.70, 0.96, 1.0), 9)

			draw_line(ent_px, pos_px, Color(1.0, 0.88, 0.38, 0.78), 1.5)
			var meio := ent_px.lerp(pos_px, 0.5)
			var dist_tiles := Vector2(_pos_entidade).distance_to(Vector2(_pos_entrada))
			_txt(meio + Vector2(4, -4), "d = %.1f tiles" % dist_tiles, Color(1.0, 0.94, 0.55), 9)

		# Separação mínima dos inimigos já posicionados.
		if _subtipo_e3 in ["inimigo", "item"]:
			var r_out_px := _raio_outros * 16.0
			for outro in _outros_inimigos:
				var op := _centro_px(outro)
				draw_arc(op, r_out_px, 0.0, TAU, 36, Color(1.0, 0.45, 0.38, 0.48), 1.2)

		if _subtipo_e3 == "inimigo" and _rota_astar.size() >= 2:
			draw_polyline(_rota_astar, Color(0.35, 0.98, 0.62, 0.82), 1.8)
			for pt in _rota_astar:
				draw_circle(pt, 2.0, Color(0.65, 1.0, 0.78, 0.90))

		var cor_foco := Color(1.0, 0.38, 0.38) if _eh_chefe else Color(0.45, 1.0, 0.62)
		draw_arc(pos_px, 14.0, 0.0, TAU, 32, cor_foco, 2.0)
		_txt(pos_px + Vector2(-24, -18), "%s %s" % [_nome_entidade, _pos_entidade], Color(1.0, 0.98, 0.75), 10)


# --- Gráfico de convergência (Etapa 1) ---
# A nota F(M_j) de cada candidato: círculo verde se viável, cruz vermelha na
# faixa de baixo se violou uma restrição rígida. A linha dourada em degraus é
# o melhor acumulado, F*_i = max F(M_j) para j <= i.
class _GraficoConvergencia extends Control:
	var _notas: Array[float] = []
	var _viaveis: Array[bool] = []
	var _melhores: Array[float] = []
	var _total: int = 15
	var _fonte: Font = load("res://arte/BoldPixels.ttf")

	func atualizar_dados(notas: Array[float], viaveis: Array[bool],
			melhores: Array[float], total: int):
		_notas = notas.duplicate()
		_viaveis = viaveis.duplicate()
		_melhores = melhores.duplicate()
		_total = max(1, total)
		queue_redraw()

	func _draw():
		var rect := Rect2(Vector2.ZERO, size)
		draw_rect(rect, Color(0.04, 0.07, 0.06, 0.92), true)
		draw_rect(rect, Color(1.0, 0.86, 0.52, 0.25), false, 1.0)

		var margem_esq := 38.0
		var margem_dir := 14.0
		var margem_topo := 20.0
		var margem_base := 18.0
		var area_w: float = maxf(40.0, size.x - margem_esq - margem_dir)
		var area_h: float = maxf(24.0, size.y - margem_topo - margem_base)

		# A escala vertical acompanha só as notas viáveis; os inviáveis (nota
		# <= -150) ficam presos na linha de baixo, senão achatariam o gráfico.
		var f_min := -40.0
		var f_max := 155.0
		for n in _notas:
			if n > -150.0:
				f_min = minf(f_min, n - 10.0)
				f_max = maxf(f_max, n + 10.0)
		var span := maxf(20.0, f_max - f_min)

		# Linhas de referência em F = 0 e F = 100.
		for ref_f in [0.0, 100.0]:
			if ref_f >= f_min and ref_f <= f_max:
				var ry: float = margem_topo + area_h * (1.0 - (ref_f - f_min) / span)
				draw_line(Vector2(margem_esq, ry), Vector2(margem_esq + area_w, ry),
					Color(1.0, 1.0, 1.0, 0.10), 1.0)
				if _fonte:
					draw_string(_fonte, Vector2(4, ry + 4), "%d" % int(ref_f),
						HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.65, 0.74, 0.69, 0.80))

		# Faixa dos inviáveis.
		var y_inviavel := margem_topo + area_h - 2.0
		draw_line(Vector2(margem_esq, y_inviavel), Vector2(margem_esq + area_w, y_inviavel),
			Color(0.85, 0.28, 0.28, 0.28), 1.0)

		if _fonte:
			draw_string(_fonte, Vector2(8, 13),
				"CONVERGÊNCIA F*_i = max F(M_j)   [● Viável   ✕ Rígida violada   ━ Curva F*]",
				HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.96, 0.86, 0.55, 0.95))

		var n_atual := _notas.size()
		if n_atual == 0:
			return

		var pts_melhor := PackedVector2Array()
		for i in range(n_atual):
			var u: float = 0.5 if _total <= 1 else float(i) / float(_total - 1)
			var px: float = margem_esq + u * area_w
			var nota_i: float = _notas[i]
			var viavel_i: bool = _viaveis[i]
			var py: float = y_inviavel
			if viavel_i and nota_i > -150.0:
				py = margem_topo + area_h * (1.0 - clampf((nota_i - f_min) / span, 0.0, 1.0))

			var m_i: float = _melhores[i]
			var my: float = y_inviavel
			if m_i > -150.0:
				my = margem_topo + area_h * (1.0 - clampf((m_i - f_min) / span, 0.0, 1.0))
			pts_melhor.append(Vector2(px, my))

			draw_line(Vector2(px, y_inviavel), Vector2(px, py),
				Color(0.35, 0.75, 0.45, 0.25) if viavel_i else Color(0.85, 0.30, 0.30, 0.25), 1.0)

			if viavel_i:
				var eh_recorde: bool = (i == 0) or (nota_i > _melhores[i - 1])
				draw_circle(Vector2(px, py), 4.2 if eh_recorde else 3.0,
					Color(1.0, 0.86, 0.38) if eh_recorde else Color(0.42, 0.90, 0.54))
			else:
				var d := 3.2
				draw_line(Vector2(px - d, py - d), Vector2(px + d, py + d), Color(0.95, 0.35, 0.35), 1.6)
				draw_line(Vector2(px - d, py + d), Vector2(px + d, py - d), Color(0.95, 0.35, 0.35), 1.6)

		# F*_i em degraus: só sobe quando aparece um candidato melhor.
		if pts_melhor.size() >= 2:
			for i in range(pts_melhor.size() - 1):
				var p0: Vector2 = pts_melhor[i]
				var p1: Vector2 = pts_melhor[i + 1]
				draw_line(p0, Vector2(p1.x, p0.y), Color(1.0, 0.84, 0.35, 0.90), 2.0)
				draw_line(Vector2(p1.x, p0.y), p1, Color(1.0, 0.84, 0.35, 0.90), 2.0)

