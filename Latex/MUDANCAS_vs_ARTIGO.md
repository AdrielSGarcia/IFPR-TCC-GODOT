# O protótipo frente ao artigo — o que mudou, o que precisa ser corrigido e o que ainda não tem lugar no texto

> **STATUS (23/09/2026): as correções deste documento JÁ FORAM APLICADAS.**
>
> **`sbc-template.tex`** — reescrito conforme as seções abaixo. Compila sem erros e sem
> referências indefinidas: 19 páginas de corpo + 1 de nota do apêndice + 12 do GDD = 32.
> Versão anterior preservada em `sbc-template_ANTES-qualificacao.{tex,pdf}.bak`.
>
> **`GDD_Dungeon_Procedural_TCC.docx`** — refatorado (revisão 2), de 3 para 12 páginas,
> com 8 figuras e 7 tabelas. Gerado por `montar_gdd.js`, que é a fonte a editar daqui em
> diante. Revisão 1 preservada em `GDD_REVISAO1_ORIGINAL.{docx,pdf}.bak`.
>
> **`figuras/`** — diagramas e gráficos gerados neste passo, com as fontes `.mmd` ao lado:
> `fluxo_geracao` (substitui `Fluxo.png`), `arquitetura` (substitui
> `Diagrama_Arquitetura.png`), `masmorra_exemplo` (grafo real, semente 20260923),
> `camadas_z`, `armas_perfis`, `paleta_profundidade`, além das capturas do jogo.
> Para regerar: **`Latex/figuras/gerar.sh`** (sem argumentos refaz todos; com
> argumentos, só os nomeados). Use sempre o invólucro, nunca o `mmdc` direto: ele
> isola o cache de fontes do Chromium do puppeteer, que do contrário escreve
> symlinks em `~/.cache/fontconfig` capazes de derrubar qualquer aplicação Qt —
> foi o que quebrou o plasmashell em 23/09/2026. O próprio script explica e
> verifica isso ao final.
>
> **Reestruturação do código (14/10/2026).** O PCGCore, o GeradorMapa e o Main
> foram divididos em 26 módulos, em quatro pastas (`pcg/`, `mundo/`,
> `entidades/`, `interface/`). A Tabela 1 e a Figura 4 do artigo foram refeitas
> para a nova estrutura, e a §5.3 ganhou um parágrafo sobre a verificação por
> testes de caracterização (`testes/`). As tabelas de módulos que aparecem mais
> abaixo neste documento descrevem a estrutura ANTERIOR e ficam como registro.
>
> **Taxa de convergência (14/10/2026):** medida em 6.000 candidatos — 98,0% viáveis, 100% das salas
> convergem. Ver §5.5 do artigo e testes/medir_convergencia.gd.
>
> **Pendências remanescentes:**
> 1. FoxCharacter: resolvido (14/10/2026) — domínio público, por declaração do autor.
> 2. BoldPixels é CC BY-SA 4.0 e exige crédito; dado no README. (Correção: o commit
>    a5c109e afirmou que não restava ShareAlike no projeto. Restava, na fonte — mas
>    só obriga quem a modifica, o que este projeto não faz.)
> 3. Sem origem identificada: `Top-down_Tileset_32x32.png` (vegetação) e
>    `MediavelFree.png` (barra de vida). Resolvido: o tileset está coberto por
>    `arte/LICENCA_Vegetacao_Cainos_MysticWoods.txt`, e a barra de vida foi
>    redesenhada como arte própria (`ferramentas/desenhar_barra_vida.py`).

Documento de trabalho para a atualização de `sbc-template.tex`.
Base de comparação: `Latex/sbc-template.pdf` (18 páginas, versão da qualificação).
Estado do código: `tcc-jogo-pcg/`, 5.460 linhas de GDScript em 13 arquivos, Godot 4.6.2.

Este texto segue a estrutura do artigo, seção por seção. Em cada uma, três perguntas:
o que o artigo afirma, o que o protótipo faz hoje, e qual é a natureza da diferença.

A distinção mais importante do documento é entre **três tipos de divergência**, porque
elas exigem tratamentos editoriais diferentes:

- **Correção** — o artigo descreve algo que o código nunca fez. Precisa ser corrigido,
  não atualizado. São poucos casos, mas são os graves.
- **Avanço** — o artigo descreve como trabalho futuro algo que já está pronto e medido.
  É o grosso das mudanças, e é o que transforma "Resultados Parciais" em resultado.
- **Lacuna** — o protótipo tem coisas que o artigo não menciona em lugar nenhum.
  Exigem decisão: entram no texto ou ficam de fora do escopo declarado.

---

## 1. Introdução

**Sem divergência de conteúdo.** A introdução promete "um protótipo funcional de jogo
bidimensional que atua não apenas como entretenimento, mas como um laboratório visual",
com uma ferramenta didática que renderiza os algoritmos "de forma cadenciada na tela" e
permite "controlar a velocidade de geração (como em um efeito de câmera lenta)".

Isso está cumprido e é hoje o ponto mais forte do protótipo. O Modo Observador
implementado vai além do prometido: além da velocidade (0,5× / 1× / 2× / 4×), ele
permite **pausar e retroceder** a linha do tempo da geração, passo a passo, nos dois
sentidos. O artigo pode ser mais ambicioso aqui do que foi na qualificação.

Uma única frase merece ajuste: o parágrafo fala em "Modo Observador" entre parênteses,
como um nome provisório. Ele virou o nome definitivo, inclusive na interface. Vale
remover o "que chamaremos de", que sugere provisoriedade.

---

## 2. Fundamentação Teórica

### 2.1 Geração Procedural de Conteúdo (PCG)

**Sem divergência.** A seção é conceitual e continua válida integralmente.

### 2.2 Computação Evolutiva — **a correção mais importante do trabalho**

Esta é a divergência que, se não for tratada, compromete a honestidade técnica do
artigo. Ela aparece em pelo menos cinco pontos do texto.

**O que o artigo afirma.** A seção descreve o protótipo como usuário de Computação
Evolutiva: "o processo inicia-se com a criação de uma **população** de matrizes
espaciais"; "as matrizes com as melhores pontuações são **preservadas e sofrem
mutações, gerando uma nova iteração**"; "ao garantir que apenas indivíduos com alta
aptidão **sobrevivam**". Na Seção 5.1 o texto diz "implementou-se um **Algoritmo
Evolutivo** como validador de design. O sistema gera um ecossistema com 15 candidatos
(**gerações**)". A legenda da Figura 2 fala em "Simplex Noise e **Algoritmo Evolutivo**".

**O que o código faz.** `PCGCore.generate()` é um laço de 15 iterações independentes:

```gdscript
const CANDIDATOS_PADRAO = 15 # Quantos mapas independentes disputam por sala

func generate() -> Dictionary:
    var melhor_nota = -9999.0
    for i in range(CANDIDATOS_PADRAO):
        var candidato = gerar_e_avaliar_candidato()
        if candidato["fitness"] > melhor_nota:
            melhor_nota = candidato["fitness"]
            melhor_grid = candidato["matriz"]
            ...
    print("Gerar-e-Testar concluído (%d candidatos). Melhor aptidão: %.1f" % ...)
```

Cada candidato é sorteado do zero, com uma semente nova. **Não há população que
persista entre iterações, não há seleção de pais, não há cruzamento, e nenhum candidato
herda coisa alguma do anterior.** O melhor é guardado; os outros 14 são descartados e
não influenciam nada. Isso é **Gerar-e-Testar** (*Generate-and-Test*) — uma busca
aleatória com filtro, não um algoritmo evolutivo. O próprio `print` do console já diz
isso, e a Seção 4.3 do artigo **já usa o termo correto** ("a abordagem de Gerar-e-Testar
(*Generate-and-Test*)"). O texto está, portanto, internamente contraditório: nomeia a
técnica certa numa seção e a errada em quatro outras.

**Cuidado com um falso positivo.** A palavra "mutação" *existe* no código, mas descreve
outra coisa: `MUTACAO_MAX = 0.20` é a variação estocástica de ±20% aplicada aos
**atributos de cada entidade** (vida, dano, velocidade de um inimigo) no momento em que
ela é instanciada. É mutação no sentido coloquial de "variação sorteada", não no sentido
evolutivo de "operador genético aplicado a um indivíduo herdado". Quem ler o código
procurando confirmar o artigo vai encontrar essa constante e se convencer errado.

**Como corrigir sem perder a seção.** A saída não é apagar a fundamentação sobre
Computação Evolutiva — ela é boa e o trabalho de Pontes e Gomes segue sendo correlato
legítimo. A saída é **reposicionar**: manter a seção como fundamentação do *espaço de
soluções* (Search-Based PCG), e acrescentar um parágrafo justificando a escolha do
Gerar-e-Testar em vez de um AG completo. Essa justificativa é forte e existe de fato:

1. **Propósito didático.** O Modo Observador precisa mostrar o processo. Gerar-e-Testar
   é observável em quinze passos legíveis — "este candidato tirou 89, o melhor até agora
   era 67, a tela atualiza". Um AG com população, elitismo, cruzamento e mutação tem um
   estado interno que não cabe em tela e que o espectador não consegue acompanhar. A
   técnica mais simples é a que serve ao objetivo declarado do trabalho.
2. **O espaço de busca não recompensa recombinação.** Cruzar duas matrizes de ruído
   produz uma matriz que não é ruído coerente de coisa nenhuma — perde-se justamente a
   propriedade (continuidade do gradiente) que motivou usar Simplex Noise. O operador de
   cruzamento, aqui, destrói a estrutura que se quer preservar.
3. **Custo.** A geração roda em tempo real, entre uma sala e outra. Quinze avaliações
   independentes custam o que foi medido; um AG com N gerações custa N vezes mais para
   um ganho que não foi demonstrado necessário.

Escrito assim, deixa de ser um erro e vira uma **decisão de projeto fundamentada** — que
é academicamente mais valioso do que a alegação original.

**Pontos exatos a alterar:**

| Local | Trecho | Ação |
|---|---|---|
| §2.2 | "população de matrizes", "preservadas e sofrem mutações", "sobrevivam" | reescrever como fundamentação de Search-Based PCG; mover a descrição do protótipo para o novo parágrafo de justificativa |
| §4.3 | "validação estrutural (Algoritmo Evolutivo e $A^*$)" | trocar por "Gerar-e-Testar" |
| §5.1 | "implementou-se um Algoritmo Evolutivo como validador" | trocar por "Gerar-e-Testar"; trocar "15 candidatos (gerações)" por "15 candidatos independentes" |
| Fig. 2 (legenda) | "Simplex Noise e Algoritmo Evolutivo" | trocar por "Simplex Noise e Gerar-e-Testar" |
| §4.4 | "dentro do limite de gerações estipulado pelo Algoritmo Evolutivo" | trocar por "dentro do orçamento de candidatos" |

### 2.2.1 Função de Aptidão

**Válida, e agora verificável.** A separação entre restrições rígidas e flexíveis está
implementada como descrito. As rígidas (gargalos, acessos bloqueados) derrubam a nota; as
flexíveis (teto populacional) ajustam. O artigo pode passar a citar números medidos em
vez de descrever a intenção — ver §4.4 adiante.

O parágrafo final da subseção, sobre a incerteza da busca e a necessidade de "uma etapa
extra de validação", continua correto e ganhou substância: essa etapa existe e é o
`validar_navegabilidade()`.

### 2.3.1 Ruído Coerente e Simplex Noise

**Divergência pequena, de exemplo.** O artigo ilustra o *thresholding* com "valores
$v > 0.5$ definem paredes sólidas". No protótipo o corte separa **terra de grama** (dois
tipos de chão, ambos transitáveis), e o papel de obstáculo é feito depois, pelas
decorações e pelo mato denso (`TILE_MATO`) — não pelo limiar do ruído. É um detalhe, mas
como o artigo usa esse exemplo para explicar a técnica, vale alinhá-lo ao que o leitor
verá se abrir o código.

### 2.3.2 Teoria dos Grafos e Busca de Caminhos — **correção de precisão**

**O que o artigo afirma.** "Por meio de simulações com o algoritmo $A^*$, o sistema
comprovará matematicamente a ausência de ilhas isoladas" (§4.4), e a $A^*$ aparece como
a ferramenta de validação topológica.

**O que o código faz.** São **duas** estruturas distintas, e só uma usa A*:

- **Entre salas**, `GrafoSalas` mantém um `AStar2D` de verdade (`grafos_salas.gd:47`),
  com as salas como vértices (`astar.add_point`) e as passagens como arestas
  (`astar.connect_points`). É aqui que a A* atua.
- **Dentro de uma sala**, `PCGCore.validar_navegabilidade()` **não usa A***: faz uma
  inundação (BFS/*flood fill*) a partir de uma porta sobre o mapa de bloqueio, e mede
  (a) se todas as outras portas foram alcançadas e (b) que **percentual da área
  transitável** ficou acessível.

Essa diferença não é um defeito — é a escolha certa, e vale defendê-la no texto. A* responde
"existe caminho entre **estes dois pontos**"; para provar ausência de ilhas seria preciso
rodá-la uma vez por par de pontos. A inundação responde "**o que** é alcançável a partir
daqui" numa passada só, que é exatamente a pergunta da validação. Trocar a afirmação por
"busca em largura (*flood fill*) para cobertura, e A* sobre o grafo de salas para
conectividade" deixa o artigo mais preciso **e** mais bem fundamentado.

---

## 3. Trabalhos Relacionados

**Sem divergência.** Nada a alterar. O parágrafo de posicionamento ("os estudos citados
tendem a explorar técnicas de forma isolada... ou priorizam o resultado final do conteúdo
gerado, sem ênfase na observação do processo") ficou **mais** verdadeiro com o Modo
Observador implementado, e pode ser reforçado com uma frase sobre o que o modo entrega
hoje.

---

## 4. Metodologia

### 4.1 Pesquisa

**Sem divergência.**

### 4.2 Concepção e Regras de Design — **correção de nomenclatura e de escopo**

**Correção 1 — "Modo Debug" não existe.** O artigo descreve "dois ciclos distintos: um
'Modo Jogo'... e um '**Modo Debug**', em que o avatar se torna invencível para permitir a
observação isolada e cadenciada da malha topológica". A Seção 4.3.1, poucas páginas
depois, chama a mesma coisa de "Modo Observador". A origem do termo é o GDD (Seção 2.1),
que define "Modo Debug (Didático) ... Avatar invencível" — o artigo herdou a nomenclatura
dali, e o protótipo seguiu por outro caminho. Na interface do protótipo o menu tem
três opções: COMEÇAR, **MODO OBSERVADOR** e SAIR. Unificar em "Modo Observador" em todo
o texto.

**Correção 2 — a descrição do modo está errada, não só o nome.** O artigo diz que o modo
funciona colocando "o avatar em estado de invencibilidade", isentando o jogador "de
desafios mecânicos". Não é isso que foi construído. O Modo Observador **não é uma partida
com o jogador imortal**: é um modo próprio, com câmera panorâmica que enquadra a clareira
inteira, árvore de execução pausada, HUD de narração e uma barra de linha do tempo. O
jogador não está jogando — está assistindo, e controla o relógio. A invencibilidade
deixou de ser o mecanismo porque deixou de ser necessária.

**Ampliação de escopo — de sala única a masmorra ramificada.** O artigo descreve "as
salas" e "os corredores" de forma abstrata. O que existe hoje é um gerador de masmorra
por **crescimento de ramos**, com parâmetros explícitos em `grafos_salas.gd`:
`RAMO_MIN = 3`, `RAMO_MAX = 7`, `CHANCE_SEGUIR_RETO = 0.62`, `FRACAO_TRONCO = 0.45` e
`PESO_BIFURCACAO = 4` (que favorece bifurcações em salas de passagem, não em pontas).
As profundidades saem de uma BFS a partir da sala inicial, e a sala mais profunda é
promovida a **sala final** — o objetivo que encerra a masmorra. Isso merece uma
subseção própria, porque é a estrutura que dá forma a tudo o que vem depois
(dificuldade, itens, armas e, agora, a paleta de cores).

**Substituição de mecânica — portas viraram saídas por proximidade.** O GDD e o texto
falam em portas. O protótipo removeu o objeto porta (`porta.gd` está órfão no repositório,
ver §6) e o substituiu por uma **abertura no mato**: o PCG abre uma trilha de terra até o
vão (`abrir_trilha_das_saidas`), e a passagem dispara por proximidade, sinalizada por uma
luz aditiva — quente quando liberada, **azul-fria quando ainda trancada**. A sala final
usa esse mesmo mecanismo com `exige_sala_limpa`, só abrindo depois que o chefe cai.

### 4.3 Desenvolvimento

**Sem divergência de método.** A justificativa da escolha da Godot segue válida.
Apenas os dois trechos de nomenclatura listados acima.

### 4.3.1 Modo Observador — **de projeto a implementação completa**

O artigo descreve o modo em tempo futuro ("será possível visualizar", "aplicará o mesmo
nível de controle"). Está tudo implementado, e em três etapas encadeadas:

1. **Disputa dos candidatos.** A HUD mostra, candidato a candidato: número do candidato,
   quantos foram descartados, aptidão deste, melhor aptidão até agora, se as portas são
   alcançáveis e qual a área navegável em percentual. A tela só redesenha quando um
   candidato supera o melhor — que é exatamente o "descarte de matrizes reprovadas e a
   atualização da tela apenas quando a função de *Fitness* encontra uma topologia
   superior" prometido no artigo.
2. **Construção da malha, passo a passo.** Cada operação de construção é registrada como
   um evento na linha do tempo, e `reproduzir_eventos()` reconstrói o estado do mapa após
   os primeiros *n* eventos. É isso que permite **retroceder**: para voltar, basta
   reproduzir menos eventos. O usuário controla com Espaço (pausa), 1/2/3/4 (velocidade)
   e as setas (passo a passo, nos dois sentidos).
3. **Narração das entidades.** `_narrar_inimigo()` e `_narrar_item()` exibem, para cada
   entidade instanciada, o tipo sorteado, os atributos-base, a mutação aplicada e a
   restrição que a posição precisou respeitar. É a "exibição das mutações e das restrições
   aplicadas a cada elemento" do artigo, cumprida literalmente.

A frase final da subseção — sobre invencibilidade do avatar — deve sair, pelo motivo
explicado em §4.2.

### 4.4 Avaliação — **as quatro métricas já têm número**

O artigo lista quatro métricas em tempo futuro. Três já podem ser preenchidas com
medições feitas em execução automatizada da engine (Godot em modo headless, script de
regressão próprio). Os valores abaixo são os medidos até aqui:

| Métrica do artigo | Situação | Medição |
|---|---|---|
| **Taxa de Convergência** | a medir | ainda não instrumentada — ver §6 |
| **Desempenho Computacional** | **medida** | troca de sala completa (geração + *bitmasking* + instanciação de entidades + renderização): **média 57,2 ms, pior caso 67,0 ms** em 8 trocas consecutivas |
| **Navegabilidade Estrutural** | **medida** | 60 salas (5 masmorras × 12): **0 com navegabilidade ruim, 0 acessos bloqueados**; cobertura ≥ 95% em todas; exatamente 1 sala final por masmorra |
| **Variância e Consistência** | **parcial** | 1.584 entidades planejadas em 25 masmorras: distribuição equilibrada dos 4 tipos de arma (50/63/53/54); chefe com vida em 894 ± 20% (medido: 722 a 1.079 em 400 sorteios) |

Vale registrar no texto uma **nota metodológica** que custou caro para ser aprendida:
medições de tempo neste trabalho são feitas em **tempo de relógio** (`Time.get_ticks_usec`)
ou em **quadros de física** (`Engine.get_physics_frames`), nunca em quadros de `_process`.
Contar quadros de `_process` mede a taxa de renderização da máquina, não o custo do
algoritmo — e produz números que variam com o *hardware* e com a janela estar visível ou
não. Essa distinção é exatamente o tipo de cuidado que a seção de Avaliação promete
("substituir percepções subjetivas por dados algorítmicos") e merece uma frase.

---

## 5. Desenvolvimento e Resultados Parciais

### 5.1 Geração Topológica

Além da troca de nomenclatura já tratada em §2.2, a seção segue correta. A Figura 2
(comparativo *Drunkard's Walk* + Autômatos Celulares × Simplex Noise) continua ilustrando
bem o argumento — só a legenda precisa do ajuste de termo.

### 5.2 O Desafio da Renderização — **correção técnica + um resultado novo**

**Correção — o *bitmasking* não é de 16 casos, é de 47.** O artigo diz: "o sistema avalia
os **vizinhos cardeais** de cada bloco e atribui valores binários (1, 2, 4 e 8), gerando
um identificador de **0 a 15**".

Foi assim que a implementação começou, e **foi assim que ela falhou**. Os quatro vizinhos
cardeais não bastam: eles não distinguem uma quina externa de uma borda reta com um canto
diagonal preenchido, e o resultado é a arte encaixando errado justamente nas quinas — o
problema que o *autotiling* deveria resolver. A tabela `TRANSICAO` do protótipo tem hoje
**47 entradas** e a máscara usa **oito bits**: os quatro lados (N=1, L=2, S=4, O=8) e os
quatro cantos diagonais (NL=16, SL=32, SO=64, NO=128), com a regra de que **um canto só
entra na máscara quando os dois lados adjacentes a ele também são terra** — porque, se um
deles for grama, a peça de borda já desenha aquele canto, e somar o bit escolheria uma
peça diferente da que a arte espera.

Isso é o *blob autotiling* de 47 peças, padrão da indústria, e a correção é importante
para o artigo por dois motivos: o número 15 está errado, e a **história de por que ele
não bastou** é um resultado de engenharia melhor do que a solução pronta.

> Registro metodológico honesto: essa falha passou despercebida por um tempo porque o
> teste que eu havia escrito para validar o autotile partia da mesma premissa errada do
> código (16 casos). Um teste que compartilha a premissa do código sob teste concorda com
> ele por construção. A detecção só veio da inspeção dos pixels da arte.

**Resultado novo — a Reserva de Espaço precisou ser estendida.** O artigo descreve
corretamente o conceito: "áreas adjacentes a objetos grandes recebem um valor invisível
negativo (ex: -2) na matriz, sinalizando ao gerador que aquele quadrante, embora
transponível, já está visualmente ocupado".

O que se descobriu depois é que essa reserva estava sendo consultada **apenas na
colocação de outras decorações** — resolvia pedra-sobre-árvore, que era o problema
original. Mas o planejamento de **entidades** (inimigos, frascos e armas) consultava um
mapa diferente, o de bloqueio, que cobre só a parte **sólida** do objeto. E as duas coisas
são diferentes de propósito: uma árvore de 4×6 *tiles* tem apenas 2×2 *tiles* sólidos (o
tronco), porque caminhar sob a borda da copa e ser desenhado atrás dela é justamente o
efeito que o Y-Sort existe para dar. O efeito colateral era que os outros 20 *tiles* —
a copa inteira — continuavam elegíveis para sorteio, e um frasco ou uma arma podia nascer
**debaixo da folhagem**, invisível para o jogador.

A correção foi expor a informação que já existia (`celula_sob_decoracao()`) e consultá-la
nos três planejamentos. Verificação: **1.584 entidades planejadas em 25 masmorras, zero
sob folhagem**. A lição, que cabe no artigo, é que "bloqueia o movimento" e "esconde da
vista" são duas perguntas distintas sobre o mesmo objeto, e um gerador procedural precisa
das duas separadas.

**Complemento — a pilha de camadas precisou virar documento.** A Figura 3 do artigo já
trata de Z-Index. Vale acrescentar que a ordem de desenho, decidida caso a caso em sete
arquivos diferentes, produziu três defeitos do mesmo tipo: a arma no chão em z=1 (acima
de toda árvore, como se pendurada nos galhos), a lâmina do golpe em z=1 (varrendo por
cima da floresta) e a luz coada de folhagem em z=8 (a sombra da copa caindo sobre a
própria copa). A pilha está hoje documentada num bloco único em `gerador_mapa.gd`, com uma
regra que impede a reincidência: **um objeto que está no chão pertence ao nível 0 e não
escolhe `z_index` nenhum** — quem o ordena é o Y-Sort, pela sua posição. Só sai do nível 0
o que não é objeto do mundo: o desenho do chão (abaixo), o ar e a iluminação (acima) e a
interface (bem acima).

### 5.3 Arquitetura Modular, Grafos e a Orquestração do Caos

**Avanço — a camada de grafos saiu de "em fase de implementação".** O último parágrafo da
seção diz: "nesta etapa parcial, a camada de grafos encontra-se em fase de implementação:
a abstração das salas em vértices e dos corredores em arestas já está estruturada, e a
próxima iteração do desenvolvimento concentra-se na validação automática da conectividade
por meio do algoritmo $A^*$".

Essa iteração aconteceu. O `AStar2D` está montado, a BFS de profundidades roda, a sala
final é eleita, e a validação automática de conectividade tem resultado medido (§4.4).
Esse parágrafo pode ser reescrito como resultado, não como promessa — é a mudança de
maior impacto na leitura da seção.

**Atualização — a Tabela 1 tem três linhas e o sistema tem onze componentes.** A tabela
lista `PCGCore`, `GeradorMapa` e `Main`. A separação de responsabilidades que ela defende
continua válida e até se fortaleceu, mas o retrato está desatualizado:

| Componente | Linhas | Papel |
|---|---:|---|
| `PCGCore` | 955 | motor lógico: ruído, aptidão, Gerar-e-Testar, planejamento de entidades |
| `GeradorMapa` | 1.627 | interpretador visual: *autotiling*, reserva espacial, instanciação, Modo Observador |
| `Main` | 706 | controlador: *game loop*, estados, HUD, transições, menu |
| `GrafoSalas` | 245 | grafo da masmorra: `AStar2D`, BFS de profundidade, crescimento por ramos, sala final |
| `Jogador` | 510 | avatar: 8 direções, esquiva, ataque, arma equipada |
| `Inimigo` | 314 | busca simples, desvio de obstáculo, separação, chefe |
| `Efeitos` (*autoload*) | 294 | camada de retorno visual compartilhada |
| `Saida` | 197 | passagem por proximidade (substitui `Porta`) |
| `ArmaNoChao` | 177 | arma largada, coleta e troca |
| `MenuInicial` | 175 | abertura e escolha de modo |
| `ItemCura` | 120 | frascos e seus efeitos |

Duas observações para o texto: (a) o `GeradorMapa` concentrando 1.627 linhas é o ponto de
maior pressão sobre o SRP que a seção defende, e seria honesto reconhecê-lo — o Modo
Observador inteiro mora ali dentro e poderia ser um componente próprio; (b) `Efeitos`
como *autoload* é a única quebra deliberada do isolamento, e vale justificá-la: qualquer
entidade precisa emitir retorno visual, e a alternativa (injetar a dependência em todas)
custaria mais acoplamento do que resolve.

---

## 6. Lacunas — o que existe no protótipo e não tem lugar no artigo

Estes itens **não** são divergências: são coisas construídas que o texto simplesmente não
menciona. Cada um exige uma decisão editorial: entra, ou fica explicitamente fora do
escopo declarado?

**6.1 Sistema de armas com troca.** Quatro tipos (`adaga`, `espada`, `sabre`, `machado`)
que giram o triângulo dano × alcance × cadência. Largadas no mapa, recolhidas com uma
tecla, e a arma atual volta ao chão no lugar da nova.

**Recomendo que entre — e é importante notar que isto não é escopo novo: é o GDD sendo
cumprido.** A Seção 2.3 do GDD já especificava "Combate Corpo a Corpo (Melee): ataques
direcionais baseados na **arma equipada** (ex: espada para ataques rápidos com área de
cone à frente, martelo para ataques lentos com dano em área ao redor)". O eixo
rápido-e-curto × lento-e-pesado que o GDD descreve é exatamente o que os quatro tipos
implementam. A única divergência é que o "dano em área ao redor" do martelo virou um
**cone mais largo** (`largura`) em vez de um golpe circular — decisão tomada para manter
um só modelo de acerto para todas as armas, e que vale registrar como tal.

Há ainda um motivo metodológico para o sistema entrar no artigo: é um caso em que a
restrição de *design* foi **verificada formalmente**. O teste comprova **zero pares
dominados** entre os quatro tipos — nenhuma arma é melhor que outra em todos os atributos
simultaneamente. Isso é exatamente o tipo de "restrição flexível" que a §2.2.1 descreve,
aplicada a entidades em vez de topologia, e demonstra a generalidade da abordagem.

**6.2 Progressão por profundidade.** Inimigos (4 tipos), itens (4 tipos) e armas têm
pesos de sorteio que variam com a profundidade da sala no grafo. O chefe da sala final é
recalculado a partir do perfil `brutamontes` (`CHEFE = {vida: 5.0, dano: 1.4, velocidade:
0.85}` como multiplicadores). **Recomendo que entre**, porque é a ligação direta entre a
estrutura topológica (o grafo) e o balanceamento — precisamente o que a §4.3 promete ao
falar em "evitar picos injustos na curva de dificuldade".

> Nota de implementação que vale um parêntese no texto: a promoção a chefe tinha um
> defeito sutil. Ela renomeava o inimigo já sorteado e multiplicava os atributos **do
> tipo originalmente sorteado**, então um chefe promovido a partir de uma Vespa ficava
> com um terço da vida de um promovido a partir de um Goblin. O chefe era forte ou fraco
> por sorte. A correção foi recalcular tudo a partir do perfil de referência, e a
> verificação passou a medir a dispersão, que agora vem só da mutação de ±20% prevista no
> GDD: 400 sorteios deram média 894, mínimo 722 e máximo 1.079.

**6.3 Camada de apresentação e ambientação.** *Parallax* de fundo, sombra de borda
simulando mata fechada, sombras projetadas no chão, luz coada pela folhagem, pólen,
folhas caindo, vaga-lumes na orla e vinheta de tela. **Recomendo que fique de fora**, com
uma exceção: a **paleta por profundidade**. Ela usa um `CanvasModulate` para tingir a sala
inteira em função da distância até a entrada — clareira inicial quente, mata esfriando,
sala final avermelhada. Isso não é enfeite: como todas as salas saem do mesmo gerador,
elas tendem a se parecer e o jogador perde a noção de quanto andou. A cor transforma a
profundidade do grafo em informação percebida, sem mapa nem texto. É um resultado de
*Level Design* procedural e cabe na §5.3.

**6.4 Higiene do repositório.** Dois arquivos estão órfãos e devem ser removidos antes de
qualquer publicação do código: `porta.gd` + `porta.tscn` (substituídos por `Saida`) e
`pcg_antigo.gd`. Nada no projeto os referencia. A pasta `arte/` também acumulou folhas de
*sprite* de tentativas abandonadas (`raposa_*`, `raposa2_*`, `raposa3_*`, `fox-NESW.png`,
`shiba_base.png`).

---

## 7. Pendências que bloqueiam a versão final

1. **Taxa de Convergência não está instrumentada.** É a única das quatro métricas de §4.4
   sem número. Falta registrar, por candidato, se ele passou nas restrições rígidas, e
   acumular a proporção ao longo de muitas sementes. É um trabalho pequeno e deveria ser
   o próximo.
2. **Licença de `arte/FoxCharacter/` não confirmada.** O pacote "8-direction Top Down
   Character" (Gamekrazzy, itch.io) precisa ter os termos verificados e registrados em
   `arte/LICENCA_FoxCharacter.txt`. Um TCC publicado com arte de licença não verificada é
   um problema real.
3. **A Figura 1 (Fluxo.png) provavelmente cita "Algoritmo Evolutivo".** Se citar, precisa
   ser regerada junto com as correções de §2.2.
4. **O GDD no apêndice diverge em dois pontos — e converge em vários.** Como ele entra no
   PDF via `\includepdf`, o leitor vai compará-lo com o texto, então convém saber o que
   ele diz de fato:

   - **Diverge na topologia.** A Seção 2.2 do GDD diz que a topologia usa "utilização
     híbrida de algoritmos (ex: **Cellular Automata**) fatiando uma matriz bidimensional
     para criar chão transponível (0) e paredes sólidas (1)". Essa é precisamente a
     abordagem **abandonada** — a que aparece do lado esquerdo da Figura 2 do artigo,
     como exemplo do que não funcionou.
   - **Diverge no Modo Debug, e é aqui que nasce o problema de §4.2.** A Seção 2.1 do GDD
     define "Modo Debug (Didático) ... Avatar invencível para permitir observação
     contínua". O artigo herdou daí tanto o nome quanto a descrição — e o protótipo
     divergiu dos dois. A correção precisa ser feita nos dois documentos, ou declarada.
   - **Converge em quase todo o resto**, mais até do que o artigo: o combate baseado em
     arma equipada (§6.1), a esquiva com *i-frames*, a coleta ativa por tecla com a regra
     de "não pegar cura com a vida cheia" (implementada literalmente, o aviso lê "vida
     cheia"), `Inimigo Comum` com vida 100 / dano 10 e mutação de ±20%, e `Item de Cura`
     com recuperação 25 e mutação de ±10%. Todos esses valores batem com o código.

   Recomendação: **não reescrever o GDD**. Acrescentar um parágrafo curto na abertura do
   Apêndice dizendo que ele é o documento de concepção **inicial**, e que o
   desenvolvimento divergiu dele em dois pontos — a topologia (Autômatos Celulares →
   Simplex Noise + Gerar-e-Testar) e o Modo Debug (→ Modo Observador, sem invencibilidade)
   —, ambos documentados nas Seções 5.1 e 4.3.1. É mais honesto do que reescrever a
   história e dá muito menos trabalho.

---

## Resumo executivo

Se houver tempo para apenas três mudanças, devem ser estas:

1. **Trocar "Algoritmo Evolutivo" por "Gerar-e-Testar"** em cinco lugares, e acrescentar
   o parágrafo que justifica a escolha. É a diferença entre um artigo que descreve o que
   o código faz e um que não descreve.
2. **Reescrever o último parágrafo da §5.3** — a camada de grafos deixou de ser promessa
   e virou resultado medido.
3. **Corrigir o *bitmasking* de 16 para 47 casos** na §5.2, contando por que 16 não
   bastou. É a melhor história de engenharia do trabalho e está sendo desperdiçada.
