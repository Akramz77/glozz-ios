#!/bin/sh
# Les images et polices sont stockées en base64 (.b64) dans le dépôt :
# cette commande les décode à leur emplacement d'origine, après un clonage.
set -eu
cd "$(dirname "$0")/.."
find ios-glozz -name '*.b64' | while read -r f; do
  out="${f%.b64}"
  base64 -d < "$f" > "$out"
  echo "restauré : $out"
done
