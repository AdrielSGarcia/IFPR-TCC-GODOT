# 9. Exercícios

Cada exercício diz o que mudar, o que observar e o resultado que você deve
encontrar. Os resultados vêm das medições deste manual (60 salas, sementes
fixas). Se o seu número ficar parecido, você entendeu; se ficar muito
diferente, confira se a mudança foi para o lugar certo.

Para cada um, você pode olhar no jogo (Modo Observador, tecla `R` para gerar de
novo) ou medir com a ferramenta de experimentos. Desfaça a mudança antes do
próximo exercício, ou use a ferramenta, que nunca altera o projeto.

---

### 1. O limiar

Em `pcg/terreno.gd`, mude `LIMIAR_GRAMA` para `0.3`.

**Observe:** quanto da sala é trilha de terra, quantas árvores nascem e, no
Observador, quantos candidatos aparecem como INVIÁVEL.

**Esperado:** terra sobe de 46% para 73%, árvores caem de 6,8 para 4,7, e quase
metade dos candidatos falha por "poucas_arvores".

**Pergunta:** por que uma mudança no chão mexeu nas árvores? (Capítulo 2,
seção 1.)

---

### 2. Ruído coerente contra ruído branco

Em `_fatiar_ruido`, troque `ruido.get_noise_2d(x, y)` por `randf_range(-1.0, 1.0)`.

**Observe:** a cara do chão e a nota F\* dos candidatos.

**Esperado:** o chão vira um salpicado sem manchas, e a nota **sobe** (de 119
para 133), com 100% de candidatos viáveis.

**Pergunta:** se a nota subiu, o mapa ficou melhor? O que a aptidão deixa de
medir? (Capítulo 3, "A aptidão só vê o que conta".)

---

### 3. A busca

Em `pcg/pcg_core.gd`, mude `CANDIDATOS_PADRAO` para `1` e depois para `50`.

**Observe:** a nota média, a menor quantidade de árvores numa sala e o tempo.

**Esperado:** com 1, nota 17, salas com até 1 árvore e 7% de salas inviáveis,
em 4 ms. Com 50, nota 129 e no mínimo 7 árvores, em 215 ms.

**Pergunta:** de 15 para 50 candidatos, quanto a nota sobe e quanto o tempo
sobe? Valeria a pena?

---

### 4. A busca desfaz o ajuste

Em `pcg/terreno.gd`, mude `CHANCE_ARVORE` para `0.10`, sem mexer na aptidão.
Depois, mude também `MAX_ARVORES` em `pcg/aptidao.gd` para `4`.

**Observe:** a média de árvores nas duas situações.

**Esperado:** cortar a chance pela metade (0,20 para 0,10) só leva as árvores de
6,8 para 5,7, porque a busca escolhe os candidatos que saíram arborizados mesmo
assim. Com o teto em 4, a média vai para 4,0.

**Pergunta:** por que mudar só o gerador não bastou? (Capítulo 4, "A busca
desfaz ajustes que a aptidão não aceita".)

---

### 5. A regra que garante a qualidade

Em `_plantar_vegetacao`, troque `if m.tem_grama_por_perto(x, y):` por `if true:`.

**Observe:** no Observador, quantos candidatos ficam inviáveis e qual restrição
eles violam.

**Esperado:** 93% dos candidatos inviáveis, por "entulho_isolado". Mesmo
escolhendo o melhor de 15, mais de um terço das salas termina com pedra no
caminho.

**Pergunta:** quem garante que as salas do jogo são boas: a busca ou as regras
de construção?

---

### 6. Um bioma seu

Siga a receita do capítulo 4 e crie um bioma. Escolha uma ideia (deserto de
pedras, bosque fechado, campo aberto) e ajuste três ou quatro números.

**Observe:** se o bioma aparece nos ramos da masmorra e se os números medidos
batem com a sua intenção.

**Esperado:** se você mexer no gerador numa direção que a aptidão pune (menos
árvores com o mínimo de árvores intacto, por exemplo), o resultado não vai sair
como pensou. Ajuste a aptidão junto.

---

### 7. Uma forma sua

Siga a receita do capítulo 4 e crie a forma diagonal (`"D_NE": ["NE", "SO"]`).

**Observe:** a forma no minimapa, a sombra seguindo o contorno e a área que
sobra.

**Esperado:** 71% da área, 4,8 árvores, 93% de candidatos viáveis.

**Desafio:** tente aumentar `FRACAO_LARGURA_CORTE` para `0.48`. O que acontece
com as saídas? (Esperado: 38% dos candidatos com saída trancada e nenhum
viável na cruz.)

---

### 8. Um critério novo na aptidão

Siga a receita do capítulo 3 para premiar água, com `OBSTACULOS_MAX = 6`.

**Observe:** a água e as árvores.

**Esperado:** a água vai de 0,4% para 3,8%, e as árvores caem de 6,8 para 5,9.

**Pergunta:** qual peso para a água faria a sala ter mais lago que árvore? Qual
o custo disso para o jogador?

---

### 9. A masmorra

Em `pcg/grafos_salas.gd`, mude `FRACAO_TRONCO` para `0.9`. Depois volte e mude
`RAMO_MIN` para `1` e `RAMO_MAX` para `2`.

**Observe:** no minimapa do Modo Observador, a forma da masmorra e a
profundidade da sala final.

**Esperado:** com o tronco longo, uma linha de umas 12 salas até o chefe. Com
ramos curtos, uma masmorra cheia de becos, com a final a uns 7 passos.

**Pergunta:** qual das duas é mais difícil, e por quê? (Capítulo 5,
"Profundidade e dificuldade".)

---

### 10. Para ir além

Estes não têm resposta pronta.

- Faça a aptidão medir o tamanho da maior mancha de grama e premiar salas com
  manchas grandes. A nota do ruído branco (exercício 2) deve cair. Quanto?
- Troque a escolha "fica com o melhor" por um sorteio com chance proporcional à
  nota. As salas ficam mais variadas? Piores?
- Use o segundo ruído (o de árvores) também para decidir onde nascem os
  inimigos, para que eles se escondam nos bosques. Onde fica isso no código?
  (Dica: `Planejamento._celulas_elegiveis`.)
