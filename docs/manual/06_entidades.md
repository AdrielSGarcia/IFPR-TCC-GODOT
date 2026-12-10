# 6. Inimigos, itens e armas

Arquivos: [`pcg/perfis.gd`](../../pcg/perfis.gd) (os números),
[`pcg/planejamento.gd`](../../pcg/planejamento.gd) (onde e o quê) e
[`mundo/entidades_da_sala.gd`](../../mundo/entidades_da_sala.gd) (cria os nós).
Funções: [referência](referencia/pcg.md#planejamentogd-planejamento).

Depois que a sala está desenhada, o jogo decide o que vai nela. Essa parte
também é geração procedural, com três sorteios: **onde** cada coisa nasce,
**que tipo** ela é e **com que atributos**.

## Onde: as células elegíveis

`Planejamento._celulas_elegiveis()` monta a lista de células onde algo pode
nascer. Uma célula entra se:

- é caminhável (não é água, tronco, pedra nem mata);
- é alcançável a pé a partir da entrada (busca em largura);
- está fora da faixa protegida das saídas;
- não está sob a arte de uma árvore ou pedra (a reserva `-2` do capítulo 1).

A última regra foi acrescentada depois que itens apareciam escondidos sob as
copas: a célula era caminhável, mas o jogador não via o que havia nela.

Sobre essa lista, cada tipo de entidade exige distâncias mínimas, em células:

```gdscript
const DIST_MIN_DA_ENTRADA = 7       # inimigo longe de quem acabou de entrar
const DIST_MIN_ENTRE_INIMIGOS = 4
const DIST_MIN_ITEM_DA_ENTRADA = 4
const DIST_MIN_ITEM_INIMIGO = 3
const DIST_MIN_ENTRE_ITENS = 5
```

A lista é embaralhada e percorrida em ordem; a primeira célula que respeita as
distâncias leva a entidade. Se nenhuma respeitar, a entidade simplesmente não
nasce. Subir muito essas distâncias numa sala pequena (uma cruz, por exemplo)
faz a sala ter menos inimigos do que o pedido.

## Quantos

No inspetor do nó `GeradorMapa` (`main.tscn`), categoria Dificuldade:

| Propriedade | Padrão | Efeito |
|---|---:|---|
| `inimigos_na_sala_inicial` | 0 | a entrada é segura |
| `inimigos_por_profundidade` | 1 | uma sala de profundidade 3 tem 3 inimigos |
| `inimigos_maximo` | 5 | o teto, da profundidade 5 em diante |
| `itens_por_sala` | 1 | frascos por sala |
| `armas_por_sala` | 1 | armas por sala |
| `profundidade_minima_de_arma` | 1 | a primeira arma aparece já na segunda sala |

## Que tipo: o sorteio pela profundidade

Cada tipo em `Perfis` tem dois números:

```gdscript
"batedor": { "nome": "Vespa", ..., "peso_base": 3.0, "peso_por_profundidade": -0.5 },
```

O peso de um tipo numa sala é `peso_base + peso_por_profundidade x profundidade`
(nunca abaixo de zero), e `Planejamento.sortear_tipo()` sorteia com chance
proporcional ao peso. Com os valores atuais:

| Profundidade | Vespa | Slime | Goblin | Lobo | Javali |
|---:|---:|---:|---:|---:|---:|
| 1 | 40% | 32% | 13% | 9% | 7% |
| 2 | 27% | 27% | 19% | 15% | 12% |
| 4 | 10% | 21% | 27% | 23% | 19% |
| 6 | 0% | 17% | 32% | 28% | 23% |
| 8 | 0% | 13% | 33% | 29% | 24% |

A vespa, fraca e rápida, domina a entrada e some da profundidade 6 em diante;
goblin, lobo e javali tomam conta do fundo. Os itens seguem a mesma regra:

| Profundidade | Cura | Vigor | Ligeireza | Força |
|---:|---:|---:|---:|---:|
| 1 | 57% | 16% | 13% | 14% |
| 4 | 34% | 24% | 21% | 21% |
| 8 | 13% | 31% | 28% | 29% |

Perto da entrada o jogo dá cura; no fundo, melhorias permanentes (que valem só
até o fim da masmorra).

**Experimente:** dar `peso_base: 2.0` ao lobo (hoje 0,0) muda a primeira sala com
inimigos de 9% para 31% de lobos, e a profundidade 4 de 23% para 36%. Um número
mudou a personalidade da masmorra inteira.

## Com que atributos: a mutação

O atributo final de um inimigo é:

```
valor-base do GDD  x  multiplicador do tipo  x  (1 + sorteio entre -20% e +20%)
```

Isso vale para vida, dano e velocidade. A percepção (a distância em que o
inimigo nota o jogador) não varia, porque é ela que dá a personalidade do tipo:
o lobo cruza a clareira atrás do jogador, o goblin quase não o nota.

Por exemplo, a vida de um goblin: `100 x 1,8 x (0,8 a 1,2)` = entre 144 e 216.
A mutação está em `Planejamento.mutar()` e o teto em `Perfis.MUTACAO_MAX`
(0,20); itens usam `MUTACAO_ITEM` (0,10).

O nome "mutação" vem do uso comum, não dos algoritmos genéticos: não há pai nem
herança, só um sorteio no momento em que o inimigo é planejado. Subir
`MUTACAO_MAX` para 0,5 deixa os inimigos do mesmo tipo muito diferentes entre
si (um goblin pode ter de 90 a 270 de vida); baixar para 0 deixa todos iguais.

## O chefe

Na sala final, `EntidadesDaSala._promover_chefe()` pega o inimigo planejado
**mais longe da entrada** e o transforma em chefe. A variante (Fênix Rubra,
Titã de Magma, Devorador Abissal ou Cervo Ancestral) sai da posição dele, e os
atributos são os do goblin multiplicados pelos da variante em `Perfis.CHEFES`:
a vida fica perto de `100 x 1,8 x 5` = 900, com a mesma mutação de ±20%.

## As armas

As seis armas de `Perfis.TIPOS_ARMA` multiplicam quatro atributos do jogador:

| Arma | Dano | Alcance | Recarga | Largura |
|---|---:|---:|---:|---:|
| Adaga | 0,62 | 0,80 | 0,55 | 0,85 |
| Espada | 1,00 | 1,00 | 1,00 | 1,00 |
| Sabre | 0,85 | 1,35 | 1,15 | 0,85 |
| Machado | 1,75 | 0,90 | 1,70 | 1,45 |
| Lança | 1,15 | 1,55 | 1,38 | 0,72 |
| Martelo | 2,15 | 0,82 | 2,05 | 1,65 |

(Recarga maior é pior: mais tempo entre golpes.)

A regra do balanceamento é que nenhuma arma seja melhor que outra em tudo. Se
você mudar estes números, confira: para cada par de armas A e B, B não pode ser
igual ou melhor que A nos quatro atributos (lembrando que em recarga "melhor" é
menor). Uma arma que perde em tudo para outra nunca vale a troca, e o jogador
deixa de ter uma decisão.

## Receita: um inimigo novo

Em `Perfis.TIPOS_INIMIGO`, acrescente:

```gdscript
"sentinela": {
    "nome": "Sentinela",
    "textura": "res://arte/inimigo_goblin.png",   # reaproveita uma arte existente
    "vida": 2.5, "dano": 0.6, "velocidade": 0.45, "percepcao": 0.7,
    "peso_base": 0.0, "peso_por_profundidade": 0.35,
},
```

Isso basta para ele ser sorteado (cada vez mais com a profundidade) e aparecer
no jogo, com o comportamento padrão de um inimigo terrestre. O comportamento
especial dos outros tipos é decidido em `entidades/inimigo.gd` pelo valor de
`tipo`. Para o novo voar sobre a água, por exemplo, acrescente o nome dele nas
listas de `ignora_agua_no_astar()` e `eh_voador()`. A tabela completa de quem
faz o quê está na [referência](referencia/entidades_e_testes.md#os-valores-de-tipo).

A textura precisa ter o mesmo formato das outras folhas de inimigo; reaproveitar
uma existente com outra cor é o caminho mais simples (a cor de cada inimigo já
varia com a mutação, em `aplicar_cor_da_mutacao()`).
