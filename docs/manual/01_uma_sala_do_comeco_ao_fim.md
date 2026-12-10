# 1. Uma sala, do começo ao fim

Este capítulo segue uma sala desde o momento em que você escolhe o modo na
tela inicial até ela aparecer na tela, citando a função responsável por cada
passo. Os capítulos seguintes detalham cada um.

## O caminho

```
Main.iniciar_masmorra()                          interface/main.gd
 └─ GrafoSalas.gerar_layout_masmorra(14)         pcg/grafos_salas.gd
     quais salas existem, como se ligam, a profundidade de cada uma,
     qual é a final, a forma e o bioma de cada sala

GeradorMapa.carregar_sala(sala)                  mundo/gerador_mapa.gd
 ├─ (se a sala ainda não foi gerada)
 │   PCGCore.generate()                          pcg/pcg_core.gd
 │    └─ 15 vezes:
 │        Terreno.gerar(matriz)                  pcg/terreno.gd      monta um candidato
 │        Aptidao.avaliar(matriz)                pcg/aptidao.gd      dá a nota
 │         └─ Navegabilidade.validar(matriz)     pcg/navegabilidade.gd
 │    fica com o candidato de maior nota
 │
 └─ _desenhar_sala(sala)
     ├─ Autotile.desenhar(...)                   mundo/autotile.gd   tiles do chão
     ├─ Decoracoes.instanciar_todas(...)         mundo/decoracoes.gd árvores, pedras, lagos
     ├─ Ambiente.aplicar_clima(...)              mundo/ambiente.gd   sombra, luz, cor
     ├─ saídas, paredes invisíveis, posição do jogador
     └─ EntidadesDaSala.instanciar_*()           mundo/entidades_da_sala.gd
         └─ Planejamento.planejar_*()            pcg/planejamento.gd onde nasce cada inimigo,
                                                                     item e arma, com que atributos
```

A divisão em duas metades é o que importa: **tudo o que decide** está em
`pcg/`, e **tudo o que desenha** está em `mundo/`. A primeira metade devolve
números; a segunda os transforma em cena.

## A matriz da sala

O gerador trabalha sobre uma `MatrizSala` (`pcg/matriz_sala.gd`): duas grades de
40 x 25 células, cada célula com um número.

A grade **`grid`** guarda o chão:

| Valor | Nome | O que é |
|---|---|---|
| 0 | `TERRA` | trilha de terra |
| 1 | `GRAMA` | grama |
| 2 | `MATO` | mata fechada (bloqueia). Na borda e nos cantos cortados pela forma é parede; no interior da sala vira água rasa |

A grade **`grid_topo`** guarda o que está em cima do chão:

| Valor | Nome | O que é |
|---|---|---|
| -1 | `VAZIO` | nada |
| -2 | `RESERVADA` | ocupada pela arte de um objeto vizinho (a copa de uma árvore cobre 4x6 células) |
| 10 | `ARVORE` | célula de origem de uma árvore |
| 11, 14 | `ARBUSTO_A`, `ARBUSTO_B` | arbustos |
| 12, 13 | `PEDRA_A`, `PEDRA_B` | pedras |
| 15 | `FOLHAS_NO_CHAO` | detalhe do chão, desenhado como flores e tufos de grama (só enfeite, não bloqueia). O nome é antigo |

A reserva (`-2`) resolve um problema que aparece cedo em qualquer gerador em
grade. Uma árvore ocupa uma célula na matriz, mas o desenho dela cobre 4x6. Sem
reservar as células cobertas, o gerador plantava uma pedra "embaixo" da copa, e
na tela as duas se sobrepunham. Hoje, toda vez que um objeto é plantado, as
células da arte dele são marcadas como reservadas, e nada mais nasce ali.

## Os 15 candidatos

`PCGCore.generate()` chama `Terreno.gerar()` quinze vezes. Cada chamada parte do
zero e não sabe nada das anteriores. Cada candidato recebe uma nota de
`Aptidao.avaliar()` e, no fim, fica o de maior nota. Os outros catorze são
descartados.

Essa técnica se chama **Gerar-e-Testar** (*generate-and-test*). Não há
população que evolua, nem cruzamento, nem herança entre candidatos: são quinze
sorteios independentes e uma escolha. O artigo explica por que se escolheu isso
em vez de um algoritmo evolutivo (Seção 4.3), e o capítulo 3 mostra, com
medições, o que a escolha entre quinze faz e o que ela não faz.

## Quando a sala é gerada

Cada sala é gerada **na primeira vez** que o jogador entra nela. O resultado
fica guardado em `SalaDungeon.dados_mapa`; ao voltar, a sala é só redesenhada,
igual. Os inimigos, itens e armas também são planejados uma vez só e
guardados.

Uma masmorra nova (morte, vitória ou escolher outro modo no menu de pausa)
descarta tudo, inclusive o personagem, e começa do zero.

## Onde olhar primeiro

Para entender o algoritmo, leia nesta ordem:

1. `PCGCore.generate()` em `pcg/pcg_core.gd` (umas 20 linhas)
2. `Terreno.gerar()` em `pcg/terreno.gd` e as funções que ele chama
3. `Aptidao.avaliar()` em `pcg/aptidao.gd`

São cerca de 550 linhas no total, com os comentários. O resto do projeto existe
para mostrar o resultado na tela e torná-lo jogável.
