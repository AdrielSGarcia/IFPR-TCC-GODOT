extends SceneTree

# Teste de caracterização da cena, complemento de caracterizacao.gd (que cobre
# só as matrizes do núcleo). Carrega as salas de uma masmorra com semente fixa e
# registra a árvore de nós do mundo: ordem entre irmãos, z_index, posição,
# textura e região, material, partículas e o conteúdo das três camadas de tiles.
# A ordem importa porque mover um nó de pai pode mudar a ordem de desenho sem
# mudar número nenhum (a sombra passa a cobrir a árvore, por exemplo).
#
# Regrave a referência (--gravar) só quando a mudança na cena for intencional.
#
# Como rodar:
#   godot --headless --path . -s res://testes/caracterizacao_cena.gd
#   godot --headless --path . -s res://testes/caracterizacao_cena.gd -- --gravar

const REFERENCIA = "res://testes/referencia_cena.txt"
const SALAS = 7

var _raiz: Node
var _quadro := 0
var _rodando := false

func _initialize():
	_raiz = load("res://main.tscn").instantiate()
	_raiz.quantidade_salas = 6
	get_root().add_child(_raiz)

func _process(_delta: float) -> bool:
	_quadro += 1
	if _quadro == 40:
		for n in _raiz.get_children():
			if n is MenuInicial:
				n._selecao = 0
				n._confirmar()
	# Espera a partida começar. A masmorra só nasce depois que a cortina fecha,
	# em tempo real, e no modo headless os quadros passam rápido demais para
	# contar só por eles.
	if _quadro > 40 and not _rodando and _raiz._em_partida and not _raiz._ocupado:
		_rodando = true
		_executar()
	return false

func _executar():
	var g = _raiz.get_node("GeradorMapa")
	var linhas := []

	# Grafo próprio com semente fixa, porque o que o Main gerou ao abrir não tem.
	seed(424242)
	var grafo := GrafoSalas.new()
	grafo.gerar_layout_masmorra(SALAS)
	g.profundidade_maxima = grafo.profundidade_maxima()

	for k in range(grafo.lista_salas.size()):
		var sala = grafo.lista_salas[k]
		# Ressemeia a cada sala porque as partículas do ambiente consomem o
		# gerador aleatório global numa quantidade que depende do tempo de quadro.
		seed(1000 + k)
		await g.carregar_sala(sala, "")
		var foto := []
		_fotografar(g, 0, foto)
		linhas.append("sala %d (prof %d%s): %d nós, impressão %s" % [
			k, sala.profundidade, ", FINAL" if sala.eh_final else "",
			foto.size(), var_to_str(foto).md5_text().substr(0, 16)])
		for l in foto:
			linhas.append("  " + l)

	_concluir(linhas)

func _r(v) -> String:
	# Arredonda para que diferenças no 15º dígito não acusem divergência.
	if v is float:
		return "%.3f" % v
	if v is Vector2:
		return "(%.2f,%.2f)" % [v.x, v.y]
	if v is Color:
		return "(%.3f,%.3f,%.3f,%.3f)" % [v.r, v.g, v.b, v.a]
	if v is Rect2:
		return "[%s %s]" % [_r(v.position), _r(v.size)]
	return str(v)

func _fotografar(no: Node, nivel: int, saida: Array):
	for filho in no.get_children():
		var nome: String = filho.name
		if nome.begins_with("@"):
			nome = "@"
		var script_nome := ""
		if filho.get_script():
			script_nome = filho.get_script().resource_path.get_file()
		var partes := ["%s%s:%s %s" % ["  ".repeat(nivel), filho.get_class(), nome, script_nome]]

		if filho is CanvasItem:
			partes.append("z=%d%s vis=%s mod=%s" % [filho.z_index,
				"" if filho.z_as_relative else "abs", filho.visible, _r(filho.modulate)])
			if filho.material is CanvasItemMaterial:
				partes.append("blend=%d" % filho.material.blend_mode)
		if filho is Node2D:
			partes.append("pos=%s esc=%s" % [_r(filho.position), _r(filho.scale)])
		if filho is Sprite2D:
			var tex: Texture2D = filho.texture
			# Só o tamanho da região, porque a luz coada move a origem com o tempo.
			partes.append("tex=%s reg=%s/%s ofs=%s cent=%s filt=%d" % [
				("%dx%d" % [tex.get_width(), tex.get_height()]) if tex else "-",
				filho.region_enabled, _r(filho.region_rect.size),
				_r(filho.offset), filho.centered, filho.texture_filter])
			if tex is AtlasTexture:
				partes.append("atlas=%s" % _r(tex.region))
		if filho is CPUParticles2D:
			partes.append("qtd=%d vida=%s forma=%d ret=%s pontos=%d z=%d" % [
				filho.amount, _r(filho.lifetime), filho.emission_shape,
				_r(filho.emission_rect_extents), filho.emission_points.size(), filho.z_index])
		if filho is CanvasModulate:
			partes.append("cor=%s" % _r(filho.color))
		if filho is CollisionShape2D and filho.shape is RectangleShape2D:
			partes.append("forma=%s" % _r(filho.shape.size))
		if filho is TileMapLayer:
			var celulas := []
			for c in filho.get_used_cells():
				celulas.append([c, filho.get_cell_atlas_coords(c)])
			celulas.sort()
			partes.append("tiles=%d impressao=%s" % [celulas.size(),
				var_to_str(celulas).md5_text().substr(0, 12)])

		saida.append(" ".join(partes))
		# Dois níveis bastam para pegar sombra, sprite e colisão do jogador e de
		# cada entidade.
		if nivel < 2 and not (filho is TileMapLayer):
			_fotografar(filho, nivel + 1, saida)

func _concluir(linhas: Array):
	var texto := "\n".join(linhas) + "\n"
	if "--gravar" in OS.get_cmdline_user_args():
		var f := FileAccess.open(REFERENCIA, FileAccess.WRITE)
		f.store_string(texto)
		f.close()
		print("Referência da cena regravada: %d linhas." % linhas.size())
		quit(0)
		return

	var esperado := FileAccess.get_file_as_string(REFERENCIA).split("\n", false)
	var divergencias := 0
	for i in range(max(linhas.size(), esperado.size())):
		var a: String = esperado[i] if i < esperado.size() else "(nada)"
		var b: String = linhas[i] if i < linhas.size() else "(nada)"
		if a != b:
			divergencias += 1
			if divergencias <= 12:
				print("DIVERGE linha %d\n  esperado: %s\n  obtido:   %s" % [i + 1, a, b])
	if divergencias == 0:
		print("OK: cena idêntica à referência (%d linhas, %d salas)." % [linhas.size(), SALAS])
	else:
		print("FALHOU: %d linhas da cena divergem da referência." % divergencias)
	quit(0 if divergencias == 0 else 1)
