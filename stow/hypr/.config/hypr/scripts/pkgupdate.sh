#!/bin/bash

theme="$HOME/.config/rofi/themes/rofi-hypr-menu.rasi"

message="<span foreground='#edbdcf' weight='bold'>СИСТЕМА</span>  <span foreground='#8e909a'>·  Пакетный менеджер обновит установленные пакеты. Сохраните работу перед продолжением.</span>"
if [[ "${1:-}" != "--run-update" ]]; then
    answer=$(printf '%s\n' "Отмена" "Обновить систему" | rofi -dmenu -i -no-custom \
        -config "$theme" -p "Обновление" \
        -mesg "$message") || exit 0
    [[ "$answer" == "Обновить систему" ]] || exit 0
    kitty --title update --hold --override initial_window_width=100c \
        --override initial_window_height=34c sh -c '"$HOME/.config/hypr/scripts/pkgupdate.sh" --run-update'
    exit $?
fi

update_status=1
if command -v pacman >/dev/null 2>&1; then
    aur=$(command -v yay || command -v paru || true)
    if [[ -n "$aur" ]]; then
        "$aur" -Syyu --noconfirm
        update_status=$?
    else
        printf '\nНе найден yay или paru для обновления пакетов.\n'
        update_status=1
    fi
elif command -v dnf >/dev/null 2>&1; then
    sudo dnf update && sudo dnf upgrade -y
    update_status=$?
elif command -v zypper >/dev/null 2>&1; then
    sudo zypper up -y
    update_status=$?
else
    printf '\nНе найден поддерживаемый менеджер пакетов.\n'
    update_status=1
fi

printf '\n'
if ((update_status == 0)); then
    printf 'Обновление завершено.\n'
else
    printf 'Обновление завершилось с ошибкой.\n'
fi
read -r -p "Нажмите Enter, чтобы закрыть это окно..."
