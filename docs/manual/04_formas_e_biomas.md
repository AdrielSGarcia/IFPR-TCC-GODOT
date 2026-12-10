# 4. Formas e biomas

Arquivos: [`pcg/formas.gd`](../../pcg/formas.gd) e
[`pcg/biomas.gd`](../../pcg/biomas.gd). Funções:
[referência](referencia/pcg.md#formasgd-formas).

As formas e os biomas são as duas fontes de variedade entre salas. Nenhum dos
dois traz algoritmo novo: a forma muda **onde** o gerador pode trabalhar, e o
bioma muda **com que números** ele trabalha.

## Formas

![formas no jogo](img/formas_no_jogo.png)

A sala é sempre uma grade de 40 x 25. A forma corta cantos dessa grade e os
transforma em mata fechada:

```gdscript
const CANTOS_CORTADOS := {
    "retangulo": [],
    "L_NE": ["NE"], "L_NO": ["NO"], "L_SE": ["SE"], "L_SO": ["SO"],
    "T_N": ["NO", "NE"], "T_S": ["SO", "SE"], "T_L": ["NE", "SE"], "T_O": ["NO", "SO"],
    "cruz": ["NO", "NE", "SO", "SE"],
}
```

Cada canto cortado mede `FRACAO_LARGURA_CORTE` x `FRACAO_ALTURA_CORTE` da sala
(0,40 x 0,36, ou 16 x 9 células). O corte é aplicado logo depois do ruído, por
`Terreno._aplicar_forma`, e marcado como reservado. Daí em diante o resto do
gerador não precisa saber da forma: mato bloqueia, e tudo já trata mato como
parede.

Só cantos são cortados porque as saídas ficam no centro de cada lado. Os cantos
são a região mais longe de todas as saídas, então qualquer combinação deles é
segura com qualquer combinação de saídas.

![formas](img/formas.png)

| Forma | Área que sobra | Árvores | Nota F\* | Viáveis | Saída trancada |
|---|---:|---:|---:|---:|---:|
| retângulo | 100% | 6,8 | 119,4 | 97,2% | 0% |
| L | 86% | 6,0 | 104,0 | 90,7% | 0% |
| T | 71% | 5,0 | 88,1 | 96,0% | 0% |
| cruz | 42% | 2,9 | 50,4 | 88,7% | 0,6% |

### A escala pela área

A cruz tem 42% da área do retângulo. Se ela fosse julgada com o mesmo mínimo
de 3 árvores, muitas vezes não caberiam. Por isso a aptidão multiplica os
limites pela área que sobra (`Formas.fracao_jogavel`):

```gdscript
var min_arvores: int = max(1, int(round(base_min * fracao)))
var max_arvores: int = max(min_arvores, int(round(base_max * fracao)))
var max_entulho: int = int(round(base_entulho * fracao))
```

Na cruz, a faixa vira de 1 a 3 árvores e até 5 peças de entulho. Tirando essa
escala (trocando `int(round(base_min * fracao))` por `base_min`, e o mesmo nas
outras duas):

| Cruz | Viáveis | Salas inviáveis no fim |
|---|---:|---:|
| com a escala | 88,7% | 0% |
| sem a escala | 16,2% | 10% |

Sem a escala, a busca não dá conta: uma sala em cruz a cada dez termina sem
árvores suficientes.

### O tamanho do corte

O corte de 0,40 x 0,36 é o maior que ainda deixa uma célula de folga antes da
faixa protegida das saídas. Aumentando para 0,48 x 0,44 numa cruz:

![receita formas](img/receita_formas.png)

38% dos candidatos ficaram com alguma saída inalcançável, nenhuma árvore coube e
**nenhum candidato foi viável**. A Godot também avisa no console ("corte de ...
invadiria o corredor de uma saída"), porque `_aplicar_forma` se recusa a cortar
dentro da faixa protegida, mas o que sobra em volta já fecha a passagem.

### Receita: uma forma nova

Para uma sala com dois cantos opostos cortados (uma diagonal):

1. Em `CANTOS_CORTADOS`, acrescente `"D_NE": ["NE", "SO"],` (e, se quiser, a
   orientação oposta `"D_NO": ["NO", "SE"],`).
2. Em `PESOS_FAMILIA`, acrescente a família: `"D": 2.0`. O sorteio escolhe
   primeiro a família pelo peso e depois uma das orientações dela (todas as
   formas cujo nome começa com `D_`).
3. Em `nome_legivel()`, acrescente o caso `"D"`; sem isso ela aparece no
   minimapa e no Observador como se fosse um T.

Medida, a diagonal ficou com 71% da área, 4,8 árvores e 93% de candidatos
viáveis: um meio-termo entre o T e o L. A sombra da borda, o minimapa e o
Observador já desenham a forma nova sem nenhuma mudança, porque todos usam
`Formas.cortes()`.

O peso das famílias controla a variedade da masmorra. Com o padrão
(retângulo 3, L 4, T 2, cruz 1,5), pouco mais de uma sala em quatro sai retangular (3 em 10,5).
A sala de entrada é sempre retangular (`GrafoSalas._atribuir_formas`).

---

## Biomas

![biomas no jogo](img/biomas_no_jogo.png)

Um bioma é um dicionário de ajustes em `Biomas.AJUSTES`. Cada chave tem o nome de
uma constante do Terreno ou da Aptidao, e o valor substitui o da constante nas
salas daquele bioma:

```gdscript
"seco": {
    "LIMIAR_GRAMA": 0.24,        # mais terra
    "FREQUENCIA_TERRENO": 0.06,  # manchas menores
    "CHANCE_ARVORE": 0.09,
    "LIMIAR_ENTULHO": 0.05,      # mais pedras
    "CHANCE_ENTULHO": 0.24,
    "OBSTACULOS_MAX": 0,         # sem lagos
    "TRILHAS_DE_FOLHAS": 4,
    "MIN_ARVORES": 1,            # a aptidão aceita salas quase sem árvores
    "MAX_ARVORES": 4,
    "MAX_ENTULHO": 20,           # e muitas pedras
},
```

O que não aparece fica com o valor padrão, por isso a clareira é um dicionário
vazio. Os nomes que um bioma consegue ajustar são estes (os que passam por
`Terreno._p()` ou `Biomas.parametro()`):

`LIMIAR_GRAMA`, `FREQUENCIA_TERRENO`, `FREQUENCIA_ARVORES`, `LIMIAR_ARVORES`,
`CHANCE_ARVORE`, `DIST_MIN_ENTRE_ARVORES`, `FREQUENCIA_ENTULHO`,
`LIMIAR_ENTULHO`, `CHANCE_ENTULHO`, `DIST_MIN_ENTRE_ENTULHO`, `OBSTACULOS_MIN`,
`OBSTACULOS_MAX`, `TRILHAS_DE_FOLHAS`, `MIN_ARVORES`, `MAX_ARVORES`,
`MAX_ENTULHO`, `COBERTURA_MINIMA`, `BONUS_POR_ARVORE`.

Um nome fora dessa lista é ignorado sem aviso. Se você precisar que um bioma
mude outra constante, troque o uso dela no código por `_p(m, "NOME", NOME)`.

![biomas, estrutura](img/biomas_estrutura.png)

| Bioma | Terra | Água | Árvores | Entulho | Nota F\* |
|---|---:|---:|---:|---:|---:|
| clareira | 45,7% | 0,1% | 6,8 | 8,7 | 119,4 |
| outono | 45,3% | 0,2% | 7,0 | 8,7 | 123,2 |
| inverno | 34,3% | 2,0% | 4,0 | 10,5 | 78,7 |
| seco | 73,0% | 0% | 4,0 | 14,7 | 88,7 |
| pântano | 24,0% | 2,7% | 7,5 | 8,5 | 129,3 |

(No inverno, a "grama" é desenhada como neve, e a terra como trilha congelada.)

### A busca desfaz ajustes que a aptidão não aceita

O inverno guarda a lição mais útil desta parte. A primeira versão só baixava
`CHANCE_ARVORE` para 0,13, esperando menos árvores. Saíram 7,4 por sala, **mais**
que na clareira. A aptidão continuava pagando +15 por árvore até 8, e, entre 15
candidatos, a busca escolhia justamente os poucos que tinham saído arborizados.
O ajuste no gerador foi desfeito pela seleção. Só quando o teto da aptidão
também baixou (`MAX_ARVORES: 4`) o inverno passou a ter 4 árvores.

A regra geral: **se você muda o gerador numa direção que a aptidão pune, a
busca vai procurar os candidatos que escaparam da mudança.** Gerador e aptidão
precisam concordar.

### Onde cada bioma aparece

`GrafoSalas._atribuir_biomas()` dá um bioma a cada **ramo** da masmorra. O
tronco que sai da entrada é sempre clareira; cada ramo lateral recebe um dos
biomas de `Biomas.LATERAIS`, embaralhados. A troca de bioma marca a passagem de
uma região para outra.

### Receita: um bioma novo

O exemplo abaixo cria "cinzas", um bosque queimado: chão escuro, poucas árvores e
muitas pedras. Foi testado do começo ao fim.

**1. Os números** (`pcg/biomas.gd`). Acrescente em `AJUSTES`:

```gdscript
"cinzas": {
    "LIMIAR_GRAMA": 0.15,
    "CHANCE_ARVORE": 0.10,
    "CHANCE_ENTULHO": 0.30,
    "MIN_ARVORES": 2,
    "MAX_ARVORES": 5,
    "MAX_ENTULHO": 18,
},
```

Acrescente `"cinzas"` em `LATERAIS` (para ele aparecer nos ramos) e um caso em
`nome_legivel()`.

**2. A arte** (`ferramentas/montar_biomas.py`). O jogo carrega
`arte/biomas/cinzas/terreno.png` e `vegetacao.png`; sem eles o chão fica
invisível. O script gera as duas recolorindo as folhas da clareira por família
de cor. Acrescente em `BIOMAS`:

```python
"cinzas": {
    "terreno":   {"verde": fixa(95, 0.25, 0.70), "areia": fixa(20, 0.20, 0.45)},
    "vegetacao": {"verde": fixa(30, 0.35, 0.55), "areia": fixa(20, 0.20, 0.45)},
},
```

`fixa(matiz, fator_saturação, fator_brilho)` põe todas as cores da família num
matiz só, mantendo o sombreamento. Rode `python3 ferramentas/montar_biomas.py` e
abra o projeto na Godot para ela importar as imagens novas.

**3. O clima** (opcional). Em `mundo/ambiente.gd`, `APARENCIA` define as
partículas do bioma (folhas, pólen, vagalumes, neve); em
`interface/minimapa.gd`, `CORES_BIOMA` define a cor dele no minimapa (sem isso,
cinza); em `mundo/decoracoes.gd`, `_paleta_lago()` define a cor da água.

Medido: 62% de terra, 4,5 árvores, 12,6 peças de entulho, nota 93 e 89% de
candidatos viáveis. As salas finais foram 100% viáveis.
