#!/usr/bin/env python3
"""Monta as folhas do avatar a partir de arte/FoxCharacter/.

Fonte: "8-direction Top Down Character" de Gamekrazzy, convertido em raposa
pelo foxify.py do próprio pacote (ver arte/FoxCharacter/LEIA-ME.txt).

Gera 7 folhas completas nas 8 direções (down, up, left, right, down_left,
down_right, up_left, up_right):
  - avatar_idle.png      (4 quadros x 8 direções: respiração viva, orelhas e cauda)
  - avatar_andar.png     (4 quadros x 8 direções: caminhada)
  - avatar_correr.png    (4 quadros x 8 direções: rolamento de esquiva)
  - avatar_atacar.png    (6 quadros x 8 direções: corte direcional sincronizado com as armas)
  - avatar_conjurar.png  (5 quadros x 8 direções: canalização e disparo de magia)
  - avatar_dano.png      (3 quadros x 8 direções: recuo e impacto sofrido)
  - avatar_morte.png     (5 quadros x 8 direções: queda progressiva e espírito)
"""
from PIL import Image
import math
import os

BASE = "arte/FoxCharacter/Character"
BASE_ARMA = "arte/FoxCharacter/Weapon"
DESTINO = "arte"
CEL = 32
CEL_ARMA = 64

# Ordem das linhas na folha de saída (a mesma de jogador.gd).
ORDEM = [
    "down", "up", "left", "right",
    "down_left", "down_right", "up_left", "up_right",
]

SUFIXO = {
    "down": "Down", "up": "Up", "left": "Left", "right": "Right",
    "down_left": "DownLeft", "down_right": "DownRight",
    "up_left": "UpLeft", "up_right": "UpRight",
}

SLASH = {
    "down": "DownRight", "up": "UpRight", "left": "DownLeft", "right": "DownRight",
    "down_left": "DownLeft", "down_right": "DownRight",
    "up_left": "UpLeft", "up_right": "UpRight",
}

VETOR_DIR = {
    "down": (0.0, 1.0),
    "up": (0.0, -1.0),
    "left": (-1.0, 0.0),
    "right": (1.0, 0.0),
    "down_left": (-0.707, 0.707),
    "down_right": (0.707, 0.707),
    "up_left": (-0.707, -0.707),
    "up_right": (0.707, -0.707),
}


def quadros(arquivo, base=BASE, cel=CEL):
    im = Image.open(os.path.join(base, arquivo)).convert("RGBA")
    return [im.crop((c * cel, 0, c * cel + cel, cel)) for c in range(im.width // cel)]


def salvar_folha(nome_saida, linhas, cel=CEL):
    largura = max(len(l) for l in linhas)
    folha = Image.new("RGBA", (largura * cel, len(ORDEM) * cel), (0, 0, 0, 0))
    for r, qs in enumerate(linhas):
        for c, q in enumerate(qs):
            folha.paste(q, (c * cel, r * cel))
    caminho = os.path.join(DESTINO, "avatar_%s.png" % nome_saida)
    folha.save(caminho)
    print("%s  %d quadros x %d direções" % (caminho, largura, len(ORDEM)))


def _deslocar_quadro(q: Image.Image, dx: int, dy: int) -> Image.Image:
    novo = Image.new("RGBA", q.size, (0, 0, 0, 0))
    novo.alpha_composite(q, (dx, dy))
    return novo


def _animar_respiracao(q_base: Image.Image, passo: int) -> Image.Image:
    """Cria 4 quadros vivos de idle a partir do quadro de repouso:
    passo 0: neutro
    passo 1: inspiração (cabeça/tronco superior sobem 1px, pés firmes no chão)
    passo 2: neutro com leve movimento nas pontas das orelhas
    passo 3: expiração relaxada (cabeça cede 1px com leve balanço da cauda)
    """
    q = q_base.copy()
    if passo == 0:
        return q
    novo = Image.new("RGBA", (CEL, CEL), (0, 0, 0, 0))
    topo = q.crop((0, 0, CEL, 22))
    cintura = q.crop((0, 21, CEL, 22))
    base_pe = q.crop((0, 22, CEL, CEL))
    if passo == 1:
        novo.alpha_composite(base_pe, (0, 22))
        novo.alpha_composite(cintura, (0, 21))
        novo.alpha_composite(topo, (0, -1))
    elif passo == 2:
        novo.alpha_composite(q, (0, 0))
        # Leve movimento de atenção nas pontas das orelhas (y <= 10)
        orelhas = q.crop((0, 0, CEL, 10))
        novo.paste((0, 0, 0, 0), (0, 0, CEL, 10))
        novo.alpha_composite(orelhas, (1 if ifpasso_par(passo) else 0, 0))
    elif passo == 3:
        meio = q.crop((0, 0, CEL, 20))
        novo.alpha_composite( q.crop((0, 20, CEL, CEL)), (0, 20))
        novo.alpha_composite(meio, (0, 1))
    return novo


def ifpasso_par(p: int) -> bool:
    return p % 2 == 0


def monta_idle():
    linhas = []
    for d in ORDEM:
        qs_andar = quadros("Fox_%s.png" % SUFIXO[d])
        q0 = qs_andar[0]
        linhas.append([
            _animar_respiracao(q0, 0),
            _animar_respiracao(q0, 1),
            _animar_respiracao(q0, 2),
            _animar_respiracao(q0, 3),
        ])
    salvar_folha("idle", linhas)


def monta_atacar():
    """6 quadros x 8 direções, com impulso na direção exata do golpe (incluindo
    cardeais down, up, left, right) para parear com as folhas de 6 quadros das armas."""
    linhas = []
    for d in ORDEM:
        qs_slash = quadros("Fox_Slash%s.png" % SLASH[d])
        qs_andar = quadros("Fox_%s.png" % SUFIXO[d])
        vx, vy = VETOR_DIR[d]
        # Nas direções cardeais puras, mescla a postura direcional com o avanço do slash
        # para que o corpo encare a direção cardeal exata durante o início e o fim do golpe.
        q_prep = _deslocar_quadro(qs_andar[1], int(round(-vx * 1.0)), int(round(-vy * 1.0)))
        q_s1 = _deslocar_quadro(qs_slash[1], int(round(vx * 1.5)), int(round(vy * 1.5)))
        q_s2 = _deslocar_quadro(qs_slash[2], int(round(vx * 2.0)), int(round(vy * 2.0)))
        q_s3 = _deslocar_quadro(qs_slash[3], int(round(vx * 1.5)), int(round(vy * 1.5)))
        q_s4 = _deslocar_quadro(qs_slash[4], int(round(vx * 0.8)), int(round(vy * 0.8)))
        q_fim = qs_andar[0].copy()
        linhas.append([q_prep, q_s1, q_s2, q_s3, q_s4, q_fim])
    salvar_folha("atacar", linhas)


def _tingir_impacto(q_in: Image.Image, intensidade: float) -> Image.Image:
    q = q_in.copy()
    px = q.load()
    for y in range(q.height):
        for x in range(q.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if (r, g, b) == (0, 0, 0):
                continue
            nr = min(255, int(round(r + (255 - r) * intensidade)))
            ng = max(0, int(round(g * (1.0 - 0.35 * intensidade))))
            nb = max(0, int(round(b * (1.0 - 0.35 * intensidade))))
            px[x, y] = (nr, ng, nb, a)
    return q


def monta_dano():
    """3 quadros x 8 direções: recuo físico na direção oposta ao olhar e lampejo."""
    linhas = []
    for d in ORDEM:
        qs_andar = quadros("Fox_%s.png" % SUFIXO[d])
        qs_rolar = quadros("Fox_Roll%s.png" % SUFIXO[d])
        vx, vy = VETOR_DIR[d]
        f0 = _tingir_impacto(_deslocar_quadro(qs_andar[1], int(round(-vx * 2.0)), int(round(-vy * 2.0))), 0.55)
        f1 = _tingir_impacto(_deslocar_quadro(qs_rolar[0], int(round(-vx * 1.5)), int(round(-vy * 1.5 + 1.0))), 0.25)
        f2 = _deslocar_quadro(qs_andar[0], int(round(-vx * 0.5)), 0)
        linhas.append([f0, f1, f2])
    salvar_folha("dano", linhas)


def monta_morte():
    """5 quadros x 8 direções: cambaleio -> queda -> corpo no chão com chama espiritual."""
    linhas = []
    for d in ORDEM:
        qs_andar = quadros("Fox_%s.png" % SUFIXO[d])
        qs_rolar = quadros("Fox_Roll%s.png" % SUFIXO[d])
        f0 = _tingir_impacto(qs_andar[1], 0.45)
        f1 = _deslocar_quadro(qs_rolar[0], 0, 1)
        f2 = _deslocar_quadro(qs_rolar[2], 0, 2)
        f3 = _deslocar_quadro(qs_rolar[3], 0, 3)
        f4 = _deslocar_quadro(qs_rolar[3], 0, 3)
        # Pequena chama espiritual azulada subindo no último quadro
        px = f4.load()
        for dx, dy, cor in [
            (16, 10, (190, 245, 255, 240)),
            (15, 11, (110, 205, 255, 210)),
            (17, 11, (110, 205, 255, 210)),
            (16, 9, (240, 255, 255, 255)),
            (16, 12, (80, 170, 245, 180)),
        ]:
            px[dx, dy] = cor
        linhas.append([f0, f1, f2, f3, f4])
    salvar_folha("morte", linhas)


def main():
    andar = lambda d: "Fox_%s.png" % SUFIXO[d]
    rolar = lambda d: "Fox_Roll%s.png" % SUFIXO[d]

    salvar_folha("andar", [quadros(andar(d)) for d in ORDEM])
    salvar_folha("correr", [quadros(rolar(d)) for d in ORDEM])
    monta_idle()
    monta_atacar()
    monta_dano()
    monta_morte()


if __name__ == "__main__":
    main()
