# 8. O Modo Observador

Arquivo: [`mundo/modo_observador.gd`](../../mundo/modo_observador.gd).
Funções: [referência](referencia/mundo.md#modo_observadorgd-modoobservador).

O Modo Observador é a ferramenta didática do projeto: ele refaz na tela, devagar
e sob controle do usuário, o que o gerador faz em 66 ms. Escolha-o na tela
inicial.

![observador](img/tela_observador.png)

## As três etapas

1. **A disputa entre candidatos.** O mesmo laço de `PCGCore.generate()`, um
   candidato por vez. Para cada um aparecem a nota decomposta termo a termo, se
   ele é viável (e, se não, que restrição violou), a área navegável e um
   gráfico com a nota de todos até ali e a melhor acumulada. Quando um
   candidato passa o melhor, ele é desenhado no lugar do anterior.
2. **A construção do vencedor, passo a passo.** O candidato escolhido é
   reconstruído a partir do zero, um evento por vez, nas seis fases do capítulo
   2 (ruído, forma, lagos, trilhas, vegetação, flores). Dá para andar nos dois
   sentidos.
3. **A narração das entidades.** Cada inimigo, item e arma aparece com o tipo
   sorteado, os atributos com a mutação e a regra de distância que a posição
   atendeu, desenhada no chão. A primeira sala não tem inimigos (profundidade
   0); atravesse uma saída para ver esta etapa.

## Controles

| Tecla | O que faz |
|---|---|
| `Espaço` | pausa e retoma |
| `1` `2` `3` `4` | velocidade de 0,5x a 4x |
| `←` `→` | na etapa 2, um passo para trás ou para frente |
| `A` | inverte o sentido da reprodução |
| `Home` `End` | início e fim da linha do tempo |
| `V` | liga e desliga as anotações desenhadas no mapa |
| `Enter` | conclui a etapa atual |

No inspetor do `GeradorMapa`, `velocidade_observador` (0,4 s por passo) define o
ritmo e `iniciar_pausado` (ligado) faz a geração começar parada no primeiro
candidato, esperando o `Espaço`.

## Como a linha do tempo funciona

Durante a geração no Observador, a `MatrizSala` é criada com
`registrar_eventos = true`. A partir daí, cada passo do `Terreno` chama
`m.registrar(...)` com as células que mudou:

```gdscript
m.registrar("Lagos", "Lago de raio %d em (%d, %d)" % [raio, rx, ry], "base", celulas)
```

- `fase`: o nome da fase, que aparece na barra de etapas;
- `desc`: a frase mostrada para aquele passo;
- `camada`: `"base"` para `grid` (o chão) ou `"topo"` para `grid_topo`;
- `celulas`: uma lista de `{ "pos": Vector2i, "valor": int }`.

Para mostrar o passo `n`, `MatrizSala.reproduzir_eventos()` parte de uma matriz
vazia e aplica os `n` primeiros eventos. Voltar no tempo é só reproduzir menos.
Fora do Observador, `registrar()` não faz nada, e o custo é zero.

### Receita: mostrar um passo novo no Observador

Se você acrescentar um passo ao terreno (por exemplo, uma função que espalha
cogumelos), faça duas coisas para ele aparecer na linha do tempo:

1. **Registre toda célula que o passo mudar**, com `m.registrar(...)`. Isso
   não é opcional. A linha do tempo só conhece o que foi registrado; uma
   mudança feita sem `registrar` acontece na geração, mas some da
   reconstrução. O mapa do fim da etapa 2 deixa de bater com o mapa real, e a
   sala "pula" quando a etapa 3 desenha o mapa verdadeiro.
2. **Acrescente a fase em `_formatar_pipeline_fases()`**, na lista `etapas`,
   no lugar certo da ordem. É o que desenha a barra "1.Ruído Simplex ->
   2.Recorte Forma -> ..." e destaca a fase atual.

Uma fase por evento é muita coisa para olhar (os lagos são um evento por lago;
o ruído, um evento por coluna). Agrupe as células de um mesmo "gesto" num
evento só.

## O minimapa

![minimapa](img/minimapa.png)

O minimapa (`interface/minimapa.gd`, tecla `M`) desenha cada sala na posição
dela no grafo, com a forma e a cor do bioma. No Modo Jogo, só as salas visitadas
aparecem inteiras, e as vizinhas delas, em contorno. No Modo Observador ele
mostra a masmorra inteira, com a profundidade escrita em cada sala: é o
resultado da busca em largura do capítulo 5, desenhado.

## Rotas dos inimigos

`F2` liga o `DepuradorAStar` (`mundo/depurador_astar.gd`), que desenha a rota
A\* que cada inimigo está seguindo e, num segundo modo, o custo de cada célula
(terra 0,85, grama 1,00, água 2,40 para quem não voa, e mais caro colado em
obstáculos). Mudar esses pesos em `pcg/navegabilidade.gd` muda as rotas a partir
da próxima vez que você rodar o jogo, e o F2 é o jeito de ver o efeito.
