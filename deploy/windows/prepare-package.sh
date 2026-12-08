#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
OUT_DIR="$ROOT_DIR/deploy/windows/ngclient"

export PATH="$HOME/.bun/bin:$PATH"

echo "==> Gerando build de producao do Imp Save..."
cd "$ROOT_DIR"
bun run build:prod

echo "==> Copiando build para $OUT_DIR..."
rm -rf "$OUT_DIR"
mkdir -p "$OUT_DIR"
cp -r "$ROOT_DIR/dist/ngclient/browser/"* "$OUT_DIR/"

echo "==> Pacote pronto em: $ROOT_DIR/deploy/windows"
echo "    Coloque o instalador oficial duplicati-*.msi nessa pasta e execute instalar-impsave.bat no Windows."
