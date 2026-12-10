# Manual do código

Este manual é para quem quer abrir o código do jogo, entender como uma sala é
gerada e mudar a geração para ver o que acontece. Ele não exige conhecer o
projeto antes, só o básico de GDScript.

Cada capítulo explica uma parte do gerador: o que ela faz, quais valores dá
para mexer e o que acontece no jogo quando você mexe. Os efeitos descritos não
são palpites. Foram medidos com a ferramenta de experimentos do projeto (ver
[Medindo as suas mudanças](#medindo-as-suas-mudanças)), gerando 60 salas com as
mesmas sementes antes e depois de cada mudança. As imagens comparam sempre a
mesma sala, com a mesma semente, mudando só o valor indicado.

## Capítulos

| | Capítulo | Arquivos principais |
|---|---|---|
| 1 | [Uma sala, do começo ao fim](01_uma_sala_do_comeco_ao_fim.md) | o caminho inteiro, em ordem |
| 2 | [O terreno](02_terreno.md) | `pcg/terreno.gd` |
| 3 | [A nota e a busca](03_aptidao_e_busca.md) | `pcg/aptidao.gd`, `pcg/pcg_core.gd` |
| 4 | [Formas e biomas](04_formas_e_biomas.md) | `pcg/formas.gd`, `pcg/biomas.gd` |
| 5 | [A masmorra](05_masmorra.md) | `pcg/grafos_salas.gd` |
| 6 | [Inimigos, itens e armas](06_entidades.md) | `pcg/perfis.gd`, `pcg/planejamento.gd` |
| 7 | [Da matriz para a tela](07_da_matriz_para_a_tela.md) | `mundo/` |
| 8 | [O Modo Observador](08_modo_observador.md) | `mundo/modo_observador.gd` |
| 9 | [Exercícios](09_exercicios.md) | propostas com o resultado esperado |

E a **referência de funções**, com todas as funções de todos os scripts (o que
cada uma faz e quem a chama):

- [pcg/](referencia/pcg.md): o núcleo da geração
- [mundo/](referencia/mundo.md): o desenho da sala na tela
- [interface/](referencia/interface.md): menus, HUD, minimapa e o fluxo da partida
- [entidades/ e testes/](referencia/entidades_e_testes.md)

Se é a primeira vez, leia os capítulos 1, 2 e 3 nessa ordem. Eles cobrem o
algoritmo inteiro. Os outros podem ser lidos conforme a curiosidade.

## Como o código está dividido

![Arquitetura](img/arquitetura.png)

| Pasta | O que tem | Mexer para aprender? |
|---|---|---|
| `pcg/` | O gerador. Só números e matrizes; não conhece a tela. | **Sim.** É o assunto do manual. |
| `mundo/` | Transforma a matriz em tiles, árvores, luz e partículas. | Sim, para mudar a aparência. |
| `entidades/` | Jogador, inimigos, armas, itens e saídas. | Os números, sim. O movimento e o combate, com cuidado. |
| `interface/` | Menus, HUD, minimapa e o fluxo da partida (`main.gd`). | Evite. |
| `testes/` | Testes que avisam quando a geração mudou. | Rode, não edite. |
| `ferramentas/` | Scripts de apoio, inclusive o de experimentos. | Use. |

A separação mais importante é entre `pcg/` e o resto. Nada em `pcg/` cria nós da
Godot: o gerador recebe o tamanho da sala e as saídas, e devolve matrizes. É por
isso que dá para medir milhares de salas sem abrir janela, e é por isso que você
pode mexer à vontade em `pcg/` sem quebrar menus nem o personagem.

## O que não mexer

- **`interface/main.gd`** conduz a partida: menu inicial, troca de sala,
  morte, vitória, pausa e a cortina das transições. Pequenas mudanças ali
  costumam deixar a tela preta ou o jogador preso. Se a ideia é estudar
  geração, nada do que você precisa está nesse arquivo. A única coisa dele que
  vale ajustar é `quantidade_salas`, pelo inspetor da Godot (nó raiz de
  `main.tscn`).
- **O movimento, a esquiva e o combate do jogador** (`entidades/jogador.gd`).
  Os números do topo (velocidade, vida, dano) podem mudar; a lógica abaixo
  deles, não.
- **A pilha de camadas** (`z_index`), documentada no topo de
  `mundo/gerador_mapa.gd`. Mudar um `z_index` isolado costuma fazer árvores
  aparecerem por cima de quem está na frente delas.

## Testando uma mudança no jogo

1. Abra o projeto na Godot 4.6 e rode (F5).
2. Escolha **Modo Observador** na tela inicial. Ele mostra a geração passo a
   passo: os 15 candidatos disputando, a nota de cada um e a construção do
   vencedor. A geração começa pausada; aperte `Espaço` para seguir e `Enter`
   para pular etapas.
3. Para ver outra sala com a mesma regra, aperte `R` (gera a sala atual de
   novo) ou atravesse uma saída.

Mudanças em `pcg/` também aparecem nos testes de caracterização:

```bash
godot --headless --path . -s res://testes/caracterizacao.gd
```

Se você mudou a geração de propósito, o teste vai dizer que as salas mudaram.
Isso é esperado: ele existe para avisar quando a geração muda sem você querer.
Para aceitar a mudança como a nova referência, rode com `-- --gravar` no fim.

## Medindo as suas mudanças

Olhar uma sala não diz muito: ela pode ter saído assim por sorte. Para saber o
efeito real de uma mudança, use a ferramenta de experimentos:

```bash
GODOT=/caminho/da/godot python3 ferramentas/experimentos/rodar.py ferramentas/experimentos/exemplos.json
```

Ela copia o projeto para uma pasta temporária, aplica a mudança só na cópia,
gera 60 salas com sementes fixas e imprime uma linha por experimento:

```
padrao       terra  45.7%  água  0.1%  árvores  6.8  entulho  8.7  F*   119.4  viáveis  97.2%  ...
menos_grama  terra  73.2%  água  0.0%  árvores  4.7  entulho  7.1  F*    84.0  viáveis  52.6%  ...
```

- **terra / água**: quanto da área jogável é trilha de terra e quanto é água.
- **árvores / entulho**: a média no mapa escolhido (entulho = pedras e arbustos).
- **F\***: a nota média do mapa escolhido (capítulo 3).
- **viáveis**: quantos dos candidatos não violaram nenhuma restrição rígida.
- **saída trancada**: quantos candidatos tinham alguma saída inalcançável.
- **ms**: o tempo para gerar uma sala (15 candidatos).

As três primeiras salas de cada experimento viram esquemas em
`ferramentas/experimentos/saida/`, como os deste manual. O arquivo
`exemplos.json` mostra os formatos possíveis (trocar uma constante, trocar um
ajuste de bioma, trocar uma linha de código, medir a masmorra inteira), e o
topo de `rodar.py` explica cada um.

Os esquemas usam estas cores:

| Cor | O que é |
|---|---|
| bege | terra (trilha) |
| verde claro | grama |
| verde escuro com tronco | árvore (a copa ocupa 4x6 células) |
| cinza | pedra |
| verde médio, quadrado | arbusto |
| laranja | flores e tufos de grama (`FOLHAS_NO_CHAO`) |
| azul | água |
| quase preto | mata fechada (borda da sala e cantos cortados pela forma) |
