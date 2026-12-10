#!/usr/bin/env python3
"""Gera as folhas de arte de cada bioma, recolorindo as do bioma-base.

    python3 ferramentas/montar_biomas.py

Lê   arte/terreno.png               (Pixel Plains, SnowHex)
     Top-down_Tileset_32x32.png     (vegetação)
Grava arte/biomas/<bioma>/terreno.png e vegetacao.png

POR QUE RECOLORIR, E NÃO DESENHAR OUTRA ARTE
  O autotile de 47 peças depende da posição exata de cada peça na folha. Uma
  folha recolorida mantém essa posição, então o mesmo código pinta qualquer
  bioma sem nenhuma tabela nova — e o estilo fica idêntico, porque é o mesmo
  desenho. A licença do Pixel Plains permite modificar a arte.

  Se um dia o Pixel Plains Premium for comprado, ele traz as estações oficiais
  do mesmo autor, no mesmo layout: basta trocar estas folhas pelas dele.

COMO A COR É TROCADA
  Cada cor distinta da folha é classificada por FAMÍLIA, pelo matiz:
    verde  — grama, copas, arbustos      (matiz entre 70° e 170°)
    areia  — terra e trilhas             (matiz entre 15° e 70°, saturada e clara)
    resto  — troncos, pedras, contornos  (não muda)
  e cada família recebe uma transformação em HSV própria do bioma. A troca é
  cor a cor, sem interpolação: nenhum pixel novo é inventado, e o pixel art
  continua nítido.

  O terreno e a vegetação recebem transformações DIFERENTES. No outono, por
  exemplo, pintar tudo de laranja deixaria o mapa monocromático; o que se quer
  é grama dourada sob copas avermelhadas.
"""
import colorsys
import os
from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TERRENO = os.path.join(RAIZ, "arte", "terreno.png")
VEGETACAO = os.path.join(RAIZ, "Top-down_Tileset_32x32.png")
SAIDA = os.path.join(RAIZ, "arte", "biomas")


def familia(h, s, v):
    graus = h * 360.0
    if s < 0.18:
        return "resto"
    if 70.0 <= graus <= 170.0:
        return "verde"
    if 15.0 <= graus < 70.0 and s > 0.35 and v > 0.45:
        return "areia"
    return "resto"


# Cada transformação recebe (h, s, v) em 0..1 e devolve o novo (h, s, v).
# `v` original é preservado em proporção sempre que possível: é ele que guarda
# o sombreamento do desenho, e mexer demais nele apaga o volume.
def fixa(matiz_graus, fator_s=1.0, fator_v=1.0, soma_v=0.0):
    return lambda h, s, v: (matiz_graus / 360.0,
                            min(1.0, s * fator_s),
                            min(1.0, v * fator_v + soma_v))


def gira(delta_graus, fator_s=1.0, fator_v=1.0):
    return lambda h, s, v: (((h * 360.0 + delta_graus) % 360.0) / 360.0,
                            min(1.0, s * fator_s), min(1.0, v * fator_v))


def neve(h, s, v):
    # Quase branco, levemente azulado. O valor original modula o branco para o
    # sombreamento do desenho continuar lendo.
    return (205.0 / 360.0, s * 0.14, 0.80 + 0.20 * v)


def copa_nevada(h, s, v):
    # Os verdes CLAROS da copa (onde bate luz) viram neve acumulada; os escuros
    # viram pinheiro azulado. É o contraste entre os dois que lê como "neve
    # sobre a árvore", e não como árvore pintada de branco.
    if v > 0.62:
        return (200.0 / 360.0, s * 0.12, 0.88 + 0.12 * v)
    return (170.0 / 360.0, s * 0.55, v * 0.85)


BIOMAS = {
    "outono": {
        "terreno":   {"verde": fixa(46, 0.95, 1.05), "areia": fixa(24, 0.75, 0.80)},
        "vegetacao": {"verde": fixa(18, 1.05, 1.00), "areia": fixa(24, 0.75, 0.85)},
    },
    "inverno": {
        "terreno":   {"verde": neve, "areia": fixa(28, 0.30, 0.72)},
        "vegetacao": {"verde": copa_nevada, "areia": fixa(28, 0.30, 0.72)},
    },
    "seco": {
        "terreno":   {"verde": fixa(56, 0.62, 1.08), "areia": fixa(19, 0.85, 0.92)},
        "vegetacao": {"verde": fixa(68, 0.62, 0.95), "areia": fixa(19, 0.85, 0.92)},
    },
    "pantano": {
        "terreno":   {"verde": gira(48, 0.70, 0.68), "areia": fixa(32, 0.45, 0.50)},
        "vegetacao": {"verde": gira(45, 0.72, 0.72), "areia": fixa(32, 0.45, 0.50)},
    },
}


def recolorir(origem, transformacoes):
    im = Image.open(origem).convert("RGBA")
    mapa = {}
    for cor in set(im.getdata()):
        r, g, b, a = cor
        if a == 0:
            mapa[cor] = cor
            continue
        h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
        f = familia(h, s, v)
        if f not in transformacoes:
            mapa[cor] = cor
            continue
        h2, s2, v2 = transformacoes[f](h, s, v)
        r2, g2, b2 = colorsys.hsv_to_rgb(h2, max(0.0, s2), max(0.0, v2))
        mapa[cor] = (round(r2 * 255), round(g2 * 255), round(b2 * 255), a)
    saida = Image.new("RGBA", im.size)
    saida.putdata([mapa[p] for p in im.getdata()])
    return saida, len(mapa)


def main():
    for bioma, folhas in BIOMAS.items():
        pasta = os.path.join(SAIDA, bioma)
        os.makedirs(pasta, exist_ok=True)
        for nome, origem in (("terreno", TERRENO), ("vegetacao", VEGETACAO)):
            img, n = recolorir(origem, folhas[nome])
            destino = os.path.join(pasta, nome + ".png")
            img.save(destino)
            print("  %-8s %-10s %3d cores  ->  %s" % (bioma, nome, n, os.path.relpath(destino, RAIZ)))


if __name__ == "__main__":
    main()
