"""Desenha arte/barra_vazia.png, a moldura da barra de vida do HUD.

Arte própria do projeto (substitui uma moldura de origem não identificada).
Tamanho 61x12; o trilho interno, onde o HUD desenha a vida, ocupa
Rect2(3, 2, 55, 8), o mesmo valor de TRILHO em interface/hud.gd.
Uso: python3 ferramentas/desenhar_barra_vida.py
"""
from pathlib import Path
from PIL import Image

W, H = 61, 12
CONTORNO = (28, 14, 12, 255)
BORDA = (156, 92, 58, 255)
BRILHO = (196, 128, 84, 255)
SOMBRA = (104, 58, 40, 255)
FUNDO = (40, 18, 22, 255)

img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = img.load()

def dentro(x, y, recuo):
    """Retângulo com os cantos chanfrados em 1 pixel, recuado `recuo` da borda."""
    x0, y0, x1, y1 = recuo, recuo, W - 1 - recuo, H - 1 - recuo
    if not (x0 <= x <= x1 and y0 <= y <= y1):
        return False
    return not ((x in (x0, x1)) and (y in (y0, y1)))

for x in range(W):
    for y in range(H):
        if dentro(x, y, 0):
            px[x, y] = CONTORNO
        if dentro(x, y, 1):
            # Borda acobreada: clara em cima e à esquerda, escura embaixo e à direita.
            px[x, y] = BRILHO if (y == 1 or x == 1) else (SOMBRA if (y == H - 2 or x == W - 2) else BORDA)
# Trilho: Rect2(3, 2, 55, 8), com um pixel de contorno escuro nas pontas.
for x in range(2, 59):
    for y in range(2, 10):
        px[x, y] = FUNDO
for y in range(2, 10):
    px[2, y] = CONTORNO
    px[58, y] = CONTORNO

saida = Path(__file__).resolve().parent.parent / "arte" / "barra_vazia.png"
img.save(saida)
print("escrito:", saida)
