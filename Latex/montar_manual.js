// Monta o manual do código (docs/manual) como documento do Apêndice B.
// Executar com: node montar_manual.js  (depois: soffice --headless --convert-to pdf Manual_do_Codigo.docx)
//
// O texto vem dos arquivos .md, sem cópia: mudou o manual, rode de novo. Só os
// capítulos entram; a referência de funções (docs/manual/referencia/) fica no
// repositório, ao lado do código que ela descreve.
const fs = require("fs");
const path = require("path");
const { marked } = require("../node_modules/marked");
const {
  Document, Packer, Paragraph, TextRun, HeadingLevel, AlignmentType,
  Table, TableRow, TableCell, WidthType, ShadingType, BorderStyle,
  ImageRun, LevelFormat, convertMillimetersToTwip, Footer, PageNumber,
} = require("docx");

const MANUAL = path.join(__dirname, "..", "docs", "manual");
const ARQUIVOS = [
  "README.md",
  "01_uma_sala_do_comeco_ao_fim.md",
  "02_terreno.md",
  "03_aptidao_e_busca.md",
  "04_formas_e_biomas.md",
  "05_masmorra.md",
  "06_entidades.md",
  "07_da_matriz_para_a_tela.md",
  "08_modo_observador.md",
  "09_exercicios.md",
];

// Mesmas medidas e cores do GDD (montar_gdd.js), para os dois apêndices
// terem a mesma cara.
const MARGEM = convertMillimetersToTwip(20);
const UTIL_TWIP = convertMillimetersToTwip(210 - 40);
const UTIL_PX = 643;
const AZUL = "1B2A4E", CINZA = "495057", TEXTO = "212529", CODIGO = "8A3A0A";
const MONO = "DejaVu Sans Mono";

// Os textos alternativos do manual são rótulos curtos; aqui vai a legenda.
const LEGENDAS = {
  "arquitetura.png": "As quatro pastas do projeto e como elas se chamam.",
  "limiar_grama.png": "A mesma sala com valores diferentes de LIMIAR_GRAMA.",
  "frequencia_terreno.png": "A mesma sala com valores diferentes de FREQUENCIA_TERRENO.",
  "ruido_formula.png": "Variações da fórmula do limiar: ruído coerente, ruído branco e outras.",
  "lagos.png": "Lagos com valores diferentes de OBSTACULOS.",
  "chance_arvore.png": "A mesma sala com valores diferentes de CHANCE_ARVORE.",
  "distancia_arvores.png": "A mesma sala com valores diferentes de DIST_MIN_ENTRE_ARVORES.",
  "ruido_arvores.png": "O segundo ruído, que decide onde as árvores podem nascer.",
  "entulho.png": "Pedras e arbustos com limiares diferentes e sem a regra da grama por perto.",
  "folhas.png": "As trilhas de flores e tufos no chão.",
  "candidatos.png": "A sala escolhida com 1, 5, 15 e 50 candidatos.",
  "selecao.png": "Formas diferentes de escolher entre os 15 candidatos.",
  "pesos_aptidao.png": "O efeito de mudar os pesos da aptidão.",
  "receita_agua.png": "A sala antes e depois de premiar a água na aptidão.",
  "formas_no_jogo.png": "As quatro formas de sala no jogo.",
  "formas.png": "As formas medidas: área que sobra, árvores e nota.",
  "receita_formas.png": "Uma cruz com o corte aumentado: as saídas ficam trancadas.",
  "biomas_no_jogo.png": "Os cinco biomas no jogo.",
  "biomas_estrutura.png": "A estrutura de cada bioma, sem a pintura.",
  "grafo.png": "Masmorras com parâmetros diferentes (amarelo perto da entrada, azul no fundo).",
  "grafo_reto.png": "O efeito de CHANCE_SEGUIR_RETO na forma da masmorra.",
  "camadas_z.png": "A pilha de camadas de desenho.",
  "paleta_profundidade.png": "A cor da sala conforme a profundidade.",
  "tela_observador.png": "O Modo Observador em execução.",
  "minimapa.png": "O minimapa da masmorra.",
};

let nFigura = 0;
let nLista = 0;

// ---------- trechos em linha ----------
function runs(tokens, o = {}) {
  const out = [];
  for (const t of tokens || []) {
    switch (t.type) {
      case "text":
        if (t.tokens) out.push(...runs(t.tokens, o));
        else out.push(new TextRun({ text: limpar(t.text), size: o.size || 21, bold: o.bold, italics: o.italics, color: o.color || TEXTO }));
        break;
      case "escape":
        out.push(new TextRun({ text: t.text, size: o.size || 21, bold: o.bold, italics: o.italics, color: o.color || TEXTO }));
        break;
      case "strong":
        out.push(...runs(t.tokens, { ...o, bold: true }));
        break;
      case "em":
        out.push(...runs(t.tokens, { ...o, italics: true }));
        break;
      case "codespan":
        out.push(new TextRun({ text: limpar(t.text), font: MONO, size: (o.size || 21) - 3, bold: o.bold, color: o.cor_codigo || CODIGO }));
        break;
      case "link":
        out.push(...link(t, o));
        break;
      case "br":
        out.push(new TextRun({ break: 1 }));
        break;
      default:
        out.push(new TextRun({ text: limpar(t.raw || ""), size: o.size || 21, color: o.color || TEXTO }));
    }
  }
  return out;
}

// No papel não há link: fica o texto, e o caminho quando ele é útil.
function link(t, o) {
  const texto = runs(t.tokens, o);
  const alvo = t.href.split("#")[0];
  if (alvo.startsWith("referencia/")) {
    return [...texto, new TextRun({ text: ` (docs/manual/${alvo})`, size: (o.size || 21) - 2, color: CINZA })];
  }
  return texto;
}

const limpar = (s) => s.replace(/&quot;/g, '"').replace(/&#39;/g, "'").replace(/&amp;/g, "&")
  .replace(/&lt;/g, "<").replace(/&gt;/g, ">");

// ---------- blocos ----------
function figura(src) {
  const arquivo = path.join(MANUAL, src);
  const b = fs.readFileSync(arquivo);
  const w0 = b.readUInt32BE(16), h0 = b.readUInt32BE(20);
  let w = Math.round(UTIL_PX * 0.9), h = Math.round(w * h0 / w0);
  if (h > 560) { h = 560; w = Math.round(h * w0 / h0); }
  nFigura += 1;
  const nome = path.basename(src);
  return [
    new Paragraph({
      children: [new ImageRun({ data: b, transformation: { width: w, height: h }, type: "png" })],
      alignment: AlignmentType.CENTER, spacing: { before: 160, after: 60 },
      keepNext: true, keepLines: true,
    }),
    new Paragraph({
      children: [new TextRun({ text: `Figura B.${nFigura}. ${LEGENDAS[nome] || nome}`, size: 18, italics: true, color: CINZA })],
      alignment: AlignmentType.CENTER, spacing: { after: 220 }, keepLines: true,
    }),
  ];
}

function codigo(texto) {
  const linhas = texto.replace(/\s+$/, "").split("\n");
  return linhas.map((l, i) => new Paragraph({
    children: [new TextRun({ text: l || " ", font: MONO, size: 16, color: TEXTO })],
    shading: { type: ShadingType.CLEAR, fill: "F1F3F5" },
    spacing: { before: i === 0 ? 80 : 0, after: i === linhas.length - 1 ? 160 : 0, line: 240 },
    indent: { left: 140, right: 140 },
    keepNext: i < linhas.length - 1, keepLines: true,
  }));
}

function tabela(t) {
  const n = t.header.length;
  // Largura de cada coluna proporcional ao texto mais longo dela, com piso.
  const tam = Array.from({ length: n }, (_, c) =>
    Math.max(6, t.header[c].text.length + 2, ...[t.header, ...t.rows].map((r) => Math.min(60, (r[c] ? r[c].text.length : 0)))));
  const total = tam.reduce((a, b) => a + b, 0);
  const larg = tam.map((x) => Math.round(UTIL_TWIP * x / total));
  const celula = (cel, c, o) => new TableCell({
    width: { size: larg[c], type: WidthType.DXA },
    shading: { type: ShadingType.CLEAR, fill: o.fill },
    margins: { top: 60, bottom: 60, left: 90, right: 90 },
    children: [new Paragraph({
      children: runs(cel.tokens, { size: 18, bold: o.cab, color: o.cab ? "FFFFFF" : TEXTO, cor_codigo: o.cab ? "FFFFFF" : CODIGO }),
      alignment: t.align[c] === "right" ? AlignmentType.RIGHT : t.align[c] === "center" ? AlignmentType.CENTER : AlignmentType.LEFT,
      spacing: { after: 0, line: 240 }, keepNext: !o.ultima, keepLines: true,
    })],
  });
  return [new Table({
    columnWidths: larg,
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
      new TableRow({ tableHeader: true, cantSplit: true, children: t.header.map((c, i) => celula(c, i, { cab: true, fill: "3B5BDB" })) }),
      ...t.rows.map((r, li) => new TableRow({
        cantSplit: true,
        children: r.map((c, i) => celula(c, i, { fill: li % 2 ? "F1F3F5" : "FFFFFF", ultima: li === t.rows.length - 1 })),
      })),
    ],
  }), new Paragraph({ children: [], spacing: { after: 120 } })];
}

function lista(t) {
  nLista += 1;
  return t.items.map((it) => new Paragraph({
    children: it.tokens.flatMap((s) => runs(s.tokens || [s])),
    numbering: t.ordered ? { reference: "numeros", level: 0, instance: nLista } : { reference: "pontos", level: 0 },
    spacing: { after: 70, line: 264 },
  }));
}

const NIVEL = { 1: HeadingLevel.HEADING_1, 2: HeadingLevel.HEADING_2, 3: HeadingLevel.HEADING_3 };

function blocos(tokens, arquivo) {
  const out = [];
  for (const t of tokens) {
    switch (t.type) {
      case "heading": {
        let tk = t.tokens;
        // O README abre com o título do manual, que já está na capa.
        if (arquivo === "README.md" && t.depth === 1) tk = [{ type: "text", text: "Apresentação" }];
        out.push(new Paragraph({
          children: runs(tk, { size: { 1: 30, 2: 24, 3: 22 }[t.depth], bold: true, color: t.depth === 1 ? AZUL : "3B5BDB", cor_codigo: CODIGO }),
          heading: NIVEL[Math.min(t.depth, 3)],
          spacing: { before: t.depth === 1 ? 360 : 240, after: 120 },
          keepNext: true,
        }));
        break;
      }
      case "paragraph": {
        const so = t.tokens.filter((x) => !(x.type === "text" && !x.text.trim()));
        if (so.length === 1 && so[0].type === "image") { out.push(...figura(so[0].href)); break; }
        out.push(new Paragraph({ children: runs(t.tokens), spacing: { after: 120, line: 276 }, alignment: AlignmentType.JUSTIFIED }));
        break;
      }
      case "code": out.push(...codigo(t.text)); break;
      case "table": out.push(...tabela(t)); break;
      case "list": out.push(...lista(t)); break;
      case "blockquote": out.push(...blocos(t.tokens, arquivo)); break;
      case "hr": case "space": break;
      default:
        if (t.text) out.push(new Paragraph({ children: [new TextRun({ text: t.text, size: 21 })] }));
    }
  }
  return out;
}

// ====================================================================
const filhos = [];
filhos.push(
  new Paragraph({
    children: [new TextRun({ text: "Manual do Código", bold: true, size: 44, color: AZUL })],
    alignment: AlignmentType.CENTER, spacing: { before: 400, after: 60 },
  }),
  new Paragraph({
    children: [new TextRun({ text: "Guia para entender e modificar a geração procedural do protótipo", size: 26, color: "3B5BDB" })],
    alignment: AlignmentType.CENTER, spacing: { after: 120 },
  }),
  new Paragraph({
    children: [new TextRun({ text: "Projeto: Um Protótipo de Jogo 2D como Guia Prático para o Desenvolvimento com Geração Procedural de Conteúdo", size: 20, color: CINZA })],
    alignment: AlignmentType.CENTER, spacing: { after: 300 },
  }),
);
for (const a of ARQUIVOS) {
  const md = fs.readFileSync(path.join(MANUAL, a), "utf8");
  filhos.push(...blocos(marked.lexer(md), a));
}

const doc = new Document({
  creator: "Adriel S. Garcia",
  title: "Manual do Código",
  description: "Manual do código do protótipo (docs/manual), montado para o Apêndice B",
  numbering: {
    config: [
      { reference: "pontos", levels: [{ level: 0, format: LevelFormat.BULLET, text: "•", alignment: AlignmentType.LEFT,
        style: { paragraph: { indent: { left: 420, hanging: 220 } } } }] },
      { reference: "numeros", levels: [{ level: 0, format: LevelFormat.DECIMAL, text: "%1.", alignment: AlignmentType.LEFT,
        style: { paragraph: { indent: { left: 420, hanging: 260 } } } }] },
    ],
  },
  styles: {
    default: {
      document: { run: { font: "Calibri", size: 21 } },
      heading1: { run: { font: "Calibri", size: 30, bold: true, color: AZUL } },
      heading2: { run: { font: "Calibri", size: 24, bold: true, color: "3B5BDB" } },
      heading3: { run: { font: "Calibri", size: 22, bold: true, color: "3B5BDB" } },
    },
  },
  sections: [{
    properties: { page: { margin: { top: MARGEM, bottom: MARGEM, left: MARGEM, right: MARGEM } } },
    footers: { default: new Footer({ children: [new Paragraph({
      alignment: AlignmentType.CENTER,
      children: [new TextRun({ children: ["Manual do Código · ", PageNumber.CURRENT], size: 16, color: CINZA })],
    })] }) },
    children: filhos,
  }],
});

Packer.toBuffer(doc).then((b) => {
  fs.writeFileSync(path.join(__dirname, "Manual_do_Codigo.docx"), b);
  console.log("Manual_do_Codigo.docx escrito:", (b.length / 1024).toFixed(0), "KB,", nFigura, "figuras");
});
