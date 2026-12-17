#!/bin/bash
set -euo pipefail

app="$1"
destination="${INSTALL_DIR:-$HOME/Applications}"
product="$destination/Sermo.app"
previous="$destination/Sermo Codex.app"
mkdir -p "$destination" build/Previous

bundle_id() { plutil -extract CFBundleIdentifier raw "$1/Contents/Info.plist"; }
verify_new() {
    [[ "$(bundle_id "$1")" == es.sermo.Codex ]]
    [[ "$(plutil -extract CFBundleExecutable raw "$1/Contents/Info.plist")" == Sermo ]]
    codesign --verify --deep --strict "$1"
}

verify_new "$app"
for existing in "$product" "$previous"; do
    if [[ -e "$existing" || -L "$existing" ]]; then
        [[ ! -L "$existing" && -d "$existing" ]] || { echo "Ruta no válida: $existing" >&2; exit 1; }
        id="$(bundle_id "$existing")"
        if [[ "$id" != es.sermo.Codex && ! ( "$existing" == "$product" && "$id" == es.sermo.Sermo ) ]]; then
            echo "Hay otra aplicación en $existing. No se ha modificado." >&2
            exit 1
        fi
    fi
done

check_idle() {
    if pgrep -x 'Sermo Codex' >/dev/null || pgrep -x 'Sermo' >/dev/null; then
        echo "Cierra Sermo antes de actualizar la aplicación." >&2
        exit 1
    fi
}

check_idle
# Preparar una copia completa evita mezclar recursos entre versiones.
stage="$(mktemp -d "$destination/.Sermo.XXXXXXXX")"
backup="$(mktemp -d "$PWD/build/Previous/sermo.XXXXXXXX")"
replacing=0
rollback() {
    if [[ "$replacing" == 1 ]]; then
        if [[ -e "$product" && ! -e "$stage/new" ]]; then mv "$product" "$stage/new"; fi
        if [[ -e "$backup/current.product" ]]; then mv "$backup/current.product" "$product"; fi
        if [[ -e "$backup/codex.product" ]]; then mv "$backup/codex.product" "$previous"; fi
    fi
    if [[ -e "$stage/new" ]]; then mv "$stage/new" "$backup/incomplete.product"; fi
    rmdir "$stage" 2>/dev/null || true
}
trap rollback EXIT
ditto "$app" "$stage/new"
verify_new "$stage/new"
check_idle
replacing=1
if [[ -e "$product" ]]; then mv "$product" "$backup/current.product"; fi
if [[ -e "$previous" ]]; then mv "$previous" "$backup/codex.product"; fi
mv "$stage/new" "$product"
verify_new "$product"
replacing=0
echo "Aplicación instalada en $product"
echo "Copia de la versión anterior en $backup"
