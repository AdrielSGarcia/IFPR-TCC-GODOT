#!/usr/bin/env python3
"""Desenha a geração da masmorra, passo a passo, para os slides.

    godot --headless --path . -s res://ferramentas/exportar_masmorra.gd
    python3 ferramentas/gif_masmorra.py

Lê Latex/slides/img/masmorra.json (o grafo real, na ordem em que as salas
foram criadas) e grava:
  gif_masmorra.gif   tronco e ramos crescendo, a busca em largura numerando a
                     profundidade e a sala mais funda virando a sala final
  masmorra_final.png o último quadro, para o PDF e para o slide de tela cheia
"""
import json
import os

from PIL import Image, ImageDraw, ImageFont

RAIZ = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
IMG = os.path.join(RAIZ, "Latex", "slides", "img")
FONTE = "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf"
FONTE_N = "/usr/share/fonts/dejavu-sans-fonts/DejaVuSans-Bold.ttf"

W, H = 1200, 800
CEL = 128          # distância entre centros de salas
LADO = 86          # lado do quadrado da sala
FUNDO = "#ffffff"
TINTA = "#1e293b"
SUAVE = "#64748b"
VAZIA = "#e2e8f0"
RAMOS = ["#15803d", "#2563eb", "#d97706", "#7c3aed"]  # tronco, ramo 1, 2, 3
FINAL = "#b91c1c"
DIRS = {"N": (0, -1), "S": (0, 1), "E": (1, 0), "W": (-1, 0)}


def fonte(t, negrito=False):
    return ImageFont.truetype(FONTE_N if negrito else FONTE, t)


def cor_profundidade(p, maxp):
    # Do claro (perto da entrada) ao escuro (fundo da masmorra).
    # amarelo -> verde -> azul escuro
    pontos = [(253, 230, 138), (74, 175, 98), (30, 58, 138)]
    t = p / max(1, maxp) * 2
    i = min(1, int(t))
    a, b, t = pontos[i], pontos[i + 1], t - i
    return tuple(int(a[k] + (b[k] - a[k]) * t) for k in range(3))


salas = json.load(open(os.path.join(IMG, "masmorra.json")))["salas"]
maxp = max(s["profundidade"] for s in salas)
xs = [s["x"] for s in salas]
ys = [s["y"] for s in salas]
ox = W / 2 - (min(xs) + max(xs)) / 2 * CEL
oy = (130 + (H - 75)) / 2 - (min(ys) + max(ys)) / 2 * CEL
por_coord = {(s["x"], s["y"]): s for s in salas}


def centro(s):
    return ox + s["x"] * CEL, oy + s["y"] * CEL


def quadro(titulo, sub, visiveis, cor_de, texto_de, destaque=None, nota=None):
    img = Image.new("RGB", (W, H), FUNDO)
    d = ImageDraw.Draw(img)
    d.text((40, 26), titulo, fill=TINTA, font=fonte(36, True))
    d.text((40, 76), sub, fill=SUAVE, font=fonte(24))
    # Portas primeiro, para as salas ficarem por cima.
    for s in salas:
        if s["id"] not in visiveis:
            continue
        cx, cy = centro(s)
        for dname, (dx, dy) in DIRS.items():
            if not s["portas"][dname]:
                continue
            v = por_coord.get((s["x"] + dx, s["y"] + dy))
            if v and v["id"] in visiveis:
                vx, vy = centro(v)
                d.line([(cx, cy), (vx, vy)], fill="#94a3b8", width=8)
    for s in salas:
        if s["id"] not in visiveis:
            continue
        cx, cy = centro(s)
        r = LADO / 2
        cor = cor_de(s)
        d.rectangle([cx - r, cy - r, cx + r, cy + r], fill=cor)
        if destaque == s["id"]:
            d.rectangle([cx - r - 8, cy - r - 8, cx + r + 8, cy + r + 8], outline=FINAL, width=6)
        t = texto_de(s)
        if t:
            claro = sum(cor) < 400
            f = fonte(30 if len(t) <= 2 else 18, True)
            w = d.textlength(t, font=f)
            d.text((cx - w / 2, cy - (18 if len(t) <= 2 else 11)), t, fill="#ffffff" if claro else TINTA, font=f)
        if s["id"] == 0:
            w = d.textlength("entrada", font=fonte(20, True))
            d.text((cx - w / 2, cy + r + 6), "entrada", fill=TINTA, font=fonte(20, True))
        if destaque == s["id"]:
            w = d.textlength("chefe", font=fonte(22, True))
            d.text((cx - r - 16 - w, cy - 13), "chefe", fill=FINAL, font=fonte(22, True))
    if nota:
        d.text((40, H - 42), nota, fill=SUAVE, font=fonte(22))
    return img


def ImageColorRGB(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


quadros, tempos = [], []


def add(img, ms):
    quadros.append(img)
    tempos.append(ms)


cor_ramo = lambda s: ImageColorRGB(RAMOS[s["ramo"] % len(RAMOS)])
sem_texto = lambda s: ""

# 1 e 2: o tronco e os ramos crescendo, na ordem real de criação.
visiveis = set()
for s in salas:
    visiveis.add(s["id"])
    if s["ramo"] == 0:
        tit, sub = "1. O tronco cresce a partir da entrada", "cada passo abre uma porta; de preferência segue reto"
    else:
        tit, sub = "2. Ramos laterais brotam do caminho", "cada ramo tem de 3 a 7 salas e ganha um bioma"
    add(quadro(tit, sub, set(visiveis), cor_ramo, sem_texto), 450)
tempos[-1] = 1600

# 3: a busca em largura, nível por nível.
todas = {s["id"] for s in salas}
tit, sub = "3. Busca em largura: a profundidade", "quantas portas separam cada sala da entrada"
cinza = lambda s: ImageColorRGB(VAZIA)
add(quadro(tit, sub, todas, cinza, sem_texto), 900)
for p in range(maxp + 1):
    feitas = {s["id"] for s in salas if s["profundidade"] <= p}
    add(quadro(tit, sub, todas,
               lambda s, f=feitas: cor_profundidade(s["profundidade"], maxp) if s["id"] in f else ImageColorRGB(VAZIA),
               lambda s, f=feitas: str(s["profundidade"]) if s["id"] in f else ""), 750)
tempos[-1] = 1400

# 4: a mais funda vira a sala final.
final = next(s for s in salas if s["final"])
cor_p = lambda s: ImageColorRGB(FINAL) if s["final"] else cor_profundidade(s["profundidade"], maxp)
num = lambda s: str(s["profundidade"])
ultimo = quadro("4. A sala mais funda é a sala final", "lá fica o chefe; num empate, vence a que tem menos portas",
                todas, cor_p, num, destaque=final["id"],
                nota="Vizinhas sem porta entre elas não contam: a busca anda só pelas portas.")
add(ultimo, 4000)

quadros[0].save(os.path.join(IMG, "gif_masmorra.gif"), save_all=True, append_images=quadros[1:],
                duration=tempos, loop=0, optimize=True)
ultimo.save(os.path.join(IMG, "masmorra_final.png"))
print("gif_masmorra.gif (%d quadros, %.1f s) e masmorra_final.png" % (len(quadros), sum(tempos) / 1000))
