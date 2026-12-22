#!/bin/bash

case $1 in
    ds)
        url="https://chat.deepseek.com/a/chat/s/06eaa027-74a7-4d17-a97e-d3f3eea37b6f"
        ;;
    yt)
        url="https://www.youtube.com"
        ;;
    ai)
        url="https://chat.openai.com"
        ;;
    gem)
        url="https://gemini.google.com/app"
        ;;
    ym)
        url="https://music.yandex.ru"
        ;;
    github)
        url="https://github.com"
        ;;
    ps)
        url="https://www.photopea.com/"
        ;;
    kino)
        url="https://hd.kinopoisk.ru/"
        ;;
    porno)
        url="https://rt.pornhub.com/"
        ;;

    *)
        echo "Usage: $0 {fb|yt|ai|wapp|github}"
        exit 1
        ;;
esac

# Браузер для сайтов-приложений (режим --app). Не зависит от браузера по умолчанию,
# чтобы Яндекс Музыка, Кинопоиск и остальные ссылки из apps.sh оставались в Brave.
app_browser="brave"
if ! command -v "$app_browser" >/dev/null 2>&1; then
    browser_cache="$HOME/.config/hypr/.cache/.browser"
    app_browser=$(grep '^default=' "$browser_cache" 2>/dev/null | awk -F'=' '{print $2}')
fi

if [[ -z "$app_browser" ]]; then
    notify-send "Apps" "Не найден браузер для открытия $url"
    exit 1
fi

case "$app_browser" in
    firefox|zen-browser|floorp)
        # Gecko-браузеры не поддерживают --app, открываем отдельным окном
        "$app_browser" --new-window "$url"
        ;;
    brave|google-chrome-stable|chromium|vivaldi|opera)
        flags=()
        if [[ "$app_browser" == "brave" && -f "$HOME/.config/brave-flags.conf" ]]; then
            while IFS= read -r line; do
                [[ -z "${line//[[:space:]]/}" || "$line" == \#* ]] && continue
                read -r -a extra <<< "$line"
                flags+=("${extra[@]}")
            done < "$HOME/.config/brave-flags.conf"
        else
            flags=(--ozone-platform-hint=auto --ozone-platform=wayland --enable-wayland-ime --enable-gpu-rasterization)
        fi
        "$app_browser" "${flags[@]}" --app="$url"
        ;;
    *)
        "$app_browser" --app="$url"
        ;;
esac
