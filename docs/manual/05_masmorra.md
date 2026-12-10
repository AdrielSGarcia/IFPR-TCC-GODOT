# 5. A masmorra

Arquivo: [`pcg/grafos_salas.gd`](../../pcg/grafos_salas.gd). Funções:
[referência](referencia/pcg.md#grafos_salasgd-grafosalas).

Antes de gerar qualquer sala, o jogo decide quais salas existem e como se
ligam. Isso é um **grafo**: cada sala é um vértice, cada passagem é uma aresta.
O grafo é montado uma vez por masmorra, em `GrafoSalas.gerar_layout_masmorra()`,
e custa menos de 1 ms.

## Como o grafo cresce

As salas ficam numa grade abstrata: a entrada em (0, 0), a sala ao norte em
(0, -1), e assim por diante. Duas salas só se ligam se forem vizinhas na grade,
e por isso a masmorra nunca se cruza.

1. **Tronco.** A partir da entrada, cresce um caminho de
   `FRACAO_TRONCO x quantidade_salas` salas (45% de 14 = 6). A cada passo,
   `_sortear_direcao` escolhe um lado livre, com chance `CHANCE_SEGUIR_RETO` de
   repetir a direção do passo anterior.
2. **Ramos.** Enquanto faltar sala, `_sortear_base_de_ramo` escolhe uma sala já
   existente que tenha algum lado livre, e dela cresce um ramo de
   `RAMO_MIN` a `RAMO_MAX` salas. Salas de passagem (com duas ou mais conexões)
   entram `PESO_BIFURCACAO` vezes no sorteio, e pontas, uma vez só.
3. **Profundidade.** `_calcular_profundidades` faz uma busca em largura a partir
   da entrada: a profundidade de uma sala é quantas passagens a separam da
   entrada. Ela decide quantos inimigos a sala tem, que tipos aparecem, a cor
   do clima e qual é a sala final.
4. **Sala final.** A mais profunda. No empate, a que tem menos conexões (um
   beco encerra melhor que uma passagem). Nela nasce o chefe.
5. **Forma e bioma.** A entrada é sempre um retângulo de clareira. As outras
   salas sorteiam a forma (capítulo 4), e cada ramo lateral recebe um bioma.

## O que cada parâmetro faz

```gdscript
const RAMO_MIN := 3
const RAMO_MAX := 7
const CHANCE_SEGUIR_RETO := 0.62
const FRACAO_TRONCO := 0.45
const PESO_BIFURCACAO := 4
```

E `quantidade_salas` (14), que fica no nó raiz de `main.tscn` e muda pelo
inspetor da Godot.

Medido em 300 masmorras por linha (as cores vão do amarelo, perto da entrada,
ao azul, no fundo; a entrada é branca e a sala final, vermelha):

![grafo](img/grafo.png)

| Mudança | Profundidade máxima | Pontas | Bifurcações | Ramos |
|---|---:|---:|---:|---:|
| **padrão** | **8,5** | **3,7** | **1,6** | **2,8** |
| `FRACAO_TRONCO = 0,15` | 8,1 | 4,2 | 1,9 | 3,7 |
| `FRACAO_TRONCO = 0,9` | 12,0 | 3,0 | 1,0 | 2,0 |
| `RAMO 1..2` | 6,7 | 6,2 | 3,4 | 5,8 |
| `RAMO 8..12` | 9,8 | 2,9 | 0,9 | 2,0 |
| `PESO_BIFURCACAO = 1` | 8,8 | 3,3 | 1,3 | 2,8 |
| `PESO_BIFURCACAO = 12` | 8,7 | 3,8 | 1,7 | 2,8 |
| 6 salas | 4,0 | 2,7 | 0,7 | 2,0 |
| 30 salas | 15,7 | 5,6 | 3,3 | 4,7 |

(Pontas são salas com uma só passagem; bifurcações, salas com três ou mais.)

- **O tronco decide a profundidade.** Com 90% das salas no tronco, a masmorra
  vira um corredor de 12 salas até o chefe, com quase nenhuma escolha no
  caminho.
- **O comprimento dos ramos decide a forma.** Ramos de 1 a 2 salas dão uma
  masmorra cheia de becos curtos (6 pontas, 3 bifurcações); ramos de 8 a 12
  esgotam a cota em dois ramos longos.
- **O peso de bifurcação muda pouco** nesta escala. De 1 para 12, as
  bifurcações vão de 1,3 para 1,7.
- **Seguir reto muda menos ainda:**

![seguir reto](img/grafo_reto.png)

| CHANCE_SEGUIR_RETO | Profundidade | Caixa ocupada (salas) |
|---:|---:|---|
| 0,2 | 8,6 | 5,5 x 5,5 |
| **0,62** | **8,5** | **6,1 x 6,0** |
| 0,95 | 8,6 | 6,7 x 6,9 |

O comentário no código diz que o valor alto serve para "esticar os ramos". A
medição mostra que o efeito existe, mas é pequeno: a masmorra ocupa uma área um
pouco maior, e a profundidade não muda. Com ramos de 3 a 7 salas não há
espaço para um ramo serpentear muito. É um bom exemplo de por que medir: a
intuição sobre um parâmetro nem sempre bate com o efeito dele.

## Profundidade e dificuldade

A profundidade é o número que liga a masmorra ao resto do jogo. No
`GeradorMapa` (inspetor, categoria Dificuldade):

```gdscript
@export var inimigos_na_sala_inicial: int = 0
@export var inimigos_por_profundidade: int = 1
@export var inimigos_maximo: int = 5
```

Uma sala de profundidade 3 recebe 3 inimigos; da 5 em diante, 5. A
profundidade também escolhe **quais** inimigos e itens aparecem (capítulo 6) e
a cor da sala, que esfria do bege da entrada para o azul do fundo
(`Ambiente.cor_do_clima`, capítulo 7).

Por isso uma masmorra mais profunda (tronco longo, mais salas) também é mais
difícil, sem mudar nenhum número de inimigo. E uma masmorra larga e rasa (ramos
curtos) passa mais tempo com inimigos fracos.

## Receita: masmorra em estrela

Para uma masmorra com vários ramos curtos saindo de perto da entrada:

```gdscript
const RAMO_MIN := 2
const RAMO_MAX := 3
const FRACAO_TRONCO := 0.15
const PESO_BIFURCACAO := 1
```

O tronco curto deixa a entrada no centro, os ramos curtos viram becos, e o peso
1 deixa as pontas brotarem tanto quanto as passagens. Medido em 300
masmorras: profundidade máxima 6,3 (contra 8,5 do padrão), 4,7 pontas, 2,3
bifurcações e 5,7 ramos. A masmorra fica mais rasa e com mais escolhas, e a
sala final, mais perto da entrada. Para medir as suas variações, use a
ferramenta de experimentos com `"grafo": true`.
