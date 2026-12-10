# Referência: pcg/

A pasta `pcg/` é o núcleo da geração procedural. Ela decide como é o chão de
cada sala, onde ficam árvores e pedras, que nota cada candidato recebe, quais
salas existem na masmorra e onde nascem inimigos, itens e armas. Nenhum arquivo
daqui conhece tiles, sprites ou nós da Godot: tudo sai como números em
matrizes e dicionários, que a pasta `mundo/` depois transforma em cena. Por
isso dá para rodar o gerador nos testes sem abrir janela. Para entender o
algoritmo, comece por `PCGCore.generate()`, siga para `Terreno.gerar()` e
termine em `Aptidao.avaliar()`.

## pcg_core.gd (`PCGCore`)

O laço Gerar-e-Testar: gera quinze candidatos independentes para uma sala, dá
nota a cada um e fica com o melhor. Quem o usa é o `GeradorMapa`, ao carregar
uma sala pela primeira vez, e o `ModoObservador`, que refaz o mesmo laço na
tela candidato a candidato. Comece por `generate()`. A variável estática
`ultimo_relatorio` guarda as estatísticas da última execução (notas, taxa de
viabilidade, decomposição da nota do vencedor).

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `CANDIDATOS_PADRAO` | 15 | Quantos candidatos disputam cada sala. Mais candidatos dão notas maiores, mas o custo cresce em linha reta e o ganho encolhe (a tabela no comentário do código mostra as medições). |

| Função | O que faz | Chamada por |
|---|---|---|
| `total_candidatos()` | Devolve `CANDIDATOS_PADRAO`. | `PCGCore.generate()`, `ModoObservador.observar()` |
| `registrar_relatorio(notas, viabilidades, melhores_acum, vencedor, bioma, forma)` | Recebe as notas de todos os candidatos, quais foram viáveis e a melhor nota acumulada a cada passo; calcula a taxa de viáveis, a probabilidade de convergência `1 - (1 - p)^k` e a equação do vencedor, e grava tudo em `ultimo_relatorio`. | `PCGCore.generate()`, `ModoObservador.observar()` |
| `_init(w, h, portas, registrar_eventos, forma, bioma)` | Cria a `MatrizSala` que será reaproveitada por todos os candidatos, já com as saídas, a forma, o bioma e a opção de gravar a linha do tempo. | Godot (callback), via `PCGCore.new()` em `GeradorMapa.carregar_sala()`, `ModoObservador.observar()` e nos testes |
| `generate()` | Roda `gerar_e_avaliar_candidato()` quinze vezes, guarda o de maior nota (começando de `-INF`, para o primeiro sempre ser aceito), registra o relatório e devolve `{matriz, matriz_topo, posicoes_portas}` do vencedor. Esse dicionário vira `SalaDungeon.dados_mapa`. | `GeradorMapa.carregar_sala()`, `testes/caracterizacao.gd`, `testes/medir_convergencia.gd` |
| `gerar_e_avaliar_candidato()` | Gera um candidato com `Terreno.gerar()`, avalia com `Aptidao.avaliar()` e devolve cópias das matrizes junto com nota, navegabilidade, viabilidade, violações, detalhes e, se ligado, os eventos da linha do tempo. | `PCGCore.generate()`, `ModoObservador.observar()`, testes |

## terreno.gd (`Terreno`)

Gera um candidato a sala, preenchendo a `MatrizSala` do zero em cinco etapas:
ruído e limiar (grama ou terra), forma da sala, manchas de mato, trilhas das
saídas, vegetação e folhas no chão. Não dá nota a nada; isso é da `Aptidao`.
Usa três ruídos Simplex: um para o chão, outro para agrupar árvores em bosques
e um terceiro para agrupar pedras e arbustos. Comece por `gerar()`, que chama
as etapas na ordem. Todo parâmetro passa por `_p()`, e assim o bioma pode
trocá-lo.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `FREQUENCIA_TERRENO` | 0.04 | Frequência do ruído do chão. Menor dá manchas de grama e terra maiores. |
| `LIMIAR_GRAMA` | 0.0 | Acima deste valor do ruído a célula vira grama; abaixo, terra. Maior dá menos grama. |
| `FREQUENCIA_ARVORES` | 0.15 | Frequência do ruído que marca onde podem nascer árvores (tamanho dos bosques). |
| `FREQUENCIA_ENTULHO` | 0.1 | O mesmo para pedras e arbustos. |
| `LIMIAR_ARVORES` | 0.0 | Árvores só nascem onde o ruído de árvores passa deste valor. |
| `LIMIAR_ENTULHO` | 0.2 | Pedras e arbustos só nascem onde o ruído de entulho passa deste valor. |
| `CHANCE_ARVORE` | 0.20 | Chance de plantar uma árvore em cada célula elegível. |
| `CHANCE_ENTULHO` | 0.15 | Chance de pôr pedra ou arbusto em cada célula elegível. |
| `DIST_MIN_ENTRE_ARVORES` | 8.0 | Distância mínima, em células, entre duas árvores. Junto com a chance, limita a cerca de 8 árvores por sala. |
| `DIST_MIN_ENTRE_ENTULHO` | 4.0 | Distância mínima entre duas pedras ou arbustos. |
| `TAMANHO_ARVORE` | (4, 6) | Área, em células, coberta pela arte da árvore. |
| `TAMANHO_ENTULHO` | (2, 2) | Área coberta pela arte de pedra ou arbusto. |
| `OBSTACULOS_MIN` / `OBSTACULOS_MAX` | 0 / 2 | Intervalo do sorteio de manchas de mato denso por candidato. |
| `TRILHAS_DE_FOLHAS` | 16 | Quantas trilhas de folhas no chão. |
| `PASSOS_POR_TRILHA` | 9 | Passos de cada trilha de folhas. Não passa por `_p()`, então nenhum bioma o altera. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_p(m, nome, padrao)` | Devolve o valor do parâmetro `nome` no bioma da sala, ou `padrao` se o bioma não o ajusta. É um atalho para `Biomas.parametro()`. | `Terreno.gerar()`, `_fatiar_ruido()`, `_espalhar_obstaculos()`, `_plantar_vegetacao()`, `_espalhar_folhas()` |
| `gerar(m)` | Limpa as duas matrizes, cria os três ruídos com sementes tiradas de `randi()` e chama as etapas em ordem: `_fatiar_ruido`, `_aplicar_forma`, `_espalhar_obstaculos`, `Corredores.abrir_trilha_das_saidas`, `_plantar_vegetacao`, `_espalhar_folhas`. | `PCGCore.gerar_e_avaliar_candidato()` |
| `_fatiar_ruido(m, ruido)` | Preenche `grid` célula a célula: vão das saídas vira terra, a moldura de duas células vira grama, e o interior vira grama ou terra conforme o ruído passe ou não do limiar. Zera `grid_topo` para `VAZIO`. Registra um evento por coluna. | `Terreno.gerar()` |
| `_aplicar_forma(m)` | Pega os cortes da forma (`Formas.cortes()`) e transforma cada célula deles em `MATO` no chão e `RESERVADA` em cima. Pula, com aviso, qualquer célula do corredor protegido de uma saída. No retângulo não faz nada. | `Terreno.gerar()` |
| `_espalhar_obstaculos(m)` | Sorteia de 0 a 2 manchas circulares de `MATO` com borda irregular, só onde o centro e um quadrado 7x7 em volta são grama, e nunca dentro do corredor das saídas. Na linha do tempo aparecem como "Lagos", nome antigo de quando o mato era água. | `Terreno.gerar()` |
| `_plantar_vegetacao(m, ruido_arvores, ruido_entulho)` | Primeiro planta árvores no interior, em grama, onde o ruído e a chance permitem, respeitando a distância mínima, a área livre e o corredor das saídas. Depois faz o mesmo com pedras e arbustos, que exigem grama por perto e são sorteados meio a meio entre pedra e arbusto. A ordem das condições importa para que cada semente continue gerando a mesma sala. | `Terreno.gerar()` |
| `_espalhar_folhas(m)` | Faz passeios aleatórios a partir de células sorteadas e marca `FOLHAS_NO_CHAO` onde houver grama sem nada por cima. É só visual. | `Terreno.gerar()` |
| `_area_livre(m, x0, y0, tam)` | Diz se um objeto de tamanho `tam` cabe a partir de `(x0, y0)`: nada em cima, nenhum mato embaixo, e uma margem de uma célula em volta sem mato de mancha (cortes da forma não contam). | `Terreno._plantar_vegetacao()` |
| `_marcar_area(m, x0, y0, tam, id)` | Grava o tipo do objeto na célula de origem e `RESERVADA` nas demais células da sua arte, e registra o objeto na linha do tempo. | `Terreno._plantar_vegetacao()` |

## aptidao.gd (`Aptidao`)

Dá a nota de um candidato. Tudo o que o gerador prefere se decide aqui: mudar
um peso muda o tipo de sala que sobrevive entre os quinze. As restrições
rígidas (saída trancada, cobertura baixa, entulho isolado, poucas árvores)
custam tanto que nenhum bônus compensa; as flexíveis só ajustam o equilíbrio.
Os limites de população são escalados pela área jogável da forma e podem ser
trocados pelo bioma. Comece por `avaliar()`, e leia a tabela no topo do
arquivo, que mostra que alguns pesos não mudam nada porque o `Terreno` já
evita o problema.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `PENA_SAIDA_INALCANCAVEL` | 5000.0 | Pena (rígida) se alguma saída não é alcançável a partir das outras. |
| `COBERTURA_MINIMA` | 95.0 | Porcentagem mínima do espaço caminhável que precisa ser alcançável. O bioma pode ajustar. |
| `PENA_POR_PONTO_DE_COBERTURA` | 20.0 | Pena por ponto percentual abaixo da cobertura mínima. |
| `PENA_ENTULHO_ISOLADO` | 200.0 | Pena por pedra ou arbusto em terra sem grama por perto. |
| `MIN_ARVORES` | 3 | Mínimo de árvores no retângulo (escalado pela forma, ajustável pelo bioma). Abaixo disso a pena é rígida. |
| `PENA_POUCAS_ARVORES` | 1000.0 | Pena por ficar abaixo do mínimo de árvores. |
| `MAX_ARVORES` | 8 | Teto de árvores; acima dele cada árvore custa. Escalado pela forma, ajustável pelo bioma. |
| `PENA_POR_ARVORE_EXCEDENTE` | 50.0 | Pena por árvore acima do teto. |
| `BONUS_POR_ARVORE` | 15.0 | Bônus por árvore dentro da faixa. Ajustável pelo bioma. |
| `MAX_ENTULHO` | 12 | Teto de pedras e arbustos (escalado pela forma, ajustável pelo bioma). |
| `PENA_POR_ENTULHO_EXCEDENTE` | 20.0 | Pena por entulho acima do teto. |
| `BONUS_POR_ENTULHO` | 2.0 | Bônus por entulho dentro do teto. |

| Função | O que faz | Chamada por |
|---|---|---|
| `avaliar(m)` | Valida a navegabilidade, conta árvores e entulho, aplica penas e bônus e devolve `{nota, navegabilidade, viavel, violacoes, detalhes}`. `viavel` e `violacoes` não entram na nota; servem para medir a taxa de convergência. `detalhes` traz cada parcela da conta. | `PCGCore.gerar_e_avaliar_candidato()` |
| `formatar_equacao(det, nota)` | Monta o texto `F(M) = ...` com a parcela das árvores, a do entulho e as penas rígidas, a partir dos `detalhes` de `avaliar()`. O texto do entulho escreve "+2" fixo em vez de ler `BONUS_POR_ENTULHO`. | `PCGCore.registrar_relatorio()`, `ModoObservador.observar()` |

## navegabilidade.gd (`Navegabilidade`)

Responde o que bloqueia o movimento e o que é alcançável a partir de um ponto.
Na geração, `validar()` é a restrição rígida mais importante da `Aptidao`; o
`Planejamento` usa as mesmas funções para pôr entidades só onde o jogador
chega. A segunda metade do arquivo monta a grade A* com pesos por terreno que
os inimigos usam para perseguir o jogador em tempo real. Comece por
`mapa_de_bloqueio()` e `alcancaveis_de()`.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `PESO_TERRA` | 0.85 | Custo de andar em terra no A*. Menor que a grama, então os inimigos preferem as trilhas. |
| `PESO_GRAMA` | 1.00 | Custo padrão. |
| `PESO_MARGEM_DIAGONAL` | 1.35 | Custo de célula encostada na diagonal em algo sólido. |
| `PESO_MARGEM_OBSTACULO` | 1.65 | Custo de célula encostada de lado em algo sólido. Faz o A* contornar com folga. |
| `PESO_AGUA_TERRESTRE` | 2.40 | Custo do mato (manchas) para inimigos que andam. |
| `PESO_AGUA_ANFIBIO` | 1.00 | Custo do mato para inimigos voadores. |

| Função | O que faz | Chamada por |
|---|---|---|
| `mapa_de_bloqueio(m)` | Devolve uma matriz booleana, verdadeira onde o jogador não pode pisar: células de `MATO` e a parte sólida (tronco, pé) de cada decoração, convertida para tiles. Grama, terra e copas são caminháveis. | `Navegabilidade.validar()`, `Planejamento._celulas_elegiveis()`, `testes/caracterizacao.gd` |
| `alcancaveis_de(m, origem, bloqueado)` | Devolve o conjunto (dicionário) de todas as células alcançáveis a partir de `origem` andando nas quatro direções. O comentário fala em busca em largura, mas o código tira da fila com `pop_back()`, o que é uma busca em profundidade; o conjunto resultante é o mesmo. | `Navegabilidade.validar()`, `Planejamento._celulas_elegiveis()` |
| `validar(m)` | Parte da primeira saída (ou da primeira célula livre, se não houver saídas), calcula o alcançável e devolve `{portas_ok, cobertura}`: se todas as saídas foram alcançadas e que porcentagem do espaço livre foi alcançada. | `Aptidao.avaliar()`, `testes/caracterizacao.gd` |
| `construir_astar_ponderado(m, peso_agua, tam_celula)` | Monta um `AStarGrid2D` com heurística Octile e diagonal só sem obstáculo. Marca como sólidos a borda externa (menos os vãos de saída), os cortes da forma e as partes sólidas das decorações; o mato das manchas fica transitável com `peso_agua`. Depois dá a cada célula o peso do terreno, mais alto junto de algo sólido. | `GeradorMapa._desenhar_sala()` |
| `celula_caminhavel_proxima(grade, cel)` | Se a célula é sólida, procura em anéis crescentes (até raio 11) a célula livre mais próxima. Serve para quando o inimigo ou o alvo está sobre um tronco ou um corte. | `Navegabilidade.calcular_rota_astar()` |
| `calcular_rota_astar(grade, origem_px, destino_px)` | Converte as duas posições de pixels para células, ajusta cada uma para a célula livre mais próxima e devolve o caminho do A* em coordenadas locais. | `Inimigo._calcular_rumo_inteligente()`, `ModoObservador.narrar_inimigo()` |

## corredores.gd (`Corredores`)

Cuida das saídas da sala: abre o vão de cada uma na moldura, traça a trilha de
terra que leva até ela e define o corredor protegido, a faixa diante da saída
onde nada sólido pode nascer. Sem esse corredor, cerca de 11% das saídas
nasciam com uma pedra ou tronco na frente. O `Terreno` chama as duas primeiras
funções durante a geração; os outros módulos só consultam
`celulas_protegidas()`.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `PROFUNDIDADE_CORREDOR` | 5 | Quantas células o corredor protegido (e a trilha) avança para dentro da sala. |
| `LARGURA_CORREDOR` | 2 | Largura do corredor para cada lado do eixo da saída (faixa total de 5 células). |
| `TRILHA_ALARGA_EM` | 2 | A partir de que passo a trilha de terra deixa de ter a largura do vão e alarga. |

| Função | O que faz | Chamada por |
|---|---|---|
| `calcular_celulas_de_porta(m)` | Para cada lado com saída em `config_portas`, marca as duas células da moldura no meio daquele lado e grava a mais externa em `m.posicoes_portas`. Devolve o conjunto das células de vão. | `Terreno._fatiar_ruido()` |
| `abrir_trilha_das_saidas(m)` | A partir de cada saída, pinta de terra uma trilha que entra na sala: estreita nos primeiros passos e depois com 3 a 5 células de largura. A largura vem de uma conta com a posição, sem sorteio, para a trilha ser sempre a mesma. | `Terreno.gerar()` |
| `celulas_protegidas(m)` | Devolve o conjunto de todas as células dos corredores protegidos de todas as saídas (5 de largura por 6 de profundidade cada). | `Terreno._aplicar_forma()`, `Terreno._espalhar_obstaculos()`, `Terreno._plantar_vegetacao()`, `Planejamento._celulas_elegiveis()`, `ModoObservador._desenhar_etapa_1()`, `testes/caracterizacao.gd` |
| `solido_invade(ox, oy, id, protegidas)` | Diz se a parte sólida de um objeto do tipo `id` posto em `(ox, oy)` cairia no corredor. Objetos sem parte sólida nunca invadem; a copa pode cobrir o corredor. | `Terreno._plantar_vegetacao()` |

## matriz_sala.gd (`MatrizSala`)

O modelo de dados de uma sala, do ponto de vista do gerador: duas matrizes de
números (`grid` para o chão e `grid_topo` para o que está por cima) e as
posições das saídas. Todos os outros módulos de `pcg/` leem e escrevem numa
`MatrizSala`. As constantes são o vocabulário da matriz; quando outro módulo
compara uma célula com `ARVORE` ou `RESERVADA`, é aqui que se vê o que
significa. Também guarda a linha do tempo da construção, que o Modo Observador
usa para avançar e voltar.

**Códigos da matriz**

As duas matrizes são indexadas como `grid[x][y]`. Um objeto grande ocupa
várias células de `grid_topo`: só a do canto superior esquerdo guarda o tipo,
e as demais recebem `RESERVADA`.

| Constante | Código | Matriz | Significado |
|---|---|---|---|
| `TERRA` | 0 | `grid` | Chão de terra, caminhável. É o que fica abaixo do limiar do ruído, nos vãos de saída e nas trilhas. |
| `GRAMA` | 1 | `grid` | Chão de grama, caminhável. Acima do limiar e em toda a moldura de duas células. Em outros biomas é desenhada como neve, musgo etc. |
| `MATO` | 2 | `grid` | Mato denso, intransponível para o jogador. Começou como água (daí "lagos" no `Terreno`). Aparece nas manchas de obstáculo e nos cantos cortados pela forma. No A* dos inimigos, as manchas ficam transitáveis com peso alto. |
| `VAZIO` | -1 | `grid_topo` | Nada por cima. |
| `RESERVADA` | -2 | `grid_topo` | Célula coberta pela arte de um objeto cuja origem está em outra célula, ou canto cortado pela forma. É transponível, mas ocupada: nada mais nasce ali. |
| `ARVORE` | 10 | `grid_topo` | Origem de uma árvore (arte de 4x6 células). Só o tronco bloqueia. |
| `ARBUSTO_A` | 11 | `grid_topo` | Origem de um arbusto (2x2). |
| `PEDRA_A` | 12 | `grid_topo` | Origem de uma pedra (2x2). |
| `PEDRA_B` | 13 | `grid_topo` | Origem de uma pedra, segunda variante (2x2). |
| `ARBUSTO_B` | 14 | `grid_topo` | Origem de um arbusto, segunda variante (2x2). |
| `FOLHAS_NO_CHAO` | 15 | `grid_topo` | Folhas e flores rasas, só visuais: não bloqueiam nem escondem nada. |

`ENTULHO` é a lista `[ARBUSTO_A, PEDRA_A, PEDRA_B, ARBUSTO_B]`, usada pela
`Aptidao` para contar pedras e arbustos juntos.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `TILE_PX` | 16 | Lado do tile em pixels, para converter as caixas sólidas em células. |
| `SOLIDOS` | árvore `Rect2i(20, 64, 24, 26)`; pedras e arbustos `Rect2i(4, 16, 24, 12)` | Parte sólida de cada objeto, em pixels a partir do canto superior esquerdo da arte. Define o que bloqueia na navegabilidade e a colisão montada pelo `GeradorMapa`. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(w, h, portas)` | Guarda largura, altura e, se vier, a configuração de saídas. As matrizes começam vazias. | Godot (callback), via `MatrizSala.new()` em `PCGCore._init()`, `MatrizSala.de_dados()` e `ModoObservador._desenhar_etapa_1()` |
| `de_dados(w, h, portas, dados)` | Monta uma matriz a partir de um `SalaDungeon.dados_mapa` já gerado, sem gerar nada. Não preenche `forma` nem `bioma`, que ficam no padrão. | `GeradorMapa._desenhar_sala()`, `EntidadesDaSala.instanciar_inimigos()`, `instanciar_itens()`, `instanciar_armas()`, `testes/caracterizacao.gd` |
| `registrar(fase, desc, camada, celulas, tam)` | Acrescenta um evento à linha do tempo (fase, descrição, camada `"base"` ou `"topo"`, células escritas). Não faz nada se `registrar_eventos` estiver desligado, como no modo jogo. | `Terreno._fatiar_ruido()`, `_aplicar_forma()`, `_espalhar_obstaculos()`, `_espalhar_folhas()`, `_marcar_area()`, `Corredores.abrir_trilha_das_saidas()` |
| `reproduzir_eventos(eventos_lista, quantos, w, h)` | Reconstrói as duas matrizes aplicando os primeiros `quantos` eventos sobre um mapa todo de terra. Para voltar na linha do tempo, basta reproduzir menos. | `ModoObservador._desenhar_estado_do_ponteiro()`, `testes/caracterizacao.gd` |
| `solido_em_tiles(id)` | Converte a caixa sólida em pixels de um objeto (`SOLIDOS[id]`) para o retângulo de células que ela toca, relativo à origem do objeto. | `Navegabilidade.mapa_de_bloqueio()`, `Navegabilidade.construir_astar_ponderado()`, `Corredores.solido_invade()` |
| `celula_sob_decoracao(x, y)` | Diz se a célula está sob o desenho de uma decoração, copa incluída (`RESERVADA` ou origem de objeto sólido). Evita que um item nasça escondido sob a folhagem. | `Planejamento._celulas_elegiveis()` |
| `tem_grama_por_perto(cx, cy)` | Diz se há grama ou mato no bloco 4x4 que começa uma célula acima e à esquerda de `(cx, cy)`. | `Terreno._plantar_vegetacao()`, `Aptidao.avaliar()` |

## formas.gd (`Formas`)

Define o contorno da sala: quais cantos do retângulo viram mata fechada,
formando um L, um T ou uma cruz. O `GrafoSalas` sorteia uma forma por sala e o
`Terreno` a aplica logo depois do ruído. Os cortes ficam nos cantos porque as
saídas estão no meio de cada lado, então qualquer combinação de cortes é
segura com qualquer combinação de saídas. O desenho ASCII no topo do arquivo
mostra as quatro famílias.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `CANTOS_CORTADOS` | `retangulo`, `L_NE`, `L_NO`, `L_SE`, `L_SO`, `T_N`, `T_S`, `T_L`, `T_O`, `cruz` | Cada forma e a lista de cantos que ela corta. Para criar uma forma nova, acrescente uma entrada aqui. |
| `PESOS_FAMILIA` | retângulo 3.0, L 4.0, T 2.0, cruz 1.5 | Peso de sorteio de cada família. A orientação dentro da família sai por igual. |
| `FRACAO_LARGURA_CORTE` | 0.40 | Largura de cada corte como fração da sala (16 de 40 células). |
| `FRACAO_ALTURA_CORTE` | 0.36 | Altura de cada corte como fração da sala (9 de 25 células). Maior que isso, o corte encosta no corredor das saídas. |

| Função | O que faz | Chamada por |
|---|---|---|
| `cortes(forma, w, h)` | Devolve a lista de retângulos, em células, que viram mata nesta forma. Vazia no retângulo. | `Terreno._aplicar_forma()`, `Navegabilidade.construir_astar_ponderado()`, e em `mundo/`: `Ambiente`, `Autotile`, `Decoracoes`, `GeradorMapa`, depurador do A* |
| `fracao_jogavel(forma, w, h)` | Devolve a fração do retângulo que sobra depois dos cortes: 1,0 no retângulo, cerca de 0,86 no L, 0,71 no T e 0,42 na cruz. | `Aptidao.avaliar()`, `ModoObservador.observar()` |
| `sortear()` | Sorteia primeiro a família, pelo peso, e depois uma orientação dela ao acaso. | `GrafoSalas._atribuir_formas()` |
| `nome_legivel(forma)` | Devolve o nome para mostrar ao usuário, como "L (canto nordeste cortado)". | `Terreno._aplicar_forma()`, `ModoObservador.observar()`, `MenuPausa.abrir()`, `Minimapa._escrever_legenda()` |

## biomas.gd (`Biomas`)

Um bioma é um conjunto de ajustes sobre as constantes do `Terreno` e da
`Aptidao`; o algoritmo é o mesmo. Cada chave de `AJUSTES` sobrescreve a
constante de mesmo nome, e o que não aparece fica com o valor padrão, por isso
a clareira é um dicionário vazio. A aparência (cores, arte, partículas) fica em
`mundo/ambiente.gd`. Os comentários do inverno contam um caso instrutivo:
baixar só a chance de árvore não bastou, porque a aptidão premiava árvores e
escolhia os candidatos mais arborizados.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `BASE` | `"clareira"` | Bioma do tronco principal da masmorra e valor padrão de `MatrizSala.bioma`. |
| `AJUSTES` | dicionário por bioma | Os valores que cada bioma troca. Resumo: outono tem mais árvores (0.24) e 34 trilhas de folhas; inverno tem mais grama (limiar -0.22), poucas árvores (0.13, de 2 a 4) e 3 trilhas; seco tem menos grama (limiar 0.24) em manchas menores, pouca árvore (0.09, de 1 a 4), muito entulho (até 20) e nenhuma mancha de mato; pântano tem mais grama (limiar -0.28), manchas maiores, de 2 a 5 obstáculos e mais árvores (0.26). |
| `LATERAIS` | `outono`, `inverno`, `seco`, `pantano` | Biomas que os ramos laterais podem receber. |

| Função | O que faz | Chamada por |
|---|---|---|
| `parametro(bioma, nome, padrao)` | Devolve o valor de `nome` em `AJUSTES[bioma]`, ou `padrao` se o bioma não o ajusta ou não existe. | `Terreno._p()`, `Aptidao.avaliar()` |
| `nome_legivel(bioma)` | Devolve o nome para mostrar, como "Bosque nevado" ou "Cerrado seco". | `ModoObservador.observar()`, `MenuPausa.abrir()`, `Minimapa._escrever_legenda()`, painel em `trabalhos_futuros/` |

## grafos_salas.gd (`GrafoSalas`)

A topologia da masmorra, um nível acima do conteúdo das salas: quantas salas
existem, como se ligam e a que distância cada uma fica da entrada. O `Main`
cria um grafo por partida em `iniciar_masmorra()` e o guarda até o fim. O
layout cresce em ramos, como uma árvore: um tronco longo a partir da entrada e
depois ramos laterais que brotam de salas de passagem. A profundidade de cada
sala decide quantos inimigos ela tem, os pesos de sorteio e a paleta. Comece
por `gerar_layout_masmorra()`, que mostra as etapas numeradas.

Cada sala é um objeto `SalaDungeon` com `id`, coordenada no grid de salas,
portas abertas, profundidade, ramo, forma, bioma, se é a final e, depois de
visitada, os dados do mapa e os planos de inimigos, itens e armas.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `RAMO_MIN` / `RAMO_MAX` | 3 / 7 | Intervalo de passos de cada ramo lateral. |
| `CHANCE_SEGUIR_RETO` | 0.62 | Chance de um passo seguir na mesma direção do anterior. Alta, para esticar os ramos em corredores longos. |
| `FRACAO_TRONCO` | 0.45 | Fração das salas gasta no tronco que sai da entrada. |
| `PESO_BIFURCACAO` | 4 | Quantas vezes uma sala de passagem (duas ou mais conexões) entra no sorteio de onde brota o próximo ramo. Maior deixa a masmorra mais ramificada; 1 a deixa mais linear. |

| Função | O que faz | Chamada por |
|---|---|---|
| `gerar_layout_masmorra(qtd_salas)` | Limpa o grafo, cria a entrada em (0,0), cresce o tronco, cresce ramos laterais até atingir `qtd_salas` (ou até não haver lado livre), calcula profundidades, escolhe a sala final e, só no fim, sorteia formas e biomas, para a mesma semente dar a mesma masmorra. | `Main.iniciar_masmorra()`, `testes/caracterizacao.gd`, `testes/caracterizacao_cena.gd` |
| `_crescer_ramo(origem, passos, cota, ramo)` | Anda até `passos` salas a partir de `origem`, criando cada sala nova e abrindo as portas dos dois lados. Para se a cota for atingida ou a sala ficar cercada. Devolve a ponta do ramo. | `GrafoSalas.gerar_layout_masmorra()` |
| `_sortear_direcao(sala, preferida)` | Devolve uma direção sem sala vizinha, preferindo `preferida` com chance `CHANCE_SEGUIR_RETO`. Devolve `""` se a sala está cercada. | `GrafoSalas._crescer_ramo()` |
| `_sortear_base_de_ramo()` | Monta uma urna com as salas que têm algum lado livre, com peso `PESO_BIFURCACAO` para as de passagem, e sorteia uma. Devolve `null` se nenhuma tem lado livre. | `GrafoSalas.gerar_layout_masmorra()` |
| `_definir_sala_final()` | Marca como final a sala mais funda (nunca a entrada). No empate, fica a de menos conexões, um beco sem saída. | `GrafoSalas.gerar_layout_masmorra()` |
| `_atribuir_formas()` | Dá retângulo à entrada e uma forma sorteada por `Formas.sortear()` a cada outra sala. | `GrafoSalas.gerar_layout_masmorra()` |
| `_atribuir_biomas()` | Dá clareira ao tronco (ramo 0) e, aos ramos laterais, os biomas de `Biomas.LATERAIS` embaralhados uma vez e percorridos em ciclo, para não repetir um por azar. | `GrafoSalas.gerar_layout_masmorra()` |
| `contar_conexoes(sala)` | Devolve quantas portas da sala estão abertas. | `GrafoSalas._definir_sala_final()` |
| `_calcular_profundidades()` | Busca em largura a partir da entrada, seguindo as portas abertas, e grava em cada sala a distância em salas até a entrada. | `GrafoSalas.gerar_layout_masmorra()` |
| `profundidade_maxima()` | Devolve a maior profundidade do grafo, para mostrar o progresso. | `Main.iniciar_masmorra()`, `Minimapa._escrever_legenda()`, `testes/caracterizacao_cena.gd` |
| `_adicionar_sala(sala)` | Põe a sala na lista, no mapa de coordenadas e como ponto do `AStar2D`. | `GrafoSalas.gerar_layout_masmorra()`, `GrafoSalas._crescer_ramo()` |
| `get_sala(id)` | Devolve a sala pelo id, ou `null`. | `Main.iniciar_masmorra()` |
| `get_sala_vizinha(sala, direcao)` | Devolve a sala vizinha na direção `"N"`, `"S"`, `"E"` ou `"W"`, ou `null`. | `GrafoSalas._calcular_profundidades()`, `Main._on_saida_atravessada()`, `Minimapa._desenhar()`, `Minimapa._conhecidas()` |

**Classe interna SalaDungeon**

| Função | O que faz | Chamada por |
|---|---|---|
| `_init(_id, _coord)` | Guarda o id e a coordenada da sala no grid de salas; o resto começa com os valores padrão (sem portas, profundidade 0, retângulo, clareira). | Godot (callback), via `SalaDungeon.new()` em `GrafoSalas.gerar_layout_masmorra()` e `GrafoSalas._crescer_ramo()` |

## planejamento.gd (`Planejamento`)

Decide onde nasce cada inimigo, frasco e arma de uma sala já gerada, e com que
atributos. Devolve listas de dicionários com posição, tipo e atributos; quem
transforma isso em nós da cena é o `EntidadesDaSala`. Uma célula só serve se
for caminhável, alcançável a partir da entrada, fora do corredor das saídas e
visível (fora da arte de árvores e pedras). Todos os sorteios acontecem aqui,
numa ordem fixa, para a mesma semente dar o mesmo plano. Comece por
`planejar_inimigos()`.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `DIST_MIN_DA_ENTRADA` | 7 | Distância mínima, em células, entre um inimigo e a entrada por onde o jogador chegou. |
| `DIST_MIN_ENTRE_INIMIGOS` | 4 | Distância mínima entre dois inimigos. |
| `DIST_MIN_ITEM_DA_ENTRADA` | 4 | Distância mínima entre um frasco ou arma e a entrada. |
| `DIST_MIN_ITEM_INIMIGO` | 3 | Distância mínima entre um frasco ou arma e um inimigo planejado. |
| `DIST_MIN_ENTRE_ITENS` | 5 | Distância mínima entre dois frascos (ou duas armas). |

| Função | O que faz | Chamada por |
|---|---|---|
| `sortear_tipo(tabela, profundidade, padrao)` | Sorteia uma chave da tabela com peso `peso_base + peso_por_profundidade * profundidade` (nunca negativo). Devolve `padrao` se todos os pesos forem zero. Serve para inimigos, itens e armas. | `Planejamento.planejar_inimigos()`, `planejar_itens()`, `planejar_armas()` |
| `mutar(base, teto)` | Devolve `base` multiplicado por um fator sorteado entre `1 - teto` e `1 + teto` (por padrão ±20%). | `Planejamento.planejar_inimigos()`, `planejar_itens()`, `planejar_armas()`, `EntidadesDaSala._promover_chefe()` |
| `_celulas_elegiveis(m, entrada)` | Varre o interior da sala (sem as duas células da borda) e devolve as células que não estão bloqueadas, não estão no corredor protegido, são alcançáveis a partir da entrada e não estão sob decoração. A ordem da varredura importa para o embaralhamento seguinte. | `Planejamento.planejar_inimigos()`, `Planejamento.planejar_itens()` |
| `_longe_de_todos(c, outros, distancia)` | Diz se a célula `c` está a pelo menos `distancia` de todas as posições `"pos"` da lista `outros`. | `Planejamento.planejar_inimigos()`, `Planejamento.planejar_itens()` |
| `planejar_inimigos(m, quantidade, entrada, profundidade)` | Embaralha as células elegíveis longe da entrada e escolhe até `quantidade`, espaçadas entre si. Para cada uma sorteia o tipo e calcula vida, dano e velocidade como base x perfil x mutação; a percepção vem do perfil, sem mutação. | `EntidadesDaSala.instanciar_inimigos()`, `testes/caracterizacao.gd` |
| `planejar_itens(m, quantidade, entrada, inimigos, profundidade)` | Faz o mesmo para frascos, evitando entrada, inimigos e outros frascos. Cada um recebe tipo sorteado e valor com mutação de ±10%. | `EntidadesDaSala.instanciar_itens()`, `Planejamento.planejar_armas()`, `testes/caracterizacao.gd` |
| `planejar_armas(m, quantidade, entrada, ocupadas, profundidade)` | Pega as posições de `planejar_itens()` (descartando o tipo e o valor de frasco sorteados lá, para não mudar as armas de cada semente) e sorteia para cada uma o tipo de arma e o desgaste (±10% em torno de 1). | `EntidadesDaSala.instanciar_armas()`, `testes/caracterizacao.gd` |

## perfis.gd (`Perfis`)

Só dados de balanceamento, sem nenhuma função: inimigos, chefes, itens, armas
e as faixas de mutação. É a versão executável da Seção 3.1 do GDD; se um valor
aqui diverge do GDD, um dos dois está desatualizado. Fica separado do
`Planejamento` para que quem ajusta números não mexa na lógica de onde as
coisas nascem. Os atributos são multiplicadores: `"vida": 1.8` é 1,8 vez a vida
de `INIMIGO_BASE`. O peso de sorteio de cada tipo é
`peso_base + peso_por_profundidade * profundidade`, e é isso que faz cada tipo
aparecer mais cedo ou mais tarde na masmorra.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `INIMIGO_BASE` | vida 100, dano 10, velocidade 70 | O inimigo comum do GDD; todo perfil multiplica isto. |
| `MUTACAO_MAX` | 0.20 | Variação sorteada (±20%) da vida, dano e velocidade de cada inimigo. |
| `TIPOS_INIMIGO` | cinco perfis (tabela abaixo) | Nome, textura, multiplicadores e pesos de sorteio de cada inimigo. |
| `CHEFE` | Fênix Rubra | Chefe padrão, mantido por compatibilidade. |
| `CHEFES` | quatro chefes (tabela abaixo) | Chefes da sala final, com textura, tamanho do quadro, porte e multiplicadores. |
| `MUTACAO_ITEM` | 0.10 | Variação sorteada (±10%) do valor dos itens e do desgaste das armas. |
| `TIPOS_ITEM` | quatro itens (tabela abaixo) | Nome, posição no atlas, cor, valor base e pesos de cada item. |
| `TIPOS_ARMA` | seis armas (tabela abaixo) | Nome, cor, ícone, folha de arte, multiplicadores e pesos de cada arma. |

Inimigos (`TIPOS_INIMIGO`):

| Chave | Nome | Vida | Dano | Velocidade | Percepção | Peso base | Peso por profundidade |
|---|---|---|---|---|---|---|---|
| `batedor` | Vespa | 0.55 | 0.7 | 1.12 | 1.0 | 3.0 | -0.5 |
| `comum` | Slime | 1.0 | 1.0 | 1.0 | 1.0 | 2.0 | 0.0 |
| `brutamontes` | Goblin | 1.8 | 1.5 | 0.6 | 0.85 | 0.2 | 0.6 |
| `cacador` | Lobo | 0.8 | 0.9 | 1.45 | 1.8 | 0.0 | 0.55 |
| `investidor` | Javali | 1.35 | 1.25 | 1.22 | 1.35 | 0.0 | 0.45 |

Chefes (`CHEFES`):

| Chave | Nome | Vida | Dano | Velocidade | Porte |
|---|---|---|---|---|---|
| `samurai` | Fênix Rubra | 5.0 | 1.4 | 0.88 | 1.15 |
| `magma` | Titã de Magma | 5.8 | 1.5 | 0.78 | 1.18 |
| `abissal` | Devorador Abissal | 4.6 | 1.35 | 1.02 | 1.18 |
| `campeao` | Cervo Ancestral | 5.2 | 1.45 | 0.94 | 1.15 |

Itens (`TIPOS_ITEM`):

| Chave | Nome | Efeito | Base | Peso base | Peso por profundidade |
|---|---|---|---|---|---|
| `cura` | Poção de Vida | Cura na hora | 25.0 | 5.0 | -0.45 |
| `vigor` | Coração de Vigor | Aumenta a vida máxima até o fim da masmorra | 15.0 | 1.0 | 0.30 |
| `ligeireza` | Botas de Ligeireza | Aumenta a velocidade até o fim da masmorra | 14.0 | 0.8 | 0.28 |
| `forca` | Insígnia de Força | Aumenta o dano até o fim da masmorra | 8.0 | 0.8 | 0.30 |

Armas (`TIPOS_ARMA`):

| Chave | Nome | Dano | Alcance | Recarga | Largura | Peso base | Peso por profundidade |
|---|---|---|---|---|---|---|---|
| `adaga` | Adaga | 0.62 | 0.80 | 0.55 | 0.85 | 3.0 | -0.25 |
| `espada` | Espada | 1.00 | 1.00 | 1.00 | 1.00 | 2.0 | 0.05 |
| `sabre` | Sabre | 0.85 | 1.35 | 1.15 | 0.85 | 1.0 | 0.22 |
| `machado` | Machado | 1.75 | 0.90 | 1.70 | 1.45 | 0.4 | 0.30 |
| `lanca` | Lança | 1.15 | 1.55 | 1.38 | 0.72 | 0.6 | 0.25 |
| `martelo` | Martelo | 2.15 | 0.82 | 2.05 | 1.65 | 0.2 | 0.28 |

Este script não tem funções.
