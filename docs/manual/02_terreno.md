# 2. O terreno

Arquivo: [`pcg/terreno.gd`](../../pcg/terreno.gd). Funções:
[referência](referencia/pcg.md#terrenogd-terreno).

`Terreno.gerar(m)` monta um candidato do zero, sempre na mesma ordem. Cada
passo é uma função:

| Passo | Função | O que faz |
|---|---|---|
| 1 | `_fatiar_ruido` | Lê um ruído Simplex em cada célula. Acima do limiar vira grama; abaixo, terra. A moldura de 2 células vira grama, e os vãos das saídas, terra. |
| 1b | `_aplicar_forma` | Transforma os cantos que a forma da sala corta em mata fechada (capítulo 4). |
| 2 | `_espalhar_obstaculos` | Tenta abrir de 0 a 2 lagos redondos no meio da grama. |
| 3 | `Corredores.abrir_trilha_das_saidas` | Abre uma trilha de terra diante de cada saída, entrando seis células na sala, e marca uma faixa protegida onde nada sólido pode nascer. |
| 4 | `_plantar_vegetacao` | Planta árvores e depois pedras e arbustos, guiados por mais dois ruídos. |
| 5 | `_espalhar_folhas` | Espalha flores e tufos de grama, por passeio aleatório. |

Os valores que controlam tudo isso são as constantes do topo do arquivo. Todas
passam pela função `_p()`, que deixa o bioma da sala trocar o valor (capítulo
4). Na clareira, o bioma padrão, valem as constantes como estão.

Referência para as comparações abaixo, com os valores padrão (60 salas
retangulares de clareira, 15 candidatos cada):

| terra | grama | árvores | entulho | nota F\* | candidatos viáveis |
|---:|---:|---:|---:|---:|---:|
| 45,7% | 54,2% | 6,8 | 8,7 | 119,4 | 97,2% |

---

## 1. Ruído e limiar: quanto é terra e quanto é grama

```gdscript
const FREQUENCIA_TERRENO = 0.04
const LIMIAR_GRAMA = 0.0
```

O ruído Simplex devolve, para cada célula, um número entre -1 e 1 que varia
suavemente: células vizinhas têm valores parecidos. O limiar corta esse campo
contínuo em duas classes. É a linha central de `_fatiar_ruido`:

```gdscript
if ruido.get_noise_2d(x, y) > limiar:
    m.grid[x][y] = MatrizSala.GRAMA
else:
    m.grid[x][y] = MatrizSala.TERRA
```

### `LIMIAR_GRAMA`: a proporção entre terra e grama

![LIMIAR_GRAMA](img/limiar_grama.png)

| Valor | Terra | Árvores | Nota F\* | Viáveis |
|---:|---:|---:|---:|---:|
| -0,3 | 23,7% | 7,9 | 136,8 | 100% |
| **0,0** | **45,7%** | **6,8** | **119,4** | **97,2%** |
| 0,3 | 73,2% | 4,7 | 84,0 | 52,6% |
| 0,6 | 97,1% | 0,8 | -916,1 | 0,6% |

Subir o limiar deixa menos grama. Como as árvores só nascem na grama, elas
diminuem junto, e a partir de 0,3 metade dos candidatos falha por ter árvores
de menos (o mínimo é 3). Em 0,6 a sala vira um descampado de terra, e quase
nenhum candidato é viável: a busca não tem o que escolher. Uma mudança no chão
mexeu na vegetação e na nota, porque os passos dependem uns dos outros.

### `FREQUENCIA_TERRENO`: o tamanho das manchas

![FREQUENCIA_TERRENO](img/frequencia_terreno.png)

| Valor | Terra | Viáveis | O que se vê |
|---:|---:|---:|---|
| 0,015 | 19,9% | 68,8% | manchas enormes; muitas salas saem quase inteiras de grama ou de terra |
| **0,04** | **45,7%** | **97,2%** | manchas do tamanho de um terço da sala |
| 0,10 | 53,2% | 100% | manchas pequenas e recortadas |
| 0,25 | 53,8% | 100% | um xadrez fino, quase ruído |

A frequência é quantas "ondas" do ruído cabem por célula. Frequência baixa dá
manchas grandes e contínuas; alta, manchas pequenas. Com 0,015 a mancha fica
maior que a sala, e a sala inteira cai de um lado só do limiar. Medindo os
candidatos um a um: 23% deles saíram com menos de 20% de grama, e 90% desses
não tinham árvores suficientes. Daí a viabilidade de 69%.

A tabela, porém, mostra só 19,9% de terra. É que ela descreve o mapa
**escolhido**, e a busca prefere os candidatos cheios de grama, onde cabem mais
árvores. A busca esconde parte do efeito: quem olhar só o resultado final acha
que frequência baixa dá salas verdes.

Note que frequências altas deram **notas maiores** (129 e 131) e 100% de
viabilidade, embora o mapa fique feio. A aptidão conta árvores e pedras; ela
não sabe o que é uma mancha bonita. Voltaremos a isso no capítulo 3.

### Experimentando com a fórmula do limiar

A linha do limiar é a parte mais simples de trocar e a que mais muda a cara da
sala. Duas variações:

![fórmulas do limiar](img/ruido_formula.png)

- **Ruído branco**: troque `ruido.get_noise_2d(x, y)` por
  `randf_range(-1.0, 1.0)`. Cada célula sorteia sozinha, sem olhar as vizinhas,
  e o chão vira sal e pimenta. É o que o ruído coerente evita, e o motivo de
  ele existir.
- **Trilhas finas**: troque a condição por
  `absf(ruido.get_noise_2d(x, y)) > 0.12`. Agora só vira terra onde o ruído
  está perto de zero, isto é, na fronteira entre o que seriam duas manchas. O
  resultado são caminhos estreitos e sinuosos no meio da grama.

As duas variações tiveram 100% de candidatos viáveis e notas **mais altas** que
o padrão (133 e 139). De novo: a aptidão não mede a forma do chão, só o que
está em cima dele.

---

## 2. Lagos

```gdscript
const OBSTACULOS_MIN = 0
const OBSTACULOS_MAX = 2
```

Para cada tentativa, `_espalhar_obstaculos` sorteia um ponto. O lago só é
aberto se o ponto for grama e **nenhuma** célula num quadrado 7x7 em volta for
terra. A regra impede que um lago corte uma trilha, mas recusa a maioria das
tentativas: com o padrão, a água ocupa só 0,1% da área.

![lagos](img/lagos.png)

| OBSTACULOS | Água | Viáveis |
|---|---:|---:|
| **0..2** | **0,1%** | **97,2%** |
| 2..6 | 0,6% | 95,0% |
| 6..10 | 0,8% | 91,4% |

Dez tentativas por sala resultam em menos de 1% de água. Se o objetivo for
ter mais lagos, a mudança que funciona é afrouxar a regra (por exemplo, olhar
um quadrado 5x5 em vez de 7x7: troque `range(-3, 4)` por `range(-2, 3)`), ou
premiar água na aptidão (capítulo 3, receita "premiar água").

---

## 3. Trilhas das saídas

Arquivo: [`pcg/corredores.gd`](../../pcg/corredores.gd).

```gdscript
const PROFUNDIDADE_CORREDOR = 5
const LARGURA_CORREDOR = 2
```

Para cada saída, `abrir_trilha_das_saidas` cava uma trilha de terra diante
dela, que entra `PROFUNDIDADE_CORREDOR + 1` células na sala (6, no padrão), e
marca uma faixa protegida de `2 * LARGURA_CORREDOR + 1` células de largura (5,
no padrão). Nada sólido nasce dentro dela. A trilha não chega ao centro da
sala: o resto do caminho entre as saídas depende do terreno sorteado.

| LARGURA_CORREDOR | Terra | Árvores | Viáveis |
|---:|---:|---:|---:|
| 0 | 41,5% | 7,2 | 98,2% |
| 1 | 44,1% | 6,9 | 97,4% |
| **2** | **45,7%** | **6,8** | **97,2%** |
| 4 | 49,0% | 6,2 | 91,4% |

Mesmo com largura 0 nenhuma saída ficou trancada: a trilha de uma célula ainda
é cavada e protegida. Uma faixa larga demais (4) tira espaço das árvores e
aumenta as salas com árvores de menos. O valor 2 deixa a passagem confortável
para o jogador sem roubar a sala.

---

## 4. Vegetação: árvores, pedras e arbustos

```gdscript
const FREQUENCIA_ARVORES = 0.15
const LIMIAR_ARVORES = 0.0
const CHANCE_ARVORE = 0.20
const DIST_MIN_ENTRE_ARVORES = 8.0

const FREQUENCIA_ENTULHO = 0.1
const LIMIAR_ENTULHO = 0.2
const CHANCE_ENTULHO = 0.15
const DIST_MIN_ENTRE_ENTULHO = 4.0
```

Uma árvore nasce numa célula se **todas** estas condições valem:

1. a célula é grama;
2. o ruído de árvores (um segundo Simplex) passa de `LIMIAR_ARVORES`;
3. um sorteio passa de `CHANCE_ARVORE`;
4. não há outra árvore a menos de `DIST_MIN_ENTRE_ARVORES` células;
5. as 4x6 células da arte estão livres (sem água, sem outro objeto);
6. a árvore não invade a faixa protegida de uma saída.

Pedras e arbustos seguem a mesma ideia, com o terceiro ruído, e uma condição a
mais: precisam ter grama por perto (`tem_grama_por_perto`). Uma pedra no meio
da terra entupiria a trilha.

### Quantas árvores

![CHANCE_ARVORE](img/chance_arvore.png)

| CHANCE_ARVORE | Árvores | Nota F\* | Viáveis |
|---:|---:|---:|---:|
| 0,05 | 4,6 | 87,3 | 54,0% |
| **0,20** | **6,8** | **119,4** | **97,2%** |
| 0,40 | 7,6 | 131,4 | 99,3% |
| 0,80 | 7,9 | 135,7 | 99,8% |

Quadruplicar a chance (de 0,20 para 0,80) só leva de 6,8 para 7,9 árvores. Dois
freios agem antes da chance: a distância mínima entre árvores e o teto de 8 da
aptidão. Com 40 x 25 células e 8 de distância, não cabem muitas mais.

![DIST_MIN_ENTRE_ARVORES](img/distancia_arvores.png)

| DIST_MIN_ENTRE_ARVORES | Árvores | Viáveis |
|---:|---:|---:|
| 4 | 7,9 | 99,2% |
| **8** | **6,8** | **97,2%** |
| 12 | 4,5 | 82,1% |

A distância é o freio que manda de verdade. Ela também decide o espaçamento:
com 4, as copas encostam umas nas outras e formam bosques fechados.

### Onde as árvores nascem: o segundo ruído

![ruído de árvores](img/ruido_arvores.png)

O ruído de árvores decide **onde** elas podem nascer. Com frequência baixa
(0,04) as zonas permitidas ficam grandes e poucas, e algumas salas ficam sem
nenhuma (86% viáveis). Tirando o ruído de vez (apagando a condição
`and ruido_arvores.get_noise_2d(x, y) > limiar_arvores`), qualquer grama vale,
e as árvores se espalham pela sala inteira, regularmente espaçadas pela
distância mínima. É a ideia do ruído como mapa de probabilidade (Schaal, citado
no artigo): ele agrupa as árvores em bosques em vez de distribuí-las por igual.

`LIMIAR_ARVORES` funciona do mesmo jeito: em 0,4 só sobram as zonas mais
intensas do ruído, e as árvores caem para 4,6 (52,9% viáveis).

### Pedras e arbustos

![entulho](img/entulho.png)

| Mudança | Entulho | Nota F\* | Viáveis |
|---|---:|---:|---:|
| LIMIAR_ENTULHO = -0,3 | 12,9 | 71,9 | 97,2% |
| **padrão (0,2)** | **8,7** | **119,4** | **97,2%** |
| LIMIAR_ENTULHO = 0,6 | 1,5 | 107,1 | 96,7% |
| sem a regra "grama por perto" | 9,1 | 29,5 | **6,8%** |

O último caso é o mais instrutivo do capítulo. Trocando
`if m.tem_grama_por_perto(x, y):` por `if true:`, as pedras passam a nascer
também no meio das trilhas. A aptidão pune cada pedra solta na terra
(restrição rígida), e **93% dos candidatos passam a ser inviáveis**. Mesmo
escolhendo o melhor de 15, 37% das salas terminam inviáveis, quase sempre por
pedra solta no caminho.

Isso mostra onde está a garantia de qualidade deste gerador. Não é a busca
entre 15 candidatos que evita mapas ruins: são as regras de construção, como
esta, que impedem o defeito de acontecer. A busca escolhe entre mapas que já
são bons.

---

## 5. Flores no chão

```gdscript
const TRILHAS_DE_FOLHAS = 16
const PASSOS_POR_TRILHA = 9
```

![flores](img/folhas.png)

Cada trilha parte de uma célula sorteada e dá `PASSOS_POR_TRILHA` passos em
direções aleatórias, marcando `FOLHAS_NO_CHAO` por onde passa. Apesar do nome,
o Autotile desenha essas células como **flores e tufos de grama** (o nome é de
uma versão antiga da arte). É o passeio aleatório (*drunkard's walk*) do artigo,
usado aqui só como enfeite: os detalhes não bloqueiam nada e não entram na
nota. Por isso mudá-los não altera nenhum número além da quantidade de
detalhes. `PASSOS_POR_TRILHA` não passa por `_p()`, então nenhum bioma consegue
mudá-lo.

---

## Resumo: o que mexer para conseguir o quê

| Quero... | Mexa em | Cuidado com |
|---|---|---|
| mais grama, menos trilha | `LIMIAR_GRAMA` para baixo | nada; as árvores agradecem |
| manchas maiores e mais orgânicas | `FREQUENCIA_TERRENO` para baixo | abaixo de ~0,02 salas inteiras de um tipo só |
| bosques mais fechados | `DIST_MIN_ENTRE_ARVORES` para baixo | o teto `MAX_ARVORES` da aptidão (capítulo 3) |
| árvores espalhadas por igual | tirar a condição do ruído de árvores | perde o efeito de bosque |
| menos pedras | `LIMIAR_ENTULHO` para cima | nota cai um pouco (menos +2) |
| mais lagos | afrouxar a regra do quadrado 7x7 | lagos perto demais das trilhas |
| um chão com outra cara | a linha do limiar em `_fatiar_ruido` | a aptidão não percebe a diferença |
