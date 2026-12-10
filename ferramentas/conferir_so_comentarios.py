#!/usr/bin/env python3
"""Confere que uma revisão de comentários não mexeu em código.

    python3 ferramentas/conferir_so_comentarios.py <ref-git | pasta> [arquivos.gd ...]

Compara cada .gd com a versão da referência depois de tirar comentários e
linhas em branco. Se sobrar qualquer diferença, ela é de código, e o script
mostra onde.
"""
import os, subprocess, sys

def sem_comentarios(texto):
    saida = []
    for linha in texto.splitlines():
        resto, aspas, i = [], None, 0
        while i < len(linha):
            c = linha[i]
            if aspas:
                resto.append(c)
                if c == "\\" and i + 1 < len(linha):
                    resto.append(linha[i + 1]); i += 2; continue
                if c == aspas:
                    aspas = None
            elif c in "\"'":
                aspas = c; resto.append(c)
            elif c == "#":
                break
            else:
                resto.append(c)
            i += 1
        limpa = "".join(resto).rstrip()
        if limpa.strip():
            saida.append(limpa)
    return saida

ref = sys.argv[1]
arquivos = sys.argv[2:] or subprocess.run(
    ["git", "ls-files", "-co", "--exclude-standard", "*.gd"],
    capture_output=True, text=True).stdout.split()
problemas = 0
for arq in arquivos:
    if os.path.isdir(ref):
        caminho = os.path.join(ref, arq)
        if not os.path.exists(caminho):
            continue
        a = sem_comentarios(open(caminho, encoding="utf-8").read())
    else:
        antes = subprocess.run(["git", "show", f"{ref}:{arq}"], capture_output=True, text=True)
        if antes.returncode != 0:
            continue  # arquivo novo ou não versionado na referência
        a = sem_comentarios(antes.stdout)
    b = sem_comentarios(open(arq, encoding="utf-8").read())
    if a != b:
        problemas += 1
        for k, (x, y) in enumerate(zip(a, b)):
            if x != y:
                print(f"{arq}: código diferente perto da linha de código {k+1}\n  antes: {x}\n  agora: {y}")
                break
        else:
            print(f"{arq}: {len(a)} linhas de código antes, {len(b)} agora")
print("OK: só comentários mudaram." if problemas == 0 else f"FALHOU: {problemas} arquivo(s) com código alterado.")
sys.exit(1 if problemas else 0)
