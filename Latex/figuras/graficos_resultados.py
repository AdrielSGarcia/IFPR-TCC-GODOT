#!/usr/bin/env python3
"""Desenha os dois gráficos da Seção 5.5 a partir das medições do projeto.

    python3 Latex/figuras/graficos_resultados.py

- candidatos.png: nota média e tempo por sala conforme o número de candidatos,
  em dois painéis (cada medida com o seu eixo). Lê
  ferramentas/experimentos/saida/tcc_k*.json (gerados por medicoes_tcc.json).
- alcance_expressivo.png: densidade de obstáculos x proporção de terra de
  cada sala das 25 masmorras, por bioma. Lê testes/alcance_expressivo.csv
  (gerado por testes/medir_alcance.gd).

Usa só a PIL, que já está instalada; desenha em 3x e reduz, para o PDF.
"""
import csv
import json
import os

from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AQUI = os.path.dirname(os.path.abspath(__file__))
FONTE = "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf"
FONTE_N = "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans-Bold.ttf"

E = 3  # escala de desenho
SUPERFICIE = "#fcfcfb"
TINTA = "#0b0b0b"
TINTA_2 = "#52514e"
GRADE = "#e4e3df"
SERIE = ["#2a78d6", "#eb6834", "#1baf7a", "#eda100", "#e87ba4"]


# Letra 1,5 vez maior que o desenho original: com a figura na largura da
# página, o texto fica perto do tamanho das legendas do artigo.
F = 1.5


def fonte(tam, negrito=False):
    return ImageFont.truetype(FONTE_N if negrito else FONTE, int(tam * F * E))


def eixo(d, caixa, xs, ys, xrot, yrot, titulo_y, titulo_x, fy, fx):
    """Grade, rótulos e títulos de um painel. Devolve a função que leva dado em pixel."""
    x0, y0, x1, y1 = caixa
    (xmin, xmax), (ymin, ymax) = xs, ys

    def px(x, y):
        return (x0 + (x - xmin) / (xmax - xmin) * (x1 - x0),
                y1 - (y - ymin) / (ymax - ymin) * (y1 - y0))

    for v in yrot:
        _, yy = px(xmin, v)
        d.line([(x0, yy), (x1, yy)], fill=GRADE, width=1 * E)
        t = fy(v)
        w = d.textlength(t, font=fonte(9))
        d.text((x0 - 6 * E - w, yy - 9 * E), t, fill=TINTA_2, font=fonte(9))
    for v, t in xrot:
        xx, _ = px(v, ymin)
        w = d.textlength(t, font=fonte(9))
        d.text((xx - w / 2, y1 + 5 * E), t, fill=TINTA_2, font=fonte(9))
    d.line([(x0, y1), (x1, y1)], fill=TINTA_2, width=1 * E)
    d.text((x0 - 40 * E, y0 - 32 * E), titulo_y, fill=TINTA, font=fonte(10, True))
    w = d.textlength(titulo_x, font=fonte(9))
    d.text(((x0 + x1) / 2 - w / 2, y1 + 24 * E), titulo_x, fill=TINTA_2, font=fonte(9))
    return px


def candidatos():
    ks = [1, 5, 15, 50]
    dados = [json.load(open(os.path.join(RAIZ, "ferramentas/experimentos/saida/tcc_k%d.json" % k))) for k in ks]
    nota = [x["nota"] for x in dados]
    # Desvio padrão da nota entre as 400 salas (pedido na banca). Com um só
    # candidato ele é enorme (as salas inviáveis valem -1.000), e a barra sai
    # cortada na borda do painel, com o valor escrito ao lado.
    nota_dp = [x.get("nota_dp", 0.0) for x in dados]
    ms = [x["ms"] for x in dados]
    por_candidato = sum(m / k for m, k in zip(ms, ks)) / len(ks)

    W, H = 640, 250
    img = Image.new("RGB", (W * E, H * E), SUPERFICIE)
    d = ImageDraw.Draw(img)
    # Eixo proporcional ao número de candidatos: assim o tempo, que cresce na
    # mesma proporção, aparece como uma reta.
    rotulos = [(k, str(k)) for k in ks]
    paineis = [
        ((60, 45, 300, 200), nota, (0, 140), [0, 35, 70, 105, 140], "Nota média do mapa escolhido",
         lambda v: "%d" % v, lambda v: ("%.1f" % v).replace(".", ","), [0, 1, 2, 3]),
        ((380, 45, 620, 200), ms, (0, 220), [0, 55, 110, 165, 220], "Tempo por sala (ms)",
         lambda v: "%d" % v, lambda v: "%.0f ms" % v, [2, 3]),
    ]
    for caixa, serie, ys, yrot, titulo, fy, frot, com_rotulo in paineis:
        c = tuple(v * E for v in caixa)
        px = eixo(d, c, (-1, 52), ys, rotulos, yrot, titulo, "número de candidatos por sala", fy, None)
        pts = [px(k, v) for k, v in zip(ks, serie)]
        if serie is nota:
            for k, v, dp in zip(ks, serie, nota_dp):
                lo, hi = max(ys[0], v - dp), min(ys[1], v + dp)
                xa, ya = px(k, hi)
                _, yb = px(k, lo)
                d.line([(xa, ya), (xa, yb)], fill=TINTA_2, width=1 * E)
                for yy, cortado in ((ya, v + dp > ys[1]), (yb, v - dp < ys[0])):
                    if not cortado:
                        d.line([(xa - 4 * E, yy), (xa + 4 * E, yy)], fill=TINTA_2, width=1 * E)
            t = "barras: ± 1 desvio padrão"
            d.text((c[0] + 12 * E, c[3] - 22 * E), t, fill=TINTA_2, font=fonte(8))
        d.line(pts, fill=SERIE[0], width=2 * E, joint="curve")
        for i, (x, y) in enumerate(pts):
            r = 4.5 * E if i == 2 else 3.5 * E
            d.ellipse([x - r - 2 * E, y - r - 2 * E, x + r + 2 * E, y + r + 2 * E], fill=SUPERFICIE)
            d.ellipse([x - r, y - r, x + r, y + r], fill=SERIE[0])
            if i not in com_rotulo:
                continue
            t = frot(serie[i])
            if serie is nota:
                # Com o desvio no rótulo; acima da barra, para não cruzá-la.
                dp = nota_dp[i]
                t += (" ± %.0f" % dp) if dp >= 100 else (" ± %.1f" % dp).replace(".", ",")
                if i > 0:
                    # Abaixo da barra: em cima, os rótulos se encontram no topo.
                    y = px(ks[i], serie[i] - nota_dp[i])[1] + 33 * E
            w = d.textlength(t, font=fonte(9, i == 2))
            # O primeiro ponto fica embaixo: em cima, a linha que sobe passa por ele.
            dy = 8 * E if i == 0 else -27 * E
            dx = 14 * E if i == 0 else 0
            if serie is nota and i == 0:
                dx = w / 2 + 8 * E
            if serie is nota and i == 3:
                dx = -w / 2 + 14 * E
            if serie is nota and i == 1:
                dx = w / 2 + 2 * E
                dy += 26 * E
            d.text((x - w / 2 + dx, y + dy), t, fill=TINTA, font=fonte(9, i == 2))
        if serie is ms:
            t = ("cerca de %.0f ms por candidato" % por_candidato)
            d.text((c[0] + 12 * E, c[1] + 6 * E), t, fill=TINTA_2, font=fonte(9))
    img = img.resize((W * 2, H * 2), Image.LANCZOS)
    img.save(os.path.join(AQUI, "candidatos.png"))


def alcance():
    linhas = list(csv.DictReader(open(os.path.join(RAIZ, "testes/alcance_expressivo.csv"))))
    biomas = [("clareira", "Clareira"), ("outono", "Bosque de Outono"), ("inverno", "Bosque Nevado"),
              ("seco", "Cerrado Seco"), ("pantano", "Pântano")]
    formas = ["o", "s", "t", "d", "v"]  # círculo, quadrado, triângulo, losango, triângulo invertido

    W, H = 700, 310
    img = Image.new("RGB", (W * E, H * E), SUPERFICIE)
    d = ImageDraw.Draw(img)
    caixa = tuple(v * E for v in (60, 45, 440, 255))
    px = eixo(d, caixa, (0, 20), (0, 90), [(v, "%d%%" % v) for v in (0, 5, 10, 15, 20)],
              [0, 15, 30, 45, 60, 75, 90], "Proporção de terra na sala",
              "densidade de obstáculos (troncos, pedras, arbustos e mato)", lambda v: "%d%%" % v, None)

    def marca(x, y, f, cor, r):
        anel = r + 1.5 * E
        if f == "o":
            d.ellipse([x - anel, y - anel, x + anel, y + anel], fill=SUPERFICIE)
            d.ellipse([x - r, y - r, x + r, y + r], fill=cor)
        elif f == "s":
            d.rectangle([x - anel, y - anel, x + anel, y + anel], fill=SUPERFICIE)
            d.rectangle([x - r, y - r, x + r, y + r], fill=cor)
        else:
            if f == "t":
                p = [(0, -1.25), (1.15, 0.85), (-1.15, 0.85)]
            elif f == "v":
                p = [(0, 1.25), (1.15, -0.85), (-1.15, -0.85)]
            else:
                p = [(0, -1.3), (1.1, 0), (0, 1.3), (-1.1, 0)]
            d.polygon([(x + a * anel, y + b * anel) for a, b in p], fill=SUPERFICIE)
            d.polygon([(x + a * r, y + b * r) for a, b in p], fill=cor)

    for i, (chave, _) in enumerate(biomas):
        for l in linhas:
            if l["bioma"] != chave:
                continue
            x, y = px(float(l["densidade"]) * 100, float(l["terra"]) * 100)
            marca(x, y, formas[i], SERIE[i], 3.2 * E)

    # Legenda à direita, com o nome e a quantidade de salas.
    ly = 55 * E
    for i, (chave, nome) in enumerate(biomas):
        n = sum(1 for l in linhas if l["bioma"] == chave)
        marca(462 * E, ly + 9 * E, formas[i], SERIE[i], 4.5 * E)
        d.text((474 * E, ly), "%s (%d)" % (nome, n), fill=TINTA, font=fonte(9))
        ly += 28 * E
    img = img.resize((W * 2, H * 2), Image.LANCZOS)
    img.save(os.path.join(AQUI, "alcance_expressivo.png"))


if __name__ == "__main__":
    candidatos()
    alcance()
    print("candidatos.png e alcance_expressivo.png gravados em", AQUI)
