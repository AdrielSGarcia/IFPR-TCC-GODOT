# 3. A nota e a busca

Arquivos: [`pcg/aptidao.gd`](../../pcg/aptidao.gd) e
[`pcg/pcg_core.gd`](../../pcg/pcg_core.gd). Funções:
[referência](referencia/pcg.md#aptidaogd-aptidao).

O terreno do capítulo 2 sai diferente a cada sorteio, e alguns sorteios saem
ruins. Este capítulo trata das duas peças que lidam com isso: a **função de
aptidão**, que dá uma nota a um candidato, e a **busca**, que gera vários e fica
com o melhor.

## A nota de um candidato

`Aptidao.avaliar(m)` conta o que há na matriz e soma pontos:

| Situação | Pontos | Constante | Tipo |
|---|---|---|---|
| cada árvore, dentro da faixa | +15 | `BONUS_POR_ARVORE` | flexível |
| cada árvore acima do teto | -50 (e o +15 deixa de valer) | `PENA_POR_ARVORE_EXCEDENTE` | flexível |
| árvores abaixo do mínimo | -1.000 (no lugar do bônus) | `PENA_POUCAS_ARVORES` | **rígida** |
| cada pedra ou arbusto, até o teto | +2 | `BONUS_POR_ENTULHO` | flexível |
| cada peça acima do teto | -20 (e o +2 deixa de valer) | `PENA_POR_ENTULHO_EXCEDENTE` | flexível |
| alguma saída inalcançável | -5.000 | `PENA_SAIDA_INALCANCAVEL` | **rígida** |
| área acessível abaixo de 95% | -20 por ponto que falta | `PENA_POR_PONTO_DE_COBERTURA` | **rígida** |
| cada pedra ou arbusto solto no meio da terra | -200 | `PENA_ENTULHO_ISOLADO` | **rígida** |

A faixa de árvores vai de `MIN_ARVORES` (3) a `MAX_ARVORES` (8), e o teto de
entulho é `MAX_ENTULHO` (12). Em salas com forma, esses três números são
multiplicados pela fração da sala que sobra (capítulo 4).

Um candidato é **viável** se não violou nenhuma restrição rígida. As flexíveis
mexem na nota mas não tornam o mapa inviável: uma sala com árvores demais é
feia, mas jogável.

Um exemplo, numa sala retangular de clareira:

| Candidato | Conta | Nota |
|---|---|---:|
| 7 árvores, 9 peças de entulho | 7 x 15 + 9 x 2 | **123** |
| 2 árvores, 9 peças | -1.000 + 18 | **-982** (inviável) |
| 10 árvores, 9 peças | -50 x 2 + 18 | **-82** (viável, mas perde) |

A diferença de escala entre as penalidades rígidas e os bônus é proposital.
O máximo que os bônus conseguem somar numa sala é 8 x 15 + 12 x 2 = 144, e as
penalidades de árvores de menos (-1.000), saída trancada (-5.000) e pedra solta
(-200 cada) passam disso. Assim, um candidato com qualquer um desses defeitos
perde para qualquer candidato sem eles. A exceção é a cobertura, que é
proporcional: uma sala com 94% de área acessível perde só 20 pontos. Na
prática isso nunca acontece (a cobertura foi 100% em todas as medições), mas,
se um dia acontecer, é a constante `PENA_POR_PONTO_DE_COBERTURA` que precisa
subir.

Para ver a navegabilidade, a aptidão chama `Navegabilidade.validar(m)`: uma
busca em largura que parte de uma saída e marca tudo o que é alcançável a pé.
Se alguma outra saída não foi marcada, a sala está trancada.

## A busca: 15 candidatos

`PCGCore.generate()` faz isto:

```gdscript
for i in range(total):              # total = CANDIDATOS_PADRAO = 15
    var candidato = gerar_e_avaliar_candidato()
    if candidato["fitness"] > melhor_nota:
        melhor_nota = candidato["fitness"]
        melhor = candidato
```

### Quantos candidatos

![candidatos](img/candidatos.png)

| CANDIDATOS_PADRAO | Nota F\* | Árvores (mínimo) | Salas viáveis | Tempo por sala |
|---:|---:|---:|---:|---:|
| 1 | 16,8 | 4,6 (1) | 93,3% | 4 ms |
| 5 | 107,6 | 6,0 (4) | 100% | 21 ms |
| **15** | **119,4** | **6,8 (5)** | **100%** | **66 ms** |
| 50 | 128,8 | 7,4 (7) | 100% | 215 ms |

Com 1 candidato não há escolha: 6,7% das salas saem inviáveis e algumas têm uma
árvore só. Com 5 já não aparece sala inviável. Depois disso, cada candidato a
mais rende menos: de 5 para 15 a nota sobe 12 pontos; de 15 para 50, só 9, e o
tempo triplica. Quinze é o ponto em que a sala ainda sai em bem menos de um
quadro de transição.

### Para que a escolha serve

Duas variações da escolha, mantendo os 15 candidatos:

![seleção](img/selecao.png)

| Como escolhe | Nota F\* | Árvores |
|---|---:|---:|
| fica com o último (sem escolha) | 84,7 | 4,6 |
| fica com o primeiro viável | 87,4 | 4,9 |
| **fica com a maior nota** | **119,4** | **6,8** |

"O primeiro viável" é quase tão ruim quanto não escolher. Isso confirma o que o
capítulo 2 mostrou de outro jeito: quase todo candidato já é viável (97%), então
achar um viável é fácil. O que a busca faz é **subir a qualidade** entre os
viáveis, escolhendo o que tem mais árvores e pedras dentro da faixa.

## Mexendo nos pesos

![pesos](img/pesos_aptidao.png)

| Mudança | Árvores | Entulho | Terra | Nota F\* | O que aconteceu |
|---|---:|---:|---:|---:|---|
| padrão | 6,8 | 8,7 | 45,7% | 119,4 | |
| `BONUS_POR_ARVORE = 0` | 4,5 | 11,3 | 52,9% | 22,6 | a busca passou a escolher por entulho |
| `BONUS_POR_ARVORE = 40` | 6,8 | 8,8 | 45,3% | 289,5 | as mesmas salas; só a escala da nota mudou |
| `BONUS_POR_ENTULHO = -5` | 6,6 | 6,5 | 49,9% | 67,4 | a busca passou a evitar pedras |
| `BONUS_POR_ENTULHO = 10` | 6,1 | 10,4 | 46,9% | 195,4 | mais pedras, e um pouco menos de árvores |
| `MAX_ENTULHO = 4` | 5,6 | 4,9 | 54,3% | 67,1 | pedras acima de 4 viram penalidade |
| `MAX_ARVORES = 4` | 4,0 | 9,9 | 57,2% | 79,6 | a busca passou a preferir salas com menos grama |
| `MAX_ARVORES = 30` | 6,8 | 8,7 | 45,7% | 119,4 | nada mudou |
| `MIN_ARVORES = 0` | 6,8 | 8,7 | 45,7% | 119,4 | nada mudou, mas 100% dos candidatos viraram viáveis |
| `MIN_ARVORES = 6` | 6,8 | 8,7 | 45,8% | 101,5 | só 27% dos candidatos viáveis; 1,7% das salas inviáveis |
| `COBERTURA_MINIMA = 100` | 6,8 | 8,7 | 45,7% | 119,4 | nada mudou |
| `PENA_SAIDA_INALCANCAVEL = 0` | 6,8 | 8,7 | 45,7% | 119,4 | nada mudou |

Lições que essa tabela ensina:

- **Só a ordem importa.** Multiplicar o bônus por árvore por quase três
  (`40`) não mudou as salas escolhidas: a melhor continuou sendo a melhor. A
  busca compara notas; quem muda o resultado é o que muda a ordem entre os
  candidatos.
- **O peso de um critério afeta os outros.** Com `MAX_ARVORES = 4`, a busca
  passou a preferir salas com **mais terra** (57%). Ela não sabe nada de terra,
  mas terra deixa menos espaço para árvores, e menos árvores era o que agora
  pagava.
- **Uma regra que nunca é violada não faz nada.** `MAX_ARVORES = 30`,
  `COBERTURA_MINIMA = 100` e a pena de saída trancada em zero não mudaram nenhuma
  sala. A distância entre árvores já impede mais de 8, a área já é sempre 100%
  acessível e nenhum candidato teve saída trancada. As regras de construção do
  capítulo 2 resolveram esses problemas antes de a aptidão olhar.
- **A busca compensa um gerador mal regulado, até certo ponto.** Com
  `MIN_ARVORES = 6`, 73% dos candidatos falham, mas, escolhendo entre 15, 98%
  das salas ainda saem viáveis. A busca esconde o problema, e ele só aparece
  quando se olha os candidatos, que é o que o Modo Observador mostra.

## A aptidão só vê o que conta

O capítulo 2 mostrou um chão de ruído branco, sem nenhuma mancha coerente,
recebendo nota **maior** que o padrão (133 contra 119). A aptidão deste projeto
conta árvores, pedras, saídas e área; ela não mede se o chão forma manchas, se
as trilhas são bonitas ou se a sala é divertida. Tudo o que você quer que a
busca procure precisa virar um número dentro de `avaliar()`.

## Receita: um critério novo (premiar água)

Suponha que você quer salas com mais lagos. Três mudanças em `avaliar()`:

```gdscript
# 1. junto dos outros contadores, antes dos laços
var qtd_agua := 0

# 2. dentro do laço que percorre as células, antes do teste da árvore
if m.grid[x][y] == MatrizSala.MATO and m.grid_topo[x][y] != MatrizSala.RESERVADA:
    qtd_agua += 1          # mato que não é corte da forma = água

# 3. logo antes do `return {`
nota += qtd_agua * 1.0
```

Medido com `OBSTACULOS_MAX = 6` (para haver lagos para escolher):

![receita água](img/receita_agua.png)

| | Água | Árvores | Nota F\* |
|---|---:|---:|---:|
| sem o prêmio | 0,4% | 6,8 | 118,8 |
| +1 por célula de água | 3,8% | 5,9 | 133,8 |

A água ficou quase dez vezes maior. As árvores caíram de 6,8 para 5,9, porque
lago e árvore disputam a mesma grama. Todo critério novo entra nessa disputa, e
o peso que você escolhe diz quanto de um vale trocar pelo outro: um lago de
raio 3 tem umas 28 células e vale 28 pontos, quase o mesmo que duas árvores.

Se o critério novo for uma **restrição rígida** (algo que torna o mapa
inviável), acrescente também o nome dele em `violacoes`, como as outras
fazem. É isso que o Modo Observador mostra como "INVIÁVEL — violou: ...".

## Receita: outra forma de escolher

A escolha fica em `PCGCore.generate()`. Algumas variações para experimentar:

- **Parar no primeiro bom o bastante**: `if candidato["fitness"] >= 120: break`
  logo depois de atualizar o melhor. A sala sai mais rápido, com nota um pouco
  menor.
- **Escolher por sorteio ponderado** em vez do máximo, guardando todos os
  candidatos e sorteando com chance proporcional à nota. As salas ficam mais
  variadas e, em média, piores.

Para medir essas variações, a ferramenta de experimentos tem o campo
`"selecao"` (`"primeiro_viavel"` ou `"ultimo"`), e qualquer mudança no próprio
`generate()` pode ser medida com uma troca `"LINHA"`.

## O Modo Observador e esta parte

A etapa 1 do Modo Observador é exatamente este laço, na tela: cada candidato é
desenhado, a nota aparece decomposta termo a termo (o texto vem de
`Aptidao.formatar_equacao()`), e um gráfico mostra a nota de cada candidato e a
melhor até ali. É o jeito mais direto de ver as lições acima acontecendo.
