# Referência: entidades/

A pasta `entidades/` tem o que anda, apanha ou é apanhado dentro de uma sala: o
avatar do jogador, os inimigos (comuns e chefes), as armas e os frascos no chão
e as saídas para a sala seguinte. Nenhum desses scripts sorteia nada. O PCG
decide tipo, posição e atributos em `Planejamento`, a `EntidadesDaSala` cria os
nós e passa os dicionários prontos, e as entidades só executam. Quando uma
entidade some (inimigo morto, frasco coletado, arma recolhida) ela emite um
sinal, e a `EntidadesDaSala` risca a entrada do plano da sala para ela não
voltar.

## jogador.gd (sem `class_name`)

O avatar controlado pelo teclado. A mesma instância atravessa a masmorra
inteira: o `GeradorMapa` só a reposiciona em cada sala. Cuida de movimento,
esquiva com invencibilidade, golpe corpo a corpo com seis estilos de arma, vida
e melhorias. Para começar, leia `atacar()`, que mostra como a arma altera os
valores de fábrica, e `equipar_arma()`, que devolve a arma anterior para a troca
no chão.

**Sinais:** `vida_mudou(atual, maxima)`: emitido ao nascer, ao levar dano, ao
curar e ao ganhar melhoria; o Main o liga em `_preparar_jogador()` para
atualizar a HUD. `morreu`: emitido quando a vida chega a zero em
`receber_dano()`; o Main responde em `_on_jogador_morreu()`.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `speed` | 200.0 | Velocidade de caminhada, em px/s. As melhorias de ligeireza somam aqui. |
| `vida_max` | 100.0 | Vida máxima inicial. |
| `alcance_ataque` | 34.0 | Profundidade da área do golpe, em px, antes do fator da arma. |
| `dano_ataque` | 40.0 | Dano do golpe desarmado. A arma multiplica este valor. |
| `largura_ataque` | 30.0 | Largura do retângulo do golpe. |
| `folga_ataque` | 9.0 | Folga somada à área para compensar o corpo do inimigo. |
| `recarga_ataque` | 0.35 | Segundos entre golpes, antes do fator da arma. |
| `tempo_invencivel` | 0.8 | Invencibilidade (e piscar) depois de levar dano. |
| `invencivel` | false | Imortalidade total. O Main liga no Modo Observador. |
| `impulso_esquiva` | 3.4 | Multiplicador de velocidade durante a esquiva. |
| `duracao_esquiva` | 0.10 | Duração do deslocamento da esquiva. |
| `invencibilidade_esquiva` | 0.22 | Invencibilidade dada pela esquiva. |
| `recarga_esquiva` | 0.45 | Intervalo mínimo entre esquivas. |
| `FATOR_AGUA` | 0.68 | Fator de velocidade dentro de água rasa. |
| `FOLHAS` | tabela | Arquivo, número de quadros, velocidade e loop de cada animação do avatar. |
| `AJUSTE_PE` | 1.0 | Deslocamento vertical do sprite para a pata tocar o chão. |
| `SOMBRA_RAIO`, `SOMBRA_COR` | (7, 2.8), alfa 0.30 | Tamanho e cor da sombra elíptica sob o avatar. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_montar_animacoes()` | Recorta as folhas de `FOLHAS` em animações `acao_direcao` (oito direções por ação) e monta a camada da arma. | `_ready()` |
| `_montar_camada_da_arma(caminho_folha)` | Cria (ou reaproveita) o sprite filho "Arma" e o enche com as animações `golpe_<direcao>` da folha da arma, em células de 64 px. Se a folha não carrega, usa a padrão. | `_montar_animacoes()`, `equipar_arma()` |
| `_criar_sombra()` | Gera em código uma textura de elipse esfumada e a põe como primeiro filho, atrás do sprite. | `_ready()` |
| `_ready()` | Entra no grupo "jogador", cria sombra e animações, enche a vida e emite `vida_mudou`. | Godot (callback) |
| `_physics_process(delta)` | Laço principal: desconta os temporizadores, aplica o piscar e o clarão de dano, esconde o arco da arma ao fim, lê o teclado, move (mais devagar na água, em linha reta na esquiva), solta ondulações e dispara esquiva ou ataque. | Godot (callback) |
| `entrar_na_agua()` | Conta mais um lago pisado e solta uma ondulação. | `Decoracoes._on_corpo_entrou_lago()` (sinal `body_entered` do lago) |
| `sair_da_agua()` | Desconta um lago pisado, sem ficar negativo. | `Decoracoes._on_corpo_saiu_lago()` (sinal `body_exited` do lago) |
| `esta_na_agua()` | Verdadeiro se há lago pisado ou se o pai (`GeradorMapa.esta_em_agua()`) diz que o pé está em água. | `_physics_process()`, `esquivar()` |
| `esquivar(direcao)` | Se a recarga permite, inicia a esquiva na direção dada (ou na última olhada), liga a invencibilidade e solta poeira ou ondulação. | `_physics_process()` |
| `_encerrar_esquiva()` | Zera esquiva, rolamento e contagem de lagos, para o avatar não chegar à sala nova ainda deslizando. | `GeradorMapa._posicionar_jogador()` |
| `esta_esquivando()` | Diz se o deslocamento da esquiva está em curso. | ninguém (sem uso) |
| `progresso_recarga_esquiva()` | Fração de 0 a 1 da recarga da esquiva já cumprida. | `Hud._atualizar_barras_recarga()` |
| `progresso_recarga_ataque()` | Fração de 0 a 1 da recarga do golpe, usando a recarga efetiva da arma. | `Hud._atualizar_barras_recarga()` |
| `atacar()` | Golpe: calcula alcance, largura e recarga efetivos, escolhe a frente (teclado ou última direção), toca animação e efeitos e aplica o dano. A adaga dá dois cortes de 56% do dano; o martelo aplica o dano 0,06 s depois. | `_physics_process()` |
| `_disparar_efeito_ataque(tipo_arma, frente, alcance, cor)` | Escolhe o efeito visual de `Efeitos` de acordo com o tipo de arma (arco genérico se desarmado). | `atacar()` |
| `_aplicar_dano_area(frente, alcance, largura, tipo_arma, valor_dano)` | Percorre o grupo "inimigos" e chama `receber_dano` em quem está na área: retângulo à frente, um pouco mais largo e recuado no machado, e retângulo mais círculo no ponto de impacto no martelo. | `atacar()` |
| `_mostrar_golpe_da_arma(tipo_arma, frente)` | Mostra o arco da lâmina com a cor da arma e ajusta velocidade, escala e um pequeno avanço por tipo. Nada faz se desarmado. | `atacar()` |
| `_animar_avanco(frente, tipo_arma)` | Tween no sprite do corpo que dá o movimento do golpe (salto do martelo, estocada da lança etc.) e volta à origem. | `atacar()` |
| `receber_dano(valor)` | Se não estiver invencível, tira vida, liga i-frames, piscar e clarão, mostra o número de dano e emite `vida_mudou`; com vida zero toca a morte e emite `morreu`. | `Inimigo._golpear()` |
| `tem_arma()` | Verdadeiro se há arma equipada. | `atacar()` e funções de arma deste script, `ArmaNoChao._texto_da_troca()`, `ArmaNoChao._recolher()`, `Hud.atualizar_medidores()` |
| `equipar_arma(nova)` | Guarda uma cópia do dicionário da arma, troca a folha do arco e devolve a arma anterior (vazio se não havia). | `ArmaNoChao._recolher()` |
| `largar_arma()` | Tira a arma atual e a devolve. | ninguém (sem uso) |
| `_fator_arma(campo)` | Multiplicador da arma para o campo pedido, ou 1.0 se desarmado. | `dano_efetivo()`, `alcance_efetivo()`, `largura_efetiva()`, `recarga_efetiva()` |
| `dano_efetivo()` | `dano_ataque` vezes o fator de dano da arma. | `atacar()`, `Hud.atualizar_medidores()` |
| `alcance_efetivo()` | `alcance_ataque` vezes o fator de alcance. | `atacar()`, `Hud.atualizar_medidores()` |
| `largura_efetiva()` | `largura_ataque` vezes o fator de largura. | `atacar()` |
| `recarga_efetiva()` | `recarga_ataque` vezes o fator de recarga. | `atacar()`, `progresso_recarga_ataque()`, `Hud.atualizar_medidores()` |
| `melhorar(atributo, quanto)` | Soma um bônus de "vida_max", "velocidade" ou "dano" (guardado em `bonus`) e emite `vida_mudou`. A vida máxima também enche a vida atual. | `ItemCura._coletar()` |
| `curar(valor)` | Soma vida até o máximo, se ainda vivo, e emite `vida_mudou`. | `ItemCura._coletar()` |
| `update_animation(direction)` | Atualiza a direção olhada e escolhe a animação pela prioridade morte, ataque, rolamento, dano, andar ou parado. | `_physics_process()` |
| `_duracao_da_animacao(acao)` | Duração em segundos da animação na direção atual (quadros divididos pela velocidade). | `esquivar()`, `atacar()`, `receber_dano()` |
| `_direcao_de(direcao)` | Converte um vetor em um dos oito nomes de direção (setores de 45°). | `atacar()`, `update_animation()` |
| `_tocar(acao)` | Toca `acao_<direcao>` se ainda não estiver tocando; reinicia animações em loop que pararam. | `atacar()`, `receber_dano()`, `update_animation()` |

## inimigo.gd (`Inimigo`)

Um inimigo da sala: persegue o jogador pela rota do A* ponderado da sala, golpeia
por contato e morre com animação. Uma só cena (`inimigo.tscn`) serve a todos os
tipos e aos chefes; a arte e os atributos chegam por `configurar()`. Comece por
`_physics_process()` e `_calcular_rumo_inteligente()`. Repare que `_ready()`
roda no `add_child`, antes de `configurar()`, então as animações são montadas
duas vezes: primeiro com o tipo padrão "comum", depois com o tipo certo.

**Sinais:** `morreu(inimigo)`: emitido no começo da animação de morte; a
`EntidadesDaSala._on_inimigo_morreu()` tira o inimigo do plano da sala.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `vida_max`, `dano`, `velocidade` | 100.0, 10.0, 70.0 | Valores padrão; na prática são sobrescritos por `configurar()` com os de `Planejamento`. |
| `raio_percepcao` | 140.0 | Distância em que avista o jogador. `configurar()` multiplica pela percepção do perfil; o chefe enxerga 1,35 vez mais. |
| `intervalo_golpe` | 1.0 | Segundos mínimos entre dois golpes. |
| `alcance_golpe` | 20.0 | Distância em que para de andar e golpeia. O chefe tem 1,65 vez mais. |
| `duracao_golpe` | 0.4 | Duração do golpe; o dano sai a 45% dela. |
| `tempo_de_desvio` | 0.28 | Quanto tempo o inimigo mantém o desvio depois de esbarrar num obstáculo, em segundos. Menor, ele treme na frente do tronco; maior, contorna demais. |
| `raio_separacao`, `forca_separacao` | 20.0, 0.9 | Raio e força do empurrão entre inimigos, para o bando não se sobrepor. |
| `eh_chefe` | false | Liga o comportamento de chefe (ver tabela de tipos). |
| `FATOR_AGUA_TERRESTRE` | 0.62 | Fator de velocidade dos terrestres na água. |
| `PORTE_CHEFE` | 1.20 | Escala do chefe quando o perfil não traz `porte`. |
| `ANIMACOES`, `ANIMACOES_CHEFE` | tabelas | Linha, quadros, velocidade e loop de cada animação nas folhas de 48 px (comuns) e 96 px (chefes, 8 direções). |

### Os valores de `tipo`

O valor de `tipo` é escolhido fora daqui. `Planejamento.planejar_inimigos()`
sorteia cada inimigo com `Planejamento.sortear_tipo()`, com peso
`peso_base + peso_por_profundidade × profundidade` tirado de
`Perfis.TIPOS_INIMIGO`; por isso a vespa rareia e o goblin, o lobo e o javali
aparecem mais nas salas fundas (lobo e javali têm peso zero na profundidade 0).
Na sala final, `EntidadesDaSala._promover_chefe()` pega o inimigo mais longe da
entrada, troca o tipo para "brutamontes", liga `eh_chefe` e escolhe
`variante_chefe` por `posmod(pos.x * 7 + pos.y * 13, 4)` entre as chaves de
`Perfis.CHEFES`. Dentro de `inimigo.gd`, o tipo é lido nos pontos da última
coluna.

| `tipo` | Nome no jogo | O que muda no comportamento | Onde o código decide |
|---|---|---|---|
| `"batedor"` | Vespa | Voador: atravessa a água sem custo no A* e sem perder velocidade, e não faz ondulação. Golpe padrão (bote de 85 px/s, deformação leve). | `ignora_agua_no_astar()`, `eh_voador()`, `_physics_process()`, `entrar_na_agua()` |
| `"comum"` | Slime | Anfíbio: atravessa a água sem custo e sem lentidão, mas ondula a água ao passar. Golpe padrão. Também é o tipo padrão da variável. | `ignora_agua_no_astar()`, `eh_voador()` |
| `"brutamontes"` | Goblin | Terrestre (fica a 62% da velocidade na água e o A* evita lagos). No golpe dá um salto e achata na queda. | `ignora_agua_no_astar()`, `_aplicar_fluidez_visual()` |
| `"cacador"` | Lobo | Terrestre. A mais de 48 px mira onde o jogador vai estar (posição mais 0,22 s da velocidade dele), se essa célula for livre. Bote mais rápido (115 px/s) e deformação baixa e esticada. | `_calcular_rumo_inteligente()`, `_golpear()`, `_aplicar_fluidez_visual()` |
| `"investidor"` | Javali | Igual ao caçador: mira à frente, bote de 115 px/s e deformação esticada. A diferença entre os dois está só nos atributos do perfil. | `_calcular_rumo_inteligente()`, `_golpear()`, `_aplicar_fluidez_visual()` |
| chefe (`eh_chefe = true`, `tipo = "brutamontes"`) | Fênix Rubra, Titã de Magma, Devorador Abissal, Cervo Ancestral | `eh_chefe` é testado antes de `tipo` em quase todos os ramos: arte de 96 px em 8 direções, visão 1,35 vez maior, espaço pessoal de 26 px, bote de 130 px/s com salto, recuo ao apanhar de 55 em vez de 115, empurrão a 48%, alcance de golpe 1,65 vez maior. A água depende de `variante_chefe`: "samurai" voa, "abissal" é anfíbio, "magma" e "campeao" são terrestres. | `_ready()`, `configurar()`, `_physics_process()`, `ignora_agua_no_astar()`, `eh_voador()`, `_golpear()`, `receber_dano()`, `aplicar_empurrao()`, `aplicar_cor_da_mutacao()` |

Todos os tipos também usam `tipo` para escolher a textura (`Perfis.TIPOS_INIMIGO[tipo]["textura"]`),
o porte do sprite (`aplicar_cor_da_mutacao()`) e o efeito visual do golpe
(`Efeitos.efeito_ataque_inimigo()`, chamado em `_golpear()`).

| Função | O que faz | Chamada por |
|---|---|---|
| `_ready()` | Entra no grupo "inimigos", monta animações com a textura padrão se a cena não trouxer, enche a vida, liga `animation_finished`, cria a sombra e começa olhando para baixo. | Godot (callback) |
| `configurar(atributos)` | Copia tipo, chefe, variante, vida, dano e velocidade do dicionário do plano, multiplica a percepção, remonta as animações com a arte certa e troca a sombra no chefe. | `EntidadesDaSala.instanciar_inimigos()` |
| `_montar_animacoes(caminho, lado_quadro)` | Recorta a folha em animações usando `ANIMACOES` ou, para chefe com folha de 17 linhas ou mais, `ANIMACOES_CHEFE`; pula linhas que a folha não tem. | `_ready()`, `configurar()` |
| `_physics_process(delta)` | Laço principal: desconta temporizadores, aplica lentidão e clarão, ativa o alerta ao ver o jogador, executa o bote durante o golpe, ou anda pela rota do A* com desvio, separação e fator de água; depois encara, anima e golpeia se estiver ao alcance. | Godot (callback) |
| `_pos_navegacao()` | Centro do colisor em coordenadas da sala, ponto que o A* usa. | `_calcular_rumo_inteligente()` |
| `ignora_agua_no_astar()` | Verdadeiro para quem cruza água sem custo: batedor e comum, ou os chefes "samurai" e "abissal". | `_physics_process()`, `_calcular_rumo_inteligente()`, `DepuradorAStar._draw()` |
| `eh_voador()` | Verdadeiro para o batedor e o chefe "samurai", que não fazem ondulação. | `_physics_process()`, `entrar_na_agua()` |
| `entrar_na_agua()` | Conta mais um lago pisado e solta ondulação se não for voador. | `Decoracoes._on_corpo_entrou_lago()` (sinal `body_entered` do lago) |
| `sair_da_agua()` | Desconta um lago pisado. | `Decoracoes._on_corpo_saiu_lago()` (sinal `body_exited` do lago) |
| `esta_na_agua()` | Verdadeiro se há lago pisado ou se `GeradorMapa.esta_em_agua()` confirma pela posição. | `_physics_process()` |
| `_calcular_rumo_inteligente(para_alvo, distancia)` | Devolve a direção a seguir: recalcula a rota com `Navegabilidade.calcular_rota_astar()` a cada 0,12 s (mirando à frente do jogador para caçador e investidor), descarta pontos já alcançados e aponta para o próximo. Perto do jogador ou sem A*, vai em linha reta. | `_physics_process()` |
| `_aplicar_fluidez_visual(andando)` | Deforma escala e deslocamento do sprite: salto no golpe do chefe e do brutamontes, bote esticado de caçador e investidor, ginga ao andar e respiração parado. | `_physics_process()` |
| `_ativar_alerta()` | Liga a perseguição permanente deste inimigo e de qualquer outro a até 78 px. | `_physics_process()`, `receber_dano()` |
| `_golpear()` | Marca recarga e duração, dá o bote na direção do jogador, toca o ataque e, a 45% da duração, solta o efeito e aplica o dano se o jogador ainda estiver a até 1,65 vez o alcance. | `_physics_process()` |
| `_separacao()` | Soma dos empurrões para longe dos inimigos dentro de `raio_separacao`, mais forte quanto mais perto. | `_physics_process()` |
| `_atualizar_desvio(delta, rumo)` | Ao esbarrar no cenário, escolhe deslizar pela parede no lado que leva ao jogador por 0,28 s e força o A* a recalcular. | `_physics_process()` |
| `_tem_anim_8dir()` | Verdadeiro se é chefe com animações de 8 direções carregadas. | `_animacao_ataque_atual()`, `_encarar()`, `_animar()` |
| `_animacao_ataque_atual()` | Nome da animação de ataque para a direção atual, com recuo para "ataque". | `_physics_process()`, `_golpear()` |
| `_encarar(direcao)` | Atualiza a direção olhada e escolhe a linha da folha: 8 direções no chefe, frente, costas ou lado (espelhado para a direita) nos demais. | `_ready()`, `_physics_process()` |
| `_definir_animacao(nome)` | Troca a animação atual, se existir, voltando ao quadro 0. Não dá play. | `_physics_process()`, `_golpear()`, `_encarar()`, `_animar()`, `_iniciar_morte()` |
| `_animar(movendo)` | Dá play se em movimento; parado, põe a animação idle (ou pausa no quadro 0 se não houver). | `_ready()`, `_physics_process()`, `_golpear()`, `_iniciar_morte()` |
| `aplicar_lentidao(fator, duracao)` | Reduz a velocidade por um tempo (fator entre 0,25 e 1) e tinge o sprite de azul. | ninguém (sem uso) |
| `aplicar_empurrao(direcao, forca)` | Dá um recuo na direção dada, a 48% no chefe. | ninguém (sem uso) |
| `receber_dano(valor)` | Ativa o alerta, tira vida, pisca, recua para longe do jogador, mostra número e impacto; com vida zero inicia a morte. | `_aplicar_dano_area()` de jogador.gd |
| `_iniciar_morte()` | Para, desliga o colisor, sai do grupo "inimigos", emite `morreu` e toca a animação de morte. | `receber_dano()` |
| `_on_animacao_terminou()` | Libera o nó quando a animação de morte acaba. | sinal `animation_finished` do `AnimatedSprite2D` |
| `_fator_mutacao()` | Posição de 0 a 1 da vida sorteada dentro da faixa de ±20% em torno da vida esperada do tipo (no chefe, a do goblin vezes a da variante). | `aplicar_cor_da_mutacao()` |
| `_cor_de_repouso()` | Cor do sprite fora do clarão: azulada se lento, branca caso contrário. | `_physics_process()`, `aplicar_lentidao()`, `aplicar_cor_da_mutacao()` |
| `aplicar_cor_da_mutacao()` | Ajusta a escala do sprite pelo porte do tipo e pela mutação; no chefe usa o porte do perfil e aumenta `alcance_golpe` em 1,65 vez. Apesar do nome, não muda a cor. | `EntidadesDaSala.instanciar_inimigos()` |

## arma.gd (`ArmaNoChao`)

Arma caída no chão, flutuando, que o jogador recolhe com a tecla de interação.
É criada em código (`ArmaNoChao.new()`) por `EntidadesDaSala._criar_arma()`, a
partir de `Planejamento.planejar_armas()`. Pegar é uma troca: a arma que o
jogador carregava volta ao chão no mesmo lugar. Comece por `_texto_da_troca()`
e `_recolher()`.

**Sinais:** `recolhida(arma, substituta)`: emitido ao recolher; `substituta` é a
arma que o jogador largou (vazio se estava desarmado). A
`EntidadesDaSala._on_arma_recolhida()` atualiza o plano da sala e põe a
substituta no chão.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `tipo` | "espada" | Chave em `Perfis.TIPOS_ARMA`; define ícone, cor, folha do arco e fatores. |
| `desgaste` | 1.0 | Multiplicador de ±10% sorteado na geração, aplicado ao dano. |
| `RAIO_COLETA` | 18.0 | Raio da área em que o jogador pode recolher. |
| `PERIODO_FLUTUACAO`, `ALTURA_FLUTUACAO` | 1.9, 2.5 | Período (s) e altura (px) da flutuação. |
| `MAX_DIFERENCAS` | 2 | Quantas diferenças o aviso de troca mostra. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_ready()` | Entra no grupo "armas", monta os filhos e liga os sinais de entrada e saída do corpo. | Godot (callback) |
| `_montar()` | Cria sombra, sprite com o ícone e a cor do perfil, colisor circular e o rótulo de aviso (escondido). | `_ready()` |
| `atributos()` | Dicionário da arma para o jogador: tipo, desgaste, nome, cor, folha e fatores de dano (já com desgaste), alcance, recarga e largura. | `_texto_da_troca()`, `_recolher()` |
| `_process(delta)` | Faz a arma flutuar e, com o jogador perto, mostra o aviso e recolhe ao apertar "interagir". | Godot (callback) |
| `_texto_da_troca()` | Texto do aviso: "pegar X" se desarmado, ou "trocar por X" com as duas maiores diferenças de dano, alcance e cadência em relação à arma atual. | `_process()` |
| `_recolher()` | Uma vez só: guarda a arma atual do jogador, equipa esta, mostra impacto e nome, emite `recolhida` e se libera. | `_process()` |
| `_ao_entrar(corpo)` | Guarda o jogador quando ele entra na área. | sinal `body_entered` |
| `_ao_sair(corpo)` | Esquece o jogador e esconde o aviso quando ele sai. | sinal `body_exited` |

## item_cura.gd (`ItemCura`)

Frasco coletável. O tipo "cura" devolve vida; "vigor", "ligeireza" e "forca"
dão melhorias que duram a masmorra inteira. Os quatro usam `item_cura.tscn` e
mudam só a região do atlas. A `EntidadesDaSala.instanciar_itens()` cria os
frascos a partir de `Planejamento.planejar_itens()`. Comece por `_coletar()`.

**Sinais:** `coletado(item)`: emitido ao coletar; a
`EntidadesDaSala._on_item_coletado()` tira o frasco do plano da sala.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `valor` | 25.0 | Quanto o frasco dá: pontos de vida, de vida máxima, de velocidade ou de dano, conforme o tipo. |
| `tipo` | "cura" | Chave em `Perfis.TIPOS_ITEM`: "cura", "vigor", "ligeireza" ou "forca". |

| Função | O que faz | Chamada por |
|---|---|---|
| `configurar(atributos)` | Copia tipo e valor do plano; aceita o nome antigo "recuperacao" para o valor. | `EntidadesDaSala.instanciar_itens()` |
| `_ready()` | Entra no grupo "itens", liga os sinais de área, cria a sombra e aplica a arte do tipo. | Godot (callback) |
| `_aplicar_arte()` | Duplica o `AtlasTexture` da cena e muda a região para o frasco da cor do tipo. Sem duplicar, todos os frascos trocariam juntos. | `_ready()` |
| `_process(delta)` | Faz o frasco flutuar e, com o jogador em cima, mostra o aviso ("vida cheia" se a cura for inútil) e coleta ao apertar "interagir". | Godot (callback) |
| `_e_util()` | Falso só para a cura com o jogador de vida cheia. | `_process()` |
| `_descricao()` | Texto do aviso por tipo, por exemplo "curar +25". | `_process()` |
| `_coletar()` | Aplica o efeito no jogador (`curar()` ou `melhorar()`), mostra impacto e aviso, emite `coletado` e se libera. | `_process()` |
| `_on_entrou(corpo)` | Guarda o jogador quando ele entra na área. | sinal `body_entered` |
| `_on_saiu(corpo)` | Esquece o jogador e esconde o aviso. | sinal `body_exited` |

## saida.gd (`Saida`)

Passagem para a sala seguinte. O vão no bosque já foi aberto pelo PCG em
`Corredores.abrir_trilha_das_saidas()`; este nó só põe a luz pulsante e a área de
disparo. O `GeradorMapa` cria uma por vão em `_instanciar_saidas()` e a saída
final em `_instanciar_saida_final()`, que só libera quando o grupo "inimigos"
fica vazio. Comece por `_ao_aproximar()`.

**Sinais:** `atravessada(direcao)`: emitido (adiado com `call_deferred`) quando
o jogador entra na área de uma saída liberada; o
`GeradorMapa._on_saida_atravessada()` repassa como `saida_atravessada`, e o Main
troca de sala.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `direcao` | "N" | Lado da sala (N, S, E, W) ou "FIM" na saída final. |
| `escala_luz` | 1.0 | Tamanho da luz; maior na saída final. |
| `raio` | 15.0 (`RAIO_PROXIMIDADE`) | Raio da área de disparo, em px. |
| `exige_sala_limpa` | false | Se verdadeiro, a saída nasce trancada (luz azul) até não haver inimigos. |
| `COR_LUZ`, `COR_TRANCADA` | amarelada, azulada | Cor da passagem liberada e da trancada. |
| `RECUO_LUZ` | 7.0 | Quanto a luz entra na sala a partir do vão. |
| `PERIODO_PULSO` | 1.7 | Período do pulso da luz, em segundos. |
| `ESCALA_HALO`, `ALFA_HALO` | 3.2, 0.34 | Tamanho e opacidade do halo largo atrás do núcleo. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_ready()` | Cria halo e núcleo de luz em modo aditivo (z acima da sombra das bordas), a área de disparo e liga o pulso. | Godot (callback) |
| `_cor_atual(alfa)` | Cor da luz conforme a saída esteja liberada ou trancada, com o alfa dado. | `_ready()`, `_liberar()` |
| `_process(delta)` | Desconta o tempo de armar (0,28 s) e, se trancada, libera assim que não houver inimigo válido no grupo. | Godot (callback) |
| `_liberar()` | Troca a luz para a cor quente com um estouro de escala e confere se o jogador já está em cima. | `_process()` |
| `_pulsar()` | Cria os tweens em loop do brilho, do halo e da escala. | `_ready()`, `_liberar()` (via `tween_callback`) |
| `_ao_afastar(corpo)` | Quando o jogador sai da área, deixa de esperar a saída inicial. | sinal `body_exited` da área |
| `_ao_aproximar(corpo)` | Dispara uma vez só: ignora o jogador que nasceu em cima (ele precisa sair e voltar) e a saída trancada; faz um clarão e emite `atravessada` adiado. | sinal `body_entered` da área, `_liberar()` |
| `_textura_luz()` (static) | Gera uma vez e guarda em cache o disco de luz de 64 px com queda suave. | `_ready()` |

# Referência: testes/

Scripts que rodam a Godot sem janela (`--headless`) e estendem `SceneTree`, ou
seja, são o programa inteiro enquanto rodam. Dois são testes de caracterização:
gravam uma impressão digital do que o gerador e a cena produzem com sementes
fixas e acusam qualquer diferença. Servem para refatorar sem mudar o jogo. O
terceiro mede a taxa de convergência do gerador para o artigo. Rode-os da raiz
do projeto; se o executável tiver outro nome (`godot4`, por exemplo), troque no
comando. Os dois testes saem com código 0 quando passam e 1 quando falham.

## caracterizacao.gd (sem `class_name`)

Teste do núcleo do PCG, sem cena. Para 40 sementes gera seis impressões
digitais (240 no total): a sala, o espaço navegável, o planejamento de entidades
em três profundidades, um candidato com linha do tempo do Modo Observador, o
replay pela metade e o grafo da masmorra. Compara com
`testes/referencia_geracao.txt`. Comece por `_gerar_linhas()`.

Como rodar:

    godot --headless --path . -s res://testes/caracterizacao.gd
    godot --headless --path . -s res://testes/caracterizacao.gd -- --gravar

Quando regravar (`--gravar`): só quando a geração mudar de propósito, por
exemplo um peso da aptidão, uma regra de plantio, um perfil de inimigo, item ou
arma em `Perfis`, ou o número de candidatos. Qualquer chamada nova a `randf()` ou
`shuffle()` no meio do caminho também muda as impressões, mesmo que as salas
pareçam iguais. Rode antes da mudança para ver que está verde, faça a mudança,
rode de novo, confira que as linhas que divergem são as esperadas (uma mudança
no planejamento deve afetar só as linhas "entidades") e só então regrave e
inclua o arquivo de referência no mesmo commit. Mudanças em `entidades/` não
afetam este teste, porque ele não instancia nós.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `REFERENCIA` | "res://testes/referencia_geracao.txt" | Arquivo com as impressões esperadas. |
| `PORTAS` | 4 configurações | Saídas alternadas entre as sementes, para cobrir salas com duas, três e quatro saídas. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_impressao(x)` | Converte qualquer valor em texto (`var_to_str`) e devolve os 12 primeiros caracteres do MD5. | `_gerar_linhas()` |
| `_gerar_linhas()` | Para as sementes 1 a 40, gera sala, matriz, plano de inimigos, itens e armas (profundidades 1, 3 e 6), candidato com eventos, replay e grafo de 12 salas, e devolve uma linha por impressão. | `_initialize()` |
| `_initialize()` | Com `--gravar`, escreve a referência; sem, compara linha a linha, mostra até 10 divergências e sai com 0 ou 1. | Godot (callback do `SceneTree`) |

## caracterizacao_cena.gd (sem `class_name`)

Complemento do teste anterior, para a cena montada. Abre `main.tscn`, escolhe a
primeira opção do menu, espera a partida começar e então carrega as 7 salas de
uma masmorra com semente fixa, registrando a árvore de nós do `GeradorMapa` até
dois níveis: ordem entre irmãos, z_index, visibilidade, cor, posição, escala,
textura e região, material, partículas e o conteúdo das camadas de tiles.
Compara com `testes/referencia_cena.txt`. Comece por `_executar()` e
`_fotografar()`.

Como rodar:

    godot --headless --path . -s res://testes/caracterizacao_cena.gd
    godot --headless --path . -s res://testes/caracterizacao_cena.gd -- --gravar

Quando regravar (`--gravar`): só quando a mudança na cena for intencional. Este
é o teste que pega mudanças em `entidades/`: mexer na sombra do jogador, na
escala de um inimigo, num filho novo da `Saida` ou na ordem em que os nós são
adicionados aparece aqui. Mover um nó de pai pode mudar a ordem de desenho sem
mudar número nenhum, e o teste acusa isso também. Leia as linhas "DIVERGE",
confirme que cada uma vem da sua mudança e só então regrave e faça commit da
referência junto.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `REFERENCIA` | "res://testes/referencia_cena.txt" | Arquivo com a cena esperada. |
| `SALAS` | 7 | Tamanho da masmorra gerada para o teste (semente 424242). |

| Função | O que faz | Chamada por |
|---|---|---|
| `_initialize()` | Instancia `main.tscn` com 6 salas e a põe na raiz. | Godot (callback do `SceneTree`) |
| `_process(_delta)` | Conta quadros; no 40º confirma a primeira opção do `MenuInicial` e, quando o Main está em partida e livre, chama `_executar()` uma vez. Devolve false para continuar rodando. | Godot (callback do `SceneTree`) |
| `_executar()` | Gera um grafo com semente fixa, carrega cada sala com `GeradorMapa.carregar_sala()` (ressemeando por sala, porque as partículas consomem o sorteio global), fotografa a árvore e junta as linhas. | `_process()` |
| `_r(v)` | Formata float, Vector2, Color e Rect2 com casas fixas, para que diferenças mínimas de ponto flutuante não acusem erro. | `_fotografar()` |
| `_fotografar(no, nivel, saida)` | Desce a árvore até o nível 2 e escreve uma linha por nó com as propriedades que afetam o desenho; camadas de tiles viram contagem e impressão das células. | `_executar()`, ela mesma (recursão) |
| `_concluir(linhas)` | Com `--gravar`, escreve a referência; sem, compara, mostra até 12 divergências e sai com 0 ou 1. | `_executar()` |

## medir_convergencia.gd (sem `class_name`)

Mede a taxa de convergência do gerador (Seção 4.4 do artigo). Gera 400 salas com
`PCGCore.CANDIDATOS_PADRAO` candidatos cada, conta quantos candidatos cumprem
todas as restrições rígidas da `Aptidao`, quais restrições falham e se o
candidato retido de cada sala é viável, e compara a convergência medida com a
previsão `1 - (1 - p)^k`. Não é um teste: não há referência nem falha, ele
imprime o relatório e o grava em `testes/resultado_convergencia.txt`.

Como rodar:

    godot --headless --path . -s res://testes/medir_convergencia.gd

Quando rodar de novo: o arquivo é sobrescrito a cada execução, e com as
sementes fixas o resultado só muda se o gerador mudar. Rode depois de mexer em
`Terreno`, `Aptidao`, `PCGCore` ou no número de candidatos, e atualize os números
citados no artigo. Só o tempo em segundos varia entre máquinas.

**Parâmetros que dá para mexer:**

| Nome | Valor | O que controla |
|---|---|---|
| `SALAS` | 400 | Quantas salas são geradas (sementes 7000 a 7399). |
| `SAIDA` | "res://testes/resultado_convergencia.txt" | Onde o relatório é gravado. |
| `PORTAS` | 4 configurações | Saídas alternadas entre as salas. |
| `ORCAMENTOS` | [1, 2, 3, 5, 10, 15] | Valores de k na tabela medida x prevista; os maiores que `CANDIDATOS_PADRAO` são pulados. |

| Função | O que faz | Chamada por |
|---|---|---|
| `_initialize()` | Repete a seleção de `PCGCore.generate()` candidato a candidato com `gerar_e_avaliar_candidato()`, acumula viáveis, violações, convergência por sala e posição do primeiro viável, monta o relatório, imprime, grava e sai. | Godot (callback do `SceneTree`) |
| `_wilson(sucessos, n)` | Intervalo de confiança de Wilson a 95% para uma proporção, como `Vector2(mínimo, máximo)`. | `_initialize()` |
