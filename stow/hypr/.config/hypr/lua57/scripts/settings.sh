#!/usr/bin/env bash

theme="$HOME/.config/rofi/themes/rofi-hypr-menu.rasi"
setting="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../configs" && pwd)/configs.lua"
rofi_vars="$HOME/.config/rofi/rofi-vars.rasi"
dunst="$HOME/.config/dunst/dunstrc"
changed=0

current_value() {
    awk -F= -v key="$1" '
        {
            name = $1
            gsub(/[[:space:]]/, "", name)
            if (name == key) {
                value = $2
                gsub(/[[:space:],]/, "", value)
                print value
                exit
            }
        }
    ' "$setting"
}

menu() {
    local prompt="$1" message="$2" options="$3" selected
    message="<span foreground='#edbdcf' weight='bold'>ВНЕШНИЙ ВИД</span>  <span foreground='#8e909a'>·  $message</span>"
    selected=$(printf '%s\n' "$options" | rofi -dmenu -i -no-custom -markup-rows \
        -config "$theme" -p "$prompt" -mesg "$message") || return 1
    printf '%s' "$selected"
}

edit_value() {
    local key="$1" label="$2" hint="$3" pattern="$4" existing value
    existing=$(current_value "$key")
    value=$(printf '\n' | rofi -dmenu -i -filter "$existing" \
        -config "$theme" -p "$label" \
        -mesg "Сейчас: $existing  ·  $hint") || return 1

    if [[ ! "$value" =~ $pattern ]]; then
        rofi -e "Неверное значение: $value" -config "$theme"
        return 0
    fi
    [[ "$value" != "$existing" ]] || return 0

    case "$key" in
        border)
            sed -i "s/^[[:space:]]*border = .*/    border = $value,/" "$setting"
            sed -i "s/frame_width = .*/frame_width = $value/" "$dunst"
            sed -i "s/border-size: .*/border-size: ${value}px;/" "$rofi_vars"
            ;;
        rounding)
            sed -i "s/^[[:space:]]*rounding = .*/    rounding = $value,/" "$setting"
            sed -i "s/radius: .*/radius: ${value}px;/" "$rofi_vars"
            sed -i "s/radius-second: .*/radius-second: $((value / 2))px;/" "$rofi_vars"
            sed -i "s/^[[:space:]]*corner_radius[[:space:]]*= .*/corner_radius = $((value / 2))/" "$dunst"
            ;;
        inner_gap|outer_gap|blur_size|blur_passes|opacity_act|opacity_deact|shadow_range)
            sed -i "s/^[[:space:]]*$key = .*/    $key = $value,/" "$setting"
            ;;
    esac
    changed=1
}

while :; do
    border=$(current_value border)
    rounding=$(current_value rounding)
    inner_gap=$(current_value inner_gap)
    outer_gap=$(current_value outer_gap)
    blur_size=$(current_value blur_size)
    blur_passes=$(current_value blur_passes)
    opacity_act=$(current_value opacity_act)
    opacity_deact=$(current_value opacity_deact)
    shadow=$(current_value shadow_range)

    options=$(printf '%s\n' \
        "Рамка  <span foreground='#8e909a'>·  ${border} px</span>" \
        "Скругление  <span foreground='#8e909a'>·  ${rounding} px</span>" \
        "Отступ между окнами  <span foreground='#8e909a'>·  ${inner_gap} px</span>" \
        "Отступ от края  <span foreground='#8e909a'>·  ${outer_gap} px</span>" \
        "Размытие  <span foreground='#8e909a'>·  ${blur_size} px  /  ${blur_passes} прохода</span>" \
        "Прозрачность  <span foreground='#8e909a'>·  ${opacity_act}  /  ${opacity_deact}</span>" \
        "Тень  <span foreground='#8e909a'>·  ${shadow}</span>" \
        "Готово")

    choice=$(menu "Настройки" "Выберите параметр  ·  Esc — закрыть" "$options") || break

    case "$choice" in
        "Рамка"*) edit_value border "Толщина рамки" "Введите число в пикселях" '^[0-9]+$' || break ;;
        "Скругление"*) edit_value rounding "Скругление углов" "Введите число в пикселях" '^[0-9]+$' || break ;;
        "Отступ между окнами"*) edit_value inner_gap "Интервал между окнами" "Введите число в пикселях" '^[0-9]+$' || break ;;
        "Отступ от края"*) edit_value outer_gap "Отступ от края экрана" "Введите число в пикселях" '^[0-9]+$' || break ;;
        "Размытие"*)
            edit_value blur_size "Размер размытия" "Введите число в пикселях" '^[0-9]+$' || break
            edit_value blur_passes "Проходы размытия" "Введите целое число" '^[0-9]+$' || break
            ;;
        "Прозрачность"*)
            edit_value opacity_act "Прозрачность активного окна" "Значение от 0 до 1" '^(0(\.[0-9]+)?|1(\.0+)?)$' || break
            edit_value opacity_deact "Прозрачность неактивного окна" "Значение от 0 до 1" '^(0(\.[0-9]+)?|1(\.0+)?)$' || break
            ;;
        "Тень"*) edit_value shadow_range "Дальность тени" "0 отключает тень" '^[0-9]+(\.[0-9]+)?$' || break ;;
        "Готово") break ;;
    esac
done

if ((changed)); then
    killall dunst 2>/dev/null || true
    dunst &
    hyprctl reload
    rofi -e "Настройки сохранены и применены." -config "$theme"
fi
