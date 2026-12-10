# Masmorra Procedural — laboratório visual de PCG

Protótipo de *dungeon crawler* 2D construído na **Godot 4.6.2** para o TCC
*"Um Protótipo de Jogo 2D como Guia Prático para o Desenvolvimento com Geração Procedural de Conteúdo"*
(IFPR Cascavel, orientação de Edmar A. Bellorini).

O jogo é o instrumento, não o objetivo. Ele existe para que os algoritmos de
geração procedural possam ser **observados em execução**, em vez de inspecionados
como matrizes num console. É por isso que ele tem um Modo Observador (com
decomposição algébrica da função de aptidão e gráfico de convergência ao vivo), e
é por isso que quase toda constante que governa a geração está exposta e comentada.

> **Bifurcação do repositório (`master` vs. `jogo-completo`):**
> - **`master` (esta branch):** focada estritamente nos conceitos matemáticos, algoritmos e validação científica de **PCG** para o TCC (Simplex Noise + *Thresholding*, busca *Generate-and-Test* com decomposição termo a termo da função de aptidão $F(M)$, Teoria dos Grafos com `AStar2D` e BFS, *Blob Autotiling* canônico de 47 peças e Reserva Espacial).
> - **`jogo-completo` (`git checkout jogo-completo`):** preserva a versão expandida como *Action-RPG* completo (sistema de 4 magias elementais e mana, combos de 3 golpes com *finishers* especiais e 18 variantes de afinidade de armas).

---

## Rodando

Abra a pasta do projeto na Godot 4.6.2 e execute (F5). A cena principal é
`main.tscn`. Não há dependências além da própria engine.

Pela linha de comando:

```bash
godot --path .                 # abre o jogo
godot --headless --path .      # só valida que tudo compila (deve sair sem erros)
```

**Controles.** `WASD` move · `J` ataca · `Shift` esquiva · `E` recolhe item ou
troca de arma · `R` regenera a sala atual · `M` liga e desliga o minimapa ·
`F2` mostra as rotas A* · `F11` alterna Tela Cheia · `Esc` abre o Menu de Pausa.

**O ciclo de uma partida.** Nada é gerado antes de você escolher o modo na tela
inicial. Morrer ou vencer gera outra masmorra no mesmo modo. No Menu de Pausa,
**trocar de modo** e **voltar à tela inicial** encerram a masmorra em curso: o
mapa é desmontado e a próxima nasce do zero. Em toda masmorra nova o personagem
também é novo — sem a arma, as melhorias e a vida da anterior.

No Modo Observador: `Espaço` pausa e retoma · `1 2 3 4` ajustam a velocidade
(0,5× a 4×) · `←` e `→` percorrem a linha do tempo da geração, passo a passo,
**nos dois sentidos** · `A` inverte o sentido · `Home` e `End` saltam ao início
e ao fim · `Enter` avança ou conclui a etapa · `R`, fora de uma geração em
curso, gera a sala atual de novo.

O Modo Observador começa **pausado** (`iniciar_pausado`, no inspetor do
`GeradorMapa`): a tela mostra o primeiro candidato e espera o `Espaço`.

A primeira sala tem profundidade 0 e, por projeto, nenhum inimigo. Nela, a
terceira etapa do Modo Observador explica por que não há nada a narrar; a
narração das entidades propriamente dita aparece a partir da segunda sala —
atravesse uma saída para vê-la.

---

## Por onde começar a ler

**O [manual do código](docs/manual/README.md) é o ponto de partida.** Ele explica
cada parte do gerador, o que mudar para alterar a geração e o que acontece no
jogo quando se muda, com medições e imagens comparando a mesma sala antes e
depois. Traz também receitas testadas (bioma novo, forma nova, critério novo na
aptidão), exercícios com o resultado esperado e a referência de todas as
funções de todos os scripts.

O código está em quatro pastas. Cada pasta responde a uma pergunta, e cada
arquivo abre com um parágrafo dizendo o que faz, quem o usa e por onde começar.

| Pasta | Pergunta | Conhece a tela? |
|---|---|:---:|
| `pcg/` | O que vai em cada sala? | não |
| `mundo/` | Como a sala aparece na cena? | sim |
| `entidades/` | Como cada coisa viva se comporta? | sim |
| `interface/` | Como a partida flui, e o que fica na tela? | sim |

A fronteira mais importante é a primeira linha: **nenhum arquivo de `pcg/` toca
em nós da Godot.** É isso que permite testar o gerador sem abrir janela.

### `pcg/` — o núcleo, um arquivo por conceito do artigo

| Arquivo | Linhas | Responde | Artigo |
|---|---:|---|---|
| **`pcg_core.gd`** | 112 | **Comece aqui.** O laço Gerar-e-Testar, e só ele | §2.2.1 |
| **`aptidao.gd`** | 155 | O que é um bom mapa — os pesos, nomeados | §2.2.2 |
| **`terreno.gd`** | 302 | De onde sai um candidato: ruído, limiar, vegetação | §2.3.1 |
| `navegabilidade.gd` | 111 | O que bloqueia, e o que é alcançável | §2.3.2 |
| `corredores.gd` | 129 | As saídas, e a faixa livre diante delas | — |
| `matriz_sala.gd` | 195 | O que cada número da matriz significa | §5.2 |
| `perfis.gd` | 137 | Os números de balanceamento das entidades | GDD §3.1 |
| `planejamento.gd` | 177 | Onde cada entidade nasce, e com que atributos | §5.4 |
| `grafos_salas.gd` | 314 | Quais salas existem e como se ligam | §2.3.2 |
| `formas.gd` | 108 | O contorno da sala: retângulo, L, T, cruz | — |
| `biomas.gd` | 115 | O mesmo algoritmo com outros parâmetros | — |

Lidos nesta ordem — `pcg_core`, `terreno`, `aptidao` —, os três primeiros são o
algoritmo inteiro, em cerca de 550 linhas.

### `mundo/` — da matriz para a cena

| Arquivo | Linhas | Faz |
|---|---:|---|
| `gerador_mapa.gd` | 393 | Orquestra: pede a sala ao núcleo e chama os módulos abaixo |
| `autotile.gd` | 181 | Pinta os tiles por máscara de bits de 47 peças (§5.2) |
| `decoracoes.gd` | 122 | Árvores e pedras como nós, para o Y-Sort |
| `entidades_da_sala.gd` | 199 | Inimigos, frascos e armas, a partir dos planos |
| `modo_observador.gd` | 560 | A ferramenta didática, nas três etapas (§4.3.1) |
| `ambiente.gd` | 562 | Sombra (que segue a forma), luz coada, partículas, clima e a aparência de cada bioma |
| `efeitos.gd` | 301 | *Autoload* de retorno visual: dano, impacto, sombras |

Antes de mexer em `z_index` em qualquer lugar, leia o bloco **PILHA DE CAMADAS**
no topo de `gerador_mapa.gd`: a ordem de desenho é decidida ali, e a regra que a
mantém coerente também.

### `entidades/` e `interface/`

`jogador.gd` (543), `inimigo.gd` (320), `saida.gd` (202), `arma.gd` (183) e
`item_cura.gd` (125), com as cenas correspondentes. Em `interface/`, `main.gd`
conduz a partida — abertura, pausa, opções, troca de sala, vitória, derrota —,
e `hud.gd`, `minimapa.gd`, `menu_pausa.gd`, `menu_opcoes.gd`,
`fundo_parallax.gd`, `vinheta.gd` e `menu_inicial.gd` são as camadas de tela.

O antigo **Painel de Laboratório** (tecla `L`: semente, bioma, forma, limiares e
pesos ajustados em tela) saiu do jogo e ficou guardado em
`trabalhos_futuros/painel_laboratorio/`, pasta que a Godot ignora. O README de
lá diz o que é preciso religar para trazê-lo de volta.

O minimapa (`minimapa.gd`) desenha cada sala na posição do grafo, com a
forma real e a cor do bioma. No Modo Jogo há névoa: salas visitadas inteiras,
vizinhas só em contorno, o resto oculto. No Modo Observador mostra o grafo
inteiro com a profundidade de cada sala escrita nela.


Em `ferramentas/`:

- `montar_biomas.py` gera as folhas de arte de cada bioma em `arte/biomas/`,
  recolorindo as do bioma-base por família de matiz.
- `experimentos/rodar.py` mede o efeito de mudar uma constante ou uma linha do
  gerador: aplica a mudança numa cópia do projeto, gera 60 salas com sementes
  fixas e imprime os números (ver o capítulo "Medindo as suas mudanças" do
  manual).
- `conferir_so_comentarios.py` confere que uma revisão de comentários não
  alterou nenhuma linha de código.

---

## Os parâmetros que valem mexer

É isto que torna o projeto um laboratório. Todos os valores abaixo estão
comentados no código, com a razão de serem o que são.

### Busca — `pcg/pcg_core.gd`

`CANDIDATOS_PADRAO` (15) é o orçamento da busca: quantos candidatos disputam cada
sala. Medido sobre 400 salas retangulares da clareira com 4 saídas
(`ferramentas/experimentos/medicoes_tcc.json`):

| Candidatos | Nota média | Árvores (mínimo) | Custo por sala |
|---:|---:|---:|---:|
| 1 | 46,3 | 4,8 (1) | 4 ms |
| 5 | 109,3 | 6,1 (4) | 21 ms |
| **15** | **119,8** | **6,8 (5)** | **61 ms** |
| 50 | 128,6 | 7,4 (6) | 204 ms |

O custo cresce em linha reta e o ganho encolhe — é o retorno decrescente da busca
aleatória, e o motivo de o valor ser 15. Em **1**, sem filtro nenhum, aparecem
salas com uma única árvore: rode o Modo Observador com 15 e veja exatamente essas
salas sendo descartadas.

### Aptidão — `pcg/aptidao.gd`

São os pesos que definem o que o algoritmo considera um bom mapa. Todos têm nome:

| Constante | Valor | Quando pesa | Natureza |
|---|---:|---|---|
| `PENA_SAIDA_INALCANCAVEL` | −5000 | alguma saída não é alcançável | rígida |
| `PENA_POUCAS_ARVORES` | −1000 | menos de `MIN_ARVORES` (3) árvores | rígida |
| `PENA_ENTULHO_ISOLADO` | −200 | pedra ou arbusto na terra, sem grama por perto | rígida |
| `PENA_POR_PONTO_DE_COBERTURA` | −20 / ponto | cobertura abaixo de `COBERTURA_MINIMA` (95%) | rígida |
| `PENA_POR_ARVORE_EXCEDENTE` | −50 / árvore | acima de `MAX_ARVORES` (8) | flexível |
| `PENA_POR_ENTULHO_EXCEDENTE` | −20 / peça | acima de `MAX_ENTULHO` (12) | flexível |
| `BONUS_POR_ARVORE` / `_ENTULHO` | +15 / +2 | dentro das faixas | flexível |

O cabeçalho de `aptidao.gd` traz três experimentos medidos. Dois deles mostram
mais quando **não** mudam nada: zerar a pena da saída trancada não faz aparecer
sala trancada nenhuma, porque `corredores.gd` já impede o problema na geração; e
subir o teto de árvores para 30 não produz florestas, porque `terreno.gd` não
consegue plantar mais de ~8. **A aptidão só escolhe entre o que o gerador
produz.** Para mudar o que é produzido, o lugar é o terreno.

### Terreno — `pcg/terreno.gd`

Três campos de Simplex independentes, nomeados no topo do arquivo. Frequência
menor produz manchas maiores e mais contínuas; limiar maior, menos grama.

| Constante | Valor | Governa |
|---|---:|---|
| `FREQUENCIA_TERRENO` / `LIMIAR_GRAMA` | 0,04 / 0,0 | A fronteira entre terra e grama |
| `FREQUENCIA_ARVORES` / `LIMIAR_ARVORES` | 0,15 / 0,0 | Onde os bosques podem nascer |
| `FREQUENCIA_ENTULHO` / `LIMIAR_ENTULHO` | 0,10 / 0,2 | Onde pedras e arbustos podem nascer |
| `CHANCE_ARVORE` / `DIST_MIN_ENTRE_ARVORES` | 0,20 / 8 | Quantas árvores cabem num bosque |
| `OBSTACULOS_MIN` / `OBSTACULOS_MAX` | 0 / 2 | Poças de mato no interior |

### Formas — `pcg/formas.gd`

Cada sala, exceto a de entrada, sorteia um contorno: o retângulo, um **L**
(um canto cortado), um **T** (dois) ou a **cruz** (quatro). O corte é de 16x9
células numa sala de 40x25 — o maior que não encosta nos corredores das saídas —,
e por isso qualquer forma é segura com qualquer combinação de saídas.
`PESOS_FAMILIA` (retângulo 3, L 4, T 2, cruz 1,5) controla a frequência.

Os limites de árvores e entulho da aptidão acompanham a **área jogável** da
forma (`fracao_jogavel`). Com limites absolutos, a cruz — que tem 42% da área —
só era viável em 26,7% dos candidatos; com os limites proporcionais, entre 91% e
99%.

### Biomas — `pcg/biomas.gd`

Um bioma não é código novo: é um dicionário que sobrescreve constantes do
Terreno e da Aptidão. O tronco da masmorra é sempre **clareira**; cada ramo
lateral recebe **outono**, **inverno**, **seco** ou **pântano**. Medido em
sementes fixas: o seco tem 56% de terra e 16 pedras por sala; o pântano, 3,6% de
mato; o inverno, 77% de neve e 4 árvores — todos com 96% a 100% de candidatos
viáveis.

O inverno guarda a lição mais útil: baixar só `CHANCE_ARVORE` não reduziu as
árvores, porque a seleção entre 15 candidatos escolhia os mais arborizados. Foi
preciso mudar também o teto da aptidão (`MAX_ARVORES`). A busca desfaz um
ajuste no gerador se a aptidão não concordar com ele.

### Entidades — `pcg/perfis.gd` e `pcg/planejamento.gd`

`perfis.gd` são só números: os cinco tipos de inimigo (`Vespa`, `Slime`, `Goblin`,
`Lobo`, `Javali`), os quatro itens consumíveis (`Cura`, `Vigor`, `Ligeireza`,
`Força`), os seis estilos de arma (`Adaga`, `Espada`, `Sabre`, `Machado`,
`Lança`, `Martelo` — sem dominância de Pareto nos 30 pares ordenados) e as quatro
variantes de chefe final em 8 direções, com as faixas de mutação (`MUTACAO_MAX`
±20%, `MUTACAO_ITEM` ±10%). `planejamento.gd` tem as distâncias mínimas — da
entrada, entre inimigos, entre itens — que impedem a dificuldade de virar
armadilha.

### Topologia da masmorra — `grafos_salas.gd`

| Constante | Padrão | Efeito |
|---|---:|---|
| `RAMO_MIN` / `RAMO_MAX` | 3 / 7 | Comprimento de cada ramo, em salas |
| `CHANCE_SEGUIR_RETO` | 0,62 | Probabilidade de o ramo não virar a cada passo. Valores altos dão corredores; baixos, novelos |
| `FRACAO_TRONCO` | 0,45 | Que fração das salas forma o tronco principal antes de começarem as ramificações |
| `PESO_BIFURCACAO` | 4 | O quanto salas de passagem são preferidas às pontas na hora de bifurcar. Em **1**, as bifurcações viram sorteio uniforme e a masmorra fica mais estrelada |

### Dificuldade e ambientação

Ajustáveis **pelo inspetor da Godot**, no nó `GeradorMapa` de `main.tscn` — não
exigem editar código:

`inimigos_na_sala_inicial` (0) · `inimigos_por_profundidade` (1) ·
`inimigos_maximo` (5) · `itens_por_sala` (1) · `armas_por_sala` (1) ·
`profundidade_minima_de_arma` (1) · `width` (40) · `height` (25)

E no mesmo inspetor, a categoria **Modo Observador**: `modo_observador`,
`velocidade_observador` (0,4) e `iniciar_pausado`.

Constantes de atmosfera, em `mundo/ambiente.gd`: `SOMBRA_ENTRADA` (28),
`SOMBRA_SAIDA` (64) e `SOMBRA_FORCA` (0,34) definem o quanto a mata fecha em
volta da clareira;
`POLEN_QUANTIDADE` (34), `VAGALUMES_QUANTIDADE` (26) e `FOLHAS_QUANTIDADE` (11)
controlam as partículas; `CLIMA_ENTRADA`, `CLIMA_FUNDO` e `CLIMA_FINAL`, a paleta
por profundidade.

---

## O que o gerador faz, em uma passada

**Uma vez por partida**, `GrafoSalas` cresce a masmorra por ramificação, valida a
conectividade com `AStar2D`, mede a profundidade de cada sala por busca em
largura e promove a mais profunda a sala final.

**A cada sala visitada**, `PCGCore` sorteia 15 candidatos independentes. Cada um
recebe uma nota da função de aptidão — que inclui uma busca em largura para
provar que todas as saídas são alcançáveis — e o melhor é retido. Os outros 14
são descartados e não influenciam nada.

Essa última frase é a definição da técnica: **não há população que persista, nem
seleção de pais, nem cruzamento, nem herança entre candidatos.** Isso é
Gerar-e-Testar (*Generate-and-Test*), o membro mais elementar da família
*Search-Based PCG* — e não um algoritmo evolutivo. A justificativa da escolha
está na Seção 4.3 do artigo.

Retido o melhor candidato, `GeradorMapa` o desenha — por `Autotile`, com máscara de
bits de **47 peças** (oito bits: quatro lados e quatro cantos diagonais, com um
canto só entrando na máscara quando os dois lados adjacentes a ele também são do
mesmo terreno) e instancia as entidades com perfis sorteados pela profundidade.

---

## Testes

Dois testes de caracterização, em `testes/`. Não verificam se o gerador está
*certo* — verificam se ele continua fazendo **exatamente o mesmo** que fazia.
É o que permite refatorar com segurança: quando o código só muda de lugar, nada
pode mudar.

```bash
godot --headless --path . -s res://testes/caracterizacao.gd       # o núcleo
godot --headless --path . -s res://testes/caracterizacao_cena.gd  # a cena
```

- **`caracterizacao.gd`** — 240 impressões digitais de 40 sementes: as salas, a
  linha do tempo do Modo Observador, as entidades planejadas e o grafo. Um
  limiar alterado em 0,01 faz 186 delas divergirem.
- **`caracterizacao_cena.gd`** — a árvore de nós do mundo inteira em sete salas:
  a ordem de cada nó, a camada, a posição, a textura, o material. Pega o que o
  primeiro não vê: um nó que mudou de pai e passou a ser desenhado por cima de
  outro.

Saem com código 0 se tudo bate e 1 se algo diverge, listando o quê.

Há ainda `medir_convergencia.gd`, que não é teste — não passa nem falha: mede a
taxa de convergência do gerador e grava o relatório em
`resultado_convergencia.txt`. Quando o
comportamento muda **de propósito** — um peso da aptidão, uma regra de plantio —,
a referência é regravada acrescentando `-- --gravar` ao comando.

Os dois foram escritos para a divisão do PCGCore e do GeradorMapa em outubro de
2026. As 240 impressões digitais foram gravadas *antes* da divisão, com o código
antigo, e saíram idênticas depois. O teste de cena achou, logo na primeira
execução, um vazamento real: as paredes invisíveis da sala acumulavam um conjunto
a cada duas salas.

---

## Documentação

| Onde | O quê |
|---|---|
| `docs/manual/` | O manual do código: como cada parte funciona, o que mudar e o que acontece |
| `Latex/GUIA_DAS_FORMULAS.md` | Cada fórmula do artigo em uma frase, onde ela está no código e as perguntas prováveis da banca |
| `Latex/sbc-template.tex` | O artigo. Compile com `latexmk -pdf sbc-template.tex` |
| `Latex/GDD_Dungeon_Procedural_TCC.docx` | Game Design Document, revisão 3. **Não edite à mão**: é gerado por `node Latex/montar_gdd.js` |
| `Latex/MUDANCAS_vs_ARTIGO.md` | Registro seção a seção do que o protótipo faz e do que o artigo dizia. Útil para entender *por que* o texto foi corrigido |
| `Latex/figuras/*.mmd` | Fontes dos diagramas. Regere com `Latex/figuras/gerar.sh` |
| `arte/LICENCA_*.txt` | Licença de cada pacote de arte usado |

`export_godot*.py` despejam o código inteiro num `.txt` para servir de contexto a
uma IA. O resultado **não é documentação** — envelhece em dias. Está no
`.gitignore` de propósito: regenere quando precisar, não guarde.


### Regerando figuras — leia antes

Use **sempre** `Latex/figuras/gerar.sh`, nunca o `mmdc` direto. O mermaid-cli roda
um Chromium próprio cujo fontconfig embutido escreve *symlinks* em
`~/.cache/fontconfig` que fazem qualquer aplicação Qt sofrer SEGV — foi o que
derrubou o plasmashell em 23/09/2026. O script isola o cache e confere ao final
se algo escapou. O motivo completo está comentado dentro dele.

As dependências de Node (`npm install`) não estão versionadas. O mermaid ainda
baixa um Chromium de ~650 MB para `~/.cache/puppeteer` na primeira execução.

---

## Licença

O código é distribuído sob a licença MIT e a documentação escrita pelo autor,
sob a CC BY 4.0. As artes e a fonte de terceiros **não** fazem parte dessas
licenças: cada uma segue a licença do seu autor, listada abaixo. Detalhes em
[`LICENSE`](LICENSE).

## Créditos de arte

| Arte | Autor | Licença |
|---|---|---|
| Avatar (`arte/FoxCharacter/`, convertido em raposa) | Gamekrazzy — [8-direction Top Down Character](https://gamekrazzy.itch.io/8-direction-top-down-character) | Domínio público, por declaração do autor. Ver `arte/LICENCA_FoxCharacter.txt` |
| Fonte `BoldPixels.ttf` | **BoldPixels by YukiPixels** — [yukipixels.itch.io/boldpixels](https://yukipixels.itch.io/boldpixels) | [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/deed.pt_BR), usada sem alteração |
| Terreno (`arte/terreno.png`) | SnowHex — Pixel Plains | ver `arte/LICENCA_PixelPlains.txt` |
| Vegetação e rochas (`arte/vegetacao.png`) | Cainos ([Pixel Art Top Down Basic](https://cainos.itch.io/pixel-art-top-down-basic)) e Game Endeavor ([Mystic Woods Free](https://game-endeavor.itch.io/mystic-woods)) | Uso livre em projetos gratuitos e comerciais — ver `arte/LICENCA_Vegetacao_Cainos_MysticWoods.txt` |
| Chefes *Tengu Alado* e *Guardião Tanuki*, água animada, armas, itens e magias | Pixel-Boy e AAA — [Ninja Adventure Asset Pack](https://pixel-boy.itch.io/ninja-adventure-asset-pack) | [CC0 1.0 Universal (Domínio Público)](https://creativecommons.org/publicdomain/zero/1.0/) — ver `arte/LICENCA_NinjaAdventure_CC0.txt` |
| Inimigos regulares e chefes *Titã de Magma* / *Devorador Abissal* (`arte/inimigo_*.png`) | CraftPix — *Free Field Enemies*, *Free Top-Down Hunt Animals* e *Free Slime Mobs* | CraftPix Freebie License (uso livre ilimitado) — ver `arte/LICENCA_CraftPix.txt` |
| Frascos base (`pocoes.png`) | Artisan of Artifacts — Velmora Realms Free | ver `LICENCA_ASSETS_VelmoraRealms.pdf` |
| Biomas (`arte/biomas/*/`) | Recoloridos por `ferramentas/montar_biomas.py` a partir do terreno e da vegetação acima | Herdam a licença de cada original |
| Barra de vida (`arte/barra_vazia.png`, derivada de `MediavelFree.png`) | **origem não identificada** | **pendente** |

---

## Estado

Jogo e documentos compilam sem erros nem avisos. Medições em execução
automatizada da engine em modo *headless*:

- **Desempenho** — geração de uma sala (15 candidatos) em 350 salas de 25
  masmorras: média de 58 ms, pior caso 87 ms (varia alguns ms entre execuções).
- **Navegabilidade** — as mesmas 350 salas: nenhuma saída inalcançável, 100% da
  área livre acessível; a busca em largura alcança todas as salas.
- **Instanciação** — 1.937 entidades planejadas nessas 25 masmorras, nenhuma sob
  a copa. Reproduza estes três itens com
  `godot --headless --path . -s res://testes/medir_artigo.gd`.
- **Alcance expressivo** — nas 350 salas das mesmas masmorras, obstáculos de 3,7%
  a 18,4% e terra de 3,5% a 83%, com cada bioma numa região própria; o caminho
  entre saídas é quase sempre reto. A diferença célula a célula entre duas salas
  (49%) não serve como medida de variedade: uma sala embaralhada ao acaso
  difere mais (67%). Reproduza com
  `godot --headless --path . -s res://testes/medir_alcance.gd` e redesenhe os
  gráficos com `python3 Latex/figuras/graficos_resultados.py`.
- **Balanceamento de armas** — zero pares dominados entre os seis perfis (30 pares ordenados).
- **Mapas desenhados à mão** — dez mapas avaliados pela função de aptidão: os
  dois com defeito são reprovados, mas, entre os válidos, a nota só acompanha a
  quantidade de árvores e pedras (o mapa enfileirado empata com o original, e o
  único caminho sinuoso tem a menor nota). Reproduza com
  `godot --headless --path . -s res://testes/avaliar_mapas_manuais.gd`.
- **Tamanho da sala** — dobrar as dimensões da grade (área ×4) multiplica o
  tempo por cerca de 4,8. Reproduza com
  `godot --headless --path . -s res://testes/medir_tamanho.gd`.
- **Convergência** — 6.000 candidatos em 400 salas: 97,6% viáveis (IC 95%:
  97,2% a 98,0%); o candidato retido foi viável em todas as salas, e o primeiro
  viável nunca demorou mais de dois. Reproduza com
  `godot --headless --path . -s res://testes/medir_convergencia.gd`.

  O número alto **não vem da busca**: as regras de construção (o corredor
  protegido, o entulho rente à grama) já impedem as falhas que as restrições
  rígidas puniriam. A busca serve à qualidade dentro do espaço viável — ver a
  tabela de `CANDIDATOS_PADRAO` acima.

**Pendências conhecidas:**

1. **Moldura da barra de vida**: `arte/barra_vazia.png` (derivada de `Sprites/MediavelFree.png`) não veio com arquivo de licença identificado. Todas as demais artes de cenário, vegetação, água, armas, itens, magias, inimigos e chefes já estão integralmente documentadas nos arquivos `arte/LICENCA_*.txt`.
2. A licença do FoxCharacter é uma declaração do autor num **comentário** da
   página do itch.io. Vale guardar uma captura de tela dela antes da entrega
   (ver `arte/LICENCA_FoxCharacter.txt`).
