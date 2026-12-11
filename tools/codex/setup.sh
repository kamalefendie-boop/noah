#!/usr/bin/env bash
# Настройка окружения Codex (облако, Linux x86_64): Godot 4.7.2 и импорт проекта.
# В настройках окружения Codex: Setup script — `bash tools/codex/setup.sh`.
# После него бинарник — $HOME/godot/godot (и ссылка /usr/local/bin/godot, если есть права).
set -euo pipefail

VER="4.7.2-stable"
DIR="$HOME/godot"
BIN="$DIR/godot"
URL="https://github.com/godotengine/godot-builds/releases/download/${VER}/Godot_v${VER}_linux.x86_64.zip"

if [ ! -x "$BIN" ]; then
  mkdir -p "$DIR"
  curl -fsSL -o "$DIR/godot.zip" "$URL"
  unzip -o -q "$DIR/godot.zip" -d "$DIR"
  mv "$DIR/Godot_v${VER}_linux.x86_64" "$BIN"
  rm -f "$DIR/godot.zip"
  chmod +x "$BIN"
fi
ln -sf "$BIN" /usr/local/bin/godot 2>/dev/null || true
echo "export GODOT=$BIN" >> "$HOME/.bashrc"
export GODOT="$BIN"

"$GODOT" --version
# Первый импорт: без него тесты на чистом клоне падают (нет .godot/).
cd "$(dirname "$0")/../.."
timeout 600 "$GODOT" --headless --import >/dev/null 2>&1 || true
echo "Готово: GODOT=$GODOT"
