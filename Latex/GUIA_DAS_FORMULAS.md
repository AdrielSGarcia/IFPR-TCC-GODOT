# Guia das fórmulas — para a defesa

Desde a simplificação de outubro de 2026, o artigo explica a geração em palavras, sem
equações, e as fórmulas ficaram na Seção 5 do GDD (apêndice). Este guia cobre essas
fórmulas, caso a banca pergunte por elas. Cada uma vem em uma frase, com o lugar dela no código e a pergunta
que a banca provavelmente faz. Todas foram conferidas contra o código em
26/10/2026. Nenhuma exige matemática além de somar, multiplicar e contar.

---

## 1. Fator de área jogável — α_f (GDD, Seção 5.1)

    α_f = (W·H − |C_f|) / (W·H)

**Em uma frase:** a fração da sala que sobra para o jogador depois de cortar os
cantos do formato.

**Os números:** a sala tem 40×25 = 1.000 células. Cada canto cortado tem 16×9 =
144 células.

| Formato | Cantos cortados | Conta | α_f |
|---|---:|---|---:|
| Retângulo | 0 | 1.000 / 1.000 | 1,00 |
| L | 1 | 856 / 1.000 | 0,86 |
| T | 2 | 712 / 1.000 | 0,71 |
| Cruz | 4 | 424 / 1.000 | 0,42 |

**Código:** `Formas.fracao_jogavel()` em [pcg/formas.gd](../pcg/formas.gd).

**Pergunta provável:** *"Por que escalar os limites?"*
Porque a cruz tem 42% da área. Com o mínimo fixo de 3 árvores, só 26,7% dos
candidatos em cruz eram viáveis, já que não cabia árvore. Escalando o mínimo
para 1, passaram a ser 89 a 99%.

---

## 2. A nota do mapa — F(M) (GDD, Seção 5.1 e Tabela A.2)

    F(M) = F_árvores(M) + F_entulho(M) − P_rígidas(M)

**Em uma frase:** a nota é o que as árvores valem, mais o que as pedras e os
arbustos valem, menos as penalidades.

**As regras (Tabela A.2 do GDD), sem símbolos:**

- Árvores dentro da faixa: **+15 cada**.
- Árvores acima do teto: **−50 por árvore a mais**, e o +15 deixa de valer.
- Árvores abaixo do mínimo: **−1.000**, no lugar do bônus. É restrição rígida.
- Entulho dentro do teto: **+2 cada**.
- Entulho acima do teto: **−20 por peça a mais**, e o +2 deixa de valer.
- Saída que o jogador não alcança: **−5.000**. Rígida.
- Área acessível abaixo de 95%: **−20 por ponto percentual que falta**. Rígida,
  e só é checada se as saídas forem alcançáveis.
- Pedra ou arbusto solto no meio da terra: **−200 cada**. Rígida.

**Viável** = nenhuma regra rígida violada.

**Código:** `Aptidao.avaliar()` em [pcg/aptidao.gd](../pcg/aptidao.gd). As
constantes estão no topo do arquivo, com os mesmos nomes.

**O exemplo da Tabela A.11 do GDD** (clareira retangular: 3 a 8 árvores, até 12
de entulho):

| Candidato | Conta | F | Viável? |
|---|---|---:|---|
| 7 árvores, 9 entulhos | 7×15 + 9×2 | **123** | sim |
| 2 árvores, 9 entulhos | −1.000 + 18 | **−982** | não (poucas árvores) |
| 10 árvores, 9 entulhos | −50×2 + 18 | **−82** | sim, mas perde |

**Perguntas prováveis:**

- *"De onde vieram os pesos 15, 2, 50, 1.000, 5.000?"* Foram escolhidos à mão,
  por ordem de grandeza. A ideia é que as violações rígidas pesem mais que o
  máximo que as flexíveis conseguem somar: 8×15 + 12×2 = 144. Árvores de menos
  (−1.000), saída trancada (−5.000) e pedra solta (−200 cada) passam disso, então
  um candidato com esses defeitos perde para qualquer um sem eles. A exceção é
  a cobertura, que é proporcional (94% de área custa só −20); nas medições ela
  foi sempre 100%, então isso nunca decidiu nada. Não houve ajuste
  automático dos pesos; isso está nos trabalhos futuros, item (iii).
- *"Por que o excesso de árvores não é rígido?"* Porque mata demais deixa a
  sala feia, mas ela continua jogável. Já a falta de árvores descaracteriza a
  clareira, que é a proposta visual do jogo.

---

## 3. Por que 15 candidatos — 1 − (1 − p)^k

**Em uma frase:** a chance de pelo menos um entre k sorteios independentes dar
certo, quando cada um dá certo com probabilidade p.

**A conta:** com p = 0,976, a chance de **todos** falharem é 0,024 multiplicado k
vezes. Com k = 2, isso dá cerca de 0,0006. Então a chance de pelo menos um dar
certo é 99,94%. Com k = 1, a conta prevê 97,6%, e o teste mediu 97,0%.

**O que ela mostra (GDD, Seção 5.2):** que os 15 candidatos **não** são necessários
para achar um mapa viável, porque 2 já bastariam. Eles servem para escolher o
**melhor** entre os viáveis (Tabela A.12 do GDD: a nota média sobe de 46,3
com 1 candidato para 119,8 com 15).

**Código:** a mesma conta aparece ao vivo no Modo Observador, na linha
"P(≥1 viável em k=15)" — [mundo/modo_observador.gd](../mundo/modo_observador.gd).

**Pergunta provável:** *"Então a busca é inútil?"* Não. Ela não serve para
viabilidade, e sim para qualidade. Quem garante a viabilidade são as regras de
construção: o corredor protegido nas saídas e o entulho sempre encostado na
grama.

---

## 4. Intervalo de confiança da convergência — 97,2% a 98,0%

**Em uma frase:** com 6.000 candidatos medidos, a taxa real de viáveis está
quase certamente entre 97,2% e 98,0%.

**A conta (aproximação normal):**
erro padrão = √(0,976 × 0,024 / 6.000) ≈ 0,0020.
Margem de 95% = 1,96 × 0,0020 ≈ 0,0039, ou seja, 97,6% ± 0,4 ponto.

**Código:** [testes/medir_convergencia.gd](../testes/medir_convergencia.gd),
resultado em `testes/resultado_convergencia.txt`.

---

## 5. Simplex: O(2^N) contra O(N²)

**Em uma frase:** em N dimensões, o ruído clássico consulta os 2^N cantos de um
quadrado/cubo, e o Simplex consulta os N+1 cantos de um triângulo/tetraedro.

**O ponto honesto, que o artigo mantém em palavras:** em 2D, a diferença é **4 cantos
contra 3**. A vantagem de desempenho é real em 3D e 4D, mas pequena aqui. O
motivo da escolha neste trabalho é o resultado visual: menos formas alinhadas
aos eixos da grade.

**Pergunta provável:** *"Você mediu isso?"* Não, e o artigo não afirma que
mediu. A complexidade é citada de Gustavson (2005). A frequência usada é 0,04
(0,06 no Cerrado Seco, 0,03 no Pântano) — `FREQUENCIA_TERRENO` em
[pcg/terreno.gd](../pcg/terreno.gd).

---

## 6. Custo do A* dos inimigos — w(x,y) (GDD, Seção 5.3)

    w(x,y) = max(w_piso, w_margem)

**Em uma frase:** o custo de pisar numa célula é o do tipo de chão, ou o de
estar colado num obstáculo, o que for maior.

| Situação | Custo |
|---|---:|
| Terra (trilha) | 0,85 |
| Grama | 1,00 |
| Água rasa, inimigo terrestre | 2,40 |
| Água rasa, voador ou anfíbio | 1,00 |
| Encostado de lado num tronco/pedra/borda | 1,65 |
| Encostado só na diagonal | 1,35 |

**Efeito:** o inimigo prefere a trilha, contorna lagos e faz curvas abertas nas
quinas, em vez de raspar nelas e travar.

**Código:** `Navegabilidade.construir_astar_ponderado()` em
[pcg/navegabilidade.gd](../pcg/navegabilidade.gd). Aperte **F2** no jogo para
ver as rotas.

---

## 7. Dominância de Pareto entre armas

**Em uma frase:** uma arma B "domina" a arma A se for igual ou melhor em todos
os quatro atributos (dano, alcance, cadência, largura) e estritamente melhor em
pelo menos um.

**O resultado:** com 6 armas há 6×5 = 30 pares ordenados, e nenhum é
dominado. Toda arma tem pelo menos um ponto em que vale a pena trocar por ela.

**Pergunta provável:** *"Por que 30 e não 15?"* Porque "A domina B" e "B domina
A" são perguntas diferentes, então cada par é testado nos dois sentidos.

---

## 8. Mutação de ±20% nos atributos

**Em uma frase:** cada inimigo nasce com vida, dano e velocidade sorteados até
20% acima ou abaixo do valor-base do seu tipo (itens: ±10%).

**O cuidado de vocabulário:** apesar do nome "mutação", isso **não** é um
operador genético. Não há indivíduo pai nem herança: é um sorteio na hora de
criar o inimigo. O artigo diz isso explicitamente, logo antes da seção da função de aptidão.

**Código:** `MUTACAO_MAX` e `MUTACAO_ITEM` em [pcg/perfis.gd](../pcg/perfis.gd).

---

## O que foi corrigido na revisão das fórmulas (antes da simplificação)

Cópia anterior: `Latex/sbc-template_antes_revisao_formulas.tex`.

1. **Tabela 1:** as duas linhas de excesso diziam `+15·A_max − 50(n − A_max)` e
   `+2·E_max − 20(n − E_max)`. O código só aplica a penalidade; o bônus não é
   somado. Se a banca refizesse a conta pelo artigo, o resultado não bateria
   com o jogo.
2. **Tabela de biomas:** quatro faixas `[A_min..A_max]` / `E_max` não batiam
   com `pcg/biomas.gd`. Agora: Outono 3..8 (≤12), Inverno 2..4 (≤12), Seco
   1..4 (≤20), Pântano 3..8 (≤12). As médias medidas da tabela já estavam
   corretas.
3. **Frequência do Simplex:** o artigo dizia 0,08; o código usa 0,04.
4. **Sub-etapas do terreno:** a ordem e os nomes agora seguem
   `Terreno.gerar()` e a linha do tempo do Observador: ruído → recorte do
   formato → lagos → trilhas das saídas → vegetação e entulho → flores no chão.
   O corredor protegido tem 5 células de largura, não 3.
5. **Notação reduzida:** o "vetor de hiperparâmetros" (τ, p_lago, …) virou uma
   frase, e a definição de F(M) ganhou o exemplo numérico acima.
6. **Simplex:** a afirmação de que ele é "consideravelmente mais leve" ganhou a
   ressalva de que, em 2D, a diferença é de 4 cantos contra 3.
7. **Painel de Laboratório:** saiu do protótipo e da descrição do Observador, e
   entrou nos trabalhos futuros como item (iv).
