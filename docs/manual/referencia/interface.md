# Referência: interface/

> **Aviso.** O `main.gd` conduz o fluxo da partida: menu inicial, troca de sala,
> morte e vitória. Ele depende de várias esperas (`await`) e de duas travas
> (`_em_partida` e `_ocupado`), e uma mudança pequena ali quebra o jogo com
> facilidade. Se o seu interesse é estudar a geração procedural, o lugar é a
> pasta `pcg/`; aqui fica só quem pede as salas e mostra o resultado.

A pasta `interface/` guarda o script da cena principal e as camadas de tela que
ficam por cima do mundo: o painel do jogador, o minimapa, os três menus, o fundo
de mata e a vinheta. Nenhum desses scripts gera conteúdo. Todos são criados em
código pelo `main.gd` no `_ready()` e montam os próprios nós (rótulos, painéis,
texturas) sem cena `.tscn` própria. A ordem de desenho é dada pela camada de
cada `CanvasLayer`: fundo (-10), mundo, vinheta (1), HUD e minimapa (2), pausa
(7), opções (8), menu inicial (9) e a cortina de transição (10).

## main.gd (sem `class_name`, script do nó raiz de `main.tscn`)

É o topo da cadeia. Guarda o estado que atravessa as salas (o grafo da
masmorra, a sala atual, as já visitadas), cria todas as camadas de tela e
decide o que acontece em cada momento: abrir o menu, gerar uma masmorra, trocar
de sala com a cortina, tratar morte e vitória, pausar. Quem gera e desenha a
sala é o `GeradorMapa` (nó filho `$GeradorMapa`). Para começar a ler:
`_abertura()`, `iniciar_masmorra()`, `_carregar_sala()` e
`_on_saida_atravessada()`.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `quantidade_salas` (`@export`) | 14 | Número de salas pedido ao `GrafoSalas.gerar_layout_masmorra()` em cada masmorra nova. |
| `TEMPO_CORTINA` | 0.45 | Duração, em segundos, de cada fade da cortina (fechar ou abrir). |
| `PAUSA_CORTINA` | 0.25 | Tempo com a tela toda preta depois de fechar a cortina, antes de seguir. |

Os tempos dos recados de fim de partida estão escritos direto no código: 2,2 s
de espera após a vitória (`_concluir_masmorra`) e 1,5 s após a derrota
(`_on_jogador_morreu`).

| Função | O que faz | Chamada por |
|---|---|---|
| `_ready()` | Liga `saida_atravessada` do mapa, cria FundoParallax, DepuradorAStar, Vinheta, Hud, Minimapa, MenuPausa (com todos os sinais ligados) e MenuOpcoes, cria a cortina já fechada e espera `_abertura()`. | Godot (callback) |
| `_abertura()` | Marca que não há partida, esconde HUD e minimapa, cria o `MenuInicial`, liga os sinais dele e abre a cortina sobre o mundo vazio. | `_ready()`, `_voltar_ao_menu_inicial()` |
| `_on_menu_iniciar(observador)` | Define `mapa.modo_observador`, faz o menu sumir e o libera, fecha a cortina e chama `iniciar_masmorra()`. Ignora o pedido se houver transição em curso. | sinal `MenuInicial.iniciar` |
| `_esconder_hud(escondido)` | Esconde ou mostra juntos a Hud e o Minimapa. | `_abertura()`, `iniciar_masmorra()` |
| `_congelar_jogador(congelado)` | Liga ou desliga o `_physics_process` do jogador e de todos os nós do grupo `inimigos`, sem pausar a árvore (o fundo continua animado). | várias funções do próprio Main (troca de sala, pausa, opções, morte, vitória, regerar) |
| `iniciar_masmorra()` | Desmonta a masmorra anterior, gera um `GrafoSalas` novo com `quantidade_salas`, passa a profundidade máxima ao mapa, marca a sala 0 como visitada, carrega essa sala e solta o jogador. Espera a cortina fechada e termina com ela aberta. | `_on_menu_iniciar()`, `_concluir_masmorra()`, `_on_jogador_morreu()`, `_recomecar_no_outro_modo()`, `_nova_masmorra()` |
| `_encerrar_masmorra()` | Chama `GeradorMapa.encerrar_masmorra()` (que remove o mundo e o personagem), limpa as visitadas e a sala atual. Não mexe na cortina. | `iniciar_masmorra()`, `_voltar_ao_menu_inicial()` |
| `_carregar_sala(sala, entrando_por)` | Pede a sala ao `GeradorMapa.carregar_sala()`. No Modo Jogo, ou se a sala já foi gerada, espera a geração e depois abre a cortina. No Modo Observador com sala nova, abre a cortina logo e espera, quadro a quadro, até `esta_gerando()` virar falso. | `iniciar_masmorra()`, `_on_saida_atravessada()`, `_regerar_sala_atual()` |
| `_preparar_jogador()` | Deixa o jogador invencível no Modo Observador e liga `morreu` e `vida_mudou` do personagem recém-criado, se ainda não estiverem ligados. | `iniciar_masmorra()`, `_on_saida_atravessada()` |
| `_on_saida_atravessada(direcao)` | Com `"FIM"`, conclui a masmorra. Com uma direção, acha a sala vizinha no grafo, congela o jogador, fecha a cortina, troca `sala_atual`, carrega a sala entrando pela porta oposta (`GrafoSalas.PORTA_INVERSA`) e solta o jogador se a pausa não estiver aberta. | sinal `GeradorMapa.saida_atravessada` |
| `_concluir_masmorra()` | Congela, fecha a cortina, mostra o recado de vitória com salas percorridas e total, espera 2,2 s e gera outra masmorra no mesmo modo. | `_on_saida_atravessada()` |
| `_on_jogador_morreu()` | Congela, mostra o recado de derrota, espera 1,5 s, fecha a cortina e gera outra masmorra no mesmo modo. | sinal `morreu` do jogador |
| `_atualizar_hud()` | Repassa sala atual, número de visitadas e total à `Hud.atualizar_sala()` e ao `Minimapa.atualizar()`. | várias funções do Main; lambda ligada a `vida_mudou` do jogador |
| `_criar_cortina()` | Cria um `CanvasLayer` "Transicao" na camada 10 com um `ColorRect` preto transparente em tela cheia e devolve esse retângulo. | `_ready()` |
| `_tween_da_cortina()` | Cria um Tween que ignora a escala de tempo, para a cortina andar mesmo quando o Modo Observador deixa o tempo em zero. | `_fechar_cortina()`, `_abrir_cortina()` |
| `_fechar_cortina()` | Leva a opacidade da cortina a 1 em `TEMPO_CORTINA` e espera mais `PAUSA_CORTINA`. Não faz nada se ela já estiver fechada. | `_on_menu_iniciar()`, `_on_saida_atravessada()`, `_concluir_masmorra()`, `_on_jogador_morreu()`, `_recomecar_no_outro_modo()`, `_nova_masmorra()`, `_voltar_ao_menu_inicial()`, `_regerar_sala_atual()` |
| `_abrir_cortina()` | Leva a opacidade da cortina a 0 em `TEMPO_CORTINA`. Não faz nada se ela já estiver aberta. | `_abertura()`, `_carregar_sala()` |
| `_abrir_pausa()` | Se há partida e nada está gerando, congela o jogador e abre o `MenuPausa` com o resumo da sala e o modo atual. | `_unhandled_input()` (Esc), `_on_opcoes_fechado()` |
| `_retomar_de_pausa()` | Solta o jogador e atualiza HUD e minimapa. | sinal `MenuPausa.continuar_solicitado` |
| `_abrir_opcoes(veio_da_pausa)` | Guarda de onde o menu de opções foi aberto, congela o jogador e abre o `MenuOpcoes`. | sinais `MenuInicial.opcoes` e `MenuPausa.opcoes_solicitado` |
| `_on_opcoes_fechado()` | Volta para quem abriu as opções: reativa o menu inicial, reabre a pausa ou solta o jogador. | sinal `MenuOpcoes.fechado` |
| `_recomecar_no_outro_modo()` | Inverte `mapa.modo_observador`, fecha a cortina e gera uma masmorra nova. | sinal `MenuPausa.alternar_modo_solicitado` |
| `_nova_masmorra()` | Fecha a cortina e gera uma masmorra nova no mesmo modo. | sinal `MenuPausa.nova_masmorra_solicitada` |
| `_voltar_ao_menu_inicial()` | Fecha a cortina, desmonta a masmorra, limpa o recado, volta ao Modo Jogo e chama `_abertura()`. | sinal `MenuPausa.menu_inicial_solicitado` |
| `_regerar_sala_atual()` | Apaga os dados guardados da sala atual (mapa, inimigos, itens, armas) e a carrega de novo, com as mesmas saídas, forma e bioma e um sorteio novo. | sinal `MenuPausa.regerar_sala_solicitado`, `_unhandled_input()` (R) |
| `_unhandled_input(event)` | Durante a partida, sem menu aberto: Esc abre a pausa, F2 troca o modo do `DepuradorAStar` e mostra um aviso, R regera a sala. | Godot (callback) |

## hud.gd (`Hud`)

O painel do jogador no canto superior esquerdo (barra de vida, recargas de
golpe e esquiva, linha da sala, contadores, arma e melhorias), a barra do chefe
no topo, os recados de vitória e derrota no meio e a linha de controles no
rodapé. O Main só chama `atualizar_sala()` na troca de sala; o resto é lido do
jogador e dos grupos `inimigos`, `itens` e `armas` por relógio, em `_process()`.
Comece por `_montar()` para ver onde cada peça fica.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `BARRA_ESCALA` | 3.0 | Ampliação da arte da barra de vida (`arte/barra_vazia.png`). |
| `TRILHO` | `Rect2(3, 2, 55, 8)` | Área interna da arte onde o preenchimento da vida é desenhado, em pixels da textura. Só mude se trocar a arte. |
| `BARRA_TAM` | `Vector2(61, 12)` | Tamanho da textura da barra. Só mude se trocar a arte. |
| `COR_TEXTO`, `COR_TEXTO_FRACO`, `COR_DESTAQUE` | tons de branco, cinza esverdeado e dourado | Cores dos textos. `COR_DESTAQUE` também é usada pelo Main no recado de vitória. |
| `COR_VIDA_CHEIA`, `COR_VIDA_BAIXA` | `#4aa356`, `#c41a2f` | Extremos da cor da barra de vida, misturados pela proporção de vida. `COR_VIDA_BAIXA` é a cor do recado de derrota. |
| `MARGEM_PAINEL` | 12.0 | Distância do painel às bordas da tela. |
| `LARGURA_PAINEL` | 268.0 | Largura do painel do jogador. |
| `LARGURA_BARRA_CHEFE` | 380.0 | Largura da barra do chefe. |
| `LARGURA_RECARGA`, `ALTURA_RECARGA` | 114.0, 5.0 | Tamanho das barrinhas de recarga de golpe e esquiva. |
| `INTERVALO_MEDIDORES` | 0.08 | Segundos entre atualizações dos textos e contadores. As barras de recarga são atualizadas todo quadro. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(mapa)` | Guarda o `GeradorMapa`, põe o nó na camada 2 e monta o painel. | `Hud.new()` em `main.gd` (`_ready`) |
| `_process(delta)` | Esconde o painel e a ajuda enquanto o Modo Observador está gerando, atualiza as barras de recarga e, a cada `INTERVALO_MEDIDORES`, chama `atualizar_medidores()`. | Godot (callback) |
| `esconder(escondido)` | Mostra ou esconde a camada inteira. | `main._esconder_hud()` |
| `anunciar(texto, cor)` | Escreve um recado grande no meio da tela, na cor dada. Texto vazio esconde o recado. | `main._concluir_masmorra()`, `main._on_jogador_morreu()` |
| `limpar_anuncio()` | Esconde o recado do meio da tela. | `main.iniciar_masmorra()`, `main._voltar_ao_menu_inicial()` |
| `atualizar_sala(sala, visitadas, total)` | Escreve a linha da sala: "CLAREIRA FINAL" na sala final ou "SALA x / y  PROF. n", com a marca `[OBS]` no Modo Observador, e atualiza os medidores em seguida. | `main._atualizar_hud()` |
| `_atualizar_barras_recarga()` | Lê `progresso_recarga_ataque()` e `progresso_recarga_esquiva()` do jogador, ajusta a largura das barras e as acende quando a recarga está completa. | `_process()` |
| `atualizar_medidores()` | Atualiza barra e texto de vida ("INVENCÍVEL" no Observador), conta inimigos, itens e armas nos grupos, mostra arma equipada com dano, alcance e cadência, lista os bônus (VIG, VEL, DAN) e mostra a barra do chefe com o nome tirado de `Perfis.CHEFES` quando há um chefe vivo. | `_process()`, `atualizar_sala()` |
| `_montar()` | Cria o painel do jogador, a moldura e o preenchimento da vida, os indicadores de recarga, os rótulos, a barra do chefe, o rótulo de recado e a linha de controles do rodapé. | `_init()` |
| `_criar_indicador_recarga(pai, pos, texto, cor)` | Cria um rótulo pequeno, um trilho escuro e a barra colorida dentro dele; devolve a barra para ser redimensionada depois. | `_montar()` |
| `_estilo_painel()` | Devolve um `StyleBoxFlat` escuro e translúcido, com borda fina e cantos arredondados. | `_montar()` |
| `_rotulo(tamanho, cor)` | Cria um `Label` com a fonte BoldPixels, tamanho, cor e sombra, que ignora o mouse. | `_montar()`, `_criar_indicador_recarga()` |

## minimapa.gd (`Minimapa`)

Desenha o grafo da masmorra no canto superior direito: cada sala é um
retângulo na sua posição do grafo, com a forma real e a cor do bioma, e as
linhas são as passagens. No Modo Jogo há névoa (visitadas inteiras, vizinhas só
em contorno, o resto oculto); no Modo Observador tudo aparece, com a
profundidade de cada sala escrita em cima. O desenho acontece em `_desenhar()`,
ligada ao sinal `draw` de um `Control` interno. A tecla M liga e desliga.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `LARGURA_MAX`, `ALTURA_MAX` | 200.0, 170.0 | Espaço máximo, em pixels, que o grafo pode ocupar. |
| `CELULA_MAX` | 30.0 | Lado máximo de uma célula do grafo; impede salas enormes em masmorras pequenas. |
| `PREENCHIMENTO` | 0.80 | Fração da célula ocupada pela sala; o resto é o vão por onde passa a linha. |
| `MARGEM` | 12.0 | Distância do painel às bordas da tela. |
| `ACOLCHOAMENTO` | 10.0 | Espaço interno entre a borda do painel e o desenho. |
| `ALTURA_LEGENDA`, `ALTURA_TOPO` | 18.0, 16.0 | Altura reservada para a legenda (bioma e forma) e para o cabeçalho. |
| `INTERVALO` | 0.1 | Segundos entre redesenhos (para o ponto do jogador se mexer). |
| `CORES_BIOMA` | um `Color` por bioma | Cor de cada bioma no minimapa. Ao criar um bioma novo em `pcg/biomas.gd`, acrescente a cor aqui, senão a sala sai cinza. |
| `COR_LINHA`, `COR_CONTORNO_CONHECIDA`, `COR_ATUAL`, `COR_JOGADOR`, `COR_FINAL`, `COR_TEXTO` | vários | Cores das passagens, das salas vistas só em contorno, do contorno da sala atual, do ponto do jogador, da marca da sala final e dos textos. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(mapa)` | Guarda o `GeradorMapa`, põe o nó na camada 2, carrega a fonte e monta o painel. | `Minimapa.new()` em `main.gd` (`_ready`) |
| `atualizar(grafo, atual, visitadas)` | Recebe o grafo, a sala atual e as visitadas, recalcula o enquadramento, reescreve legenda e cabeçalho e pede redesenho. | `main._atualizar_hud()` |
| `esconder(escondido)` | Esconde o painel por ordem do Main; ele só aparece se não estiver escondido e estiver ligado pela tecla M. | `main._esconder_hud()` |
| `_process(delta)` | A cada `INTERVALO` segundos pede redesenho, para o ponto do jogador acompanhar o movimento. | Godot (callback) |
| `_unhandled_input(evento)` | A tecla M liga e desliga o minimapa. | Godot (callback) |
| `_montar()` | Cria o painel ancorado no canto superior direito, o cabeçalho, o `Control` de desenho (ligado ao sinal `draw`) e a legenda. | `_init()` |
| `_enquadrar()` | Calcula o retângulo que contém as salas conhecidas, o tamanho da célula (limitado por `CELULA_MAX` e pelo espaço máximo) e redimensiona painel, desenho, cabeçalho e legenda. O minimapa começa ampliado e se afasta conforme a exploração. | `atualizar()` |
| `_escrever_legenda()` | Escreve bioma e forma da sala atual na cor do bioma e o cabeçalho: "GRAFO (n SALAS · PROF. MÁX m)" no Observador ou "MAPA (visitadas/total)" no Modo Jogo. | `atualizar()` |
| `_desenhar()` | Desenha as passagens (só leste e sul de cada sala, para não repetir), as salas (cheias se visitadas ou no Observador, em contorno se só vizinhas), a marca da sala inicial, a da sala final, os números de profundidade no Observador e, por cima, o contorno da sala atual e o ponto do jogador na posição proporcional dentro da sala. | sinal `draw` do `Control` de desenho |
| `_conhecidas()` | Devolve um dicionário com os ids das salas visitadas e das vizinhas delas; no Observador, todas. | `_enquadrar()`, `_desenhar()` |
| `_centro(s)` | Converte a coordenada de grade da sala no centro da célula, em pixels do desenho. | `_desenhar()`, `_retangulo()` |
| `_retangulo(s)` | Devolve o retângulo da sala, com a proporção da grade do mapa (largura por altura) e o `PREENCHIMENTO` da célula. | `_desenhar()` |
| `_faixas(r, forma)` | Divide o retângulo em três faixas (topo, meio, base), encurtando as pontas dos cantos cortados pela forma (`Formas.CANTOS_CORTADOS`). Devolve um retângulo só para salas retangulares. | `_desenhar()` |
| `_desenhar_marcador_final(r)` | Desenha um losango vermelho com contorno escuro no centro da sala final. | `_desenhar()` |

## menu_inicial.gd (`MenuInicial`)

A tela de abertura, criada pelo Main em `_abertura()` sobre o mundo vazio
(só a mata do fundo aparece). Oferece começar no Modo Jogo, começar no Modo
Observador, abrir as opções de tela ou sair, e só emite sinais; quem gera a
masmorra é o Main. Fica na camada 9, abaixo da cortina. Aceita teclado (W/S,
setas, Enter, Espaço) e mouse.

**Sinais:**
- `iniciar(observador)`: quando o jogador confirma "COMEÇAR" (`false`) ou "MODO OBSERVADOR" (`true`).
- `opcoes`: quando confirma "OPÇÕES DE TELA"; o menu se esconde antes de emitir.
- `sair`: quando confirma "SAIR".

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `TITULO`, `SUBTITULO` | "CLAREIRA", "geração procedural de cenários" | Textos do topo da tela. |
| `COR_TITULO`, `COR_ITEM`, `COR_ITEM_FRACO` | dourado, branco esverdeado, cinza | Cores do título e do item escolhido, dos itens e do subtítulo e dica. |
| `COR_VEU` | preto esverdeado, alfa 0.62 | Véu escuro por cima do fundo. |
| `FLUTUA_PX`, `FLUTUA_S` | 5.0, 2.6 | Amplitude (pixels) e período (segundos) do balanço do título. |
| `OPCOES` | quatro itens | Texto e ação de cada item do menu. A ação é tratada em `_confirmar()`; um item novo precisa de um caso novo lá. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_ready()` | Põe o menu na camada 9, monta a tela e faz o nó responder mesmo com a árvore pausada. | Godot (callback) |
| `_rotulo(tamanho, cor)` | Cria um `Label` centralizado com a fonte BoldPixels, cor e sombra. | `_montar()` |
| `_montar()` | Cria o `Control` raiz (usado nos fades), o véu, título, subtítulo, um rótulo clicável por item de `OPCOES` e a dica do rodapé, e pinta a seleção. | `_ready()` |
| `_pintar()` | Marca o item escolhido com `> <`, cor dourada e fonte maior; os outros ficam normais. | `_montar()`, `_on_item_hover()`, `_on_item_gui_input()`, `reativar()`, `_input()` |
| `_on_item_hover(indice)` | Move a seleção para o item sob o mouse. | sinal `mouse_entered` de cada item |
| `_on_item_gui_input(evento, indice)` | No clique esquerdo, seleciona o item e confirma. | sinal `gui_input` de cada item |
| `_process(delta)` | Enquanto ativo, balança o título e faz a dica do rodapé pulsar. | Godot (callback) |
| `abrir()` | Mostra o menu, ativa a entrada e faz um fade de 0,5 s. | `main._abertura()` |
| `reativar()` | Mostra e ativa o menu de novo, sem fade, depois de fechar as opções. | `main._on_opcoes_fechado()` |
| `fechar()` | Desativa a entrada, faz um fade de saída de 0,35 s e esconde o menu. Pode ser esperada com `await`. | `main._on_menu_iniciar()` |
| `_input(evento)` | W/S ou setas mudam a seleção; Enter, Enter do teclado numérico ou Espaço confirmam. | Godot (callback) |
| `_confirmar()` | Desativa o menu e emite o sinal da ação escolhida (`iniciar`, `opcoes` ou `sair`). | `_on_item_gui_input()`, `_input()` |

## menu_pausa.gd (`MenuPausa`)

O menu aberto com Esc durante a partida. Mostra um resumo da sala atual
(posição, profundidade, bioma, forma) e lista sete ações. Como o menu inicial,
só emite sinais; o Main executa cada ação. Fica na camada 7 e funciona com a
árvore pausada.

**Sinais:**
- `continuar_solicitado()`: ao escolher "CONTINUAR PARTIDA" ou apertar Esc.
- `alternar_modo_solicitado()`: ao escolher encerrar e recomeçar no outro modo.
- `opcoes_solicitado()`: ao escolher "OPÇÕES DE TELA".
- `regerar_sala_solicitado()`: ao escolher "REGERAR SALA ATUAL".
- `nova_masmorra_solicitada()`: ao escolher "GERAR NOVA MASMORRA".
- `menu_inicial_solicitado()`: ao escolher voltar à tela inicial.
- `sair_solicitado()`: ao escolher "SAIR DO JOGO".

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `COR_TITULO`, `COR_ITEM`, `COR_FRACO` | dourado, branco, cinza | Cores do título e item escolhido, dos itens e do resumo e dica. |
| `COR_VEU` | preto esverdeado, alfa 0.72 | Véu escuro por cima do jogo. |
| `ACOES` | sete ações | Ordem dos itens do menu. Cada ação precisa de um texto em `_texto_acao()`, de um caso em `_confirmar()` e de um sinal ligado no Main. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_ready()` | Põe o menu na camada 7, faz o nó responder com a árvore pausada, carrega a fonte, monta e esconde. | Godot (callback) |
| `esta_aberto()` | Diz se o menu está aberto. | `main._on_saida_atravessada()`, `main._unhandled_input()` |
| `abrir(sala, visitadas, total, modo_obs)` | Guarda o modo atual, volta a seleção para o primeiro item, escreve o resumo da sala, pinta os itens e faz um fade de 0,15 s. | `main._abrir_pausa()` |
| `fechar()` | Esconde o menu. Não emite sinal. | `_input()` (Esc), `_confirmar()` |
| `_montar()` | Cria o véu, o cartão central, o título "PAUSA", o rótulo de resumo, um rótulo clicável por ação e a dica do rodapé. | `_ready()` |
| `_texto_acao(acao)` | Devolve o texto de cada ação; o de `alternar_modo` muda conforme o modo atual. | `_pintar()` |
| `_pintar()` | Marca o item escolhido com `> <`, cor dourada e fonte maior. | `abrir()`, `_on_item_hover()`, `_input()` |
| `_on_item_hover(indice)` | Move a seleção para o item sob o mouse. | sinal `mouse_entered` de cada item |
| `_on_item_gui_input(evento, indice)` | No clique esquerdo, seleciona o item e confirma. | sinal `gui_input` de cada item |
| `_input(evento)` | W/S ou setas mudam a seleção, Enter ou Espaço confirmam, Esc fecha e emite `continuar_solicitado`. | Godot (callback) |
| `_confirmar()` | Fecha o menu e emite o sinal da ação escolhida. | `_on_item_gui_input()`, `_input()` |
| `_criar_label(tamanho, cor)` | Cria um `Label` centralizado (nos dois eixos) com a fonte BoldPixels, cor e sombra. | `_montar()` |

## menu_opcoes.gd (`MenuOpcoes`)

Opções de vídeo aplicadas na hora: modo de exibição, resolução, proporção de
escala e VSync. Cada mudança é aplicada e gravada em `user://opcoes_video.cfg`,
lida de novo ao abrir o jogo. Também trata o F11, que alterna tela cheia em
qualquer tela. É criado pelo Main na camada 8 e aberto pelo menu inicial ou
pela pausa. Em modo headless (testes automatizados) não mexe na janela. Comece
por `aplicar_configuracoes()`.

**Sinais:** `fechado()`: quando o menu é fechado (Esc, item "VOLTAR" ou clique nele).

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `ARQUIVO_CONFIG` | `"user://opcoes_video.cfg"` | Onde as preferências de vídeo são gravadas. |
| `COR_TITULO`, `COR_TEXTO`, `COR_FRACO`, `COR_VALOR`, `COR_VEU` | vários | Cores do título e foco, dos nomes, dos textos fracos, dos valores e do véu. |
| `MODOS_TELA` | quatro modos | Id, nome e descrição de cada modo. Os índices 2 e 3 são tratados como tela cheia em `alternar_tela_cheia_rapido()` e `_atualizar_visual()`. |
| `RESOLUCOES` | de 1152x648 a 3840x2160 | Resoluções oferecidas para os modos em janela. O índice 0 é o padrão. |
| `ESCALAS` | Expandir, Manter 16:9 | Proporção do conteúdo (`content_scale_aspect`). |
| `VSYNC_OPCOES` | Ligado, Desligado | Modos de VSync. |
| `ITENS_MENU` | sete itens | Ordem das linhas do menu; cada chave tem caso em `_atualizar_visual()`, `_explicacao_do_item()` e, quando é ação, em `_executar_selecao()`. |

A resolução base do conteúdo (1152x648) está escrita direto em
`aplicar_configuracoes()`.

| Função | O que faz | Chamada por |
|---|---|---|
| `_ready()` | Põe o menu na camada 8, faz o nó responder com a árvore pausada, carrega a fonte, monta, esconde e carrega as preferências gravadas. | Godot (callback) |
| `esta_aberto()` | Diz se o menu está aberto. | `main._unhandled_input()` |
| `abrir()` | Mostra o menu, atualiza os valores e faz um fade de 0,16 s. | `main._abrir_opcoes()` |
| `fechar()` | Esconde o menu e emite `fechado`. | `_executar_selecao()`, `_input()` (Esc) |
| `alternar_tela_cheia_rapido()` | Alterna entre tela cheia sem bordas e modo janela, aplica, grava e redesenha o menu se aberto. | `_input()` (F11) |
| `aplicar_configuracoes()` | Ajusta o modo de escala da janela (base 1152x648 e proporção escolhida), o VSync e o modo de exibição; nos modos em janela define o tamanho e centraliza. Não faz nada em headless. | `alternar_tela_cheia_rapido()`, `_carregar_preferencias()`, `restaurar_padroes()`, `_alterar_valor()`, `_executar_selecao()` |
| `_centralizar_janela(tam_janela)` | Centraliza a janela no monitor atual; se ela for do tamanho do monitor ou maior, vai para o canto superior esquerdo. | `aplicar_configuracoes()` |
| `_salvar_preferencias()` | Grava os quatro índices escolhidos em `ARQUIVO_CONFIG`. | `alternar_tela_cheia_rapido()`, `restaurar_padroes()`, `_alterar_valor()`, `_executar_selecao()` |
| `_carregar_preferencias()` | Lê os índices de `ARQUIVO_CONFIG`, limita cada um ao tamanho da sua lista e aplica. Sem arquivo, ou em headless, não faz nada. | `_ready()` |
| `restaurar_padroes()` | Volta tudo ao índice 0 (janela, 1152x648, Expandir, VSync ligado), aplica, grava e redesenha. | `_executar_selecao()` |
| `_montar()` | Cria o véu, o cartão, o título, a linha de status, uma linha clicável por item com nome e valor, a caixa de explicação e o rodapé de teclas. | `_ready()` |
| `_atualizar_visual()` | Mostra o tamanho atual da janela, destaca a linha focada e escreve nome e valor de cada item; a resolução fica apagada nos modos de tela cheia. Atualiza a explicação do item focado. | `abrir()`, `alternar_tela_cheia_rapido()`, `restaurar_padroes()`, `_alterar_valor()`, `_executar_selecao()`, `_on_linha_hover()`, `_input()` |
| `_explicacao_do_item(chave)` | Devolve o texto explicativo do item focado (a descrição da opção escolhida, ou um texto fixo para resolução e ações). | `_atualizar_visual()` |
| `_alterar_valor(delta)` | Avança ou volta, em ciclo, o valor do item focado; depois aplica, grava e redesenha. Itens de ação são ignorados. | `_executar_selecao()`, `_on_linha_gui_input()`, `_input()` |
| `_executar_selecao()` | Em itens de valor, avança uma opção; em "aplicar", aplica e grava; em "padrão", restaura; em "voltar", fecha. | `_on_linha_gui_input()`, `_input()` |
| `_on_linha_hover(indice)` | Move o foco para a linha sob o mouse. | sinal `mouse_entered` de cada linha |
| `_on_linha_gui_input(evento, indice)` | Clique esquerdo executa a linha; clique direito volta o valor uma opção. | sinal `gui_input` de cada linha |
| `_input(evento)` | F11 alterna tela cheia sempre, mesmo com o menu fechado. Com o menu aberto: W/S ou setas mudam o foco, A/D ou setas laterais mudam o valor, Enter ou Espaço executam, Esc fecha. | Godot (callback) |
| `_criar_label(tamanho, cor)` | Cria um `Label` com a fonte BoldPixels, cor e sombra, que ignora o mouse. | `_montar()` |

## fundo_parallax.gd (`FundoParallax`)

A mata escura que aparece fora da sala. São três camadas de folhagem geradas
em código, cada uma deslizando a uma fração diferente do movimento do jogador,
o que dá a sensação de profundidade. Fica na camada -10, atrás do mundo. Criado
pelo Main com o `GeradorMapa`, de onde lê a posição do jogador.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `CAMADAS` | três dicionários | Para cada camada: `escala` (fração do movimento do jogador que ela acompanha: 0.10, 0.26, 0.48), `lado` (tamanho do ladrilho, 256), `manchas` (número de copas: 24, 20, 16), `raio` (tamanho das copas: 78, 54, 36), `deriva` (deslize horizontal constante, em px/s: 2, 5, 9) e `cor`. As cores são escuras de propósito, para a clareira ser o único lugar claro. |
| `COR_FUNDO` | quase preto | Cor atrás de todas as camadas. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(mapa)` | Guarda o `GeradorMapa`, põe o nó na camada -10, cria o fundo liso e uma `TextureRect` ladrilhada por camada, com a textura gerada por `_textura_folhagem()`. | `FundoParallax.new()` em `main.gd` (`_ready`) |
| `_process(delta)` | A cada quadro, posiciona cada camada pelo deslocamento `-posição do jogador * escala` mais a deriva no tempo, usando `fposmod` para manter o deslocamento dentro de um ladrilho. Sem jogador, usa a origem. | Godot (callback) |
| `_textura_folhagem(lado, manchas, raio, cor)` | Gera uma imagem quadrada com manchas elípticas de opacidade decrescente do centro para a borda, com semente fixa por camada. Grava cada pixel com `fposmod`, então a textura ladrilha sem emenda. Devolve uma `ImageTexture`. | `_init()` |

## vinheta.gd (`Vinheta`)

Escurece as quinas da tela para o olho cair no centro, onde está o jogador.
É fixa na tela, diferente da sombra das bordas do `Ambiente`, que pertence ao
mundo. Fica na camada 1, acima do mundo e abaixo da HUD.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `ALFA` | 0.52 | Intensidade máxima do escurecimento. |
| `COR` | quase preto esverdeado | Cor do escurecimento. |
| `INICIO` | 0.62 | Distância do centro, em fração do raio da tela, onde o escurecimento começa. Abaixo de uns 0,55 a vinheta invade a área jogável. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_init()` | Põe o nó na camada 1 e cria uma `TextureRect` de tela cheia com a textura esticada (vira uma elipse em 16:9), tingida por `COR` e `ALFA`, que não bloqueia o mouse. | `Vinheta.new()` em `main.gd` (`_ready`) |
| `_textura()` | Gera uma imagem 128x128 transparente até `INICIO` e cada vez mais opaca em direção às quinas (curva com expoente 1,9). | `_init()` |
