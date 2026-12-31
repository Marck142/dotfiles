#!/bin/bash
# Быстрая проверка конфигов и скриптов перед коммитом/перезаходом в сессию.
set -uo pipefail
cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")"
fail=0

# 1. Синтаксис shell-скриптов.
while IFS= read -r -d '' f; do
    first=$(head -n1 "$f" 2>/dev/null || true)
    case "$first" in
        *bash*|*"/bin/sh"*|*"env sh"*)
            # В rofi-emoji.sh после exit идёт блок данных ### DATA ### — отрезаем его.
            bash -n <(sed '/^### DATA ###$/q' "$f") || { echo "bash -n failed: $f"; fail=1; }
            ;;
    esac
done < <(find copy stow -type f \( -name '*.sh' -o -path '*/bin/*' \) -print0)

# 2. Синтаксис Lua-конфигов.
if command -v luac >/dev/null 2>&1; then
    while IFS= read -r -d '' f; do
        luac -p "$f" || { echo "luac -p failed: $f"; fail=1; }
    done < <(find stow -type f -name '*.lua' -print0)
fi

# 3. Проверка Hyprland-конфига (если Hyprland установлен и конфиг развёрнут).
if command -v Hyprland >/dev/null 2>&1 && [[ -f "$HOME/.config/hypr/hyprland.lua" ]]; then
    out=$(mktemp)
    timeout 15 Hyprland --verify-config -c "$HOME/.config/hypr/hyprland.lua" >"$out" 2>&1 || true
    if ! grep -q 'config ok' "$out"; then
        echo "Hyprland --verify-config failed:"
        tail -40 "$out"
        fail=1
    fi
    rm -f "$out"
fi

# 4. install.sh --dry-run.
if ! ./install.sh --dry-run --no-pkgs --no-aur --no-links >/dev/null 2>&1; then
    echo "install.sh --dry-run failed"
    fail=1
fi

# 5. Сверка keybinds.lua и .keybinds: каждый бинд из Lua должен быть в справке.
python3 - <<'PY' || fail=1
import re
from pathlib import Path

def norm(s):
    s = s.lower().strip().replace('control', 'ctrl')
    parts = [p.strip() for p in s.split('+') if p.strip()]
    mods = sorted([p for p in parts if p in ('super', 'ctrl', 'alt', 'shift')])
    keys = [p for p in parts if p not in ('super', 'ctrl', 'alt', 'shift')]
    keys = ['enter' if k == 'return' else 'escape' if k == 'esc' else k for k in keys]
    return '+'.join(mods + keys)

def parse_help(text):
    known = set()
    for line in text.splitlines():
        if ' | ' not in line:
            continue
        combo = line.split(' | ')[0].strip()
        parts = [p.strip() for p in combo.split('+')]
        if not parts:
            continue
        keypart, mods = parts[-1], parts[:-1]
        keys = []
        if keypart.startswith('Свайп'):
            continue
        elif keypart.startswith('ЛКМ'):
            keys = ['mouse:272']
        elif keypart.startswith('ПКМ'):
            keys = ['mouse:273']
        elif keypart.startswith('Колёсико вниз'):
            keys = ['mouse_down']
        elif keypart.startswith('Колёсико вверх'):
            keys = ['mouse_up']
        elif keypart == 'Стрелки':
            keys = ['left', 'right', 'up', 'down']
        elif '/' in keypart:
            keys = [x.strip() for x in keypart.split('/')]
        elif re.match(r'^\d-\d$', keypart):
            a, b = keypart.split('-')
            keys = [str(n) if n != 10 else '0' for n in range(int(a), int(b) + 1)]
        elif keypart in ('Print', 'Скриншот'):
            keys = ['f12']
        else:
            keys = [keypart]
        for k in keys:
            known.add(norm(' + '.join(mods + [k])))
    return known

lua_path = Path('stow/hypr/.config/hypr/lua57/configs/keybinds.lua')
help_path = Path('stow/hypr/.config/hypr/.keybinds')
lua = lua_path.read_text()
lua_main = re.sub(r'hl\.define_submap\([^\n]*function\(\).*?\nend\)', '', lua, flags=re.S)
binds = re.findall(r'hl\.bind\("([^"]+)"', lua_main)
known = parse_help(help_path.read_text())
missing = [b for b in binds if norm(b) not in known]
if missing:
    print('keybinds: в .keybinds нет записей для:')
    for b in missing:
        print('  -', b)
    raise SystemExit(1)
PY

if [ "$fail" -eq 0 ]; then
    echo "check.sh: OK"
fi
exit "$fail"
