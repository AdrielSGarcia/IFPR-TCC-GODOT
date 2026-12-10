# Referência: mundo/

A pasta `mundo/` transforma o que a geração procedural decidiu em `pcg/` em coisas na tela: tiles, árvores, lagos, saídas, inimigos, partículas e efeitos. Ela não decide conteúdo. O `GeradorMapa` é o nó da cena que coordena tudo e reparte o trabalho entre módulos auxiliares (`Autotile`, `Decoracoes`, `Ambiente`, `EntidadesDaSala`, `ModoObservador`). `Efeitos` é um autoload usado pelo jogo inteiro, e `DepuradorAStar` é uma sobreposição de depuração que o `Main` cria.

## gerador_mapa.gd (`GeradorMapa`)

É o nó `Node2D` que monta a sala na tela. O `Main` chama `carregar_sala()`, que pede o mapa ao `PCGCore` (ou ao `ModoObservador`, se o modo didático estiver ligado), e depois `_desenhar_sala()` aciona os módulos na ordem certa. Ficam neste arquivo as saídas, o posicionamento do jogador e as paredes invisíveis da borda. O comentário do topo traz a pilha de camadas (`z_index`) que todos os scripts de `mundo/` seguem; leia antes de mexer na ordem de desenho.

**Sinais:** `saida_atravessada(direcao)`: emitido quando o jogador atravessa uma saída, com o lado da sala (`"N"`, `"S"`, `"E"`, `"W"`) ou `"FIM"` na saída final. O `Main` o ouve e consulta o `GrafoSalas` para saber qual sala vem depois.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `width` | 40 | Largura da sala em tiles. |
| `height` | 25 | Altura da sala em tiles. |
| `player_scene`, `cena_inimigo`, `cena_item_cura` | (cenas) | Cenas instanciadas para jogador, inimigos e frascos. Sem elas, nada disso nasce. |
| `inimigos_na_sala_inicial` | 0 | Inimigos na sala de profundidade 0. |
| `inimigos_por_profundidade` | 1 | Inimigos a mais por sala de distância da entrada. |
| `inimigos_maximo` | 5 | Teto de inimigos por sala. |
| `itens_por_sala` | 1 | Frascos de cura por sala que tenha inimigos. |
| `armas_por_sala` | 1 | Armas no chão por sala. |
| `profundidade_minima_de_arma` | 1 | A partir de que profundidade aparecem armas. |
| `modo_observador` | false | Liga o Modo Observador (a ferramenta didática). |
| `velocidade_observador` | 0.4 | Intervalo, em segundos, entre dois passos do observador. |
| `iniciar_pausado` | true | O observador começa pausado. |
| `OFFSET_ENTRADA` | 3 tiles para dentro | Quanto o jogador nasce afastado do vão da saída por onde entrou. |
| `ESCALA_LUZ_FINAL` | 2.4 | Tamanho da luz da saída final. |
| `RAIO_SAIDA_FINAL` | 22.0 | Raio, em pixels, da área de travessia da saída final. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_ready()` | Cria os quatro módulos auxiliares (`Decoracoes`, `Ambiente`, `EntidadesDaSala`, `ModoObservador`), passando o próprio nó para eles. | Godot (callback) |
| `carregar_sala(sala, entrando_por)` | Ponto de entrada. Guarda forma e bioma da sala, gera o mapa se `sala.dados_mapa` estiver vazio (pelo `PCGCore` ou pelo observador), desenha a sala e, no observador, explica salas sem entidades e encerra a observação. Ignora a chamada se uma observação já estiver em curso. | `Main._carregar_sala()`, `testes/caracterizacao_cena.gd` |
| `_vazia(plano)` | Devolve verdadeiro se o plano de entidades for `null` ou vazio. | `GeradorMapa.carregar_sala()` |
| `encerrar_masmorra()` | Desmonta tudo: HUD do observador, ocupantes, decorações, paredes, tiles, ambiente e o próprio jogador (que guarda arma e vida da corrida). Zera matriz e grafos A*. | `Main._encerrar_masmorra()` |
| `remover_ocupantes()` | Remove inimigos, itens, armas e saídas, deixando o terreno. | `GeradorMapa.encerrar_masmorra()`, `Main._carregar_sala()` |
| `esta_gerando()` | Diz se o Modo Observador está exibindo uma geração. | `Main._carregar_sala()`, `Main._on_saida_atravessada()`, `Main._abrir_pausa()`, `Main._regerar_sala_atual()`, `HUD._process()`, `HUD.atualizar_medidores()` |
| `_desenhar_sala(sala, entrando_por)` | Reconstrói a `MatrizSala` a partir dos dados salvos, monta os dois grafos A* (terrestre e livre), desenha o mapa, aplica o clima, posiciona o jogador, cria saídas e paredes e instancia inimigos, itens e armas, nessa ordem. | `GeradorMapa.carregar_sala()` |
| `obter_astar(ignora_agua)` | Devolve o grafo A* livre (água sem penalidade) ou o terrestre. | `Inimigo._calcular_rumo_inteligente()`, `ModoObservador.narrar_inimigo()` |
| `esta_em_agua(pos_local)` | Diz se um ponto, em coordenadas da sala, cai numa célula de `MATO` fora da borda e fora dos recortes da forma, isto é, dentro de um lago. | `Jogador.esta_na_agua()`, `Inimigo.esta_na_agua()` |
| `draw_map_on_screen(grid, grid_topo)` | Pinta os tiles com o `Autotile`, recria as decorações e garante o ambiente. Funciona também com mapas parciais. | `GeradorMapa._desenhar_sala()`, `ModoObservador.observar()`, `ModoObservador._desenhar_estado_do_ponteiro()` |
| `_unhandled_input(evento)` | Repassa teclas ao Modo Observador. | Godot (callback) |
| `quantidade_de_inimigos(sala)` | Calcula quantos inimigos a sala recebe: `inimigos_na_sala_inicial` na profundidade 0, senão `profundidade * inimigos_por_profundidade` limitado por `inimigos_maximo`. | `EntidadesDaSala.instanciar_inimigos()`, `EntidadesDaSala.instanciar_itens()`, `ModoObservador.explicar_sala_sem_entidades()` |
| `quantidade_de_armas(sala)` | Devolve `armas_por_sala`, ou 0 antes de `profundidade_minima_de_arma`. | `EntidadesDaSala.instanciar_armas()`, `ModoObservador.explicar_sala_sem_entidades()` |
| `tile_de_entrada(sala, entrando_por)` | Tile por onde o jogador chega: a porta mais `OFFSET_ENTRADA`, ou a posição atual do jogador, ou o centro da sala. Serve de referência para as distâncias mínimas das entidades. | `EntidadesDaSala.instanciar_inimigos()`, `instanciar_itens()`, `instanciar_armas()` |
| `_instanciar_saidas(sala)` | Apaga as saídas antigas e cria um nó `Saida` em cada porta aberta, ligado a `_on_saida_atravessada`. Na sala final, cria também a saída final. | `GeradorMapa._desenhar_sala()` |
| `_instanciar_saida_final(sala)` | Cria a saída `"FIM"` no tile livre mais próximo do centro, com luz maior e trancada até a sala ficar sem inimigos (`exige_sala_limpa`). | `GeradorMapa._instanciar_saidas()` |
| `_on_saida_atravessada(direcao)` | Reemite o sinal da saída como `saida_atravessada`. | sinal `Saida.atravessada` |
| `_posicionar_jogador(sala, entrando_por)` | Cria o jogador na primeira vez e o coloca perto da porta de entrada (ou num piso aleatório na primeira sala), zerando velocidade e esquiva. | `GeradorMapa._desenhar_sala()` |
| `_tile_caminhavel_corredor(pos, grid, grid_topo)` | Verdadeiro se o tile está dentro da borda, tem chão `TERRA` (rejeita os valores 1 e 2) e por cima está vazio, reservado (-2) ou com folhas (15, 16). O comentário chama 1 de "fora da forma", mas na `MatrizSala` 1 é `GRAMA`. | `GeradorMapa._posicionar_jogador()` |
| `_piso_aleatorio(grid, grid_topo)` | Sorteia um tile de `TERRA` livre; sem nenhum, devolve o centro. | `GeradorMapa._posicionar_jogador()` |
| `_tile_livre(pos, grid, grid_topo)` | Verdadeiro se o tile está no mapa, não é `MATO` e por cima está vazio ou com folhas (aqui a área reservada -2 conta como ocupada). | `GeradorMapa._piso_aleatorio()`, `GeradorMapa._tile_livre_proximo()` |
| `_tile_livre_proximo(alvo, grid, grid_topo, porta_evitar)` | Busca em largura a partir do alvo até achar um tile livre a pelo menos 2 tiles (Manhattan) da porta. Sem alternativa, devolve o próprio alvo. | `GeradorMapa._instanciar_saida_final()`, `GeradorMapa._posicionar_jogador()` |
| `criar_bordas_fisicas(sala)` | Troca o `StaticBody2D` "WorldBorder" por um novo, com quatro paredes de 20 px por fora do mapa (com vão nas portas) e colisores sobre os recortes das formas L, T e cruz. | `GeradorMapa._desenhar_sala()` |
| `_parede_horizontal(corpo, rect, pos_porta, ts, vao)` | Cria uma parede horizontal inteira, ou duas metades deixando um vão do tamanho de um tile centrado na porta. | `GeradorMapa.criar_bordas_fisicas()` |
| `_parede_vertical(corpo, rect, pos_porta, ts, vao)` | O mesmo que a anterior, para as paredes leste e oeste. | `GeradorMapa.criar_bordas_fisicas()` |
| `_criar_colisor(corpo, rect)` | Acrescenta ao corpo um `CollisionShape2D` retangular; ignora retângulos com lado menor que meio pixel. | `GeradorMapa.criar_bordas_fisicas()`, `_parede_horizontal()`, `_parede_vertical()` |

## autotile.gd (`Autotile`)

Pinta as três camadas de tiles (`LayerBase`, `LayerBorda`, `LayerTopo`) a partir das matrizes da sala. Todas as funções são estáticas e o ponto de entrada é `desenhar()`. A parte didática é `mascara_blob()`: cada vizinho de grama soma um bit (N=1, L=2, S=4, O=8, cantos 16 a 128), e o número resultante indexa direto a tabela `TRANSICAO`, que escolhe uma das 47 peças de transição entre terra e grama.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `GRAMA_X0`, `GRAMA_LARG`, `GRAMA_LINHA` | 24, 7, 4 | Faixa do tileset usada para variar a grama. |
| `TILE_MATO` | (4, 2) | Peça de mato denso. Hoje não é usada pelo desenho. |
| `TRANSICAO` | 47 entradas | Peça do tileset para cada máscara de bits. |
| `DETALHES` | 24 peças | Flores e tufos sorteados por posição na camada de topo. |
| `BORDA_ILHA_*` | (13..15, 12..14) | Peças de borda de platô usadas no contorno dos recortes da forma. |

| Função | O que faz | Chamada por |
|---|---|---|
| `desenhar(base, borda, topo, grid, grid_topo, w, h, forma)` | Limpa as camadas e pinta em três passadas: chão (terra ou grama, com borda de platô junto aos recortes), transição terra/grama pela máscara de bits, e detalhes rasos onde `grid_topo` vale 15 ou 16. Células fora da forma ficam sem tile. | `GeradorMapa.draw_map_on_screen()` |
| `fora_da_sala(x, y, grid, w, h, cortes)` | Verdadeiro se a célula está fora do mapa ou dentro de um recorte da forma. Células de `TERRA` contam sempre como dentro, para as trilhas das saídas atravessarem o recorte. | `Autotile.desenhar()`, `Autotile._tile_borda_ou_padrao()` |
| `_tile_borda_ou_padrao(x, y, grid, w, h, cortes, padrao)` | Olha os quatro vizinhos e devolve a peça de borda de platô (quina ou lado) se algum estiver fora da sala; senão, a peça padrão recebida. | `Autotile.desenhar()` |
| `mascara_blob(x, y, grid, w, h)` | Calcula a máscara de 8 bits da célula. Os lados sempre contam; um canto só conta se os dois lados vizinhos a ele forem terra. O resultado é um dos 47 índices de `TRANSICAO`. | `Autotile.desenhar()` |
| `e_grama(gx, gy, grid, w, h)` | Verdadeiro se a célula é `GRAMA` ou `MATO`. Coordenadas fora do mapa usam a célula da borda mais próxima. | `Autotile.desenhar()`, `Autotile.mascara_blob()` |
| `tile_grama(x, y)` | Escolhe a peça de grama pela posição (`x + 3y` módulo 7), para variar sem formar listras. | `Autotile.desenhar()` |
| `tile_detalhe(x, y)` | Escolhe uma flor ou tufo de `DETALHES` por um hash da posição; a mesma célula sempre recebe a mesma peça. | `Autotile.desenhar()` |

## decoracoes.gd (`Decoracoes`)

Cria um nó para cada árvore, arbusto ou pedra que o `Terreno` marcou na matriz de topo, com sprite, uma colisão pequena só na base e uma sombra no chão. Também transforma os grupos de células de `MATO` em lagos arredondados com água animada por shader. O `GeradorMapa` cria uma instância em `_ready()` e chama `instanciar_todas()` a cada desenho; comece por `_instanciar()` para entender a âncora do Y-Sort.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `TEXTURA_VEGETACAO` | `res://Top-down_Tileset_32x32.png` | Folha de arte padrão das decorações. O `Ambiente` troca `textura` conforme o bioma. |
| `VARIANTES_ARVORE` | 3 árvores 4x6 tiles | Desenhos possíveis de árvore. |
| `VARIANTES_ENTULHO` | 2 ou 3 por tipo | Desenhos possíveis de cada tipo de arbusto e pedra. |
| `COLISAO_ARVORE` | 14x10 px | Caixa de colisão do tronco. |
| `COLISAO_ROCHA` | 14x7 px | Caixa de colisão das pedras. |
| `COLISAO_ARBUSTO` | 12x6 px | Caixa de colisão dos arbustos. |
| `LARGURA_SOMBRA` | 2.1 | Largura da sombra como múltiplo da largura da colisão. |
| `OPACIDADE_SOMBRA` | 0.32 | Opacidade da sombra. |
| `RECUO_SOMBRA` | 2.0 | Quanto a sombra sobe em relação ao pé do objeto, em pixels. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(gerador)` | Guarda a referência ao `GeradorMapa`, onde os nós serão pendurados. | Godot (callback), via `Decoracoes.new()` em `GeradorMapa._ready()` |
| `limpar()` | Remove da árvore e libera todas as decorações e lagos criados. | `GeradorMapa.encerrar_masmorra()`, `GeradorMapa.draw_map_on_screen()` |
| `instanciar_todas(grid_topo, w, h, grid)` | Percorre a matriz de topo e cria uma decoração em cada célula com árvore ou entulho; se receber `grid`, cria também os lagos. | `GeradorMapa.draw_map_on_screen()` |
| `quantidade()` | Devolve quantas decorações existem. | ninguém (sem uso) |
| `lista()` | Devolve o array das decorações criadas. | ninguém (sem uso) |
| `_escolher_desenho(base_tile, id)` | Escolhe a variante de arte por um hash da posição, então a mesma semente sempre gera o mesmo desenho. | `Decoracoes._instanciar()` |
| `_caixa_colisao(id)` | Devolve a caixa de colisão do tipo: árvore, pedra ou (padrão) arbusto. | `Decoracoes._instanciar()` |
| `_instanciar(base_tile, id)` | Cria o `Node2D` com âncora no pé do tronco (11 px acima da base, para casar com os pés do jogador no Y-Sort), o sprite recortado do atlas, o `StaticBody2D` só na base e a sombra no chão. | `Decoracoes.instanciar_todas()` |
| `_instanciar_lagos(grid, w, h)` | Agrupa as células de `MATO` conectadas (8 vizinhos), fora da borda e dos recortes, e cria um lago por grupo. | `Decoracoes.instanciar_todas()` |
| `_em_corte(cel, cortes)` | Verdadeiro se a célula cai num dos retângulos recortados da forma. | `Decoracoes._instanciar_lagos()` |
| `_paleta_lago(bioma)` | Devolve as seis cores do lago (borda, espuma, raso, fundo, brilho, folha) para cada bioma, com a clareira como padrão. | `Decoracoes._criar_no_lago()` |
| `_obter_shader_agua()` | Monta (uma vez) o shader da água: margem ondulando, espuma, transição raso/fundo, duas camadas de cáustica e vitórias-régias. | `Decoracoes._criar_no_lago()` |
| `_obter_quadros_ondulacao()` | Monta (uma vez) a animação de 4 quadros de `arte/agua_ondulacao.png`; devolve `null` se a imagem faltar. | `Decoracoes._criar_no_lago()` |
| `_criar_no_lago(celulas)` | Gera a imagem do lago por metaballs sobre os centros das células (profundidade no canal R, vitórias-régias no G), aplica o shader com a paleta do bioma, acrescenta até dois anéis de ondulação e uma `Area2D` que avisa jogador e inimigos ao entrar e sair da água. | `Decoracoes._instanciar_lagos()` |
| `_on_corpo_entrou_lago(corpo)` | Chama `entrar_na_agua()` no corpo, se ele tiver o método. | sinal `Area2D.body_entered` do lago |
| `_on_corpo_saiu_lago(corpo)` | Chama `sair_da_agua()` no corpo, se ele tiver o método. | sinal `Area2D.body_exited` do lago |

## entidades_da_sala.gd (`EntidadesDaSala`)

Coloca na cena os inimigos, frascos e armas a partir dos planos do `Planejamento`, e promove a chefe um inimigo da sala final. Cada plano é sorteado na primeira visita e guardado na sala (`sala.inimigos`, `sala.itens`, `sala.armas`); quem morre ou é coletado sai do plano, então uma sala limpa continua limpa na volta. No Modo Observador, cada entidade é narrada e espera a cadência antes da próxima. Comece por `instanciar_inimigos()`.

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(gerador)` | Guarda a referência ao `GeradorMapa`. | Godot (callback), via `EntidadesDaSala.new()` em `GeradorMapa._ready()` |
| `_limpar(lista)` | Remove da árvore e libera cada nó da lista, depois a esvazia. | `EntidadesDaSala.limpar_tudo()`, `instanciar_inimigos()`, `instanciar_itens()`, `instanciar_armas()` |
| `limpar_tudo()` | Limpa as três listas de entidades. | `GeradorMapa.remover_ocupantes()` |
| `instanciar_inimigos(sala, entrando_por)` | Na primeira visita, planeja os inimigos com `Planejamento.planejar_inimigos()` e, na sala final, promove o chefe. Depois instancia cada inimigo, configura atributos e cor, aponta o jogador como alvo e liga o sinal `morreu`. No observador, narra e espera entre um e outro. | `GeradorMapa._desenhar_sala()` |
| `_promover_chefe(plano, entrada)` | Escolhe o inimigo mais distante da entrada, sorteia pela posição uma variante de `Perfis.CHEFES` e recalcula vida, dano e velocidade a partir do perfil do brutamontes vezes o da variante, com mutação. | `EntidadesDaSala.instanciar_inimigos()` |
| `_on_inimigo_morreu(_inimigo, sala, atributos)` | Tira o inimigo morto do plano da sala. | sinal `Inimigo.morreu` |
| `instanciar_itens(sala, entrando_por)` | Na primeira visita, planeja os frascos (só em salas com inimigos). Depois instancia cada frasco e liga o sinal `coletado`. No observador, narra e espera. | `GeradorMapa._desenhar_sala()` |
| `_on_item_coletado(_item, sala, atributos)` | Tira o frasco coletado do plano da sala. | sinal `ItemCura.coletado` |
| `instanciar_armas(sala, entrando_por)` | Na primeira visita, planeja as armas considerando inimigos e frascos como células ocupadas. Depois cria cada arma. No observador, narra e espera. | `GeradorMapa._desenhar_sala()` |
| `_criar_arma(sala, atributos)` | Cria um `ArmaNoChao` com tipo e desgaste do plano, na célula indicada, e liga o sinal `recolhida`. | `EntidadesDaSala.instanciar_armas()`, `EntidadesDaSala._on_arma_recolhida()` |
| `_on_arma_recolhida(_arma, substituta, sala, atributos)` | Tira a arma recolhida do plano; se o jogador largou a dele em troca, acrescenta essa arma ao plano na mesma célula e a cria na cena, para a troca poder ser desfeita. | sinal `ArmaNoChao.recolhida` |

## ambiente.gd (`Ambiente`)

Cuida da atmosfera da sala: sombra nas bordas, luz coada pelas copas, pólen, folhas (ou neve), vaga-lumes, a aparência de cada bioma e o tom de cor por profundidade. Nada aqui muda a geração; a única parte com informação de jogo é o clima, que ajuda o jogador a perceber quanto já desceu. Os nós são criados uma vez e reaproveitados. Comece por `garantir()` e `aplicar_clima()`.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `SOMBRA_ENTRADA` | 28.0 | Quanto a penumbra entra na área jogável, em pixels. |
| `SOMBRA_SAIDA` | 64.0 | Quanto a penumbra se estende para fora da sala. |
| `SOMBRA_FORCA` | 0.34 | Opacidade máxima da penumbra. |
| `COR_SOMBRA`, `COR_COPA_BORDA` | verdes escuros | Cores da penumbra (`COR_COPA_LUZ` está declarada mas não é usada). |
| `ESCALA_SOMBRA` | 4 | Redução da textura da sombra (calculada em 1/4 e ampliada). |
| `LUZ_COADA_LADO` | 160 | Lado, em pixels, da textura de manchas de luz. |
| `LUZ_COADA_MANCHAS` | 26 | Número de manchas nessa textura. |
| `LUZ_COADA_CAMADAS` | 2 camadas | Cor, modo aditivo, escala, sentido e período de cada camada de luz. |
| `POLEN_QUANTIDADE`, `POLEN_VIDA`, `POLEN_COR` | 34, 7.0 s, creme | Partículas de pólen. |
| `FOLHAS_QUANTIDADE`, `FOLHAS_VIDA`, `FOLHAS_CORES` | 11, 9.0 s, rampa verde-amarela | Partículas de folhas caindo. |
| `VAGALUMES_QUANTIDADE`, `VAGALUMES_VIDA`, `VAGALUMES_COR` | 26, 5.5 s, verde-limão | Vaga-lumes. |
| `VAGALUMES_FAIXA` | 74.0 | Distância máxima da borda em que os vaga-lumes nascem. |
| `VAGALUMES_PONTOS` | 220 | Pontos de emissão sorteados na orla. |
| `APARENCIA` | por bioma | O que cada bioma muda: quantidades e cores das partículas, neve no inverno. |
| `CLIMA_ENTRADA`, `CLIMA_FUNDO`, `CLIMA_FINAL` | quente, azulado, avermelhado | Tons da entrada, do fundo e da sala final. |
| `PROFUNDIDADE_DE_REFERENCIA` | 6.0 | Profundidade usada para normalizar o clima quando a máxima não foi informada. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(gerador)` | Guarda a referência ao `GeradorMapa`. | Godot (callback), via `Ambiente.new()` em `GeradorMapa._ready()` |
| `garantir()` | Cria o que falta (sombra, luz, pólen, folhas, vaga-lumes), ajusta ao tamanho do mapa e aplica o bioma. Só religa a visibilidade depois de um `esconder()`. | `GeradorMapa.draw_map_on_screen()` |
| `esconder()` | Esconde todos os efeitos, esquece o bioma aplicado e volta o clima para branco. | `GeradorMapa.encerrar_masmorra()` |
| `_mostrar(visivel)` | Liga ou desliga a visibilidade da sombra, das partículas e das camadas de luz. | `Ambiente.garantir()`, `Ambiente.esconder()` |
| `_tamanho_do_mapa()` | Tamanho da sala em pixels. | `_garantir_luz_coada()`, `_garantir_polen()`, `_garantir_folhas()`, `_garantir_vagalumes()` |
| `_garantir_sombra_das_bordas()` | Cria (uma vez) o sprite da penumbra em `z_index` 10 e troca sua textura pela da forma atual, calculando e guardando uma textura por forma. | `Ambiente.garantir()` |
| `_textura_sombra(forma)` | Gera a imagem da penumbra: para cada pixel, a distância com sinal até a borda da sala e dos recortes, com leve ondulação, vira opacidade (suave para dentro, quadrática para fora). | `Ambiente._garantir_sombra_das_bordas()` |
| `_distancia_para_fora_de(p, r)` | Distância com sinal de um ponto até um retângulo de cantos arredondados (raio 20): positiva fora, negativa dentro. | `Ambiente._textura_sombra()` |
| `_garantir_luz_coada()` | Cria (uma vez) as duas camadas de manchas de luz, cada uma rolando em laço por um tween, e ajusta a região delas ao tamanho do mapa. | `Ambiente.garantir()` |
| `_textura_manchas_de_luz()` | Gera, com semente fixa, uma textura de manchas que se repete sem emenda (distâncias medidas num toro). | `Ambiente._garantir_luz_coada()` |
| `_garantir_polen()` | Cria (uma vez) as partículas de pólen subindo devagar e as espalha pelo mapa. | `Ambiente.garantir()` |
| `_configurar_como_folhas(cores)` | Configura a partícula de folhas: textura de folha, queda enviesada, giro e a rampa de cores recebida. | `Ambiente._garantir_folhas()`, `Ambiente._aplicar_bioma()` |
| `_configurar_como_neve()` | Reconfigura a mesma partícula como neve: disco macio, sem giro, queda quase reta, branca. | `Ambiente._aplicar_bioma()` |
| `_rampa(cores)` | Monta um `Gradient` de quatro cores (nascer, cheia, madura, morrer) nos pontos 0, 0.18, 0.72 e 1. | `Ambiente._configurar_como_folhas()`, `Ambiente._configurar_como_neve()` |
| `_garantir_folhas()` | Cria (uma vez) as partículas de folhas e as espalha pelo mapa. | `Ambiente.garantir()` |
| `_garantir_vagalumes()` | Cria (uma vez) os vaga-lumes aditivos em `z_index` 11, que piscam duas vezes na vida, e define os pontos de emissão na orla. | `Ambiente.garantir()` |
| `_pontos_da_orla(mapa)` | Sorteia, com semente fixa, até 220 pontos a no máximo `VAGALUMES_FAIXA` da borda. | `Ambiente._garantir_vagalumes()` |
| `_aplicar_bioma()` | Se o bioma mudou, troca a textura do tileset (que muda as três camadas de uma vez) e a das decorações, e ajusta quantidade e cor das partículas conforme `APARENCIA`. | `Ambiente.garantir()` |
| `_quantidade(p, n)` | Define a quantidade de partículas; zero esconde o nó, porque `CPUParticles2D` não aceita zero. | `Ambiente._aplicar_bioma()` |
| `aplicar_clima(sala, profundidade_maxima)` | Cria (uma vez) um `CanvasModulate` e o tinge com a cor da sala. A HUD fica fora dele, em `CanvasLayer` próprio. | `GeradorMapa._desenhar_sala()` |
| `cor_do_clima(profundidade, eh_final, profundidade_maxima)` | Cor da sala: `CLIMA_FINAL` na sala final, senão uma interpolação entre entrada e fundo pela profundidade dividida pela profundidade máxima da masmorra. | `Ambiente.aplicar_clima()` |

## efeitos.gd (autoload `Efeitos`)

É um autoload: o `project.godot` o registra com o nome `Efeitos`, então qualquer script o chama como `Efeitos.impacto(...)` sem precisar de referência. O arquivo não tem `class_name`. Cria efeitos visuais em código (número de dano, clarão, poeira, golpe de cada arma, ataque de cada inimigo) e guarda em cache as texturas compartilhadas (sombra, folha, poeira). Quase todas as funções públicas recebem o nó pai e criam sprites com `top_level`, animados por tween e liberados ao fim.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `DURACAO_NUMERO` | 0.7 | Tempo que o número de dano fica na tela, em segundos. |
| `SUBIDA_NUMERO` | 26.0 | Quanto o número sobe nesse tempo, em pixels. |
| `DURACAO_IMPACTO` | 0.22 | Duração do clarão de impacto. |

| Função | O que faz | Chamada por |
|---|---|---|
| `numero_de_dano(origem, valor, cor)` | Mostra "-N" subindo e sumindo a partir da entidade atingida, com pequeno desvio lateral aleatório. | `Jogador.receber_dano()`, `Inimigo.receber_dano()` |
| `aviso(pai, posicao, texto, cor)` | Mostra um texto curto subindo e sumindo a partir de um ponto. | `ItemCura._coletar()`, `ArmaNoChao._recolher()`, `Main._unhandled_input()` (tecla F2) |
| `impacto(pai, posicao, cor)` | Clarão em anel que cresce e some no ponto do golpe. | `Efeitos.estocada_lanca()`, `Efeitos.efeito_ataque_inimigo()`, `Jogador.receber_dano()`, `Inimigo.receber_dano()`, `ItemCura._coletar()`, `ArmaNoChao._recolher()` |
| `poeira(pai, posicao, direcao, quantidade)` | Solta alguns grãos de poeira no sentido oposto ao movimento. | `Jogador.esquivar()`, `Efeitos.impacto_martelo()`, `giro_machado()`, `efeito_ataque_inimigo()` |
| `arco_de_golpe(pai, origem, direcao, alcance)` | Golpe genérico: três lâminas em meia-lua, a maior à frente e duas menores atrasadas. | `Jogador._disparar_efeito_ataque()` |
| `corte_espada(pai, origem, direcao, alcance, cor)` | Dois cortes rápidos, levemente deslocados. | `Jogador._disparar_efeito_ataque()` |
| `estocada_lanca(pai, origem, direcao, alcance, cor)` | Animação de estocada, três traços em cone que avançam e um impacto na ponta. | `Jogador._disparar_efeito_ataque()` |
| `impacto_martelo(pai, origem, direcao, alcance, cor)` | O ícone do martelo voa girando até o ponto de impacto, seguido de rochas saltando, onda de choque achatada e poeira. | `Jogador._disparar_efeito_ataque()` |
| `giro_machado(pai, origem, direcao, alcance, cor)` | Animação de giro, duas lâminas abertas e poeira. | `Jogador._disparar_efeito_ataque()` |
| `rajada_adaga(pai, origem, direcao, alcance, cor)` | Dois cortes cruzados quase simultâneos e a animação de corte duplo. | `Jogador._disparar_efeito_ataque()` |
| `corte_sabre(pai, origem, direcao, alcance, cor)` | Animação de corte curvo e duas lâminas em arco amplo. | `Jogador._disparar_efeito_ataque()` |
| `_tocar_fx_folha(pai, caminho, larg_q, alt_q, total_q, fps, posicao, rotacao, escala, cor, atraso)` | Recorta uma folha de animação horizontal em quadros, toca uma vez (com atraso opcional) e libera o nó ao terminar. Não faz nada se a imagem faltar. | `estocada_lanca()`, `impacto_martelo()`, `giro_machado()`, `rajada_adaga()`, `corte_sabre()`, `efeito_ataque_inimigo()` |
| `_lamina_custom(pai, posicao, angulo, forca, atraso, inverter, cor, duracao)` | Uma lâmina em meia-lua que aparece, gira cerca de um radiano, cresce e some. `inverter` espelha o sentido. | `corte_espada()`, `giro_machado()`, `rajada_adaga()`, `corte_sabre()`, `_lamina()`, `efeito_ataque_inimigo()` |
| `_lamina(pai, posicao, angulo, forca, atraso)` | Atalho para `_lamina_custom` com cor azulada e duração 0.17. | `Efeitos.arco_de_golpe()` |
| `_textura_estocada()` | Gera e guarda em cache um cone de vento 48x16 que afina na ponta. | `Efeitos.estocada_lanca()` |
| `_textura_corte()` | Gera e guarda em cache a meia-lua fina 64x64 das lâminas. | `Efeitos._lamina_custom()` |
| `_textura_poeira()` | Gera e guarda em cache um disco macio 24x24. Apesar do `_`, é usada de fora. | `Efeitos.poeira()`, `Efeitos.ondulacao_agua()`, `Ambiente._garantir_polen()`, `Ambiente._configurar_como_neve()`, `Ambiente._garantir_vagalumes()` |
| `_textura_impacto()` | Gera e guarda em cache um anel 24x24, oco no meio. | `Efeitos.impacto()`, `impacto_martelo()`, `_anel_choque_inimigo()` |
| `textura_sombra_chao()` | Gera e guarda em cache uma elipse branca 64x32 com queda suave; quem usa dá a cor pelo `modulate`. | `Efeitos.sombra_de_chao()` |
| `sombra_de_chao(largura, opacidade, deslocamento)` | Devolve um `Sprite2D` de sombra pronto, na largura pedida, com `z_index` -1 relativo ao dono, para ficar abaixo do Y-Sort. | `Decoracoes._instanciar()`, `Inimigo._ready()`, `Inimigo.configurar()`, `ItemCura._ready()`, `ArmaNoChao._montar()` |
| `textura_folha()` | Gera e guarda em cache uma folha 16x10 em forma de lente. | `Ambiente._configurar_como_folhas()`, `Ambiente._garantir_folhas()` |
| `_textura_anel_agua()` | Gera e guarda em cache um anel elíptico fino 28x16. | `Efeitos.ondulacao_agua()` |
| `ondulacao_agua(pai, posicao, escala_base)` | Anel de ondulação que cresce e some, mais duas gotículas saltando, ao andar na água rasa. | `Jogador._physics_process()`, `Jogador.entrar_na_agua()`, `Jogador.esquivar()`, `Inimigo._physics_process()`, `Inimigo.entrar_na_agua()` |
| `_textura_pedaco_terra()` | Gera e guarda em cache um torrão 10x10 de contorno irregular e borda escura. | `Efeitos._estilhacos_terra()` |
| `_estilhacos_terra(pai, origem, quantidade, cor, alcance_max, escala_base)` | Pedaços de terra saltando em arco em volta do ponto, girando e sumindo. | `Efeitos.efeito_ataque_inimigo()` |
| `efeito_ataque_inimigo(pai, origem, direcao, tipo, eh_chefe, variante_chefe)` | Escolhe o efeito do ataque: para chefes, pela variante (magma, abissal, campeão ou o padrão fênix); para os demais, pelo tipo (brutamontes, investidor, caçador, batedor ou o padrão slime). | `Inimigo._golpear()` |
| `_anel_choque_inimigo(pai, pos, cor, escala_final)` | Onda de choque achatada que cresce até a escala pedida e some. | `Efeitos.efeito_ataque_inimigo()` |

## modo_observador.gd (`ModoObservador`)

É a ferramenta didática: mostra a geração de uma sala em três etapas. Na Etapa 1, os candidatos do Gerar-e-Testar aparecem um a um com a nota e um gráfico de convergência; na Etapa 2, a construção do vencedor é reproduzida passo a passo, para a frente e para trás; na Etapa 3, cada entidade entra em cena com a explicação das restrições que sua posição cumpriu. Não é um nó (`RefCounted`): cria a HUD, a câmera e a sobreposição e as pendura no `GeradorMapa`. O tempo é controlado por `Engine.time_scale`, então pausar é pôr a escala em zero. Comece por `observar()`.

**Parâmetros que dá para mexer:** a velocidade e o início em pausa ficam no `GeradorMapa` (`velocidade_observador`, `iniciar_pausado`). As teclas estão em `tratar_tecla()`.

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(gerador)` | Guarda a referência ao `GeradorMapa`. | Godot (callback), via `ModoObservador.new()` em `GeradorMapa._ready()` |
| `observar(sala)` | Etapa 1: gera os candidatos com um `PCGCore` que grava eventos, desenha cada novo melhor, atualiza HUD e gráfico (viáveis, probabilidade de convergência, equação da aptidão) e espera a cadência. Registra o relatório, salva o vencedor em `sala.dados_mapa`, roda a Etapa 2 e deixa tudo pronto para a Etapa 3, religando o tempo. | `GeradorMapa.carregar_sala()` |
| `encerrar()` | Fim da observação: remove HUD e sobreposição, desativa a câmera panorâmica, volta o tempo ao normal e desliga `gerando` e `cadenciando`. | `GeradorMapa.carregar_sala()` |
| `_percorrer_linha_do_tempo(eventos, hud)` | Etapa 2: começa pausada no passo 0, cria a barra de progresso e, enquanto o usuário não confirma com Enter, avança ou recua um evento a cada intervalo. Pausa sozinha nas pontas. | `ModoObservador.observar()` |
| `_desenhar_estado_do_ponteiro()` | Reconstrói o mapa com os primeiros n eventos (`MatrizSala.reproduzir_eventos`), desenha e atualiza a sobreposição com o evento atual. | `_percorrer_linha_do_tempo()`, `_ir_para_passo()` |
| `_criar_barra_do_tempo()` | Cria a `ProgressBar` da linha do tempo abaixo do texto da HUD. | `ModoObservador._percorrer_linha_do_tempo()` |
| `_formatar_pipeline_fases(fase_atual)` | Monta a linha "1.Ruído -> 2.Recorte -> ..." com a fase atual entre colchetes. | `ModoObservador._atualizar_hud_linha_do_tempo()` |
| `_atualizar_hud_linha_do_tempo(hud, barra)` | Reescreve a HUD da Etapa 2 (passo, porcentagem, estado, fase, descrição da operação, legenda, controles) e a barra. | `_percorrer_linha_do_tempo()`, `_ir_para_passo()`, `definir_velocidade()` |
| `_mover_ponteiro(delta)` | Passo manual: pausa e anda um evento para a frente ou para trás. | `ModoObservador.tratar_tecla()` |
| `_ir_para_passo(indice)` | Salta para um passo (limitado ao intervalo válido), redesenha e atualiza a HUD. | `ModoObservador._mover_ponteiro()`, `ModoObservador.tratar_tecla()` |
| `narrar_inimigo(atributos, indice, total, entrada)` | Etapa 3: calcula a rota A* do inimigo até a entrada, atualiza a sobreposição e escreve na HUD o tipo, a distância da entrada, o perfil (ou a base de chefe) e os atributos depois da mutação. | `EntidadesDaSala.instanciar_inimigos()` |
| `narrar_item(atributos, indice, total, inimigos)` | Etapa 3 para frascos: valor sorteado e distância ao inimigo mais próximo, com os círculos de restrição. | `EntidadesDaSala.instanciar_itens()` |
| `narrar_arma(atributos, indice, total, entrada)` | Etapa 3 para armas: perfil, desgaste sorteado e distância da entrada. | `EntidadesDaSala.instanciar_armas()` |
| `explicar_sala_sem_entidades(sala)` | Em sala sem nenhuma entidade, explica o motivo (regra da profundidade ou falta de célula válida) e espera o Enter. | `GeradorMapa.carregar_sala()` |
| `_variacao(valor, base)` | Diferença percentual entre o valor sorteado e o de projeto. | `ModoObservador.narrar_inimigo()`, `ModoObservador.narrar_item()` |
| `esperar_cadencia()` | Espera o intervalo entre dois passos; pausado, cede quadros até o play. Retorna na hora se a etapa foi pulada com Enter. | `ModoObservador.observar()`, `EntidadesDaSala.instanciar_inimigos()`, `instanciar_itens()`, `instanciar_armas()` |
| `definir_velocidade(fator)` | Muda a velocidade e `Engine.time_scale` e atualiza a linha de controles da HUD (ou a HUD inteira, na Etapa 2). | `ModoObservador._mover_ponteiro()`, `ModoObservador.tratar_tecla()` |
| `tratar_tecla(evento)` | Teclas durante a observação: Espaço pausa e segue, 1 a 4 mudam a velocidade, V liga as anotações, setas, A, Home e End controlam a linha do tempo, Enter conclui a etapa ou confirma uma explicação. | `GeradorMapa._unhandled_input()` |
| `texto_controles()` | Linha de controles com o estado atual ("PAUSADO" ou "2x"). | `observar()`, `narrar_inimigo()`, `narrar_item()`, `narrar_arma()`, `definir_velocidade()` |
| `_num(valor)` | Formata a velocidade sem ".0" ("2" em vez de "2.0", mantendo "0.5"). | `_atualizar_hud_linha_do_tempo()`, `texto_controles()` |
| `_criar_hud()` | Remove a HUD antiga e cria o `CanvasLayer` "HUDObservador" com painel de fundo, coluna e o rótulo de texto. | `ModoObservador.observar()` |
| `_garantir_overlay_mapa()` | Devolve a sobreposição de anotações, criando-a se preciso, com a visibilidade escolhida pela tecla V. | `ModoObservador.observar()` |
| `_criar_grafico_convergencia()` | Cria o gráfico de convergência na coluna da HUD. | `ModoObservador.observar()` |
| `_ajustar_fundo_hud()` | Redimensiona o painel de fundo para caber o conteúdo da coluna. | `observar()`, `_atualizar_hud_linha_do_tempo()`, `narrar_inimigo()`, `narrar_item()`, `narrar_arma()`, `explicar_sala_sem_entidades()`, `definir_velocidade()` |
| `remover_hud()` | Remove a HUD e a sobreposição do `GeradorMapa`. | `ModoObservador.encerrar()`, `ModoObservador._criar_hud()`, `GeradorMapa.carregar_sala()`, `GeradorMapa.encerrar_masmorra()` |
| `_ativar_camera_panoramica()` | Cria uma `Camera2D` centrada na sala, com zoom para caber o mapa inteiro com 8% de folga, e a torna atual. | `ModoObservador.observar()` |
| `_desativar_camera_panoramica()` | Remove a câmera panorâmica e devolve o controle à câmera do jogador. | `ModoObservador.encerrar()` |

**Classe interna `_OverlayMapaObservador`** (`Node2D` em `z_index` 76, ligada e desligada pela tecla V). Desenha sobre os tiles o que a HUD explica.

| Função | O que faz | Chamada por |
|---|---|---|
| `_init()` | Fixa o `z_index` 76 absoluto. | Godot (callback) |
| `mostrar_etapa_1(grid, grid_topo, portas_pos, portas_cfg, forma, _nav, _det, cand_idx, nota_cand)` | Guarda os dados do candidato atual e pede redesenho na Etapa 1. | `ModoObservador.observar()` |
| `mostrar_etapa_2(grid, grid_topo, evento_atual, _passo, _total)` | Guarda o mapa parcial e o evento atual e pede redesenho na Etapa 2. | `ModoObservador._desenhar_estado_do_ponteiro()` |
| `mostrar_etapa_3_inimigo(pos, entrada, outros, r_entrada, r_outros, nome, eh_chefe, rota)` | Guarda posição, raios de distância mínima, inimigos já narrados e a rota A* e pede redesenho. | `ModoObservador.narrar_inimigo()` |
| `mostrar_etapa_3_item(pos, inimigos, r_min, nome)` | Guarda a posição do frasco e os inimigos com o raio mínimo. | `ModoObservador.narrar_item()` |
| `mostrar_etapa_3_arma(pos, entrada, r_entrada, nome)` | Guarda a posição da arma e a distância mínima da entrada. | `ModoObservador.narrar_arma()` |
| `_centro_px(cel)` | Centro de uma célula em pixels (tile fixo de 16 px). | `_desenhar_etapa_1()`, `_desenhar_etapa_3()` |
| `_txt(pos, texto, cor, tam)` | Escreve texto com sombra preta na fonte BoldPixels. | `_desenhar_etapa_1()`, `_desenhar_etapa_2()`, `_desenhar_etapa_3()` |
| `_draw()` | Chama o desenho da etapa atual. | Godot (callback) |
| `_desenhar_etapa_1()` | Pinta as células protegidas dos corredores, liga as portas por linhas, marca cada saída e mostra "+15" em cada árvore e "+2" em cada entulho. | `_OverlayMapaObservador._draw()` |
| `_desenhar_etapa_2()` | Contorna em verde a área reservada de cada objeto, preenche em vermelho a caixa sólida e destaca em amarelo as células escritas pelo passo atual, com o nome da fase. | `_OverlayMapaObservador._draw()` |
| `_desenhar_etapa_3()` | Desenha o círculo de distância mínima da entrada e a linha com a distância, os círculos em volta dos outros inimigos, a rota A* e um anel na entidade (vermelho se for chefe). | `_OverlayMapaObservador._draw()` |

**Classe interna `_GraficoConvergencia`** (`Control` na HUD da Etapa 1). Mostra a nota de cada candidato e a curva do melhor acumulado F*.

| Função | O que faz | Chamada por |
|---|---|---|
| `atualizar_dados(notas, viaveis, melhores, total)` | Copia os históricos de notas, viabilidade e melhor acumulado e pede redesenho. | `ModoObservador.observar()` |
| `_draw()` | Desenha o fundo, as referências F=0 e F=100, um círculo por candidato viável (dourado quando bate o recorde), uma cruz vermelha na faixa de baixo para os inviáveis e a curva F* em degraus. A escala vertical acompanha só as notas viáveis. | Godot (callback) |

## depurador_astar.gd (`DepuradorAStar`)

Sobreposição (`Node2D` em `z_index` 78) que desenha o grafo A* dos inimigos sobre a sala: os custos de cada célula por cor e a rota atual de cada inimigo vivo até o jogador. O `Main` cria uma instância em `_ready()` e a alterna com a tecla F2 entre três modos (desativado, rotas e custos, só rotas). O modo fica numa variável estática, `modo_atual`, que o painel de laboratório em `trabalhos_futuros/` também lê.

**Parâmetros que dá para mexer:** o `enum Modo` (`DESATIVADO`, `ROTAS_E_CUSTOS`, `APENAS_ROTAS`). As faixas de cor em `_draw()` dependem dos pesos definidos em `pcg/navegabilidade.gd` (água 2.40 para terrestres, margem de obstáculo 1.35, trilha 0.85); se mudar os pesos, revise os limites lá.

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(mapa)` | Guarda o `GeradorMapa`, dá nome ao nó e fixa o `z_index` 78 absoluto. | Godot (callback), via `DepuradorAStar.new()` em `Main._ready()` |
| `_ready()` | Carrega a fonte BoldPixels e aplica o modo atual. | Godot (callback) |
| `definir_modo(novo_modo)` | Define o modo (módulo 3) e sincroniza visibilidade e processamento. | `DepuradorAStar.alternar_modo()` |
| `alternar_modo()` | Passa ao próximo modo e o devolve. | `Main._unhandled_input()` (tecla F2) |
| `nome_do_modo(m)` | Nome legível de um modo, para o aviso na tela. Estática. | `Main._unhandled_input()` |
| `_sincronizar_estado()` | Fica visível e processando só fora do modo desativado; pede redesenho. | `DepuradorAStar._ready()`, `DepuradorAStar.definir_modo()` |
| `_process(_delta)` | Pede redesenho a cada quadro enquanto visível, para acompanhar os inimigos. | Godot (callback) |
| `_draw()` | No modo completo, pinta cada célula pelo peso do grafo terrestre (vermelho sólido, ciano água, âmbar margem, verde trilha). Em ambos os modos, desenha a rota A* de cada inimigo do grupo `inimigos` (dourada para terrestres, ciano para quem ignora a água), com o número de nós e o peso da água. | Godot (callback) |
