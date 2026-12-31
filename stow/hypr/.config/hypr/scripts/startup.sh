#!/bin/bash
scripts_dir="$HOME/.config/hypr/scripts"
wallpaper="$HOME/.config/hypr/.cache/current_wallpaper.png"

if [[ -d "/usr/share/openbangla-keyboard" ]]; then
    pgrep -x fcitx5 >/dev/null || (fcitx5 &> /dev/null &)
fi

"$scripts_dir/notification.sh" sys >/dev/null 2>&1 &

# Цвета и кэш обоев обычно уже созданы skwd_callback при смене обоев.
# На первом входе, если кэша ещё нет, генерируем один раз.
if [[ ! -f "$HOME/.cache/wal/colors.json" && -f "$wallpaper" ]]; then
    "$scripts_dir/wallcache.sh" >/dev/null 2>&1 || true
    "$scripts_dir/pywal.sh" >/dev/null 2>&1 || true
fi

# Восстановление span-раскладки для старого skwd-daemon (v1).
# В режиме skwd-walld (v2) обои рисует сам демон.
if pgrep -x skwd-daemon >/dev/null 2>&1; then
    ( "$HOME/.local/bin/skwd-span-boot" >/dev/null 2>&1 & )
fi

# Долгоживущие процессы сессии: запускаем по одному разу.
pgrep -x waybar >/dev/null || (waybar >/dev/null 2>&1 &)
pgrep -x swaync >/dev/null || (swaync >/dev/null 2>&1 &)
pgrep -x hypridle >/dev/null || (hypridle >/dev/null 2>&1 &)
pgrep -x pypr >/dev/null || (pypr >/dev/null 2>&1 &)
"$scripts_dir/polkit.sh" >/dev/null 2>&1 &

# История буфера: после записи сигналим waybar (сигнал 7) обновить счётчик.
pgrep -f 'wl-paste --type text --watch' >/dev/null || \
    (wl-paste --type text --watch "$scripts_dir/cliphist_watch.sh" >/dev/null 2>&1 &)
pgrep -f 'wl-paste --type image --watch' >/dev/null || \
    (wl-paste --type image --watch "$scripts_dir/cliphist_watch.sh" >/dev/null 2>&1 &)

"$scripts_dir/default_browser.sh" >/dev/null 2>&1 &
