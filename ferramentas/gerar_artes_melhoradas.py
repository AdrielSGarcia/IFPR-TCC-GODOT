#!/usr/bin/env python3
"""Monta e harmoniza os recursos de pixel art do projeto em resolução nativa 1:1
(sem redimensionamento não-inteiro que serrilha contornos e sem tarjas retas):

1. Top-down_Tileset_32x32.png — árvores (22,0), (18,0) e (14,0) e decorações
   (26,0), (28,0), (30,0), (26,2), (28,2), (30,2), (26,4), (28,4) e (30,4)
   em pixel art 1:1 limpa, 0 pixels cortados nas bordas (touch=0,0,0,0) e sem
   costuras internas de contorno nas copas.
2. Cinco Inimigos Regulares com 8 Linhas de Animação (288x384, células 48x48):
   - arte/inimigo_goblin.png
   - arte/inimigo_lobo.png
   - arte/inimigo_slime.png
   - arte/inimigo_javali.png (em 1:1 nativo sem distorção de escala 32->38)
   - arte/inimigo_vespa.png
   Linhas 0..7: frente, lado, costas, morte, ataque_frente, ataque_lado, ataque_costas, idle.
3. Quatro Bosses Finais em 8 Direções (17 linhas x 6 colunas de 96x96 = 576x1632):
   - arte/inimigo_chefe.png         (Samurai Rubro — Ninja Adventure CC0)
   - arte/inimigo_chefe_magma.png   (Titã de Magma — CraftPix Slime3)
   - arte/inimigo_chefe_abissal.png (Devorador Abissal — CraftPix Slime2)
   - arte/inimigo_chefe_campeao.png (Campeão Sombrio — CraftPix Swordsman_lvl3)
4. arte/armas_icones.png, arte/arma_<tipo>.png (6 quadros x 8 direções, 384x512,
   com rastros de movimento pixel-art embutidos) e folhas de magias elementais
   (arte/fx_magia_{fogo,gelo,arcano,raio}.png).
"""
import colorsys
import math
import os
import shutil
from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCRATCH = "/home/AdrielSG/.gemini/antigravity/brain/c7223e78-9795-4e4e-883f-c464679863f3/scratch"

# Paleta original exata de Top-down_Tileset_32x32.png (SnowHex)
CONTORNO = (16, 20, 31, 255)
VERDES = [
    (25, 51, 45, 255),
    (37, 86, 46, 255),
    (70, 130, 50, 255),
    (117, 167, 67, 255),
    (168, 202, 88, 255),
]
MADEIRAS = [
    (16, 20, 31, 255),
    (52, 28, 39, 255),
    (96, 44, 44, 255),
    (132, 74, 54, 255),
    (172, 114, 78, 255),
]
PEDRAS = [
    (32, 46, 55, 255),
    (57, 74, 80, 255),
    (87, 114, 119, 255),
    (129, 151, 150, 255),
    (168, 181, 178, 255),
]


def _limpar_sombra_rc(im_in: Image.Image) -> Image.Image:
    """Remove a sombra cinza oval semitransparente/opaca que fica sob os objetos
    de rc_objects.png, preservando 100% do contorno escuro (16,20,31) e do objeto."""
    im = im_in.copy().convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a < 200:
                px[x, y] = (0, 0, 0, 0)
            elif abs(r - 117) <= 8 and abs(g - 117) <= 8 and abs(b - 126) <= 10:
                px[x, y] = (0, 0, 0, 0)
    return im


def _remapear_vegetacao_1a1(im_in: Image.Image) -> Image.Image:
    """Harmoniza um sprite 1:1 para a paleta exata de verdes e madeiras do
    Top-down_Tileset_32x32.png sem alterar sua resolução nativa."""
    im = _limpar_sombra_rc(im_in)
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            if r < 28 and g < 32 and b < 42:
                px[x, y] = CONTORNO
                continue
            h, s, v = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            graus = h * 360.0
            if 65.0 <= graus <= 170.0 and s > 0.20:
                if v < 0.30:
                    px[x, y] = VERDES[0]
                elif v < 0.45:
                    px[x, y] = VERDES[1]
                elif v < 0.60:
                    px[x, y] = VERDES[2]
                elif v < 0.74:
                    px[x, y] = VERDES[3]
                else:
                    px[x, y] = VERDES[4]
            else:
                if v < 0.25:
                    px[x, y] = MADEIRAS[1]
                elif v < 0.44:
                    px[x, y] = MADEIRAS[2]
                elif v < 0.62:
                    px[x, y] = MADEIRAS[3]
                else:
                    px[x, y] = MADEIRAS[4]
    return im


def _unificar_contorno_copa(im_copa: Image.Image) -> Image.Image:
    """Fundir múltiplos tufos de folhagem numa única copa coesa:
    1) Substitui pixels de CONTORNO internos (que não tocam transparência) por
       sombra foliar natural (VERDES[0] ou VERDES[1]), eliminando costuras pretas.
    2) Garante margem de 1px limpa nas bordas da célula 64x96 e aplica contorno
       externo contínuo 1px nos pixels que tocam o fundo transparente."""
    im = im_copa.copy()
    w, h = im.size
    px = im.load()

    # Limpa a borda externa de 1px para garantir touch=(0,0,0,0)
    for x in range(w):
        px[x, 0] = (0, 0, 0, 0)
        px[x, h - 1] = (0, 0, 0, 0)
    for y in range(h):
        px[0, y] = (0, 0, 0, 0)
        px[w - 1, y] = (0, 0, 0, 0)

    # Converte contornos antigos em folha escura para recriar apenas a silhueta externa real
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if px[x, y] == CONTORNO:
                px[x, y] = VERDES[0] if y > 28 else VERDES[1]

    # Aplica contorno 1px apenas nos pixels da borda da silhueta foliar
    borda = []
    for y in range(1, h - 1):
        for x in range(1, w - 1):
            if px[x, y][3] == 0:
                continue
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                if px[x + dx, y + dy][3] == 0:
                    borda.append((x, y))
                    break
    for bx, by in borda:
        px[bx, by] = CONTORNO
    return im


def atualizar_vegetacao():
    orig_path = os.path.join(SCRATCH, "orig_tileset.png")
    destino = os.path.join(RAIZ, "Top-down_Tileset_32x32.png")
    im = Image.open(orig_path).convert("RGBA")
    px = im.load()

    # 1. Remove a sombra semitransparente (a < 200) embutida na árvore (22,0)
    #    e nos 4 objetos originais (26,0), (28,0), (30,0), (28,2).
    for x in range(352, 512):
        for y in range(0, 96):
            if px[x, y][3] < 200:
                px[x, y] = (0, 0, 0, 0)

    # Suaviza os pixels de quina inferior da grama da pedra original (28,0)
    for gx, gy in [(448 + 3, 26), (448 + 4, 26), (448 + 28, 26), (448 + 27, 26),
                   (448 + 3, 25), (448 + 28, 25)]:
        px[gx, gy] = (0, 0, 0, 0)
    for gx, gy in [(448 + 4, 25), (448 + 5, 26), (448 + 27, 25), (448 + 26, 26)]:
        if px[gx, gy][3] > 0:
            px[gx, gy] = CONTORNO

    rc = Image.open(os.path.join(SCRATCH, "itch_assets/rc_objects.png")).convert("RGBA")
    na_nat = Image.open(os.path.join(SCRATCH, "itch_assets/na_nature.png")).convert("RGBA")

    arvore_orig = im.crop((352, 0, 416, 96))
    copa_orig = arvore_orig.crop((0, 0, 64, 58))
    tronco_orig = arvore_orig.crop((14, 50, 50, 78))

    def _apenas_copa_verde(im_arvore: Image.Image, y_fim: int) -> Image.Image:
        copa = im_arvore.crop((0, 0, im_arvore.width, y_fim)).copy()
        px_c = copa.load()
        for yy in range(copa.height):
            for xx in range(copa.width):
                cor = px_c[xx, yy]
                if cor[3] == 0:
                    continue
                if cor in MADEIRAS[1:]:
                    px_c[xx, yy] = (0, 0, 0, 0)
        for yy in range(copa.height - 8, copa.height):
            for xx in range(copa.width):
                if px_c[xx, yy] == CONTORNO:
                    tem_verde = False
                    for ddx, ddy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                        nx, ny = xx + ddx, yy + ddy
                        if 0 <= nx < copa.width and 0 <= ny < copa.height and px_c[nx, ny] in VERDES:
                            tem_verde = True
                            break
                    if not tem_verde:
                        px_c[xx, yy] = (0, 0, 0, 0)
        return copa

    # 2. Árvore (18, 0) [x=288..352, y=0..96]: Carvalho Frondoso de Copa Unificada (sem costuras e sem tocar borda)
    cel_arv1 = Image.new("RGBA", (64, 96), (0, 0, 0, 0))
    rc_tree = _remapear_vegetacao_1a1(rc.crop((0, 80, 48, 144)))
    rc_copa = _apenas_copa_verde(rc_tree, 45)
    copa_unificada_1 = Image.new("RGBA", (64, 62), (0, 0, 0, 0))
    copa_unificada_1.alpha_composite(copa_orig, (0, 4))
    copa_unificada_1.alpha_composite(rc_copa, (8, 2))
    copa_unificada_1 = _unificar_contorno_copa(copa_unificada_1)
    cel_arv1.alpha_composite(tronco_orig, (14, 50))
    cel_arv1.alpha_composite(copa_unificada_1, (0, 0))
    im.paste(cel_arv1, (18 * 16, 0))

    # 3. Árvore (14, 0) [x=224..288, y=0..96]: Pinheiro / Cipreste Silvestre de Copa Unificada
    cel_arv2 = Image.new("RGBA", (64, 96), (0, 0, 0, 0))
    rc_cipreste = _apenas_copa_verde(_remapear_vegetacao_1a1(rc.crop((128, 96, 160, 140))), 38)
    copa_unificada_2 = Image.new("RGBA", (64, 62), (0, 0, 0, 0))
    copa_unificada_2.alpha_composite(rc_copa, (3, 14))
    copa_unificada_2.alpha_composite(rc_copa, (13, 14))
    copa_unificada_2.alpha_composite(rc_copa, (8, 6))
    copa_unificada_2.alpha_composite(rc_cipreste, (16, 2))
    copa_unificada_2 = _unificar_contorno_copa(copa_unificada_2)
    cel_arv2.alpha_composite(tronco_orig, (14, 50))
    cel_arv2.alpha_composite(copa_unificada_2, (0, 0))
    im.paste(cel_arv2, (14 * 16, 0))

    # 4. Decoração (26, 2): Toco com raízes 1:1 de SnowHex (rc_objects 160,112..192,144)
    cel_toco = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    stump = _remapear_vegetacao_1a1(rc.crop((160, 112, 192, 144)))
    cel_toco.alpha_composite(stump, (0, 1))
    im.paste(cel_toco, (26 * 16, 2 * 16))

    # 5. Decoração (30, 2): Aglomerado de Rochas Musgosas 1:1 (substitui o cilindro reto antigo)
    rocha_base = im.crop((28 * 16, 2 * 16, 28 * 16 + 32, 2 * 16 + 32)).copy()
    rocha_musgo = im.crop((28 * 16, 0, 28 * 16 + 32, 32)).copy()
    cel_rocha = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    cel_rocha.alpha_composite(rocha_base.crop((3, 4, 29, 27)), (1, 2))
    cel_rocha.alpha_composite(rocha_musgo.crop((3, 4, 29, 27)), (5, 5))
    px_cr = cel_rocha.load()
    # Unifica contornos internos onde a rocha da frente sobrepõe a de trás
    for y in range(2, 30):
        for x in range(2, 30):
            if px_cr[x, y] == CONTORNO:
                tem_transp = any(px_cr[x + dx, y + dy][3] == 0 for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)])
                if not tem_transp and y > 10:
                    px_cr[x, y] = PEDRAS[1] if y > 18 else PEDRAS[2]
    im.paste(cel_rocha, (30 * 16, 2 * 16))

    # 6. Decoração (26, 4): Arbusto Silvestre Florido 1:1 (100% autocontido, touch=0,0,0,0)
    arbusto_base = im.crop((30 * 16, 0, 30 * 16 + 32, 32)).copy()
    cel_arbusto = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    cel_arbusto.alpha_composite(arbusto_base.crop((2, 6, 30, 27)), (2, 6))
    cel_arbusto.alpha_composite(arbusto_base.crop((5, 6, 27, 22)), (5, 3))
    cel_arbusto = _unificar_contorno_copa(cel_arbusto)
    px_ab = cel_arbusto.load()
    for fx, fy, cor_centro, cor_petala in [
        (10, 11, (255, 238, 130, 255), (242, 108, 138, 255)),
        (20, 10, (255, 238, 130, 255), (242, 108, 138, 255)),
        (15, 16, (255, 245, 160, 255), (125, 206, 255, 255)),
        (9, 19, (255, 238, 130, 255), (242, 108, 138, 255)),
        (21, 18, (255, 238, 130, 255), (242, 108, 138, 255)),
    ]:
        px_ab[fx, fy] = cor_centro
        for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            if px_ab[fx + dx, fy + dy] != CONTORNO:
                px_ab[fx + dx, fy + dy] = cor_petala
    im.paste(cel_arbusto, (26 * 16, 4 * 16))

    # 7. Decoração (28, 4): Monólito / Obelisco Rúnico Antigo 1:1 (silhueta vertical distinta)
    cel_runa = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    # Base musgosa da pedra (28,0) + pilar de pedra talhada erguido no centro
    cel_runa.alpha_composite(rocha_musgo.crop((4, 14, 28, 27)), (4, 15))
    px_r = cel_runa.load()
    for y in range(4, 25):
        meia_larg = 4 if y < 7 else (5 if y < 10 else 6)
        for x in range(16 - meia_larg, 16 + meia_larg):
            if y == 4 or x == 16 - meia_larg or x == 16 + meia_larg - 1:
                px_r[x, y] = CONTORNO
            elif y == 5 or x == 16 - meia_larg + 1:
                px_r[x, y] = PEDRAS[4] if y < 12 else PEDRAS[3]
            elif x >= 16 + meia_larg - 2 or y > 21:
                px_r[x, y] = PEDRAS[1]
            else:
                px_r[x, y] = PEDRAS[2] if (x + y) % 5 != 0 else PEDRAS[3]
    # Topo chanfrado do obelisco
    px_r[12, 4] = (0, 0, 0, 0)
    px_r[19, 4] = (0, 0, 0, 0)
    px_r[12, 5] = CONTORNO
    px_r[19, 5] = CONTORNO
    # Glifo rúnico luminoso cravado na face do obelisco
    for rx, ry in [
        (15, 8), (16, 8),
        (14, 9), (17, 9),
        (15, 10), (16, 10),
        (15, 11), (16, 11), (13, 11), (18, 11),
        (15, 12), (16, 12),
        (14, 13), (17, 13),
        (15, 14), (16, 14),
        (15, 15), (16, 15),
    ]:
        px_r[rx, ry] = (92, 228, 255, 255)
    for rx, ry in [(15, 9), (16, 9), (15, 11), (16, 11), (15, 13), (16, 13)]:
        px_r[rx, ry] = (220, 254, 255, 255)
    im.paste(cel_runa, (28 * 16, 4 * 16))

    # 8. Decoração (30, 4): Rocha de Cristal 1:1 (na_nature 112,256..144,288 — 100% autocontida)
    cel_cristal = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    ore_rock = na_nat.crop((112, 256, 144, 288)).convert("RGBA")
    px_o = ore_rock.load()
    for y in range(32):
        for x in range(32):
            r, g, b, a = px_o[x, y]
            if a < 200:
                px_o[x, y] = (0, 0, 0, 0)
                continue
            if r < 30 and g < 30 and b < 38:
                px_o[x, y] = CONTORNO
            elif b > r + 12 or r > g + 35:
                px_o[x, y] = (r, g, b, 255)
            else:
                v = max(r, g, b) / 255.0
                idx = min(4, max(0, int(round((v - 0.25) / 0.55 * 4.0))))
                px_o[x, y] = PEDRAS[idx]
    cel_cristal.alpha_composite(ore_rock, (0, 0))
    im.paste(cel_cristal, (30 * 16, 4 * 16))

    im.save(destino)
    print("  [OK] Top-down_Tileset_32x32.png atualizado em resolução 1:1 limpa (0 cortes de borda).")

    # Mantém o tile (4, 2) em arte/terreno.png como grama natural contínua
    caminho_terreno = os.path.join(RAIZ, "arte", "terreno.png")
    im_t = Image.open(caminho_terreno).convert("RGBA")
    grama_base = im_t.crop((24 * 16, 4 * 16, 25 * 16, 5 * 16))
    im_t.paste(grama_base, (4 * 16, 2 * 16))
    im_t.save(caminho_terreno)


# ====================================================================
# 2. INIMIGOS REGULARES COM 8 LINHAS DE ANIMAÇÃO (288x384, células 48x48)
# ====================================================================
# Linhas:
#   0: frente        (caminhada para baixo)
#   1: lado          (caminhada lateral — esquerda por padrão; flip_h para direita)
#   2: costas        (caminhada para cima)
#   3: morte         (6 quadros)
#   4: ataque        (ataque para baixo / frente)
#   5: ataque_lado   (ataque lateral)
#   6: ataque_costas (ataque para cima / costas)
#   7: idle          (respiração/flutuação de alerta em repouso, 6 quadros)

def _gerar_idle_respirando(linha_frente: Image.Image, flutuante: bool = False) -> Image.Image:
    """Gera uma faixa de 6 quadros (288x48) de animação idle viva em repouso."""
    if flutuante:
        return linha_frente.copy()
    faixa = Image.new("RGBA", (288, 48), (0, 0, 0, 0))
    q0 = linha_frente.crop((0, 0, 48, 48))
    q3 = linha_frente.crop((3 * 48, 0, 4 * 48, 48))
    for col in range(6):
        base = q0 if col in (0, 1, 2, 5) else q3
        cel = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        if col in (0, 3):
            cel.alpha_composite(base, (0, 0))
        elif col in (1, 2):
            # Inspiração: metade superior do tronco/cabeça sobe 1px mantendo a cintura e os pés contínuos
            topo = base.crop((0, 0, 48, 31))
            cintura = base.crop((0, 30, 48, 31))
            pes = base.crop((0, 31, 48, 48))
            cel.alpha_composite(pes, (0, 31))
            cel.alpha_composite(cintura, (0, 30))
            cel.alpha_composite(topo, (0, -1))
        else:
            # Expiração: leve relaxamento do torso sem fresta horizontal
            topo = base.crop((0, 0, 48, 30))
            pes = base.crop((0, 30, 48, 48))
            cel.alpha_composite(pes, (0, 30))
            cel.alpha_composite(topo, (0, 1))
        faixa.paste(cel, (col * 48, 0))
    return faixa


def _gerar_ataque_vespa(faixa_voo: Image.Image, direcao: str) -> Image.Image:
    """Cria uma faixa de 6 quadros (288x48) de investida de ferrão para a vespa
    na direção especificada ('frente', 'lado', 'costas')."""
    faixa = Image.new("RGBA", (288, 48), (0, 0, 0, 0))
    desloc = {
        "frente": [(0, -2), (0, -3), (0, 5), (0, 4), (0, 1), (0, 0)],
        "lado":   [(2, -1), (3, -1), (-6, 1), (-4, 1), (-1, 0), (0, 0)],
        "costas": [(0, 2), (0, 3), (0, -5), (0, -4), (0, -1), (0, 0)],
    }[direcao]
    for col in range(6):
        q = faixa_voo.crop((col * 48, 0, (col + 1) * 48, 48))
        cel = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
        dx, dy = desloc[col]
        cel.alpha_composite(q, (dx, dy))
        if col in (2, 3):
            px = cel.load()
            # Ferrão/rastro venenoso verde-limão e âmbar no ápice da ferroada
            if direcao == "frente":
                pts = [(24, 36), (24, 37), (24, 38), (23, 36), (25, 36)]
            elif direcao == "lado":
                pts = [(11, 29), (10, 29), (9, 29), (11, 28), (11, 30)]
            else:
                pts = [(24, 16), (24, 15), (24, 14), (23, 16), (25, 16)]
            for i_pt, (px_x, px_y) in enumerate(pts):
                if 0 <= px_x < 48 and 0 <= px_y < 48:
                    px[px_x, px_y] = (210, 255, 95, 255) if i_pt < 3 else (75, 195, 45, 255)
        faixa.paste(cel, (col * 48, 0))
    return faixa


def gerar_inimigos_regulares():
    pasta_td = os.path.join(RAIZ, "Sprites", "free-field-enemies-pixel-art-for-tower-defense")

    # 1. Goblin (pasta 2), Lobo (pasta 3) e Slime (pasta 1) — todos em 48x48 1:1 nativo!
    configs_td = [
        ("inimigo_goblin.png", "2", "Attack"),
        ("inimigo_lobo.png",   "3", "Attack"),
        ("inimigo_slime.png",  "1", "Special"),
    ]
    for nome_arq, subpasta, sufixo_atk in configs_td:
        p_sub = os.path.join(pasta_td, subpasta)
        d_walk = Image.open(os.path.join(p_sub, "D_Walk.png")).convert("RGBA")
        s_walk = Image.open(os.path.join(p_sub, "S_Walk.png")).convert("RGBA")
        u_walk = Image.open(os.path.join(p_sub, "U_Walk.png")).convert("RGBA")
        d_death = Image.open(os.path.join(p_sub, "D_Death.png")).convert("RGBA")
        d_atk = Image.open(os.path.join(p_sub, f"D_{sufixo_atk}.png")).convert("RGBA")
        s_atk = Image.open(os.path.join(p_sub, f"S_{sufixo_atk}.png")).convert("RGBA")
        u_atk = Image.open(os.path.join(p_sub, f"U_{sufixo_atk}.png")).convert("RGBA")
        caminho_walk2 = os.path.join(p_sub, "D_Walk2.png")
        if os.path.exists(caminho_walk2):
            idle_row = Image.open(caminho_walk2).convert("RGBA")
        else:
            idle_row = _gerar_idle_respirando(d_walk, flutuante=False)

        folha = Image.new("RGBA", (288, 48 * 8), (0, 0, 0, 0))
        for r_idx, faixa in enumerate([d_walk, s_walk, u_walk, d_death, d_atk, s_atk, u_atk, idle_row]):
            folha.paste(faixa, (0, r_idx * 48))
        folha.save(os.path.join(RAIZ, "arte", nome_arq))
        print(f"  [OK] arte/{nome_arq} atualizado (8 linhas x 6 quadros 48x48 1:1).")

    # 2. Vespa (pasta 4) — voo em 3 direções + morte + ferroada direcional em 3 direções + voo pairado
    p_vespa = os.path.join(pasta_td, "4")
    v_d = Image.open(os.path.join(p_vespa, "D_Walk.png")).convert("RGBA")
    v_s = Image.open(os.path.join(p_vespa, "S_Walk.png")).convert("RGBA")
    v_u = Image.open(os.path.join(p_vespa, "U_Walk.png")).convert("RGBA")
    v_death = Image.open(os.path.join(p_vespa, "D_Death.png")).convert("RGBA")
    folha_vespa = Image.new("RGBA", (288, 48 * 8), (0, 0, 0, 0))
    linhas_vespa = [
        v_d,
        v_s,
        v_u,
        v_death,
        _gerar_ataque_vespa(v_d, "frente"),
        _gerar_ataque_vespa(v_s, "lado"),
        _gerar_ataque_vespa(v_u, "costas"),
        _gerar_idle_respirando(v_d, flutuante=True),
    ]
    for r_idx, faixa in enumerate(linhas_vespa):
        folha_vespa.paste(faixa, (0, r_idx * 48))
    folha_vespa.save(os.path.join(RAIZ, "arte", "inimigo_vespa.png"))
    print("  [OK] arte/inimigo_vespa.png atualizado (8 linhas x 6 quadros 48x48 1:1).")

    # 3. Javali (CraftPix Boar 32x32 em 1:1 nativo centralizado em 48x48, sem distorção 32->38!)
    pasta_boar = os.path.join(
        RAIZ, "Sprites",
        "craftpix-net-789196-free-top-down-hunt-animals-pixel-sprite-pack",
        "PNG", "Without_shadow", "Boar"
    )
    b_walk = Image.open(os.path.join(pasta_boar, "Boar_Walk.png")).convert("RGBA")
    b_atk = Image.open(os.path.join(pasta_boar, "Boar_Attack.png")).convert("RGBA")
    b_death = Image.open(os.path.join(pasta_boar, "Boar_Death.png")).convert("RGBA")
    b_idle = Image.open(os.path.join(pasta_boar, "Boar_Idle.png")).convert("RGBA")

    def _montar_faixa_boar(img_src: Image.Image, row_src: int, n_cols_src: int,
                           impulso_dir=(0, 0)) -> Image.Image:
        faixa = Image.new("RGBA", (288, 48), (0, 0, 0, 0))
        for col in range(6):
            c_src = min(n_cols_src - 1, (col * n_cols_src) // 6)
            q = img_src.crop((c_src * 32, row_src * 32, (c_src + 1) * 32, (row_src + 1) * 32))
            cel = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
            fator_imp = 1 if col in (2, 3) else 0
            ox = 8 + impulso_dir[0] * fator_imp
            oy = 12 + impulso_dir[1] * fator_imp
            cel.alpha_composite(q, (ox, oy))
            faixa.paste(cel, (col * 48, 0))
        return faixa

    # Em Boar_*.png: row 0 = down (frente), row 1 = up (costas), row 2 = left (lado)
    folha_javali = Image.new("RGBA", (288, 48 * 8), (0, 0, 0, 0))
    linhas_javali = [
        _montar_faixa_boar(b_walk, 0, 6),                      # 0: frente
        _montar_faixa_boar(b_walk, 2, 6),                      # 1: lado
        _montar_faixa_boar(b_walk, 1, 6),                      # 2: costas
        _montar_faixa_boar(b_death, 0, 6),                     # 3: morte
        _montar_faixa_boar(b_atk, 0, 5, impulso_dir=(0, 3)),   # 4: ataque_frente
        _montar_faixa_boar(b_atk, 2, 5, impulso_dir=(-3, 0)),  # 5: ataque_lado
        _montar_faixa_boar(b_atk, 1, 5, impulso_dir=(0, -3)),  # 6: ataque_costas
        _montar_faixa_boar(b_idle, 0, 4),                      # 7: idle
    ]
    for r_idx, faixa in enumerate(linhas_javali):
        folha_javali.paste(faixa, (0, r_idx * 48))
    folha_javali.save(os.path.join(RAIZ, "arte", "inimigo_javali.png"))
    print("  [OK] arte/inimigo_javali.png atualizado em 1:1 nativo (8 linhas x 6 quadros 48x48).")


## ====================================================================
# 3. QUATRO BOSSES FINAIS EM 8 DIREÇÕES (25 linhas x 6 quadros de 96x96)
#    Linhas 0..7:   andar_*  (8 direções)
#    Linhas 8..15:  ataque_* (8 direções, com bote direcional e rastro)
#    Linha  16:     morte
#    Linhas 17..24: idle_*   (8 direções, respiração/flutuação em repouso)
# ====================================================================
ANGULOS_8 = [90.0, -90.0, 180.0, 0.0, 135.0, 45.0, -135.0, -45.0]


def _tingir_rastro(quadro: Image.Image, cor_rastro, fator_alfa: float = 0.42) -> Image.Image:
    """Cria uma silhueta translúcida na cor elemental do Boss para servir de rastro
    de movimento (afterimage) na direção exata do bote em 8 direções."""
    out = Image.new("RGBA", quadro.size, (0, 0, 0, 0))
    px_in = quadro.load()
    px_out = out.load()
    w, h = quadro.size
    cr, cg, cb = cor_rastro[0], cor_rastro[1], cor_rastro[2]
    for y in range(h):
        for x in range(w):
            r, g, b, a = px_in[x, y]
            if a > 0:
                na = int(a * fator_alfa)
                px_out[x, y] = (
                    min(255, int(r * 0.35 + cr * 0.65)),
                    min(255, int(g * 0.35 + cg * 0.65)),
                    min(255, int(b * 0.35 + cb * 0.65)),
                    na,
                )
    return out


def _colar_rgba(destino: Image.Image, origem: Image.Image, ox: int, oy: int):
    """Cola `origem` sobre `destino` com alpha_composite garantindo que nenhum pixel
    visível (getbbox) ultrapasse ou seja cortado pela borda do quadro 96x96."""
    bbox = origem.getbbox()
    if bbox is None:
        return
    bx0, by0, bx1, by1 = bbox
    dw, dh = destino.size
    if (bx1 - bx0) <= dw - 2:
        if ox + bx0 < 1:
            ox = 1 - bx0
        elif ox + bx1 > dw - 1:
            ox = (dw - 1) - bx1
    if (by1 - by0) <= dh - 2:
        if oy + by0 < 1:
            oy = 1 - by0
        elif oy + by1 > dh - 1:
            oy = (dh - 1) - by1
    sw, sh = origem.size
    x0_d = max(0, ox)
    y0_d = max(0, oy)
    x1_d = min(dw, ox + sw)
    y1_d = min(dh, oy + sh)
    if x1_d <= x0_d or y1_d <= y0_d:
        return
    recorte = origem.crop((x0_d - ox, y0_d - oy, x1_d - ox, y1_d - oy))
    destino.alpha_composite(recorte, (x0_d, y0_d))


def _recortar_quadro(im: Image.Image, col_idx: int, lin_idx: int,
                     tam_orig: int, escala_corpo: int) -> Image.Image:
    q = im.crop((col_idx * tam_orig, lin_idx * tam_orig,
                 (col_idx + 1) * tam_orig, (lin_idx + 1) * tam_orig))
    if escala_corpo > 1:
        q = q.resize((tam_orig * escala_corpo, tam_orig * escala_corpo), Image.NEAREST)
    return q


def _gerar_boss_craftpix_8dir(walk_path: str, atk_path: str, death_path: str, idle_path: str,
                              mapa_linhas_orig: dict, cor_rastro,
                              nome_saida: str, recolorir_fn=None, escala_corpo: int = 2,
                              indices_walk=None, indices_atk=None,
                              indices_death=None, indices_idle=None,
                              flutuante: bool = False):
    walk_im = Image.open(walk_path).convert("RGBA")
    atk_im = Image.open(atk_path).convert("RGBA")
    death_im = Image.open(death_path).convert("RGBA")
    idle_im = Image.open(idle_path).convert("RGBA")

    if recolorir_fn is not None:
        walk_im = recolorir_fn(walk_im)
        atk_im = recolorir_fn(atk_im)
        death_im = recolorir_fn(death_im)
        idle_im = recolorir_fn(idle_im)

    tam_orig = walk_im.height // 4
    n_walk = walk_im.width // tam_orig
    n_atk = atk_im.width // tam_orig
    n_death = death_im.width // tam_orig
    n_idle = idle_im.width // tam_orig
    tam_final = tam_orig * escala_corpo

    if indices_walk is None:
        indices_walk = [min(n_walk - 1, (c * n_walk) // 6) for c in range(6)]
    if indices_atk is None:
        indices_atk = [min(n_atk - 1, int(round(c * (n_atk - 1) / 5.0))) for c in range(6)]
    if indices_death is None:
        indices_death = [min(n_death - 1, int(round(c * (n_death - 1) / 5.0))) for c in range(6)]
    if indices_idle is None:
        indices_idle = [min(n_idle - 1, (c * n_idle) // 6) for c in range(6)]

    lado = 96
    folha = Image.new("RGBA", (lado * 6, lado * 25), (0, 0, 0, 0))

    # Mapeamento de 8 direções sem rotação destrutiva: mantém a arte pixel-art 100%
    # nítida e usa deslocamento vetorial + rastro direcional nas diagonais.
    fonte_dir = [
        ("down",  0,  0),   # 0: down (frente)
        ("up",    0,  0),   # 1: up (costas)
        ("left",  0,  0),   # 2: left (esquerda)
        ("right", 0,  0),   # 3: right (direita)
        ("left", -2,  2),   # 4: down_left (diagonal inferior-esquerda)
        ("right", 2,  2),   # 5: down_right (diagonal inferior-direita)
        ("left", -2, -2),   # 6: up_left (diagonal superior-esquerda)
        ("right", 2, -2),   # 7: up_right (diagonal superior-direita)
    ]

    base_xy = (lado - tam_final) // 2

    for dir_idx, (card, dx_diag, dy_diag) in enumerate(fonte_dir):
        lin_orig = mapa_linhas_orig[card]
        ang = ANGULOS_8[dir_idx]
        rad = math.radians(ang)
        ux, uy = math.cos(rad), math.sin(rad)

        # 1. Linhas 0..7: ANDAR (8 direções)
        for col in range(6):
            c_orig = indices_walk[col]
            q = _recortar_quadro(walk_im, c_orig, lin_orig, tam_orig, escala_corpo)
            cel = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
            passo = 1 if col in (1, 2) else (-1 if col in (4, 5) else 0)
            ox = int(round(base_xy + dx_diag + ux * passo))
            oy = int(round(base_xy + dy_diag + uy * passo))
            _colar_rgba(cel, q, ox, oy)
            folha.paste(cel, (col * lado, dir_idx * lado))

        # 2. Linhas 8..15: ATAQUE (8 direções com antecipação, bote vetorial e afterimage)
        desloc_atk = [0.0, -3.0, 6.0, 8.0, 4.0, 0.0]
        for col in range(6):
            c_orig = indices_atk[col]
            q = _recortar_quadro(atk_im, c_orig, lin_orig, tam_orig, escala_corpo)
            cel = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
            imp = desloc_atk[col]
            ox = int(round(base_xy + dx_diag + ux * imp))
            oy = int(round(base_xy + dy_diag + uy * imp))
            if col in (2, 3, 4):
                rastro = _tingir_rastro(q, cor_rastro, 0.42 if col == 3 else 0.30)
                rx = int(round(ox - ux * 5.0))
                ry = int(round(oy - uy * 5.0))
                _colar_rgba(cel, rastro, rx, ry)
            _colar_rgba(cel, q, ox, oy)
            folha.paste(cel, (col * lado, (8 + dir_idx) * lado))

        # 3. Linhas 17..24: IDLE (8 direções em repouso, sem achatar no chão)
        for col in range(6):
            c_orig = indices_idle[col]
            q = _recortar_quadro(idle_im, c_orig, lin_orig, tam_orig, escala_corpo)
            cel = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
            osc_y = int(round(math.sin(col * math.pi / 3.0) * (2.0 if flutuante else 1.0)))
            ox = base_xy + dx_diag
            oy = base_xy + dy_diag - osc_y
            _colar_rgba(cel, q, ox, oy)
            folha.paste(cel, (col * lado, (17 + dir_idx) * lado))

    # 4. Linha 16: MORTE
    lin_morte = mapa_linhas_orig["down"]
    for col in range(6):
        c_orig = indices_death[col]
        q = _recortar_quadro(death_im, c_orig, lin_morte, tam_orig, escala_corpo)
        cel = Image.new("RGBA", (lado, lado), (0, 0, 0, 0))
        _colar_rgba(cel, q, base_xy, base_xy)
        folha.paste(cel, (col * lado, 16 * lado))

    destino = os.path.join(RAIZ, "arte", nome_saida)
    folha.save(destino)
    print(f"  [OK] arte/{nome_saida} gerado (25 linhas x 6 quadros 96x96 nítidos, 576x2400).")


def _recolorir_fenix_rubra(im: Image.Image) -> Image.Image:
    """Transforma a plumagem da ave (Black_grouse) em tons rubros/dourados de Fênix."""
    out = im.copy().convert("RGBA")
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            if r > 170 and g < 90:
                px[x, y] = (255, 215, 70, a)
            elif lum > 155:
                nr = min(255, int(lum * 1.15 + 35))
                ng = min(255, int(lum * 0.88 + 10))
                nb = min(255, int(lum * 0.38))
                px[x, y] = (nr, ng, nb, a)
            else:
                nr = min(255, int(lum * 1.45 + 38))
                ng = min(255, int(lum * 0.42 + 8))
                nb = min(255, int(lum * 0.48 + 14))
                px[x, y] = (nr, ng, nb, a)
    return out


def _recolorir_cervo_ancestral(im: Image.Image) -> Image.Image:
    """Estiliza o cervo de chifres (Deer) como o Cervo Ancestral,
    com galhada dourada-esmeralda luminosa e pelagem mística da floresta."""
    out = im.copy().convert("RGBA")
    px = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            lum = 0.299 * r + 0.587 * g + 0.114 * b
            if lum > 165:
                px[x, y] = (175, 255, 190, a)
            elif lum > 110:
                nr = min(255, int(r * 0.82 + 25))
                ng = min(255, int(g * 1.28 + 32))
                nb = min(255, int(b * 0.95 + 20))
                px[x, y] = (nr, ng, nb, a)
            else:
                nr = min(255, int(r * 0.65 + 10))
                ng = min(255, int(g * 0.95 + 18))
                nb = min(255, int(b * 0.75 + 12))
                px[x, y] = (nr, ng, nb, a)
    return out


def gerar_todos_os_bosses():
    pasta_slimes = os.path.join(RAIZ, "Sprites", "craftpix-free-slime-mobs-pixel-art")
    pasta_hunt = os.path.join(
        RAIZ,
        "Sprites",
        "craftpix-net-789196-free-top-down-hunt-animals-pixel-sprite-pack",
        "PNG",
        "Without_shadow",
    )
    pasta_grouse = os.path.join(pasta_hunt, "Black_grouse")
    pasta_deer = os.path.join(pasta_hunt, "Deer")
    mapa_4dir = {"down": 0, "up": 1, "left": 2, "right": 3}

    # 1. FÊNIX RUBRA (Black_grouse 4-dir em voo contínuo, 2x pixel-art nítido)
    _gerar_boss_craftpix_8dir(
        walk_path=os.path.join(pasta_grouse, "Black_grouse_Flight.png"),
        atk_path=os.path.join(pasta_grouse, "Black_grouse_Flight.png"),
        death_path=os.path.join(pasta_grouse, "Black_grouse_Death.png"),
        idle_path=os.path.join(pasta_grouse, "Black_grouse_Flight.png"),
        mapa_linhas_orig=mapa_4dir,
        cor_rastro=(255, 185, 65),
        nome_saida="inimigo_chefe.png",
        recolorir_fn=_recolorir_fenix_rubra,
        escala_corpo=2,
        indices_walk=[0, 1, 2, 3, 4, 5],
        indices_atk=[0, 1, 2, 3, 4, 5],
        indices_death=[0, 1, 2, 3, 3, 3],
        indices_idle=[0, 1, 2, 3, 4, 5],
        flutuante=True,
    )

    # 2. TITÃ DE MAGMA (Slime3 4-dir em 2x pixel-art nítido, sem arco artificial)
    _gerar_boss_craftpix_8dir(
        walk_path=os.path.join(pasta_slimes, "Slime3_Walk_without_shadow.png"),
        atk_path=os.path.join(pasta_slimes, "Slime3_Attack_without_shadow.png"),
        death_path=os.path.join(pasta_slimes, "Slime3_Death_without_shadow.png"),
        idle_path=os.path.join(pasta_slimes, "Slime3_Walk_without_shadow.png"),
        mapa_linhas_orig=mapa_4dir,
        cor_rastro=(255, 140, 35),
        nome_saida="inimigo_chefe_magma.png",
        escala_corpo=2,
        indices_walk=[0, 1, 2, 3, 4, 7],
        indices_atk=[1, 2, 3, 5, 6, 7],
        indices_death=[0, 2, 4, 6, 8, 9],
        indices_idle=[0, 1, 2, 3, 2, 1],
    )

    # 3. DEVORADOR ABISSAL (Slime2 4-dir em 2x pixel-art nítido, mordida de crânio abissal)
    _gerar_boss_craftpix_8dir(
        walk_path=os.path.join(pasta_slimes, "Slime2_Walk_without_shadow.png"),
        atk_path=os.path.join(pasta_slimes, "Slime2_Attack_without_shadow.png"),
        death_path=os.path.join(pasta_slimes, "Slime2_Death_without_shadow.png"),
        idle_path=os.path.join(pasta_slimes, "Slime2_Walk_without_shadow.png"),
        mapa_linhas_orig=mapa_4dir,
        cor_rastro=(95, 210, 255),
        nome_saida="inimigo_chefe_abissal.png",
        escala_corpo=2,
        indices_walk=[0, 1, 2, 3, 4, 7],
        indices_atk=[1, 3, 4, 5, 6, 8],
        indices_death=[0, 2, 4, 6, 8, 9],
        indices_idle=[0, 1, 2, 3, 2, 1],
    )

    # 4. CERVO ANCESTRAL (Deer 4-dir: Idle real em repouso, Walk ao caminhar, Run no ataque)
    _gerar_boss_craftpix_8dir(
        walk_path=os.path.join(pasta_deer, "Deer_Walk.png"),
        atk_path=os.path.join(pasta_deer, "Deer_Run.png"),
        death_path=os.path.join(pasta_deer, "Deer_Death.png"),
        idle_path=os.path.join(pasta_deer, "Deer_Idle.png"),
        mapa_linhas_orig=mapa_4dir,
        cor_rastro=(140, 255, 175),
        nome_saida="inimigo_chefe_campeao.png",
        recolorir_fn=_recolorir_cervo_ancestral,
        escala_corpo=2,
        indices_walk=[0, 1, 2, 3, 4, 5],
        indices_atk=[0, 1, 2, 3, 4, 5],
        indices_death=[0, 1, 2, 3, 3, 3],
        indices_idle=[0, 1, 2, 3, 2, 1],
    )

    # Corrige também arte/agua_ondulacao.png para ter fundo 100% transparente (sem quadrado azul)
    rip = Image.open(os.path.join(SCRATCH, "itch_assets/na_ripples.png")).convert("RGBA")
    px_r = rip.load()
    for y in range(rip.height):
        for x in range(rip.width):
            r, g, b, a = px_r[x, y]
            if r < 90:
                px_r[x, y] = (0, 0, 0, 0)
            else:
                px_r[x, y] = (235, 250, 255, 215)
    rip.save(os.path.join(RAIZ, "arte", "agua_ondulacao.png"))
    print("  [OK] arte/agua_ondulacao.png com fundo transparente atualizado.")


# ====================================================================
# 4. ARMAS (6 QUADROS X 8 DIREÇÕES COM RASTRO) E MAGIAS ELEMENTAIS
# ====================================================================
ARMAS_ORDEM = ["adaga", "espada", "sabre", "machado", "lanca", "martelo"]


def _cor_ponto_arma(tipo, s, t, c_cabo, c_cabo_esc, c_ouro, c_ouro_esc, c_aco, c_aco_esc, c_aco_luz):
    if tipo == "adaga":
        if 0.0 <= s < 4.0 and abs(t) <= 1.2:
            return c_ouro if s < 1.2 else c_cabo
        if 4.0 <= s <= 5.5 and abs(t) <= 3.2:
            return c_ouro if t <= 0 else c_ouro_esc
        if 5.5 < s <= 14.5:
            larg = max(0.0, 2.0 * (1.0 - (s - 5.5) / 9.2))
            if abs(t) <= larg:
                return c_aco_luz if t < -0.2 else (c_aco if t < 0.6 else c_aco_esc)
        return None

    elif tipo == "espada":
        if 0.0 <= s <= 1.5 and abs(t) <= 1.6:
            return c_ouro
        if 1.5 < s < 5.5 and abs(t) <= 1.2:
            return c_cabo if int(s) % 2 == 0 else c_cabo_esc
        if 5.5 <= s <= 7.2 and abs(t) <= 4.8:
            return c_ouro if t <= 0 else c_ouro_esc
        if 7.2 < s <= 21.5:
            fator = 1.0 if s < 17.5 else max(0.0, (21.5 - s) / 4.0)
            larg = 2.1 * fator
            if abs(t) <= larg:
                if abs(t) < 0.45 and s < 18.0:
                    return c_aco_esc
                return c_aco_luz if t < 0 else c_aco
        return None

    elif tipo == "sabre":
        if 0.0 <= s < 6.0 and abs(t) <= 1.2:
            return c_ouro if int(s * 1.5) % 2 == 0 else c_cabo_esc
        if 6.0 <= s <= 7.5 and abs(t) <= 3.4:
            return c_ouro
        if 7.5 < s <= 23.5:
            progresso = (s - 7.5) / 16.0
            curva = -2.4 * (progresso ** 1.8)
            larg = 1.8 * (1.0 - 0.55 * (progresso ** 2))
            if abs(t - curva) <= larg:
                return (255, 248, 210, 255) if (t - curva) < 0 else (232, 198, 125, 255)
        return None

    elif tipo == "machado":
        if 0.0 <= s <= 19.0 and abs(t) <= 1.3:
            if s > 17.8 or s < 1.2:
                return c_ouro_esc
            return c_cabo if t <= 0 else c_cabo_esc
        if 10.5 <= s <= 18.5:
            meio_s = 14.8
            dist_s = abs(s - meio_s)
            larg_max_frente = 3.2 + (7.5 - abs(t)) * 0.45
            if -7.8 <= t <= -1.2 and dist_s <= larg_max_frente:
                if t <= -5.8:
                    return c_aco_luz
                elif t <= -3.2:
                    return c_aco
                else:
                    return c_aco_esc
            larg_max_tras = 2.2 + (5.2 - abs(t)) * 0.35
            if 1.2 <= t <= 5.2 and dist_s <= larg_max_tras:
                if t >= 3.8:
                    return c_aco_luz
                return c_aco if t >= 2.5 else c_aco_esc
        return None

    elif tipo == "lanca":
        if 0.0 <= s <= 17.0 and abs(t) <= 1.1:
            if 14.5 <= s <= 16.8:
                return (214, 54, 48, 255)
            return c_cabo if t <= 0 else c_cabo_esc
        if 14.5 <= s <= 16.5 and 1.1 < t <= 3.2:
            return (214, 54, 48, 255)
        if 17.0 < s <= 25.5:
            p = (s - 17.0) / 8.5
            larg = 2.8 * math.sin(p * math.pi) if p < 0.35 else 2.8 * (1.0 - (p - 0.35) / 0.65)
            if abs(t) <= max(0.0, larg):
                return c_aco_luz if t < 0 else c_aco
        return None

    elif tipo == "martelo":
        if 0.0 <= s <= 19.0 and abs(t) <= 1.3:
            if s > 18.0 or s < 1.5:
                return c_ouro
            return c_cabo if t <= 0 else c_cabo_esc
        if 13.0 <= s <= 18.2 and abs(t) <= 6.5:
            if abs(t) >= 5.2 and (s < 13.8 or s > 17.4):
                return None
            if abs(t) <= 1.8:
                return c_ouro if s < 16.0 else c_ouro_esc
            if abs(t) >= 5.0:
                return c_aco_luz
            return c_aco if s < 16.0 else c_aco_esc
        return None

    return None


def _desenhar_rastro_arco(celula: Image.Image, ang_ini: float, ang_fim: float,
                          r_min: float, r_max: float, cor_ext, cor_int):
    """Desenha um rastro (motion smear) de arco em pixel-art nítido antes da lâmina."""
    px = celula.load()
    w, h = celula.size
    cx, cy = w / 2.0, h / 2.0
    passos = 48
    for i in range(passos + 1):
        t = i / float(passos)
        ang = math.radians(ang_ini + (ang_fim - ang_ini) * t)
        ca, sa = math.cos(ang), math.sin(ang)
        esp_fator = math.sin(t * math.pi) ** 0.7
        rm0 = r_min + (r_max - r_min) * (1.0 - esp_fator) * 0.45
        rm1 = r_max
        r = rm0
        while r <= rm1:
            ix = int(round(cx + ca * r))
            iy = int(round(cy + sa * r))
            if 0 <= ix < w and 0 <= iy < h and px[ix, iy][3] == 0:
                px[ix, iy] = cor_int if r >= rm1 - 2.2 and t > 0.35 else cor_ext
            r += 0.75


def _desenhar_rastro_linear(celula: Image.Image, ang_graus: float, r_ini: float, r_fim: float,
                            larg: float, cor_ext, cor_int, shift_x: float = 0.0, shift_y: float = 0.0):
    """Desenha um rastro linear de estocada em pixel-art."""
    px = celula.load()
    w, h = celula.size
    cx, cy = w / 2.0 + shift_x, h / 2.0 + shift_y
    rad = math.radians(ang_graus)
    ux, uy = math.cos(rad), math.sin(rad)
    px_v, py_v = -uy, ux
    s = r_ini
    while s <= r_fim:
        p = (s - r_ini) / max(1.0, (r_fim - r_ini))
        l_at = larg * (1.0 - p * 0.65)
        t = -l_at
        while t <= l_at:
            ix = int(round(cx + ux * s + px_v * t))
            iy = int(round(cy + uy * s + py_v * t))
            if 0 <= ix < w and 0 <= iy < h and px[ix, iy][3] == 0:
                px[ix, iy] = cor_int if abs(t) < 0.9 else cor_ext
            t += 0.75
        s += 0.75


def _desenhar_arma_geometrica(img_celula: Image.Image, tipo: str, angulo_graus: float,
                              offset_base: float = 10.0, escala: float = 1.0,
                              shift_x: float = 0.0, shift_y: float = 0.0):
    w, h = img_celula.size
    cx, cy = w / 2.0 + shift_x, h / 2.0 + shift_y
    ang = math.radians(angulo_graus)
    ux, uy = math.cos(ang), math.sin(ang)
    px_v, py_v = -uy, ux
    px = img_celula.load()

    c_cont = (22, 24, 30, 255)
    c_cabo_esc = (92, 52, 34, 255)
    c_cabo = (138, 82, 48, 255)
    c_ouro_esc = (178, 132, 42, 255)
    c_ouro = (238, 194, 72, 255)
    c_aco_esc = (118, 134, 156, 255)
    c_aco = (178, 196, 218, 255)
    c_aco_luz = (236, 246, 255, 255)

    pontos_cor = {}
    for sy in range(-4, 57):
        s = sy / 2.0
        for ty in range(-24, 25):
            t = ty / 2.0
            cor = _cor_ponto_arma(tipo, s, t, c_cabo, c_cabo_esc, c_ouro, c_ouro_esc, c_aco, c_aco_esc, c_aco_luz)
            if cor is None:
                continue
            wx = cx + ux * (offset_base + s * escala) + px_v * (t * escala)
            wy = cy + uy * (offset_base + s * escala) + py_v * (t * escala)
            ix, iy = int(round(wx)), int(round(wy))
            if 2 <= ix < w - 2 and 2 <= iy < h - 2:
                pontos_cor[(ix, iy)] = cor

    for (ix, iy) in list(pontos_cor.keys()):
        for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
            viz = (ix + dx, iy + dy)
            if 1 <= viz[0] < w - 1 and 1 <= viz[1] < h - 1 and viz not in pontos_cor:
                px[viz[0], viz[1]] = c_cont

    for (ix, iy), cor in pontos_cor.items():
        px[ix, iy] = cor


def _aplicar_contorno_fx(cel: Image.Image, cor_contorno, margem: int = 1):
    """Limpa a margem externa da célula e adiciona contorno de pixel-art 1px
    ao redor dos pixels opacos para destacar o efeito sobre qualquer terreno."""
    w, h = cel.size
    px = cel.load()
    for x in range(w):
        for m in range(margem):
            px[x, m] = (0, 0, 0, 0)
            px[x, h - 1 - m] = (0, 0, 0, 0)
    for y in range(h):
        for m in range(margem):
            px[m, y] = (0, 0, 0, 0)
            px[w - 1 - m, y] = (0, 0, 0, 0)

    borda = []
    for y in range(margem, h - margem):
        for x in range(margem, w - margem):
            if px[x, y][3] > 60:
                continue
            for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]:
                nx, ny = x + dx, y + dy
                if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= 180:
                    borda.append((x, y))
                    break
    for bx, by in borda:
        px[bx, by] = cor_contorno


def _estilizar_fx_lamina_na(caminho_src: str, n_quadros: int, cor_sombra, cor_contorno) -> Image.Image:
    """Enriquece uma folha de corte 32x32 do Ninja Adventure com sombreamento de
    gume metálico, núcleo branco brilhante e contorno escuro de alto contraste,
    garantindo margem de 1px sem tocar na borda."""
    src = Image.open(caminho_src).convert("RGBA")
    out = Image.new("RGBA", (n_quadros * 32, 32), (0, 0, 0, 0))
    for q in range(n_quadros):
        cel_orig = src.crop((q * 32, 0, (q + 1) * 32, 32))
        # Centraliza os pixels originais dentro de 2..29 para nunca cortar o contorno
        cel = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        recorte = cel_orig.crop((2, 2, 30, 30))
        cel.alpha_composite(recorte, (2, 2))
        px = cel.load()
        # Sombreamento interno nos pixels que estão a 1px da borda da lâmina
        sombra_pts = []
        for y in range(2, 30):
            for x in range(2, 30):
                if px[x, y][3] < 180:
                    continue
                viz_vazio = sum(
                    1 for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]
                    if px[x + dx, y + dy][3] < 100
                )
                if viz_vazio >= 1 and (x + y + q) % 2 == 0:
                    sombra_pts.append((x, y))
                else:
                    px[x, y] = (255, 255, 255, 255)
        for sx, sy in sombra_pts:
            px[sx, sy] = cor_sombra
        _aplicar_contorno_fx(cel, cor_contorno, margem=1)
        out.paste(cel, (q * 32, 0))
    return out


def _gerar_fx_estocada_5q() -> Image.Image:
    """Gera uma folha de 5 quadros 32x32 (160x32) orientada horizontalmente (0° -> direita)
    para a habilidade de estocada de lança: ponta perfurante + anéis de choque sônicos
    + vórtice espiral e contorno pixel-art nítido."""
    out = Image.new("RGBA", (5 * 32, 32), (0, 0, 0, 0))
    c_cont = (20, 32, 46, 235)
    c_ext = (155, 228, 255, 245)
    c_meio = (215, 248, 255, 255)
    c_nuc = (255, 255, 255, 255)

    for q in range(5):
        cel = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        px = cel.load()
        x_ini = [5, 3, 2, 7, 13][q]
        x_ponta = [21, 28, 29, 29, 29][q]
        abertura_max = [4.2, 6.2, 7.2, 5.5, 3.5][q]

        # Cone principal de perfuração
        for x in range(x_ini, x_ponta + 1):
            u = (x - x_ini) / max(1.0, float(x_ponta - x_ini))
            # Mais largo no terço médio-frontal, afinando em ponta aguda à direita
            env = math.sin(u * math.pi) ** 0.75 * (1.15 - 0.35 * u)
            meia_l = abertura_max * env
            if u > 0.72:
                meia_l = max(0.6, abertura_max * (1.0 - u) * 2.1)
            for y in range(2, 30):
                dy = abs(y - 15.5)
                if dy <= meia_l:
                    if q >= 3 and dy < meia_l * 0.38 and u < 0.65:
                        continue
                    if dy <= max(0.8, meia_l * 0.38):
                        px[x, y] = c_nuc
                    elif dy <= meia_l * 0.72:
                        px[x, y] = c_meio
                    else:
                        px[x, y] = c_ext

        # Anéis sônicos verticais ao redor do eixo da lança nos quadros 1, 2 e 3
        aneis_x = [[10], [9, 17], [8, 16, 23], [14, 22], [21]][q]
        for ax in aneis_x:
            alt_anel = [6, 9, 10, 8, 5][q]
            for dy_i in range(-alt_anel, alt_anel + 1):
                yy = 16 + dy_i
                xx = ax - int(round((dy_i * dy_i) / max(6.0, float(alt_anel * 2.2))))
                if 2 <= xx < 30 and 2 <= yy < 30:
                    px[xx, yy] = c_nuc if abs(dy_i) <= alt_anel // 2 else c_ext
                    if xx + 1 < 30 and abs(dy_i) >= alt_anel - 2:
                        px[xx + 1, yy] = c_meio

        _aplicar_contorno_fx(cel, c_cont, margem=1)
        out.paste(cel, (q * 32, 0))
    return out


def _atualizar_itens_coletaveis():
    """Garante que os 4 tipos de itens coletáveis em pocoes.png e arte/itens_coletaveis.png
    (32x64, células 16x16) tenham contorno escuro nítido e 0 pixels cortados nas bordas
    (touch=0,0,0,0 em todas as 8 células)."""
    caminho_pocoes = os.path.join(RAIZ, "pocoes.png")
    im = Image.open(caminho_pocoes).convert("RGBA")
    nova = Image.new("RGBA", (32, 64), (0, 0, 0, 0))
    c_cont = (20, 22, 32, 255)

    for r in range(4):
        for c in range(2):
            cel = im.crop((c * 16, r * 16, (c + 1) * 16, (r + 1) * 16)).copy()
            px = cel.load()
            if r == 0:
                # Linha 0 (Poção): remove o halo branco externo que encostava na borda 16x16
                # mantendo 100% do frasco e seu contorno escuro interno
                for y in range(16):
                    for x in range(16):
                        cr, cg, cb, ca = px[x, y]
                        if ca > 0 and cr > 230 and cg > 210 and cb > 210:
                            # Verifica se é parte do halo externo fora do contorno escuro
                            if x in (0, 1, 14, 15) or y in (0, 1, 15):
                                px[x, y] = (0, 0, 0, 0)
                            else:
                                tem_vazio = any(
                                    px[x + dx, y + dy][3] == 0
                                    for dx, dy in [(-1, 0), (1, 0), (0, -1), (0, 1)]
                                    if 0 <= x + dx < 16 and 0 <= y + dy < 16
                                )
                                if tem_vazio:
                                    px[x, y] = (0, 0, 0, 0)
            elif r == 1:
                # Linha 1 (Coração de Vigor): recolhe 1px nas laterais x=0 e x=15 para dentro
                cel_in = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
                miolo = cel.crop((1, 1, 15, 14))
                cel_in.alpha_composite(miolo, (1, 1))
                cel = cel_in
                _aplicar_contorno_fx(cel, c_cont, margem=1)
            elif r == 2:
                # Linha 2 (Botas de Ligeireza): desloca 1px para a direita para afastar da borda x=0
                cel_in = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
                cel_in.alpha_composite(cel, (1, 0))
                cel = cel_in
                _aplicar_contorno_fx(cel, c_cont, margem=1)
            elif r == 3:
                # Linha 3 (Insígnia de Força): aplica contorno escuro nítido com margem de 1px
                _aplicar_contorno_fx(cel, c_cont, margem=1)

            # Garantia final de margem 1px limpa nas 4 bordas da célula 16x16
            px_f = cel.load()
            for i in range(16):
                px_f[i, 0] = (0, 0, 0, 0)
                px_f[i, 15] = (0, 0, 0, 0)
                px_f[0, i] = (0, 0, 0, 0)
                px_f[15, i] = (0, 0, 0, 0)
            nova.paste(cel, (c * 16, r * 16))

    nova.save(caminho_pocoes)
    nova.save(os.path.join(RAIZ, "arte", "itens_coletaveis.png"))
    print("  [OK] pocoes.png e arte/itens_coletaveis.png atualizados (0 cortes de borda).")


def gerar_armas_e_efeitos():
    for orig_nome, dest_nome in [
        ("na_rock_fx.png", "fx_impacto_rocha.png"),
        ("na_ripples.png", "agua_ondulacao.png"),
    ]:
        shutil.copyfile(
            os.path.join(SCRATCH, "itch_assets", orig_nome),
            os.path.join(RAIZ, "arte", dest_nome),
        )

    # Folhas de habilidades de armas aprimoradas com contorno escuro e sombreamento nítido
    _estilizar_fx_lamina_na(
        os.path.join(SCRATCH, "itch_assets", "na_slash_dbl.png"),
        4, (165, 228, 255, 245), (20, 28, 44, 235)
    ).save(os.path.join(RAIZ, "arte", "fx_corte_duplo.png"))

    _estilizar_fx_lamina_na(
        os.path.join(SCRATCH, "itch_assets", "na_slash_circ.png"),
        4, (255, 205, 155, 245), (36, 20, 24, 235)
    ).save(os.path.join(RAIZ, "arte", "fx_giro.png"))

    _estilizar_fx_lamina_na(
        os.path.join(SCRATCH, "itch_assets", "na_slash_curved.png"),
        4, (255, 232, 158, 245), (34, 26, 18, 235)
    ).save(os.path.join(RAIZ, "arte", "fx_corte_curvo.png"))

    _gerar_fx_estocada_5q().save(os.path.join(RAIZ, "arte", "fx_estocada.png"))

    orig = Image.open(os.path.join(SCRATCH, "orig_tileset.png")).convert("RGBA")
    agua_tile = orig.crop((0, 64, 32, 96))
    agua_tile.save(os.path.join(RAIZ, "arte", "agua_caustica.png"))

    # 1. Ícones 32x32 no chão (arte/armas_icones.png: 192x32)
    icones = Image.new("RGBA", (len(ARMAS_ORDEM) * 32, 32), (0, 0, 0, 0))
    for i, tipo in enumerate(ARMAS_ORDEM):
        celula = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        _desenhar_arma_geometrica(celula, tipo, -42.0, offset_base=-8.5, escala=0.82)
        icones.paste(celula, (i * 32, 0))
    icones.save(os.path.join(RAIZ, "arte", "armas_icones.png"))

    # 2. Folhas de golpe em 8 direções com 6 QUADROS (arte/arma_<tipo>.png: 384x512, células 64x64)
    #    Todos os raios e avanços são calibrados para manter 100% da lâmina/cabeça da arma
    #    dentro de [1..62, 1..62] (0 pixels cortados nas bordas!).
    for tipo in ARMAS_ORDEM:
        folha = Image.new("RGBA", (6 * 64, 8 * 64), (0, 0, 0, 0))
        for linha, ang_base in enumerate(ANGULOS_8):
            rad_base = math.radians(ang_base)
            dir_vec = (math.cos(rad_base), math.sin(rad_base))
            perp_vec = (-dir_vec[1], dir_vec[0])
            sentido = -1.0 if linha in (1, 2, 6) else 1.0

            for q in range(6):
                celula = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
                if tipo == "lanca":
                    # Quadro 0: recuo de preparação; Quadros 1..3: estocada relâmpago com rastro perfurante; 4..5: retorno
                    avanco = [-3.0, 0.5, 4.5, 3.5, 1.5, -0.5][q]
                    if q in (2, 3):
                        _desenhar_rastro_linear(
                            celula, ang_base, 6.0, 25.0, 3.0,
                            (95, 195, 255, 190), (235, 250, 255, 240)
                        )
                    _desenhar_arma_geometrica(celula, tipo, ang_base, offset_base=1.0 + avanco, escala=0.90)
                elif tipo == "martelo":
                    # Quadros 0..1: ergue acima da cabeça; Quadros 2..3: esmaga no chão com onda sísmica; 4..5: recuperação
                    desvio = [-64.0, -34.0, 0.0, 6.0, 10.0, 4.0][q] * sentido
                    avanco = [0.0, 1.5, 4.0, 4.5, 3.5, 1.5][q]
                    elev_y = [-3.0, -3.5, 1.0, 2.0, 1.5, 0.5][q]
                    if q in (2, 3):
                        _desenhar_rastro_arco(
                            celula, ang_base - 46.0 * sentido, ang_base + desvio,
                            14.0, 24.5, (235, 145, 48, 195), (255, 232, 140, 240)
                        )
                    _desenhar_arma_geometrica(
                        celula, tipo, ang_base + desvio,
                        offset_base=5.0, escala=0.95,
                        shift_x=dir_vec[0] * avanco,
                        shift_y=dir_vec[1] * avanco + elev_y,
                    )
                elif tipo == "machado":
                    # Varredura brutal de 220° com rastro carmesim/laranja pesado nos quadros 1..4
                    desvios = [-110.0, -55.0, 12.0, 68.0, 102.0, 112.0]
                    desvio = desvios[q] * sentido
                    if q in (1, 2, 3, 4):
                        ang_ant = ang_base + desvios[q - 1] * sentido
                        _desenhar_rastro_arco(
                            celula, ang_ant, ang_base + desvio,
                            15.0, 25.5, (215, 68, 52, 195), (255, 215, 130, 240)
                        )
                    _desenhar_arma_geometrica(celula, tipo, ang_base + desvio, offset_base=6.5, escala=0.96)
                elif tipo == "adaga":
                    # Estocadas gêmeas frenéticas alternadas com rastros turquesa velozes
                    av1 = [1.0, 7.5, 3.0, 8.0, 4.0, 1.5][q]
                    av2 = [7.0, 2.5, 8.0, 3.0, 6.5, 1.5][q]
                    if q in (1, 3):
                        _desenhar_rastro_linear(
                            celula, ang_base - 10.0, 7.0, 21.0, 2.2,
                            (72, 225, 195, 185), (220, 255, 245, 235),
                            shift_x=perp_vec[0] * 3.2, shift_y=perp_vec[1] * 3.2
                        )
                    elif q in (2, 4):
                        _desenhar_rastro_linear(
                            celula, ang_base + 10.0, 7.0, 21.0, 2.2,
                            (72, 225, 195, 185), (220, 255, 245, 235),
                            shift_x=-perp_vec[0] * 3.2, shift_y=-perp_vec[1] * 3.2
                        )
                    _desenhar_arma_geometrica(
                        celula, tipo, ang_base - 10.0, offset_base=4.0 + av1, escala=0.90,
                        shift_x=perp_vec[0] * 3.2, shift_y=perp_vec[1] * 3.2,
                    )
                    _desenhar_arma_geometrica(
                        celula, tipo, ang_base + 10.0, offset_base=4.0 + av2, escala=0.90,
                        shift_x=-perp_vec[0] * 3.2, shift_y=-perp_vec[1] * 3.2,
                    )
                else:
                    # Espada e Sabre: corte fluido de 6 quadros com rastro de lâmina luminoso
                    amp = 74.0 if tipo == "sabre" else 58.0
                    fracs = [-1.0, -0.55, 0.05, 0.62, 0.92, 1.0]
                    desvio = (amp * fracs[q]) * sentido
                    if q in (1, 2, 3, 4):
                        ang_ant = ang_base + (amp * fracs[q - 1]) * sentido
                        cor_e = (238, 190, 75, 190) if tipo == "sabre" else (110, 185, 255, 185)
                        cor_i = (255, 250, 210, 240) if tipo == "sabre" else (235, 248, 255, 240)
                        _desenhar_rastro_arco(celula, ang_ant, ang_base + desvio, 14.5, 26.0, cor_e, cor_i)
                    off_b = 5.5 if tipo == "sabre" else 6.0
                    esc_b = 0.92 if tipo == "sabre" else 0.95
                    _desenhar_arma_geometrica(celula, tipo, ang_base + desvio, offset_base=off_b, escala=esc_b)

                folha.paste(celula, (q * 64, linha * 64))

        folha.save(os.path.join(RAIZ, "arte", f"arma_{tipo}.png"))
        if tipo == "espada":
            folha.save(os.path.join(RAIZ, "arte", "avatar_arma.png"))

    _atualizar_itens_coletaveis()
    print("  [OK] Ícones, folhas de 6 quadros das 6 armas (0 cortes) e efeitos de ataque gerados.")


def main():
    atualizar_vegetacao()
    gerar_inimigos_regulares()
    gerar_todos_os_bosses()
    gerar_armas_e_efeitos()


if __name__ == "__main__":
    main()
