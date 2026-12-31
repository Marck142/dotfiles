#!/bin/bash

# Закрываем открытый rofi при обновлении темы.
if pidof rofi >/dev/null 2>&1; then
    pkill rofi
fi

# SwayNC перечитывает конфиг без перезапуска; запускаем только если не работает.
if command -v swaync >/dev/null 2>&1; then
    if pgrep -x swaync >/dev/null 2>&1; then
        swaync-client -rs >/dev/null 2>&1 || true
    else
        (swaync >/dev/null 2>&1 &)
    fi
fi

if pgrep -x waybar >/dev/null 2>&1; then
    pkill -SIGUSR2 waybar 2>/dev/null || true
fi

hyprctl reload >/dev/null 2>&1
exit 0
