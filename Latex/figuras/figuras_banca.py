#!/usr/bin/env python3
"""Monta as figuras acrescentadas ao artigo depois da banca final.

    python3 Latex/figuras/figuras_banca.py

A banca pediu que algumas figuras que estavam só nos slides fossem para o
texto, e que houvesse um desenho para o ruído e para a grade do Simplex Noise:

  ruidos.png          ruído branco, Simplex Noise e o Simplex fatiado pelo
                      limiar (as três imagens saem do próprio jogo; ver
                      ferramentas/figuras_slides.gd)
  grade_simplex.png   a célula do Perlin (quadrado, 4 vértices) e a do Simplex
                      (triângulo, 3 vértices), desenhadas aqui
  astar_jogo.png      a rota do A* no jogo (tecla F2) e o custo de cada célula
  masmorra_grafo.png  o grafo de uma masmorra, com a profundidade de cada sala
  mapas_manuais.png   os dez mapas feitos à mão de testes/avaliar_mapas_manuais.gd

Usa só a PIL, como o graficos_resultados.py.
"""
import math
import os
import re

from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
AQUI = os.path.dirname(os.path.abspath(__file__))
SLIDES = os.path.join(RAIZ, "Latex", "slides", "img")
FONTE = "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf"
FONTE_N = "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans-Bold.ttf"
TINTA = "#1a1a1a"
TINTA_2 = "#52514e"


def fonte(tam, negrito=False):
    return ImageFont.truetype(FONTE_N if negrito else FONTE, tam)


def legenda_embaixo(paineis, legendas, margem=20, altura_leg=54, tam=26):
    """Põe os painéis lado a lado, cada um com a sua legenda embaixo."""
    h = max(p.height for p in paineis)
    w = sum(p.width for p in paineis) + margem * (len(paineis) + 1)
    img = Image.new("RGB", (w, h + altura_leg + 2 * margem), "white")
    d = ImageDraw.Draw(img)
    x = margem
    for p, t in zip(paineis, legendas):
        img.paste(p, (x, margem))
        d.rectangle([x - 1, margem - 1, x + p.width, margem + p.height], outline="#333333", width=2)
        tw = d.textlength(t, font=fonte(tam))
        d.text((x + (p.width - tw) / 2, margem + h + 12), t, fill=TINTA, font=fonte(tam))
        x += p.width + margem
    return img


def ruidos():
    nomes = ["ruido_branco_jogo.png", "ruido_simplex_jogo.png", "ruido_limiar_jogo.png"]
    paineis = [Image.open(os.path.join(SLIDES, n)).convert("RGB") for n in nomes]
    img = legenda_embaixo(paineis, ["(a) ruído branco", "(b) Simplex Noise",
                                    "(c) Simplex fatiado pelo limiar"])
    img.save(os.path.join(AQUI, "ruidos.png"))


def grade_simplex():
    """Duas grades com o mesmo ponto P: no quadrado, P depende dos 4 cantos;
    no triângulo, dos 3 vértices."""
    W, H, L = 1400, 620, 170
    img = Image.new("RGB", (W, H), "white")
    d = ImageDraw.Draw(img)
    cinza, azul, laranja = "#b8b6b0", "#2a78d6", "#eb6834"

    def seta(p, ang):
        d = ImageDraw.Draw(img)
        x, y = p
        x2, y2 = x + 52 * math.cos(ang), y + 52 * math.sin(ang)
        d.line([(x, y), (x2, y2)], fill=laranja, width=5)
        for da in (2.6, -2.6):
            d.line([(x2, y2), (x2 + 16 * math.cos(ang + da), y2 + 16 * math.sin(ang + da))],
                   fill=laranja, width=5)

    # Grade de quadrados.
    ox, oy = 70, 70
    for i in range(4):
        d.line([(ox + i * L, oy), (ox + i * L, oy + 2 * L)], fill=cinza, width=3)
    for j in range(3):
        d.line([(ox, oy + j * L), (ox + 3 * L, oy + j * L)], fill=cinza, width=3)
    cel = [(ox + L, oy), (ox + 2 * L, oy), (ox + L, oy + L), (ox + 2 * L, oy + L)]
    d.rectangle([cel[0], cel[3]], outline=azul, width=7)
    angs = [0.6, 2.3, -1.1, 3.6]
    for c, a in zip(cel, angs):
        d.ellipse([c[0] - 11, c[1] - 11, c[0] + 11, c[1] + 11], fill=azul)
        seta(c, a)
    p = (ox + 1.55 * L, oy + 0.6 * L)
    for c in cel:
        d.line([p, c], fill=azul, width=2)
    d.ellipse([p[0] - 12, p[1] - 12, p[0] + 12, p[1] + 12], fill=TINTA)
    d.text((p[0] + 14, p[1] + 4), "P", fill=TINTA, font=fonte(34, True))
    t = "Perlin: célula quadrada, 4 vértices"
    d.text((ox + 1.5 * L - d.textlength(t, font=fonte(30)) / 2, oy + 2 * L + 40), t,
           fill=TINTA, font=fonte(30))

    # Grade de triângulos, desenhada numa tela à parte e recortada no mesmo
    # tamanho da grade de quadrados.
    tela = Image.new("RGB", (3 * L, 2 * L + 40), "white")
    dt = ImageDraw.Draw(tela)
    alt = L * math.sqrt(3) / 2
    bx, by = -L / 2, 20

    def v(i, j):
        return (bx + i * L + (j % 2) * L / 2, by + j * alt)

    for j in range(4):
        dt.line([v(-2, j), v(6, j)], fill=cinza, width=3)
    for i in range(-3, 7):
        for j in range(3):
            a0, a1 = v(i, j), v(i + (j % 2), j + 1)
            b1 = v(i + (j % 2) - 1, j + 1)
            dt.line([a0, a1], fill=cinza, width=3)
            dt.line([a0, b1], fill=cinza, width=3)
    tri = [v(1, 0), v(2, 0), v(1, 1)]
    dt.polygon(tri, outline=azul, width=7)
    p = ((tri[0][0] + tri[1][0] + tri[2][0]) / 3 + 8, (tri[0][1] + tri[1][1] + tri[2][1]) / 3 - 6)
    for c in tri:
        dt.line([p, c], fill=azul, width=2)
    ox2 = 760
    img.paste(tela, (ox2, oy - 20))
    d = ImageDraw.Draw(img)
    for c, a in zip(tri, [0.6, 2.3, -1.1]):
        c = (c[0] + ox2, c[1] + oy - 20)
        d.ellipse([c[0] - 11, c[1] - 11, c[0] + 11, c[1] + 11], fill=azul)
        seta(c, a)
    p = (p[0] + ox2, p[1] + oy - 20)
    d.ellipse([p[0] - 12, p[1] - 12, p[0] + 12, p[1] + 12], fill=TINTA)
    d.text((p[0] + 14, p[1] + 4), "P", fill=TINTA, font=fonte(34, True))
    t = "Simplex: célula triangular, 3 vértices"
    d.text((ox2 + 1.5 * L - d.textlength(t, font=fonte(30)) / 2, oy + 2 * L + 40), t,
           fill=TINTA, font=fonte(30))
    # Recorte: a grade de triângulos passa da área; limpa as bordas.
    img = img.crop((40, 30, W - 70, oy + 2 * L + 95))
    img.save(os.path.join(AQUI, "grade_simplex.png"))


def astar_jogo():
    gif = Image.open(os.path.join(SLIDES, "gif_astar.gif"))
    gif.seek(gif.n_frames // 2)
    jogo = gif.convert("RGB").crop((175, 12, 680, 352))
    custos = Image.open(os.path.join(SLIDES, "astar_custos.png")).convert("RGB")
    custos = custos.resize((int(custos.width * jogo.height / custos.height), jogo.height), Image.NEAREST)
    jogo = jogo.resize((jogo.width * 2, jogo.height * 2), Image.LANCZOS)
    custos = custos.resize((custos.width * 2, custos.height * 2), Image.NEAREST)
    img = legenda_embaixo([jogo, custos], ["(a) rota no jogo (tecla F2)",
                                          "(b) custo de cada célula e a rota"])
    img.save(os.path.join(AQUI, "astar_jogo.png"))


def masmorra_grafo():
    im = Image.open(os.path.join(SLIDES, "masmorra_final.png")).convert("RGB")
    im.crop((220, 110, 990, 740)).save(os.path.join(AQUI, "masmorra_grafo.png"))


def mapas_manuais():
    txt = open(os.path.join(RAIZ, "testes", "resultado_mapas_manuais.txt"), encoding="utf-8").read()
    notas = {}
    for linha in txt.splitlines():
        m = re.match(r"\s*(\d+)\s+.*?\s(-?\d+\.\d)\s+(sim|não)", linha)
        if m:
            notas[int(m.group(1))] = (float(m.group(2)), m.group(3))
    paineis, legendas = [], []
    for n in range(1, 11):
        p = Image.open(os.path.join(RAIZ, "testes", "mapas_manuais", "mapa_%02d.png" % n)).convert("RGB")
        paineis.append(p)
        nota, viavel = notas[n]
        legendas.append(("%d: nota %.0f" % (n, nota)) + ("" if viavel == "sim" else " (reprovado)"))
    linhas = [legenda_embaixo(paineis[:5], legendas[:5], tam=24, altura_leg=44),
              legenda_embaixo(paineis[5:], legendas[5:], tam=24, altura_leg=44)]
    img = Image.new("RGB", (linhas[0].width, linhas[0].height + linhas[1].height), "white")
    img.paste(linhas[0], (0, 0))
    img.paste(linhas[1], (0, linhas[0].height))
    img.save(os.path.join(AQUI, "mapas_manuais.png"))


if __name__ == "__main__":
    ruidos()
    grade_simplex()
    astar_jogo()
    masmorra_grafo()
    mapas_manuais()
    print("figuras gravadas em", AQUI)
