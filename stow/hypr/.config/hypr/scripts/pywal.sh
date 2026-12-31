#!/bin/bash
set -uo pipefail

scripts_dir="$HOME/.config/hypr/scripts"
cache_dir="$HOME/.config/hypr/.cache"
current_wallpaper="$cache_dir/current_wallpaper.png"
mode_file="$cache_dir/.current_mode"

# Генерируем палитру pywal (если есть текущие обои).
if [[ -f "$current_wallpaper" ]]; then
    rm -rf "$HOME/.cache/wal/schemes"
    if [[ -f "$mode_file" ]]; then
        case "$(cat "$mode_file" 2>/dev/null || true)" in
            dark)  wal -q -e -i "$current_wallpaper" ;;
            light) wal -q -e -l -i "$current_wallpaper" ;;
            *)     wal -q -e -i "$current_wallpaper" ;;
        esac
    else
        wal -q -e -i "$current_wallpaper"
    fi
fi

colors_file="$HOME/.cache/wal/colors.json"
if [[ ! -f "$colors_file" ]]; then
    echo "Colors file not found!" >&2
    exit 1
fi

copy_color() {
    local src="$1" dst="$2"
    [[ -f "$src" ]] || return 0
    mkdir -p "$(dirname "$dst")" || return 0
    [[ -L "$dst" ]] && rm -f "$dst"
    cp -f "$src" "$dst" || true
}

# Hyprland-палитра (используется Lua-конфигом при reload).
copy_color "$HOME/.cache/wal/colors-hyprland.conf" "$HOME/.config/hypr/configs/colors-hyprland.conf"

# Kitty: цвета + аккуратное обновление рамок активного окна.
kitty_colors="$HOME/.cache/wal/colors-kitty.conf"
kitty_conf="$HOME/.config/kitty/kitty.conf"
if [[ -f "$kitty_colors" ]]; then
    active_border_color=$(awk '$1 == "foreground" { print $2; exit }' "$kitty_colors")
    inactive_border_color=$(awk '$1 == "color5" { print $2; exit }' "$kitty_colors")
    if [[ -f "$kitty_conf" && -n "$active_border_color" && -n "$inactive_border_color" ]]; then
        sed -i -E \
            -e "s/^active_border_color .*/active_border_color ${active_border_color}/" \
            -e "s/^inactive_border_color .*/inactive_border_color ${inactive_border_color}/" \
            "$kitty_conf"
    fi
    copy_color "$kitty_colors" "$HOME/.config/kitty/colors-kitty.conf"
    if pgrep -x kitty >/dev/null 2>&1; then
        # shellcheck disable=SC2046
        kill -SIGUSR1 $(pgrep -x kitty) 2>/dev/null || true
    fi
fi

# Rofi, Waybar, SwayNC, GTK.
copy_color "$HOME/.cache/wal/colors-rofi-dark.rasi" "$HOME/.config/rofi/themes/rofi-colors.rasi"
copy_color "$HOME/.cache/wal/colors-waybar.css" "$HOME/.config/waybar/style/theme.css"
if command -v swaync >/dev/null 2>&1; then
    copy_color "$HOME/.cache/wal/colors-swaync.css" "$HOME/.config/swaync/colors.css"
fi
copy_color "$HOME/.cache/wal/colors.css" "$HOME/.config/gtk-3.0/colors.css"

background_color=$(jq -r '.special.background // empty' "$colors_file")
foreground_color=$(jq -r '.special.foreground // empty' "$colors_file")

# Цвета в monitor.sh (если файл есть).
monitor_setup_script="$scripts_dir/monitor.sh"
if [[ -f "$monitor_setup_script" && -n "$foreground_color" ]]; then
    sed -i -E \
        -e "s/--spinner.foreground .*/--spinner.foreground \"${foreground_color}\" \\\\/" \
        -e "s/--title.foreground .*/--title.foreground \"${foreground_color}\" \\\\/" \
        -e "s/--header.foreground .*/--header.foreground \"${foreground_color}\" \\\\/" \
        -e "s/--selected.foreground .*/--selected.foreground \"${foreground_color}\" \\\\/" \
        -e "s/--cursor.foreground .*/--cursor.foreground \"${foreground_color}\" \\\\/" \
        "$monitor_setup_script"
fi

# VS Code settings.json: правим через jq, не ломая JSON.
vscode_settings_file="$HOME/.config/Code/User/settings.json"
if [[ -f "$vscode_settings_file" && -n "$background_color" && -n "$foreground_color" ]] \
        && jq -e . "$vscode_settings_file" >/dev/null 2>&1; then
    tmp_settings=$(mktemp) || tmp_settings=""
    if [[ -n "$tmp_settings" ]] && jq \
        --arg bg "$background_color" --arg fg "$foreground_color" '
        def setif(k; v): if has(k) then .[k] = v else . end;
        setif("editor.background"; $bg)
        | setif("sideBar.background"; $bg)
        | setif("sideBar.border"; $bg)
        | setif("sideBar.foreground"; $fg)
        | setif("editorGroupHeader.tabsBackground"; $bg)
        | setif("activityBar.background"; $bg)
        | setif("activityBar.border"; $bg)
        | setif("activityBar.foreground"; $fg)
        | setif("tab.activeBackground"; $bg)
        | setif("tab.activeForeground"; $fg)
        | setif("tab.activeBorder"; $bg)
        | setif("tab.border"; $bg)
        | setif("tab.inactiveBackground"; $bg)
        | setif("tab.inactiveForeground"; $fg)
        | setif("terminal.foreground"; $fg)
        | setif("terminal.background"; $bg)
        ' "$vscode_settings_file" > "$tmp_settings"; then
        mv "$tmp_settings" "$vscode_settings_file"
    else
        [[ -n "$tmp_settings" ]] && rm -f "$tmp_settings"
    fi
fi

# Перезапуск/обновление компонентов и Hyprland.
"${scripts_dir}/Refresh.sh"
