# 7. Da matriz para a tela

Arquivos: a pasta [`mundo/`](../../mundo). Funções:
[referência](referencia/mundo.md).

Tudo o que os capítulos anteriores descreveram termina numa matriz de números.
A pasta `mundo/` transforma essa matriz em algo que se vê e se joga. Nada aqui
muda o mapa: se uma árvore está numa célula, ela vai estar lá, qualquer que
seja a mudança que você faça nesta pasta. O que muda é a aparência.

| Módulo | O que faz |
|---|---|
| `GeradorMapa` | Organiza tudo: pede a sala, chama os módulos abaixo, cria as saídas, as paredes invisíveis e posiciona o jogador. |
| `Autotile` | Pinta o chão nas três camadas de tiles, escolhendo a peça certa de borda para cada célula. |
| `Decoracoes` | Cria um nó para cada árvore, pedra, arbusto e lago, com colisão e sombra. |
| `Ambiente` | Sombra da mata em volta, luz coada pelas copas, partículas e a cor da sala. |
| `EntidadesDaSala` | Cria os inimigos, itens e armas a partir dos planos do capítulo 6. |
| `Efeitos` | Retorno visual de combate: números de dano, impactos, poeira. É um *autoload*, acessível de qualquer script. |

## O autotile de 47 peças

Uma célula de terra encostada na grama precisa de uma peça de borda virada para
o lado certo. `Autotile.mascara_blob()` olha os 8 vizinhos de cada célula de
terra e monta um número de 8 bits:

```
 128   1   16        bits 1, 2, 4, 8: grama ao norte, leste, sul, oeste
   8   .   2         bits 16, 32, 64, 128: grama numa diagonal,
  64   4   32        só se os dois lados vizinhos dela NÃO forem grama
```

A regra das diagonais existe porque, se o norte já é grama, a peça de borda do
norte já cobre o canto nordeste, e o canto não muda nada. Com essa redução, das
256 combinações sobram 47 peças diferentes, e `TRANSICAO` diz qual tile do
tileset usar para cada uma. É o *blob autotiling* do artigo (Seção 5.2).

Se a borda de alguma combinação ficar com uma emenda visível, o lugar de mexer
é a tabela `TRANSICAO`: cada máscara aponta para uma posição no tileset
`arte/terreno.png`.

## A pilha de camadas

O topo de `mundo/gerador_mapa.gd` documenta a ordem de desenho:

![camadas](img/camadas_z.png)

| z_index | O que fica ali |
|---:|---|
| -2 | chão e bordas do autotile |
| -1 | detalhes do chão, luz coada, sombras projetadas |
| 0 | o mundo: jogador, inimigos, árvores, pedras, itens, armas, ordenados pelo Y-Sort |
| 9 | ar da clareira: pólen, folhas caindo |
| 10 | sombra da mata em volta da sala |
| 11 | luzes que furam a sombra: saídas, vaga-lumes |
| 80+ | avisos, números de dano, impactos |

A regra é: **todo objeto que está no chão fica no nível 0 e não define
`z_index`**. Quem decide se a raposa aparece na frente ou atrás de uma árvore é o
Y-Sort da Godot, pela posição vertical. Três defeitos do projeto vieram de
quebrar essa regra (uma arma em z=1 aparecia pendurada nas copas, por exemplo).
Se um objeto novo aparecer por cima do que deveria estar na frente dele,
confira se ele não ganhou um `z_index`.

## O que dá para mudar na aparência

### A sombra da mata (`mundo/ambiente.gd`)

```gdscript
const SOMBRA_ENTRADA := 28.0   # quanto a penumbra avança para dentro, em pixels
const SOMBRA_SAIDA := 64.0     # quanto ela se estende para fora da sala
const SOMBRA_FORCA := 0.34     # opacidade
```

A sombra segue o contorno da sala, inclusive os cantos cortados pela forma.
`SOMBRA_ENTRADA` já foi 82; com valores assim a penumbra engolia as árvores da
borda e escurecia as quinas das salas em L, T e cruz.

### A cor de cada sala

```gdscript
const CLIMA_ENTRADA := Color(1.0, 0.98, 0.92)   # quente, perto da entrada
const CLIMA_FUNDO := Color(0.72, 0.82, 1.0)     # frio, no fundo da masmorra
const CLIMA_FINAL := Color(1.0, 0.78, 0.72)     # a sala do chefe
```

![paleta](img/paleta_profundidade.png)

`Ambiente.cor_do_clima()` mistura as duas primeiras pela profundidade da sala
dividida pela profundidade máxima da masmorra. É a única parte da ambientação
que carrega informação: como todas as salas saem do mesmo gerador, elas se
parecem, e a cor diz ao jogador o quanto ele já se afastou da entrada. Se você
deixar as duas cores iguais, perde essa pista; se trocar por cores muito
saturadas, o jogo inteiro fica tingido.

### Partículas e biomas

`POLEN_QUANTIDADE`, `FOLHAS_QUANTIDADE` e `VAGALUMES_QUANTIDADE` controlam as
partículas da clareira. Cada bioma pode trocar esses números, as cores e ligar a
neve em `APARENCIA`. Quantidade zero desliga o efeito.

### Lagos (`mundo/decoracoes.gd`)

Os lagos são desenhados com um *shader* de água (cáusticas e espuma) e mudam de
cor por bioma em `_paleta_lago()`. Mudar a paleta não muda nada no mapa nem na
navegação; mudar o shader pode deixar a água ilegível no fundo escuro do
pântano, então teste nos dois biomas mais escuros.

## Uma ressalva sobre testes

Mudanças nesta pasta não aparecem em `testes/caracterizacao.gd`, que só olha
as matrizes. Elas aparecem em `testes/caracterizacao_cena.gd`, que fotografa a
árvore de nós da cena. Se você mudou a aparência de propósito, regrave a
referência dele com `-- --gravar`.
