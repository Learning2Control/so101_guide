#!/usr/bin/env bash
# Symlink every command in bin/ into ~/.local/bin (without the .sh) and create the conda env if missing.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
mkdir -p ~/.local/bin
for f in "$HERE"/bin/*.sh; do ln -sf "$f" ~/.local/bin/"$(basename "$f" .sh)"; done
echo "Commands linked into ~/.local/bin:"; ls "$HERE"/bin/*.sh | xargs -n1 basename | sed 's/\.sh$//;s/^/  /'
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) echo 'Add to ~/.zshrc:  export PATH="$HOME/.local/bin:$PATH"';; esac
[ -f ~/.so101.env ] || echo "Next: init_so101"
