#!/usr/bin/env python3
"""Monta as figuras de formas e de biomas a partir das capturas do jogo.

    godot --path . --resolution 1280x720 -s res://ferramentas/capturar_salas.gd
    python3 ferramentas/montar_figuras_salas.py

Grava a mesma figura no artigo/GDD (Latex/figuras) e no manual (docs/manual/img):
  formas_salas.png  = formas_no_jogo.png   as quatro formas, mesma semente
  biomas.png        = biomas_no_jogo.png   os cinco biomas, todos em retângulo
"""
import os
import shutil

from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
CAPT = os.path.join(RAIZ, "Latex", "slides", "img", "capturas")
FIG = os.path.join(RAIZ, "Latex", "figuras")
MANUAL = os.path.join(RAIZ, "docs", "manual", "img")
FONTE_N = "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans-Bold.ttf"

# Os limites da sala saem da captura do retângulo: as colunas e linhas claras
# (fora da sala é o fundo escuro). Uma margem pequena mantém a luz das saídas.
def _limites():
    im = Image.open(os.path.join(CAPT, "forma_retangulo.png")).convert("L")
    w, h = im.size
    px = im.load()
    cols = [x for x in range(w) if sum(px[x, y] for y in range(0, h, 4)) / (h / 4) > 45]
    rows = [y for y in range(h) if sum(px[x, y] for x in range(0, w, 4)) / (w / 4) > 45]
    m = 14
    return max(0, cols[0] - m), max(0, rows[0] - m), min(w, cols[-1] + m), min(h, rows[-1] + m)


X0, Y0, X1, Y1 = _limites()
PAINEL_W = 640
MARGEM, LEGENDA = 20, 52


def painel(nome):
    img = Image.open(os.path.join(CAPT, nome + ".png")).convert("RGB").crop((X0, Y0, X1, Y1))
    return img.resize((PAINEL_W, int(PAINEL_W * img.height / img.width)), Image.LANCZOS)


def montar(itens, colunas, saida_fig, saida_manual):
    paineis = [(painel(n), t) for n, t in itens]
    ph = paineis[0][0].height
    linhas = (len(paineis) + colunas - 1) // colunas
    W = colunas * PAINEL_W + (colunas + 1) * MARGEM
    H = linhas * (ph + LEGENDA) + (linhas + 1) * MARGEM
    img = Image.new("RGB", (W, H), "white")
    d = ImageDraw.Draw(img)
    f = ImageFont.truetype(FONTE_N, 22)
    for i, (p, t) in enumerate(paineis):
        lin, col = divmod(i, colunas)
        na_linha = min(colunas, len(paineis) - lin * colunas)
        # A última linha incompleta fica centralizada.
        desloc = (colunas - na_linha) * (PAINEL_W + MARGEM) // 2
        x = MARGEM + col * (PAINEL_W + MARGEM) + desloc
        y = MARGEM + lin * (ph + LEGENDA + MARGEM)
        img.paste(p, (x, y))
        d.rectangle([x - 1, y - 1, x + PAINEL_W, y + ph], outline="#333333", width=2)
        d.text((x + 4, y + ph + 10), t, fill="#1a1a1a", font=f)
    img.save(os.path.join(FIG, saida_fig))
    shutil.copy(os.path.join(FIG, saida_fig), os.path.join(MANUAL, saida_manual))
    print(saida_fig, img.size, "->", saida_manual)


montar([("forma_retangulo", "retângulo (100% da área)"),
        ("forma_L_NE", "L, canto nordeste cortado (86% da área)"),
        ("forma_T_S", "T, cantos do sul cortados (71% da área)"),
        ("forma_cruz", "cruz (42% da área)")],
       2, "formas_salas.png", "formas_no_jogo.png")

montar([("bioma_clareira", "Clareira"),
        ("bioma_outono", "Bosque de Outono"),
        ("bioma_inverno", "Bosque Nevado"),
        ("bioma_seco", "Cerrado Seco"),
        ("bioma_pantano", "Pântano")],
       3, "biomas.png", "biomas_no_jogo.png")
