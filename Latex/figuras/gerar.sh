#!/usr/bin/env bash
# Regenera os diagramas .mmd deste diretório.
#
# ISOLAMENTO DE CACHE — não remova.
# O mermaid-cli roda um Chromium próprio (~/.cache/puppeteer), cujo fontconfig
# embutido é mais novo que o do sistema. Ao gerar o cache de fontes, ele escreve
# 126 arquivos .cache-12 E MAIS 378 symlinks .cache-9/10/11 apontando para eles.
#
# São os SYMLINKS que quebram o sistema, não os arquivos v12. O fontconfig do
# sistema (2.17.0, escreve v9) abre o que pensa ser um .cache-9, recebe um
# payload v12 pelo symlink, e o cabeçalho passa na validação — porque ela
# rejeita versões mais ANTIGAS, não mais novas. O resultado é SEGV em
# FcCharSetFindLeafForward, ou seja, em qualquer aplicação Qt que desenhe texto.
# Foi assim que o plasmashell entrou em crash-loop em 23/09/2026.
#
# Apontar XDG_CACHE_HOME para um diretório descartável mantém esse cache longe
# do ~/.cache/fontconfig compartilhado. O Chromium recria o seu em segundos.
set -euo pipefail
cd "$(dirname "$0")"

CACHE_ISOLADO="${TMPDIR:-/tmp}/mermaid-cache-$(id -u)"
mkdir -p "$CACHE_ISOLADO"

MMDC="../../node_modules/.bin/mmdc"
[ -x "$MMDC" ] || { echo "mmdc não encontrado em $MMDC"; exit 1; }

for origem in "${@:-$(ls *.mmd)}"; do
  nome="${origem%.mmd}"
  echo "  $nome.mmd -> $nome.png"
  XDG_CACHE_HOME="$CACHE_ISOLADO" \
    "$MMDC" -p ../../puppeteer-config.json -c mermaid-config.json \
            -i "$nome.mmd" -o "$nome.png" -s 3 -b white
done

# Rede de segurança: se algo ainda tiver escapado para o cache compartilhado,
# avisa em vez de deixar o desktop cair no próximo reboot.
if ls ~/.cache/fontconfig/*.cache-12 >/dev/null 2>&1 \
   || find ~/.cache/fontconfig -name '*.cache-*' -type l 2>/dev/null | grep -q .; then
  echo
  echo "ATENÇÃO: apareceram caches v12 ou symlinks em ~/.cache/fontconfig."
  echo "Remova-os antes de reiniciar, ou aplicações Qt vão sofrer SEGV:"
  echo "  find ~/.cache/fontconfig -name '*.cache-*' -type l -delete"
  echo "  rm -f ~/.cache/fontconfig/*.cache-12 && fc-cache -f"
  exit 1
fi
echo "Cache de fontes do sistema intacto."
