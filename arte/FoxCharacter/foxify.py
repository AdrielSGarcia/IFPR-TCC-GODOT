"""Converte o personagem TopDownCharacter (Gamekrazzy) em uma raposa.
Etapas por frame: troca de paleta -> remove o topete central -> orelhas -> rabo.
"""
from PIL import Image
import glob, os, sys

SRC = "/home/claude/TopDownCharacter/Character"
OUT = "/home/claude/FoxCharacter/Character"
os.makedirs(OUT, exist_ok=True)

OUTLINE = (0, 0, 0, 255)
# cores originais
HAIR, HAIR_D = (224, 60, 40), (130, 60, 61)
SKIN, SKIN_D = (245, 183, 132), (218, 101, 94)
SHIRT, PANTS, GREY, WHITE = (52, 52, 52), (0, 82, 128), (123, 123, 123), (255, 255, 255)

# paleta da raposa
FUR = (236, 128, 44, 255)
FUR_D = (168, 72, 38, 255)
CREAM = (252, 240, 222, 255)
CREAM_D = (226, 196, 172, 255)
EYE = (40, 24, 28, 255)
TIP = (70, 38, 30, 255)       # ponta escura da orelha
INNER = (248, 196, 180, 255)  # interior da orelha
PALETTE = {
    HAIR: FUR, HAIR_D: FUR_D,
    SKIN: CREAM, SKIN_D: CREAM_D,
    SHIRT: (58, 104, 72, 255),      # tunica verde
    PANTS: (96, 66, 50, 255),       # calca marrom
    GREY: (126, 168, 110, 255),     # detalhe verde claro
    WHITE: EYE,                     # olhos
}
SKINS = {CREAM[:3], CREAM_D[:3]}
FURS = {FUR[:3], FUR_D[:3]}

C = {'#': OUTLINE, 'o': FUR, 'O': FUR_D, 'w': CREAM, 'W': CREAM_D, 'k': TIP, 'i': INNER}

EAR_L = ["..#..",
         ".#k#.",
         ".#k#.",
         "#oio#",
         "#oio#"]
EAR_L_BACK = ["..#..",
              ".#k#.",
              ".#k#.",
              "#oOo#",
              "#oOo#"]

def mirror(m):
    return [row[::-1] for row in m]

TAIL_SIDE = [  # ponta para cima/esquerda, base no lado direito
    ".###.....",
    "#www#....",
    "#wwoo#...",
    ".#ooOo###",
    "..#oOOoo#",
    "...##OO#.",
    ".....##..",
]
TAIL_BACK = [  # visto de costas
    "..###..",
    ".#oOo#.",
    ".#oOo#.",
    "#ooOoo#",
    "#oOOOo#",
    ".#www#.",
    "..###..",
]


def opaque(px, x, y, w, h):
    return 0 <= x < w and 0 <= y < h and px[x, y][3] > 0


def stamp(px, w, h, m, x0, y0, behind=False):
    for dy, row in enumerate(m):
        for dx, ch in enumerate(row):
            if ch == '.':
                continue
            x, y = x0 + dx, y0 + dy
            if not (0 <= x < w and 0 <= y < h):
                continue
            if behind and px[x, y][3] > 0:
                continue
            px[x, y] = C[ch]


def head_info(px, x0, w, h):
    """Retorna dados da cabeca no frame que comeca em x0 (32px), ou None."""
    pts = [(x, y) for y in range(h) for x in range(x0, x0 + 32) if px[x, y][3] > 0]
    if not pts:
        return None
    skin = [(x, y) for x, y in pts if px[x, y][:3] in SKINS]
    top = min(y for _, y in pts)
    if len(skin) < 2:
        return None
    face = min(y for _, y in skin)
    if face - top < 6:          # cabeca de cabeca pra baixo (rolando)
        return None
    # linha "principal" da cabeca: primeira linha com largura >= 7
    main = None
    for y in range(top, face):
        xs = [x for x, yy in pts if yy == y]
        if xs and max(xs) - min(xs) >= 7:
            main = y
            break
    if main is None:
        return None
    # linha mais larga da cabeca
    widest, L, R = main, 99, -1
    for y in range(main, face):
        xs = [x for x, yy in pts if yy == y]
        if xs and max(xs) - min(xs) > R - L:
            widest, L, R = y, min(xs), max(xs)
    return dict(top=top, main=main, face=face, L=L, R=R, pts=pts)


def remove_tuft(px, w, h, x0, info):
    """Apaga o topete acima da massa principal da cabeca e fecha o contorno."""
    cut = info["main"]
    for y in range(0, cut):
        for x in range(x0, x0 + 32):
            px[x, y] = (0, 0, 0, 0)
    for x in range(x0, x0 + 32):
        for y in range(cut, info['face']):
            if px[x, y][3] > 0:
                if px[x, y] != OUTLINE and y > 0:
                    px[x, y - 1] = OUTLINE
                break


def col_top(px, x, h):
    for y in range(h):
        if px[x, y][3] > 0:
            return y
    return None


def add_ears(px, w, h, x0, info, facing):
    L, R = info['L'], info['R']
    back = facing.startswith('Up')
    ear_l = EAR_L_BACK if back else EAR_L
    ear_r = mirror(ear_l)
    if facing in ('Down', 'Up'):
        xl, xr = L, R - 4
    elif facing.endswith('Right'):    # olhando p/ direita: orelhas puxadas p/ tras
        xl, xr = L, L + 5
    else:                              # esquerda
        xl, xr = R - 9, R - 4
    for m, ex in ((ear_l, xl), (ear_r, xr)):
        t = col_top(px, ex + 2, h)
        if t is None:
            continue
        base = t
        stamp(px, w, h, m, ex, base - len(m) + 1)
        # liga a base da orelha na cabeca
        for dx in range(5):
            x = ex + dx
            y = base + 1
            while y < info['face'] and (px[x, y][3] == 0 or px[x, y] == OUTLINE):
                if px[x, y][3] == 0 and dx in (0, 4):
                    px[x, y] = OUTLINE
                elif dx not in (0, 4):
                    px[x, y] = FUR_D if dx == 2 else FUR
                else:
                    break
                y += 1


def body_rows(px, x0, h):
    """Linha do quadril: primeira linha com calca (marrom)."""
    pants = PALETTE[PANTS]
    for y in range(h):
        for x in range(x0, x0 + 32):
            if px[x, y] == pants:
                return y
    return None


def add_tail(px, w, h, x0, info, facing, frame):
    hip = body_rows(px, x0, h)
    if hip is None:
        return
    wag = (0, -1, 0, 1)[frame % 4]
    row_px = [x for x in range(x0, x0 + 32) if px[x, hip][3] > 0]
    if not row_px:
        return
    left, right = min(row_px), max(row_px)
    tail_l = TAIL_SIDE                # ponta para a esquerda
    tail_r = mirror(TAIL_SIDE)        # ponta para a direita
    tw = len(TAIL_SIDE[0])
    if facing == 'Up':
        cx = (left + right) // 2
        stamp(px, w, h, TAIL_BACK, cx - 3 + wag, hip - 2)
    elif facing == 'Down':
        stamp(px, w, h, tail_r, right - 3, hip - 5 + wag, behind=True)
    elif facing.endswith('Right'):     # rabo sai pela esquerda (tras)
        over = facing.startswith('Up')
        stamp(px, w, h, tail_l, left - tw + 3, hip - 5 + wag, behind=not over)
    else:
        over = facing.startswith('Up')
        stamp(px, w, h, tail_r, right - 2, hip - 5 + wag, behind=not over)


def process(path):
    name = os.path.basename(path)
    kind = name.replace('Character_', '').replace('.png', '')
    facing = kind.replace('Roll', '').replace('Slash', '')
    im = Image.open(path).convert('RGBA')
    w, h = im.size
    px = im.load()
    for y in range(h):
        for x in range(w):
            p = px[x, y]
            if p[3] and p[:3] in PALETTE:
                px[x, y] = PALETTE[p[:3]]
    report = []
    for f in range(w // 32):
        x0 = f * 32
        # isola o frame numa copia para detectar a cabeca sem interferencia
        info = head_info(px, x0, w, h)
        if info:
            remove_tuft(px, w, h, x0, info)
            info = head_info(px, x0, w, h) or info
            add_tail(px, w, h, x0, info, facing, f)
            add_ears(px, w, h, x0, info, facing)
            report.append('ok')
        else:
            report.append('--')
    im.save(os.path.join(OUT, name.replace('Character_', 'Fox_')))
    return name, report


if __name__ == '__main__':
    for p in sorted(glob.glob(SRC + '/*.png')):
        n, r = process(p)
        print(n.ljust(34), ' '.join(r))
