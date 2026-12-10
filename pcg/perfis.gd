class_name Perfis
extends RefCounted

# Só dados de balanceamento: inimigos, chefes, itens, armas e as faixas de
# mutação. É a versão executável da Seção 3.1 do GDD; se um valor aqui diverge
# do GDD, um dos dois está desatualizado. Fica separado do Planejamento para
# que quem ajusta números não esbarre na lógica de posicionamento ("quanto
# vale" fica aqui, "onde nasce" fica lá).
#
# Os atributos são multiplicadores sobre a base: "vida": 1.8 é 1,8 vez a vida de
# INIMIGO_BASE. O peso de sorteio é
#     peso = peso_base + peso_por_profundidade * profundidade_da_sala
# e por isso cada tipo aparece mais cedo ou mais tarde na masmorra.

# --- Inimigos ---
## O "Inimigo Comum" do GDD. Todo perfil é um multiplicador sobre isto.
const INIMIGO_BASE = { "vida": 100.0, "dano": 10.0, "velocidade": 70.0 }

## Variação sorteada dos atributos de um inimigo ao nascer: ±20%. "Mutação" no
## sentido comum; o projeto não usa operadores genéticos.
const MUTACAO_MAX = 0.20

## Cinco espécies, cada uma com arte e papel tático próprios.
const TIPOS_INIMIGO = {
	"batedor": {
		"nome": "Vespa",
		"textura": "res://arte/inimigo_vespa.png",
		"vida": 0.55, "dano": 0.7, "velocidade": 1.12, "percepcao": 1.0,
		"peso_base": 3.0, "peso_por_profundidade": -0.5
	},
	"comum": {
		"nome": "Slime",
		"textura": "res://arte/inimigo_slime.png",
		"vida": 1.0, "dano": 1.0, "velocidade": 1.0, "percepcao": 1.0,
		"peso_base": 2.0, "peso_por_profundidade": 0.0
	},
	"brutamontes": {
		"nome": "Goblin",
		"textura": "res://arte/inimigo_goblin.png",
		"vida": 1.8, "dano": 1.5, "velocidade": 0.6, "percepcao": 0.85,
		"peso_base": 0.2, "peso_por_profundidade": 0.6
	},
	"cacador": {
		"nome": "Lobo",
		"textura": "res://arte/inimigo_lobo.png",
		"vida": 0.8, "dano": 0.9, "velocidade": 1.45, "percepcao": 1.8,
		"peso_base": 0.0, "peso_por_profundidade": 0.55
	},
	"investidor": {
		"nome": "Javali",
		"textura": "res://arte/inimigo_javali.png",
		"vida": 1.35, "dano": 1.25, "velocidade": 1.22, "percepcao": 1.35,
		"peso_base": 0.0, "peso_por_profundidade": 0.45
	},
}

## Chefe padrão, mantido por compatibilidade. Os quatro chefes finais (arte em
## 8 direções) estão em CHEFES.
const CHEFE = {
	"nome": "Fênix Rubra",
	"textura": "res://arte/inimigo_chefe.png",
	"lado_quadro": 96,
	"porte": 1.15,
	"vida": 5.0,
	"dano": 1.4,
	"velocidade": 0.88,
}

const CHEFES = {
	"samurai": {
		"nome": "Fênix Rubra",
		"textura": "res://arte/inimigo_chefe.png",
		"lado_quadro": 96,
		"porte": 1.15,
		"vida": 5.0,
		"dano": 1.4,
		"velocidade": 0.88,
	},
	"magma": {
		"nome": "Titã de Magma",
		"textura": "res://arte/inimigo_chefe_magma.png",
		"lado_quadro": 96,
		"porte": 1.18,
		"vida": 5.8,
		"dano": 1.5,
		"velocidade": 0.78,
	},
	"abissal": {
		"nome": "Devorador Abissal",
		"textura": "res://arte/inimigo_chefe_abissal.png",
		"lado_quadro": 96,
		"porte": 1.18,
		"vida": 4.6,
		"dano": 1.35,
		"velocidade": 1.02,
	},
	"campeao": {
		"nome": "Cervo Ancestral",
		"textura": "res://arte/inimigo_chefe_campeao.png",
		"lado_quadro": 96,
		"porte": 1.15,
		"vida": 5.2,
		"dano": 1.45,
		"velocidade": 0.94,
	},
}

# --- Coletáveis ---
## Mutação do valor dos itens e do desgaste das armas: ±10%.
const MUTACAO_ITEM = 0.10

## Quatro itens, cada um numa linha de pocoes.png / itens_coletaveis.png:
##   cura (linha 0)       cura na hora
##   vigor (linha 1)      aumenta a vida máxima até o fim da masmorra
##   ligeireza (linha 2)  aumenta a velocidade até o fim da masmorra
##   forca (linha 3)      aumenta o dano até o fim da masmorra
const TIPOS_ITEM = {
	"cura": {
		"nome": "Poção de Vida", "atlas": Vector2i(1, 0), "cor": Color(0.95, 0.35, 0.35),
		"base": 25.0, "peso_base": 5.0, "peso_por_profundidade": -0.45,
	},
	"vigor": {
		"nome": "Coração de Vigor", "atlas": Vector2i(1, 1), "cor": Color(0.45, 0.90, 0.50),
		"base": 15.0, "peso_base": 1.0, "peso_por_profundidade": 0.30,
	},
	"ligeireza": {
		"nome": "Botas de Ligeireza", "atlas": Vector2i(1, 2), "cor": Color(0.45, 0.70, 1.0),
		"base": 14.0, "peso_base": 0.8, "peso_por_profundidade": 0.28,
	},
	"forca": {
		"nome": "Insígnia de Força", "atlas": Vector2i(1, 3), "cor": Color(1.0, 0.85, 0.35),
		"base": 8.0, "peso_base": 0.8, "peso_por_profundidade": 0.30,
	},
}

# --- Armas ---
## Seis armas, com ícone no chão (arte/armas_icones.png) e arte do golpe em 8
## direções (arte/arma_<tipo>.png). Nenhuma domina outra: cada uma se destaca
## em dano, alcance, cadência ou largura.
const TIPOS_ARMA = {
	"adaga": {
		"nome": "Adaga", "cor": Color(0.85, 0.94, 1.00),
		"icone_idx": 0, "folha": "res://arte/arma_adaga.png",
		"dano": 0.62, "alcance": 0.80, "recarga": 0.55, "largura": 0.85,
		"peso_base": 3.0, "peso_por_profundidade": -0.25,
	},
	"espada": {
		"nome": "Espada", "cor": Color(1.00, 1.00, 1.00),
		"icone_idx": 1, "folha": "res://arte/arma_espada.png",
		"dano": 1.00, "alcance": 1.00, "recarga": 1.00, "largura": 1.00,
		"peso_base": 2.0, "peso_por_profundidade": 0.05,
	},
	"sabre": {
		"nome": "Sabre", "cor": Color(1.00, 0.92, 0.72),
		"icone_idx": 2, "folha": "res://arte/arma_sabre.png",
		"dano": 0.85, "alcance": 1.35, "recarga": 1.15, "largura": 0.85,
		"peso_base": 1.0, "peso_por_profundidade": 0.22,
	},
	"machado": {
		"nome": "Machado", "cor": Color(1.00, 0.86, 0.80),
		"icone_idx": 3, "folha": "res://arte/arma_machado.png",
		"dano": 1.75, "alcance": 0.90, "recarga": 1.70, "largura": 1.45,
		"peso_base": 0.4, "peso_por_profundidade": 0.30,
	},
	"lanca": {
		"nome": "Lança", "cor": Color(0.90, 1.00, 0.92),
		"icone_idx": 4, "folha": "res://arte/arma_lanca.png",
		"dano": 1.15, "alcance": 1.55, "recarga": 1.38, "largura": 0.72,
		"peso_base": 0.6, "peso_por_profundidade": 0.25,
	},
	"martelo": {
		"nome": "Martelo", "cor": Color(0.96, 0.88, 1.00),
		"icone_idx": 5, "folha": "res://arte/arma_martelo.png",
		"dano": 2.15, "alcance": 0.82, "recarga": 2.05, "largura": 1.65,
		"peso_base": 0.2, "peso_por_profundidade": 0.28,
	},
}

