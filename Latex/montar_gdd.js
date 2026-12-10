// Monta o GDD revisado. Executar com: node montar_gdd.js
const fs = require("fs");
const path = require("path");
const {
  Document, Packer, Paragraph, TextRun, HeadingLevel, AlignmentType,
  Table, TableRow, TableCell, WidthType, ShadingType, BorderStyle,
  ImageRun, LevelFormat, convertMillimetersToTwip,
} = require("docx");

const FIG = path.join(__dirname, "figuras");

// A4 com margens de 2 cm: sobra 17 cm de faixa útil.
const MARGEM = convertMillimetersToTwip(20);
const UTIL_TWIP = convertMillimetersToTwip(210 - 40); // 9638
const UTIL_PX = 643; // 17 cm a 96 dpi — largura das imagens que ocupam a faixa toda
const UTIL_TWIP_PAISAGEM = convertMillimetersToTwip(297 - 40); // 14572
const UTIL_PX_PAISAGEM = 972; // 25,7 cm a 96 dpi

const AZUL = "1B2A4E", CINZA = "495057", VERDE = "0B4A3A", LARANJA = "8A3A0A";

// ---------- auxiliares ----------
const p = (texto, o = {}) => new Paragraph({
  children: [new TextRun({ text: texto, size: o.size || 21, bold: o.bold, italics: o.italics, color: o.color || "212529" })],
  spacing: { after: o.after === undefined ? 120 : o.after, before: o.before || 0, line: 276 },
  alignment: o.align,
});

const h = (texto, nivel) => new Paragraph({
  text: texto,
  heading: nivel,
  spacing: { before: nivel === HeadingLevel.HEADING_1 ? 360 : 260, after: 140 },
});

// Parágrafo com trechos em negrito: "Assim: **isto** fica forte".
const pr = (partes, o = {}) => new Paragraph({
  children: partes.map(([t, b]) => new TextRun({ text: t, bold: !!b, size: 21 })),
  spacing: { after: o.after === undefined ? 120 : o.after, line: 276 },
});

const bullet = (texto, o = {}) => new Paragraph({
  children: [new TextRun({ text: texto, size: 21 })],
  numbering: { reference: "pontos", level: 0 },
  spacing: { after: 70, line: 264 },
});

// Destaque em caixa, para notas de revisão.
const nota = (titulo, corpo) => new Table({
  columnWidths: [UTIL_TWIP],
  width: { size: UTIL_TWIP, type: WidthType.DXA },
  borders: {
    top:    { style: BorderStyle.SINGLE, size: 2, color: "ADB5BD" },
    bottom: { style: BorderStyle.SINGLE, size: 2, color: "ADB5BD" },
    left:   { style: BorderStyle.SINGLE, size: 12, color: "E8590C" },
    right:  { style: BorderStyle.SINGLE, size: 2, color: "ADB5BD" },
    insideHorizontal: { style: BorderStyle.NONE }, insideVertical: { style: BorderStyle.NONE },
  },
  rows: [new TableRow({ children: [new TableCell({
    width: { size: UTIL_TWIP, type: WidthType.DXA },
    shading: { type: ShadingType.CLEAR, fill: "FFF4E6" },
    margins: { top: 130, bottom: 130, left: 160, right: 160 },
    children: [
      p(titulo, { bold: true, color: LARANJA, after: 60, size: 20 }),
      p(corpo, { size: 20, after: 0 }),
    ],
  })] })],
});

function figura(arquivo, legenda, larguraPx) {
  const abs = path.join(FIG, arquivo);
  const dim = tamanhoPng(abs);
  const w = larguraPx || UTIL_PX;
  const hgt = Math.round(w * dim.h / dim.w);
  return [
    new Paragraph({
      children: [new ImageRun({ data: fs.readFileSync(abs), transformation: { width: w, height: hgt }, type: "png" })],
      alignment: AlignmentType.CENTER,
      spacing: { before: 160, after: 60 },
      keepNext: true, keepLines: true,
    }),
    new Paragraph({
      children: [new TextRun({ text: legenda, size: 18, italics: true, color: CINZA })],
      alignment: AlignmentType.CENTER,
      spacing: { after: 220 },
      keepLines: true,
    }),
  ];
}

// Lê largura/altura direto do cabeçalho IHDR do PNG.
function tamanhoPng(arquivo) {
  const b = fs.readFileSync(arquivo);
  return { w: b.readUInt32BE(16), h: b.readUInt32BE(20) };
}

function tabela(cabecalho, linhas, pesos) {
  const total = pesos.reduce((a, b) => a + b, 0);
  const larguras = pesos.map((x) => Math.round(UTIL_TWIP * x / total));
  const celula = (txt, o = {}) => new TableCell({
    // keepNext em todas as linhas menos a última mantém a tabela numa página só.
    width: { size: larguras[o.i], type: WidthType.DXA },
    shading: { type: ShadingType.CLEAR, fill: o.fill || "FFFFFF" },
    margins: { top: 70, bottom: 70, left: 100, right: 100 },
    children: [new Paragraph({
      children: [new TextRun({ text: String(txt), bold: o.bold, size: 18, color: o.bold ? "FFFFFF" : "212529" })],
      alignment: o.align, spacing: { after: 0, line: 240 }, keepNext: !o.ultima, keepLines: true,
    })],
  });
  return new Table({
    columnWidths: larguras,
    width: { size: UTIL_TWIP, type: WidthType.DXA },
    borders: {
      top: { style: BorderStyle.SINGLE, size: 4, color: "868E96" },
      bottom: { style: BorderStyle.SINGLE, size: 4, color: "868E96" },
      left: { style: BorderStyle.SINGLE, size: 2, color: "CED4DA" },
      right: { style: BorderStyle.SINGLE, size: 2, color: "CED4DA" },
      insideHorizontal: { style: BorderStyle.SINGLE, size: 2, color: "DEE2E6" },
      insideVertical: { style: BorderStyle.SINGLE, size: 2, color: "DEE2E6" },
    },
    rows: [
      new TableRow({
        tableHeader: true, cantSplit: true,
        children: cabecalho.map((c, i) => celula(c, { i, bold: true, fill: "3B5BDB" })),
      }),
      ...linhas.map((linha, li) => new TableRow({
        cantSplit: true,
        children: linha.map((c, i) => celula(c, { i, fill: li % 2 ? "F1F3F5" : "FFFFFF", ultima: li === linhas.length - 1 })),
      })),
    ],
  });
}

const legenda = (t) => new Paragraph({
  children: [new TextRun({ text: t, size: 18, italics: true, color: CINZA })],
  alignment: AlignmentType.CENTER, spacing: { before: 60, after: 220 },
});
const tituloTab = (t) => new Paragraph({
  children: [new TextRun({ text: t, size: 19, bold: true, color: CINZA })],
  spacing: { before: 200, after: 90 },
  keepNext: true,
});

// ====================================================================
const filhos = [];
const A = (...x) => filhos.push(...x.flat());

// ---------- capa ----------
A(new Paragraph({
  children: [new TextRun({ text: "Game Design Document (GDD)", bold: true, size: 44, color: AZUL })],
  alignment: AlignmentType.CENTER, spacing: { before: 400, after: 60 },
}));
A(new Paragraph({
  children: [new TextRun({ text: "Masmorra Procedural", bold: true, size: 34, color: "3B5BDB" })],
  alignment: AlignmentType.CENTER, spacing: { after: 200 },
}));
A(new Paragraph({
  children: [new TextRun({ text: "Projeto: Um Protótipo de Jogo 2D como Guia Prático para o Desenvolvimento com Geração Procedural de Conteúdo", size: 22, color: CINZA })],
  alignment: AlignmentType.CENTER, spacing: { after: 40 },
}));
A(new Paragraph({
  children: [new TextRun({ text: "Revisão 3 — outubro de 2026 · documento alinhado ao protótipo expandido", size: 19, italics: true, color: CINZA })],
  alignment: AlignmentType.CENTER, spacing: { after: 300 },
}));
A(figura("tela_jogo.png", "Figura A.1. O protótipo em execução: clareira gerada proceduralmente, avatar, inimigos e HUD.", 560));

// ---------- 1 ----------
A(h("1. Concepção e Desenvolvimento", HeadingLevel.HEADING_1));

A(h("1.1 Categoria", HeadingLevel.HEADING_2));
A(p("Protótipo Acadêmico; Ferramenta Didática Interativa; Jogo 2D."));

A(h("1.2 Conceito", HeadingLevel.HEADING_2));
A(p("Este projeto consiste no desenvolvimento de um protótipo de jogo bidimensional focado na implementação e análise de algoritmos de Geração Procedural de Conteúdo (PCG). Diferente de jogos comerciais padrão, a aplicação serve simultaneamente como entretenimento e como um laboratório visual interativo para o ensino e observação de algoritmos estruturais e de busca aplicados em tempo real."));

A(h("1.3 Gênero e Plataforma", HeadingLevel.HEADING_2));
A(bullet("Gênero: Dungeon Crawler 2D com elementos de Action Roguelike (geração procedural integral por semente e morte permanente / permadeath)."));
A(bullet("Perspectiva: 2D Top-Down em 8 direções, com ordenação por profundidade (Y-Sort)."));
A(bullet("Motor Gráfico: Godot Engine 4.6.2."));
A(bullet("Linguagem: GDScript."));
A(bullet("Escala: 32 módulos distribuídos em quatro camadas: núcleo lógico (pcg/), mundo (mundo/), entidades (entidades/) e interface (interface/)."));

A(h("1.4 Cenário e Sinopse", HeadingLevel.HEADING_2));
A(p("O ambiente do jogo se passa em clareiras naturais suspensas e interconectadas, geradas proceduralmente em cinco biomas parametrizados (Clareira, Outono, Inverno, Seco e Pântano) e quatro famílias de contorno geométrico de sala (Retangular, Cruz, T e L). A cada nova execução, tanto a topologia de cada clareira quanto a estrutura da masmorra que as encadeia são construídas do zero, garantindo um percurso único."));
A(p("O jogador controla uma raposa aventureira que explora as clareiras interconectadas, utiliza seis estilos de armas corpo a corpo, recolhe quatro tipos de itens consumíveis, enfrenta cinco famílias de monstros e avança até a clareira final, onde um entre quatro Chefes em 8 direções guarda o portal que encerra a masmorra."));

A(h("1.5 Registro de Revisão", HeadingLevel.HEADING_2));
A(p("Este documento encontra-se na revisão 3, consolidando a parametrização matemática de biomas e contornos, a decomposição em tempo real da função de aptidão e o balanceamento das entidades sobre a revisão 2. As duas divergências arquiteturais em relação à concepção inicial (revisão 1) permanecem registradas abaixo:"));
A(nota("Divergência 1: Topologia",
  "A revisão 1 previa Autômatos Celulares. Testes preliminares mostraram que a técnica produzia caminhos isolados e exigia sobreposição artificial de elementos. Adotou-se Simplex Noise com seleção por aptidão (Gerar-e-Testar), detalhado na Seção 2.2."));
A(new Paragraph({ children: [], spacing: { after: 100 } }));
A(nota("Divergência 2: Segundo modo de execução",
  "A revisão 1 o chamava de “Modo Debug” e previa sua implementação por meio de um avatar invencível. Ele foi implementado como “Modo Observador” (câmera panorâmica, sobreposição geométrica no mapa [V], decomposição matemática da função de aptidão, gráfico de convergência em tempo real e linha do tempo navegável). Um Painel de Laboratório, que alterava em tela a semente, o bioma, o contorno da sala, o limiar do ruído e os pesos da aptidão, chegou a ser prototipado e foi retirado desta versão: o protótipo fica com o Modo Observador, que mostra o algoritmo, e o painel, que muda o algoritmo, foi para os trabalhos futuros do artigo."));
A(p("Os demais itens da revisão 1 (combate baseado em arma equipada, esquiva com quadros de invencibilidade, coleta ativa por tecla e a tabela de atributos com mutação estocástica) foram implementados conforme especificado e detalhados nas Seções 2.4 e 3.1.", { before: 160 }));

// ---------- 2 ----------
A(h("2. Game Design (Mecânicas e Estruturas)", HeadingLevel.HEADING_1));

A(h("2.1 Modos de Execução", HeadingLevel.HEADING_2));
A(p("O sistema oferece duas experiências de uso, escolhidas na tela inicial. Nada é gerado antes dessa escolha: a masmorra nasce quando o modo é confirmado, e quem abre no Modo Observador vê a primeira geração desde o início."));
A(tabela(
  ["Modo / Ferramenta", "Foco principal", "Comportamento do sistema"],
  [
    ["Modo Jogo", "Jogabilidade e balanceamento",
     "Geração instantânea em segundo plano, encoberta pela transição entre salas. O foco recai sobre o combate direcional, a esquiva, a exploração e a curva de dificuldade derivada da profundidade no grafo."],
    ["Modo Observador", "Visualização algorítmica e ensino",
     "Mostra a geração devagar. A câmera enquadra a sala inteira, e anotações sobre o mapa [V] marcam as faixas protegidas, as saídas alcançáveis, as copas reservadas e as regras de posição das entidades. A nota de cada candidato aparece parcela por parcela, com um gráfico das notas e uma linha do tempo que anda nos dois sentidos."],
    ["Supervisão A* [F2]", "Visualização das rotas",
     "Desenha na sala as rotas que os inimigos estão seguindo e o custo de cada célula do terreno."],
  ], [2.4, 2.6, 7.0]));
A(legenda("Tabela A.1. Modos de execução."));
A(p("Uma masmorra termina de três formas. Na morte e na vitória sobre o chefe, uma masmorra nova é gerada no mesmo modo. No menu de pausa (Esc), trocar de modo ou voltar à tela inicial encerra a masmorra em curso, e o mapa é desmontado. Em toda masmorra nova o personagem também é novo: a arma equipada, as melhorias dos frascos e a vida da anterior não passam para a próxima, porque ela é outra geração.", { before: 160 }));
A(figura("tela_observador.png", "Figura A.2. Modo Observador: a disputa entre candidatos narrada na tela, com aptidão, descartes e área navegável.", 600));

A(h("2.2 Algoritmos e Regras de PCG", HeadingLevel.HEADING_2));
A(p("A geração opera em dois níveis, mostrados no fluxograma da Figura 3 do artigo. O primeiro monta a masmorra inteira, uma vez por partida, em cerca de 0,2 ms. O segundo gera cada sala no momento em que o jogador entra nela: os 15 candidatos de uma sala retangular levam cerca de 61 ms, e menos nos formatos recortados (57 ms em L, 54 ms em T e 49 ms em Cruz), que têm menos área para preencher. Os tempos variam alguns milissegundos de uma execução para outra."));
A(pr([
  ["Topologia em 6 sub-etapas, Contornos e Água Rasa Transitável. ", true],
  ["O módulo Terreno.gerar() constrói cada candidato em seis sub-etapas sobre a grade 40×25: (1) amostragem do Simplex Noise (FastNoiseLite, frequência 0,04; 0,06 no Cerrado Seco e 0,03 no Pântano) e fatiamento pelo limiar do bioma em terra (0) e grama (1); (2) recorte dos cantos da sala conforme o formato; (3) escavação de espelhos d'água internos nas manchas de grama; (4) abertura de uma trilha de terra diante de cada saída, com 5 blocos de largura e 6 de profundidade, onde nada sólido é plantado; (5) plantio de árvores (colisão 2×2 no tronco e reserva de copa 4×6, valor −2) e de pedras e arbustos 2×2 sempre junto à grama; e (6) pequenas trilhas de flores e tufos de grama por passeio aleatório. Os lagos internos funcionam como zonas de água rasa transitáveis (vau): o jogador e os inimigos terrestres podem caminhar sobre a água sofrendo redução de velocidade e gerando ondulações nos pés, enquanto inimigos voadores ou anfíbios os atravessam sem penalidade."],
]));
A(pr([
  ["Seleção por aptidão F(M). ", true],
  ["Quinze candidatos independentes disputam cada sala sob a função F(M) = F_árvores(M) + F_entulho(M) − P_rígidas(M). Os limites ideais de árvores [A_min, A_max] e o teto de entulho E_max do bioma são escalados proporcionalmente pelo fator de área jogável α_forma = (W·H − |C_forma|) / (W·H). Um candidato é viável se, e somente se, P_rígidas(M) = 0. Trata-se de Gerar-e-Testar, sem população persistente ou cruzamento."],
]));
A(tituloTab("Tabela A.2. Termos da função de aptidão F(M) (pcg/aptidao.gd)."));
A(tabela(
  ["Natureza", "Termo / Critério", "Peso / Equação", "Papel no Level Design"],
  [
    ["Flexível", "Árvores na faixa (n_a ≤ A_max)", "+15 · n_a", "Mais árvores dão sombra e cobertura à sala"],
    ["Flexível", "Excesso de árvores (n_a > A_max)", "−50 · (n_a − A_max)", "Árvores demais fecham a visão; acima do teto, o bônus deixa de valer"],
    ["Flexível", "Entulho na faixa (n_e ≤ E_max)", "+2 · n_e", "Pedras e arbustos criam obstáculos para o combate"],
    ["Flexível", "Excesso de entulho (n_e > E_max)", "−20 · (n_e − E_max)", "Evita encher o chão de obstáculos; acima do teto, o bônus deixa de valer"],
    ["Rígida", "Saída inalcançável (BFS)", "−5.000", "Descarta mapas que bloqueiam a progressão entre salas"],
    ["Rígida", "Escassez de árvores (n_a < A_min)", "−1.000", "Rejeita salas com menos árvores que o mínimo do bioma e do formato"],
    ["Rígida", "Entulho isolado na terra (n_isol)", "−200 · n_isol", "Pune rochas ou arbustos soltos no meio de trilhas de terra"],
    ["Rígida", "Cobertura navegável c(M) < 95%", "−20 · (95 − c(M))", "Pune bolsões inacessíveis e ilhas isoladas na clareira"],
  ], [1.6, 3.0, 2.8, 4.6]));
A(pr([
  ["Navegabilidade e Perseguição Persistente por A* Ponderado. ", true],
  ["Na validação estrutural da sala, uma busca em largura sobre a matriz de bloqueio comprova que todas as saídas são alcançáveis e que a área acessível supera 95%. Na escala da masmorra, a conexão vem da própria construção: a masmorra cresce como uma árvore a partir da entrada, sem fechar ciclos, e a busca em largura que mede a profundidade alcança todas as salas. O A* é usado só no combate: a partir do instante em que o jogador entra no raio de percepção de um monstro (ou o atinge), a entidade mantém perseguição persistente pela sala sobre uma grade AStarGrid2D ponderada: trilhas de terra têm peso w = 0,85, grama w = 1,00, margens ortogonais/diagonais de obstáculos e recortes w = 1,65 / 1,35 (para contornar quinas com folga) e água rasa w = 2,40 para terrestres (ou w = 1,00 para voadores e anfíbios)."],
], { before: 120 }));
A(pr([
  ["Distribuição de entidades e Reserva de espaço (−2). ", true],
  ["Um segundo ruído decide onde nascem as árvores, o que as agrupa em bosques. Os inimigos, itens e armas são sorteados entre as células livres e alcançáveis, longe da entrada e com distância mínima entre si. Células cobertas pela copa de uma árvore recebem o valor −2 na matriz: o jogador passa por ali (a colisão é só a base 2×2 do tronco), mas nenhuma entidade pode nascer sob a copa 4×6."],
]));

A(h("2.3 Estrutura da Masmorra", HeadingLevel.HEADING_2));
A(p("A masmorra cresce por ramificação a partir da sala inicial. Cada ramo tem de 3 a 7 salas, com 62% de chance de seguir em linha reta a cada passo; bifurcações são favorecidas em salas de passagem, e não em pontas, o que produz percursos com desvios exploráveis em vez de um corredor único."));
A(p("Concluído o crescimento, uma busca em largura atribui a cada sala sua profundidade (a distância até a entrada, medida em número de salas). A sala de maior profundidade é promovida a sala final."));
A(figura("masmorra_exemplo.png", "Figura A.3. Masmorra realmente gerada pelo protótipo (12 salas). Duas bifurcações, duas pontas sem saída e a sala final na profundidade 7.", 260));
A(p("As passagens entre salas não são portas. O gerador abre uma trilha de terra até uma abertura no perímetro da clareira, e a transição dispara por proximidade. A saída da sala final permanece trancada até que o Chefe seja derrotado."));

A(h("2.4 Estrutura das Mecânicas Principais", HeadingLevel.HEADING_2));
A(bullet("Combate corpo a corpo direcional: ataques em 8 direções com seis estilos de armas (Adaga, Espada, Sabre, Machado, Lança e Martelo), cada qual com folha dedicada de 6 quadros com rastro de movimento (motion smear) e perfil distinto de dano, alcance, recarga e largura de golpe."));
A(bullet("Movimentação defensiva (esquiva/roll): deslocamento rápido com quadros de invencibilidade temporária (i-frames) e partículas de poeira."));
A(bullet("Coleta ativa e troca de equipamento: o jogador pressiona [E] sobre itens consumíveis (Cura, Vigor, Ligeireza e Força) ou sobre armas no chão para equipá-las, deixando a arma anterior na posição."));

A(h("2.5 Progressão por Profundidade, Biomas e Formatos de Sala", HeadingLevel.HEADING_2));
A(p("A profundidade no grafo governa a quantidade e o perfil dos inimigos, os pesos de sorteio dos itens e das armas, a eleição da sala final e a transição cromática. Além disso, o módulo Biomas parametriza cinco ecossistemas distintos (Clareira, Outono, Inverno, Seco e Pântano), cada um com constantes próprias de terreno e aptidão, paleta de vegetação e espelhos d'água animados por shader, enquanto o módulo Formas define quatro famílias de contorno geométrico (Retângulo, L, T e Cruz)."));
A(figura("paleta_profundidade.png", "Figura A.4. A mesma masmorra em quatro profundidades. A paleta transita de tons quentes na entrada para tons frios no fundo, com tratamento próprio na sala final e Chefe em 8 direções.", 460));
A(figura("biomas.png", "Figura A.5. Os cinco biomas parametrizados pelo módulo Biomas: Clareira, Bosque de Outono, Bosque Nevado, Cerrado Seco e Pântano.", 540));
A(figura("formas_salas.png", "Figura A.6. As quatro famílias de contorno geométrico de sala (Retângulo, L, T e Cruz) e sua fração de área jogável α_forma.", 500));

// ---------- 3 ----------
A(h("3. Produção e Interface", HeadingLevel.HEADING_1));

A(h("3.1 Tabelas de Atributos de Entidades", HeadingLevel.HEADING_2));
A(p("As entidades instanciadas sofrem mutação numérica estocástica limitada, preservando a coesão do desafio. Os valores abaixo são os efetivamente implementados em pcg/perfis.gd."));

A(tituloTab("Tabela A.3. Avatar do jogador (valores-base, sem arma equipada, 6 folhas em 8 direções)."));
A(tabela(
  ["Atributo", "Valor", "Observação"],
  [
    ["Vida máxima", "100", "Recuperável por Poção de Cura (+25) e ampliável por Coração de Vigor (+15)"],
    ["Velocidade base", "175 px/s", "Ampliável por Bota de Ligeireza (+14 px/s)"],
    ["Dano de ataque base", "40", "Multiplicado pelo perfil da arma equipada e ampliável por Tomo de Força (+8)"],
    ["Alcance / Largura base", "34 px / 30 px", "Multiplicados pelo perfil da arma equipada"],
    ["Recarga do ataque / esquiva", "0,35 s / 0,45 s", "Esquiva concede 0,22 s de invencibilidade (i-frames)"],
    ["Animações em 8 direções", "6 folhas", "idle (4q), andar (4q), correr (4q), atacar (6q), dano (3q), morte (5q)"],
  ], [3, 2.2, 4.8]));

A(tituloTab("Tabela A.4. Inimigos regulares (8 linhas de animação: frente, lado, costas, morte, 3 ataques direcionais e idle) e os 4 Chefes Finais em 8 direções (25 linhas x 6 quadros 96x96: caminhada, ataque com bote, morte e idle em 8 direções)."));
A(tabela(
  ["Perfil", "Nome", "Vida", "Dano", "Veloc.", "Percepção", "Comportamento"],
  [
    ["Batedor", "Vespa", "0,55", "0,70", "1,12", "1,00", "Voa rápido e ignora a água"],
    ["Comum", "Slime", "1,00", "1,00", "1,00", "1,00", "Anfíbio, ignora a água"],
    ["Brutamontes", "Goblin", "1,80", "1,50", "0,60", "0,85", "Lento, resistente e de golpe forte"],
    ["Caçador", "Lobo", "0,80", "0,90", "1,45", "1,80", "Percebe o jogador de longe e é rápido"],
    ["Investidor", "Javali", "1,35", "1,25", "1,22", "1,35", "Resistente e rápido"],
    ["Chefe", "Fênix Rubra", "×5,0", "×1,40", "×0,88", "-", "Voa e ignora a água"],
    ["Chefe", "Titã de Magma", "×5,8", "×1,50", "×0,78", "-", "O mais resistente e o mais lento"],
    ["Chefe", "Devorador Abissal", "×4,6", "×1,35", "×1,02", "-", "Anfíbio e o mais rápido dos chefes"],
    ["Chefe", "Cervo Ancestral", "×5,2", "×1,45", "×0,94", "-", "Equilibrado"],
  ], [2.2, 2.4, 1.1, 1.1, 1.2, 1.4, 4.6]));
A(legenda("Depois de avistar o jogador, todo inimigo o persegue pela sala usando o A*. Os chefes têm animações em 8 direções."));

A(tituloTab("Tabela A.5. Itens consumíveis (4 tipos com artes 16x16 distintas em arte/itens_variados.png). Mutação de ±10%."));
A(tabela(
  ["Item", "Arte", "Efeito base", "Peso na entrada", "Variação por profundidade"],
  [
    ["Cura", "Poção de Cura Rubi", "Recupera 25 de vida", "5,0", "−0,45 (rarefaz ao avançar)"],
    ["Vigor", "Coração de Vigor", "+15 de vida máxima", "1,0", "+0,30 (adensa nas salas fundas)"],
    ["Ligeireza", "Bota de Ligeireza", "+14 de velocidade", "0,8", "+0,28"],
    ["Força", "Tomo de Força", "+8 de dano de ataque", "0,8", "+0,30"],
  ], [1.8, 2.2, 2.8, 1.6, 2.6]));

A(tituloTab("Tabela A.6. Armas (6 estilos com folhas de 6 quadros em 8 direções e mutação de desgaste de ±20%)."));
A(tabela(
  ["Arma", "Dano", "Alcance", "Recarga", "Largura", "Característica"],
  [
    ["Adaga", "0,62", "0,80", "0,55", "0,85", "Golpes muito rápidos, de curto alcance"],
    ["Espada", "1,00", "1,00", "1,00", "1,00", "Referência: 1,00 em tudo"],
    ["Sabre", "0,85", "1,35", "1,15", "0,85", "Alcance maior que a espada, dano menor"],
    ["Machado", "1,75", "0,90", "1,70", "1,45", "Dano alto e golpe largo, recarga lenta"],
    ["Lança", "1,15", "1,55", "1,38", "0,72", "O maior alcance, golpe estreito"],
    ["Martelo", "2,15", "0,82", "2,05", "1,65", "O maior dano e o golpe mais largo, a recarga mais lenta"],
  ], [1.6, 1.1, 1.3, 1.3, 1.3, 5.4]));
A(figura("armas_perfis.png", "Figura A.7. Perfis das seis armas nos quatro atributos (Dano, Alcance, Cadência = 1/Recarga e Largura do Golpe)."));
A(pr([
  ["Nenhuma arma é melhor em tudo. ", true],
  ["Comparando as seis armas duas a duas (30 pares), nenhuma é igual ou melhor que outra nos quatro atributos ao mesmo tempo. Martelo, Lança e Adaga lideram um atributo cada; Espada, Sabre e Machado ficam no meio, sem perder para nenhuma outra em tudo."],
]));

A(h("3.2 Controles", HeadingLevel.HEADING_2));
A(tabela(
  ["Contexto", "Tecla / Botão", "Ação"],
  [
    ["Modo Jogo", "W A S D / Setas", "Movimentação em oito direções"],
    ["Modo Jogo", "J / Clique Esq.", "Atacar com a arma equipada"],
    ["Modo Jogo", "Shift", "Esquivar (roll em 8 direções com i-frames)"],
    ["Modo Jogo", "E", "Recolher item consumível ou trocar de arma"],
    ["Modo Jogo", "M / Tab", "Alternar modo do minimapa"],
    ["Global", "F2", "Alternar a Supervisão de Rotas A*"],
    ["Global", "R", "Regerar a sala atual"],
    ["Global", "Esc", "Menu de Pausa: regerar a sala, nova masmorra, encerrar e trocar de modo, encerrar e voltar à tela inicial, Opções de Vídeo"],
    ["Modo Observador", "Espaço / 1..4 / ← → / V", "Pausar, ajustar velocidade (0,5× a 4×), navegar passo a passo e alternar overlay [V]"],
  ], [2.6, 2.6, 6.8]));
A(legenda("Tabela A.7. Mapa de controles."));

A(h("3.3 Direção de Arte", HeadingLevel.HEADING_2));
A(p("A arte é em pixel art, sem redimensionamento fracionado. Nas salas em L, T e Cruz, os cantos cortados viram mata fechada, com uma sombra suave na borda (opacidade 0,34). Os lagos são desenhados por um shader de água, com reflexos em movimento, espuma na margem e ondulações quando alguém passa."));
A(p("A ordenação de desenho segue a regra de que todo objeto situado no solo pertence ao nível neutro e delega sua ordenação ao Y-Sort, com âncora calibrada na base real dos pés (+11 px), permitindo caminhar livremente por trás das copas das árvores sem saltos visuais."));
A(figura("camadas_z.png", "Figura A.8. Pilha de camadas de desenho.", 300));

A(h("3.4 Interface (HUD, Minimapa e Opções de Vídeo)", HeadingLevel.HEADING_2));
A(p("A HUD reúne no canto superior esquerdo: barra de vida, indicadores de recarga de golpe e esquiva, identificação da sala e profundidade, contadores em tempo real de inimigos, itens e armas, e os atributos efetivos da arma equipada. No topo central, a barra do chefe exibe dinamicamente o nome da variante sorteada para a clareira final. O menu de pausa (Esc) inclui o módulo MenuOpcoes, permitindo alternar em tempo real entre Janela, Tela Cheia e Tela Cheia sem Bordas, além de seis resoluções (de 1280×720 a 3840×2160) e VSync."));
A(figura("tela_menu.png", "Figura A.9. Tela de abertura. Nenhuma sala foi gerada ainda: o fundo é só a mata escura, e a masmorra nasce quando o modo é escolhido.", 520));

// ---------- 4 ----------
A(h("4. Estado de Implementação e Métricas de Desempenho, Eficiência e Aptidão", HeadingLevel.HEADING_1));
A(p("As métricas abaixo foram aferidas por execução automatizada da engine em modo headless, com sementes fixas. Saem de testes/medir_convergencia.gd, testes/medir_artigo.gd e ferramentas/experimentos/medicoes_tcc.json (Tabelas A.10 e A.12), além dos testes de caracterização (240 impressões digitais e o retrato nó a nó da cena)."));
A(tabela(
  ["Aspecto", "Situação", "Verificação"],
  [
    ["Geração topológica e contornos", "Concluído", "Simplex Noise + Gerar-e-Testar (15 candidatos), 5 biomas e 4 famílias de forma"],
    ["Navegabilidade", "Concluído", "350 salas de 25 masmorras, com todos os biomas e formatos: nenhuma saída inalcançável, 100% da área livre acessível"],
    ["Grafo da masmorra", "Concluído", "Busca em largura alcança todas as salas (0,22 ms por partida); exatamente uma sala final por masmorra"],
    ["Desempenho global", "Concluído", "Sala retangular: cerca de 61 ms (61 a 64 ms nos 5 biomas); L: 57 ms; T: 54 ms; Cruz: 49 ms"],
    ["Alcance expressivo e entidades", "Concluído", "350 salas: obstáculos de 3,7% a 18,4% e terra de 3,5% a 83% (testes/medir_alcance.gd); caminho entre saídas quase sempre reto (sinuosidade mediana 1,00 nas 253 salas com duas saídas ou mais); 1.937 entidades, nenhuma sob a copa"],
    ["Variedade e balanceamento", "Concluído", "5 inimigos (8 linhas de anim.), 4 chefes em 8 direções, 4 itens e 6 armas (0 pares dominados)"],
    ["Testes de caracterização", "Concluído", "240/240 impressões digitais do núcleo PCG idênticas e 864 linhas de cena verificadas"],
    ["Taxa de convergência", "Concluído", "97,6% de 6.000 candidatos viáveis (400 salas com 2 a 4 saídas); todas as salas terminam com mapa válido"],
  ], [3, 1.8, 7.2]));
A(legenda("Tabela A.8. Estado de implementação e métricas globais aferidas."));

A(tituloTab("Tabela A.9. Tempo de cada etapa (1.500 candidatos de 100 salas retangulares da clareira, testes/medir_artigo.gd)."));
A(tabela(
  ["Etapa do Pipeline", "Escopo", "Tempo Médio", "Fração", "Operações Dominantes"],
  [
    ["GrafoSalas.gerar_layout_masmorra()", "Por partida", "0,22 ms", "-", "Crescimento dos ramos (14 salas) e busca em largura da profundidade"],
    ["Terreno.gerar()", "Por candidato", "2,10 ms", "51,5%", "Simplex Noise (40×25), formato, lagos, trilhas das saídas, árvores, pedras e flores"],
    ["Aptidao.avaliar()", "Por candidato", "1,98 ms", "48,5%", "Busca em largura a partir das saídas, área acessível e cálculo da nota F(M)"],
    ["Total por candidato", "1 candidato", "4,08 ms", "100%", "15 × 4,08 ms ≈ 61 ms por sala"],
  ], [2.6, 1.8, 1.6, 1.4, 4.6]));

A(tituloTab("Tabela A.10. Resultados por bioma (salas retangulares) e por formato (clareira). 400 salas com 4 saídas por linha, k = 15 (ferramentas/experimentos/medicoes_tcc.json)."));
A(tabela(
  ["Configuração", "Escala α_f", "Faixa ideal", "Candidatos viáveis", "Nota F*", "Árvores", "Entulho", "Tempo"],
  [
    ["Clareira, retângulo (base)", "1,00", "3..8 árv. / ≤12 ent.", "96,6%", "119,8", "6,8", "8,7", "61 ms"],
    ["Bioma: Bosque de Outono", "1,00", "3..8 árv. / ≤12 ent.", "97,8%", "123,0", "7,0", "8,8", "64 ms"],
    ["Bioma: Bosque Nevado", "1,00", "2..4 árv. / ≤12 ent.", "100%", "77,2", "4,0", "10,4", "63 ms"],
    ["Bioma: Cerrado Seco", "1,00", "1..4 árv. / ≤20 ent.", "98,5%", "87,6", "3,9", "14,8", "63 ms"],
    ["Bioma: Pântano", "1,00", "3..8 árv. / ≤12 ent.", "99,4%", "131,0", "7,6", "8,8", "61 ms"],
    ["Forma: L", "0,86", "3..7 árv. / ≤10 ent.", "90,8%", "102,6", "5,9", "7,3", "57 ms"],
    ["Forma: T", "0,71", "2..6 árv. / ≤9 ent.", "95,9%", "87,3", "5,0", "6,4", "54 ms"],
    ["Forma: Cruz", "0,42", "1..3 árv. / ≤5 ent.", "89,3%", "51,1", "2,9", "3,8", "49 ms"],
  ], [2.5, 1.1, 2.2, 1.2, 1.1, 1.1, 1.1, 1.7]));

A(p("Nos formatos recortados, a proporção de candidatos viáveis cai (89,3% na Cruz e 90,8% no L) porque sobra menos área para as árvores, mas, com 15 candidatos, todas as salas terminaram com um mapa válido.", { before: 160 }));

A(h("5. Detalhes Técnicos da Geração", HeadingLevel.HEADING_1));
A(p("Esta seção reúne os detalhes técnicos que o artigo descreve apenas em palavras. Os valores vêm do código do protótipo e das medições automatizadas; as Tabelas A.10 e A.12 podem ser refeitas com python3 ferramentas/experimentos/rodar.py ferramentas/experimentos/medicoes_tcc.json (sementes 5000 a 5399)."));

A(h("5.1 Função de Aptidão em Detalhe", HeadingLevel.HEADING_2));
A(p("Antes de contar os elementos da sala, a aptidão considera quanto da sala o jogador pode percorrer. O fator de área jogável é α_f = (W·H − |C_f|) / (W·H), em que W·H é o total de células da sala (40 × 25 = 1.000) e |C_f| o número de células que o formato transforma em mata fechada. Cada canto cortado tem 16 × 9 = 144 células, o que dá α = 1,00 no retângulo, 0,86 no L, 0,71 no T e 0,42 na cruz. Os limites de árvores [A_min, A_max] e o teto de entulho E_max do bioma são multiplicados por α_f e arredondados; a clareira retangular aceita de 3 a 8 árvores e até 12 peças de entulho, e a mesma clareira em cruz, de 1 a 3 árvores e até 5 peças."));
A(p("A nota é F(M) = F_árvores(M) + F_entulho(M) − P_rígidas(M), com os termos da Tabela A.2. Um candidato é viável quando não viola nenhuma restrição rígida. Os bônus somam no máximo 8 × 15 + 12 × 2 = 144 pontos numa sala retangular, enquanto as penalidades de árvores de menos (−1.000), saída trancada (−5.000) e pedra solta (−200 cada) passam disso; assim, um candidato com esses defeitos perde para qualquer um sem eles. A penalidade de cobertura é proporcional e, nas medições, nunca chegou a ser aplicada (a área acessível foi sempre de 100%)."));
A(tituloTab("Tabela A.11. Exemplo de cálculo da aptidão numa sala retangular da clareira (3 a 8 árvores, até 12 peças de entulho)."));
A(tabela(
  ["Candidato", "Cálculo", "Nota F", "Situação"],
  [
    ["7 árvores e 9 peças de entulho", "7 × 15 + 9 × 2", "123", "Viável"],
    ["2 árvores e 9 peças de entulho", "−1.000 + 9 × 2", "−982", "Inviável (poucas árvores)"],
    ["10 árvores e 9 peças de entulho", "−50 × (10 − 8) + 9 × 2", "−82", "Viável, mas perde para qualquer candidato dentro da faixa"],
  ], [3.4, 3.2, 1.4, 4.0]));

A(h("5.2 Orçamento de Candidatos e Convergência", HeadingLevel.HEADING_2));
A(p("Como os candidatos são sorteados de forma independente, a chance de ao menos um entre k candidatos ser viável é 1 − (1 − p)^k, em que p é a proporção de candidatos viáveis. No teste de convergência (testes/medir_convergencia.gd), 97,6% de 6.000 candidatos de 400 salas com duas a quatro saídas foram viáveis (intervalo de confiança de 95% entre 97,2% e 98,0%). Com p = 0,976, a chance de todos falharem em k = 2 tentativas é 0,024 × 0,024 ≈ 0,0006, ou seja, a chance de encontrar um mapa viável já passa de 99,9%; com um único candidato, a previsão é 97,6% e o medido foi 97,0%. Isso mostra que a alta aprovação vem das regras de construção (a trilha protegida diante das saídas e as pedras sempre junto à grama), e não da busca: os 15 candidatos servem principalmente para melhorar a qualidade do mapa escolhido, como mostra a Tabela A.12."));
A(tituloTab("Tabela A.12. Qualidade e custo do mapa escolhido conforme o número de candidatos k (400 salas retangulares da clareira com 4 saídas por linha)."));
A(tabela(
  ["Candidatos (k)", "Nota média F*", "Árvores (mínimo)", "Salas viáveis", "Tempo por sala"],
  [
    ["1", "46,3", "4,8 (1)", "96,0%", "4 ms"],
    ["5", "109,3", "6,1 (4)", "100%", "21 ms"],
    ["15", "119,8", "6,8 (5)", "100%", "61 ms"],
    ["50", "128,6", "7,4 (6)", "100%", "204 ms"],
  ], [2.2, 2.2, 2.4, 2.2, 2.2]));
A(p("A nota média com um único candidato é baixa porque as poucas salas inviáveis (4% delas) recebem −1.000 e puxam a média para baixo. As salas com 4 saídas são o caso mais difícil, por isso a aprovação aqui fica um pouco abaixo da do teste de convergência. O ganho é grande de 1 para 5 candidatos e pequeno depois de 15, enquanto o tempo cresce na mesma proporção de k; por isso o protótipo usa 15."));

A(h("5.3 Custo dos Caminhos dos Inimigos (A* Ponderado)", HeadingLevel.HEADING_2));
A(p("A perseguição usa uma grade AStarGrid2D montada pelo módulo Navegabilidade. O custo de cada célula é w(x, y) = max(w_piso, w_margem), ou seja, o maior entre o custo do tipo de chão e o custo de estar colado a um obstáculo. As rotas podem ser vistas no jogo pela tecla F2."));
A(tabela(
  ["Situação da célula", "Custo"],
  [
    ["Trilha de terra", "0,85"],
    ["Grama", "1,00"],
    ["Água rasa, inimigo terrestre", "2,40"],
    ["Água rasa, inimigo voador ou anfíbio (Vespa, Slime, Fênix Rubra, Devorador Abissal)", "1,00"],
    ["Vizinha, pelos lados, de tronco, rocha ou borda", "1,65"],
    ["Vizinha apenas na diagonal", "1,35"],
  ], [8.0, 2.0]));
A(legenda("Tabela A.13. Custos usados pelo A* dos inimigos (pcg/navegabilidade.gd)."));

A(h("5.4 Autotiling por Máscara de Bits", HeadingLevel.HEADING_2));
A(p("Para cada bloco de terra, o Autotile monta um número de 8 bits a partir dos vizinhos que são grama: 1, 2, 4 e 8 para norte, leste, sul e oeste, e 16, 32, 64 e 128 para os cantos nordeste, sudeste, sudoeste e noroeste. Um bit de canto só é somado quando os dois lados vizinhos a ele são do mesmo terreno do bloco central; se um deles já é grama, a peça de borda daquele lado já desenha o canto. Com essa regra, as 256 combinações possíveis se reduzem a 47 peças diferentes (blob autotiling). A primeira versão do protótipo usava só os 4 bits dos lados (16 combinações) e não distinguia algumas quinas, o que fazia o encaixe falhar nos cantos."));

A(h("5.5 Testes de Caracterização", HeadingLevel.HEADING_2));
A(p("Antes de dividir o código em módulos, foram gravadas 240 impressões digitais da geração para 40 sementes fixas, cobrindo as salas, a linha do tempo do Modo Observador, as entidades e o grafo da masmorra, além de um retrato nó a nó da cena montada (hoje com 864 linhas). Depois de cada mudança, os testes comparam a geração com essas referências. Para conferir a sensibilidade do teste, alterar um único limiar do ruído em 0,01 mudou 186 das 240 impressões. O retrato da cena também revelou um defeito antigo, em que as paredes invisíveis da borda se acumulavam a cada troca de sala."));

A(h("5.6 Balanceamento das Armas", HeadingLevel.HEADING_2));
A(p("Uma arma B domina uma arma A quando é igual ou melhor que A nos quatro atributos (dano, alcance, cadência e largura do golpe) e estritamente melhor em pelo menos um. Com seis armas, há 6 × 5 = 30 pares ordenados, e o teste automatizado (testes/medir_artigo.gd) confirmou que nenhum deles é dominado: cada arma tem ao menos um atributo em que supera as outras, o que mantém a troca de armas como uma escolha do jogador."));
A(p("Para que nenhuma arma seja claramente mais forte, o dano foi ajustado junto com a recarga, de modo que o dano por segundo (dano dividido pela recarga), em relação à espada, fique próximo de 1. A adaga chega a 1,13, mas tem o menor alcance (0,80); o machado (1,03) e o martelo (1,05) compensam a lentidão com golpes mais largos (1,45 e 1,65); o sabre (0,74) e a lança (0,83) trocam dano por segundo por alcance (1,35 e 1,55). Assim, a arma mais forte depende da situação: as de alcance maior atacam de longe, e as de golpe largo atingem vários inimigos de uma vez."));

// ====================================================================
const doc = new Document({
  creator: "Adriel S. Garcia",
  title: "Game Design Document — Masmorra Procedural",
  description: "GDD revisado, alinhado ao protótipo implementado",
  numbering: {
    config: [{
      reference: "pontos",
      levels: [{
        level: 0, format: LevelFormat.BULLET, text: "•", alignment: AlignmentType.LEFT,
        style: { paragraph: { indent: { left: 420, hanging: 220 } } },
      }],
    }],
  },
  styles: {
    default: {
      document: { run: { font: "Calibri", size: 21 } },
      heading1: { run: { font: "Calibri", size: 30, bold: true, color: AZUL } },
      heading2: { run: { font: "Calibri", size: 24, bold: true, color: "3B5BDB" } },
    },
  },
  sections: [
    {
      properties: { page: { margin: { top: MARGEM, bottom: MARGEM, left: MARGEM, right: MARGEM } } },
      children: filhos,
    },
  ],
});

Packer.toBuffer(doc).then((b) => {
  fs.writeFileSync(path.join(__dirname, "GDD_Dungeon_Procedural_TCC.docx"), b);
  console.log("GDD_Dungeon_Procedural_TCC.docx escrito:", (b.length / 1024).toFixed(0), "KB");
});
