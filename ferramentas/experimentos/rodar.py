#!/usr/bin/env python3
"""Mede o efeito de mudar uma constante (ou uma linha) do gerador.

    python3 ferramentas/experimentos/rodar.py ferramentas/experimentos/exemplos.json

Para cada experimento da lista, copia o projeto para uma pasta temporária,
aplica as trocas na cópia, gera salas com sementes fixas e imprime uma linha de
resultados. O projeto original nunca é alterado. Os números ficam em
ferramentas/experimentos/saida/<rotulo>.json e as três primeiras salas viram
esquemas em saida/<rotulo>_0.png, _1.png e _2.png. Como as sementes são as
mesmas em todos os experimentos, a sala _0 de um experimento é diretamente
comparável com a _0 de outro.

Cada experimento é um objeto JSON:

    {"rotulo": "limiar_alto",
     "trocas": [["pcg/terreno.gd", "LIMIAR_GRAMA", 0.3]],
     "bioma": "clareira", "forma": "retangulo", "salas": 60}

- Uma troca ["arquivo", "NOME", valor] muda a constante `const NOME = ...` do
  arquivo. Se não houver constante com esse nome, procura a chave "NOME" num
  dicionário (é assim que se muda um ajuste de bioma em pcg/biomas.gd).
- Uma troca ["arquivo", "LINHA", ["texto antigo", "texto novo"]] troca um
  trecho de código. Serve para experimentar com as fórmulas.
- "selecao": "primeiro_viavel" ou "ultimo" mede o gerador sem a escolha pelo
  melhor candidato.
- "grafo": true mede masmorras inteiras (pcg/grafos_salas.gd) em vez de salas;
  aí "salas" é o número de salas por masmorra.

A Godot é procurada na variável de ambiente GODOT, ou como `godot` no PATH.
"""
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

AQUI = os.path.dirname(os.path.abspath(__file__))
PROJETO = os.path.dirname(os.path.dirname(AQUI))
SAIDA = os.path.join(AQUI, "saida")
COPIA = os.path.join(tempfile.gettempdir(), "experimentos_pcg")
GODOT = os.environ.get("GODOT", "godot")

# O que não precisa ir para a cópia: o artigo, os builds, o histórico.
IGNORAR = shutil.ignore_patterns(".git", "build", "Latex", "node_modules", "Sprites",
                                 "trabalhos_futuros", "saida")


def preparar():
    if not os.path.isdir(COPIA):
        print("Copiando o projeto para", COPIA, "(só na primeira vez)...")
        shutil.copytree(PROJETO, COPIA, ignore=IGNORAR, symlinks=True)
    # Os scripts do projeto são recopiados toda vez: assim a cópia sempre mede o
    # código como ele está agora, inclusive com as suas edições.
    for pasta in ("pcg", "mundo", "interface", "entidades"):
        for raiz, _, nomes in os.walk(os.path.join(PROJETO, pasta)):
            for nome in nomes:
                if nome.endswith(".gd"):
                    origem = os.path.join(raiz, nome)
                    destino = os.path.join(COPIA, os.path.relpath(origem, PROJETO))
                    os.makedirs(os.path.dirname(destino), exist_ok=True)
                    shutil.copy(origem, destino)
    for script in ("medir_salas.gd", "medir_grafo.gd"):
        shutil.copy(os.path.join(AQUI, script), os.path.join(COPIA, "_" + script))


def restaurar(arquivos):
    for arq in arquivos:
        shutil.copy(os.path.join(PROJETO, arq), os.path.join(COPIA, arq))


def trocar(arquivo, nome, valor):
    caminho = os.path.join(COPIA, arquivo)
    texto = open(caminho, encoding="utf-8").read()
    if nome == "LINHA":
        antigo, novo = valor
        if antigo not in texto:
            sys.exit("Trecho não encontrado em %s:\n%s" % (arquivo, antigo))
        texto = texto.replace(antigo, novo)
    else:
        const = re.compile(r"^(const %s\s*:?=\s*)([^\n#]+)" % re.escape(nome), re.M)
        chave = re.compile(r'("%s"\s*:\s*)([^,\n]+)' % re.escape(nome))
        if const.search(texto):
            texto = const.sub(lambda m: m.group(1) + str(valor), texto, count=1)
        elif chave.search(texto):
            texto = chave.sub(lambda m: m.group(1) + str(valor), texto, count=1)
        else:
            sys.exit("Nem constante nem chave %s em %s" % (nome, arquivo))
    open(caminho, "w", encoding="utf-8").write(texto)


def medir(exp):
    preparar()
    trocas = exp.get("trocas", [])
    arquivos = sorted({t[0] for t in trocas})
    restaurar(arquivos)  # parte sempre do código original
    for arquivo, nome, valor in trocas:
        trocar(arquivo, nome, valor)

    os.makedirs(SAIDA, exist_ok=True)
    rotulo = exp["rotulo"]
    json_saida = os.path.join(SAIDA, rotulo + ".json")
    png = os.path.join(SAIDA, rotulo)
    if exp.get("grafo"):
        args = ["-s", "res://_medir_grafo.gd", "--", json_saida, png, str(exp.get("salas", 14))]
    else:
        args = ["-s", "res://_medir_salas.gd", "--", json_saida, png,
                exp.get("bioma", "clareira"), exp.get("forma", "retangulo"),
                str(exp.get("salas", 60)), exp.get("selecao", "melhor")]
    if os.path.exists(json_saida):
        os.remove(json_saida)
    proc = subprocess.run([GODOT, "--headless", "--path", COPIA] + args,
                          capture_output=True, text=True, timeout=900)
    restaurar(arquivos)

    if not os.path.exists(json_saida):
        erros = [l for l in (proc.stdout + proc.stderr).splitlines() if "ERROR" in l]
        print("%-26s FALHOU" % rotulo, *erros[:5], sep="\n  ")
        return
    r = json.load(open(json_saida))
    if exp.get("grafo"):
        print("%-26s profundidade %4.1f  pontas %4.1f  bifurcações %4.1f  ramos %4.1f  caixa %4.1f x %4.1f" % (
            rotulo, r["prof"], r["pontas"], r["bifurc"], r["ramos"], r["largura"], r["altura"]))
    else:
        print("%-26s terra %5.1f%%  água %4.1f%%  árvores %4.1f  entulho %4.1f  F* %7.1f  viáveis %5.1f%%  saída trancada %4.1f%%  %5.1f ms" % (
            rotulo, r["terra"], r["agua"], r["arv"], r["ent"], r["nota"], r["viaveis"],
            r["portas_bloqueadas"], r["ms"]))
        if r.get("violacoes"):
            total = r["salas"] * r["k"]
            print(" " * 27 + "violações: " + ", ".join(
                "%s %.1f%%" % (k, 100.0 * v / total) for k, v in sorted(r["violacoes"].items())))


if __name__ == "__main__":
    if len(sys.argv) < 2:
        sys.exit(__doc__)
    for experimento in json.load(open(sys.argv[1], encoding="utf-8")):
        medir(experimento)
