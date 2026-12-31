#!/bin/bash
# Пост-обработка Skwd v2: pywal-цвета, кэш обоев и тема SDDM.
NEW_WALL="${1:-}"
WALL_TYPE="${2:-static}"
WALL_NAME_HINT="${3:-}"
WALL_THUMB="${4:-}"

export cacheDir="$HOME/.config/hypr/.cache"
export thmbDir="${cacheDir}/thumbs"
scripts_dir="$HOME/.config/hypr/scripts"
mkdir -p "$thmbDir"
chmod u+w "$thmbDir" 2>/dev/null || true

baseName="$(basename "${WALL_NAME_HINT:-$NEW_WALL}")"
wallName="${baseName%.*}"
wallName="${wallName%.*}"
printf '%s\n' "$wallName" > "${cacheDir}/.wallpaper"

TARGET_IMG=""
if [ "$WALL_TYPE" = "video" ]; then
    TARGET_IMG="${cacheDir}/video_frame.png"
    if [ ! -s "$TARGET_IMG" ] || [ -n "$NEW_WALL" ]; then
        rm -f "$TARGET_IMG"
        if [ -n "$NEW_WALL" ] && [ -f "$NEW_WALL" ]; then
            ffmpeg -ss 00:00:00 -i "$NEW_WALL" -vframes 1 -q:v 2 "$TARGET_IMG" >/dev/null 2>&1 || true
        fi
    fi
    if [ ! -s "$TARGET_IMG" ] && [ -n "$WALL_THUMB" ] && [ -f "$WALL_THUMB" ]; then
        magick "$WALL_THUMB" -quality 92 "$TARGET_IMG" >/dev/null 2>&1 || cp -f "$WALL_THUMB" "$TARGET_IMG" 2>/dev/null || true
    fi
    [ -s "$TARGET_IMG" ] && ln -sf "$TARGET_IMG" "${cacheDir}/current_wallpaper.png"
else
    if [ -f "$NEW_WALL" ]; then
        TARGET_IMG="$NEW_WALL"
        ln -sf "$TARGET_IMG" "${cacheDir}/current_wallpaper.png"
    elif [ -f "$WALL_THUMB" ]; then
        TARGET_IMG="$WALL_THUMB"
        ln -sf "$TARGET_IMG" "${cacheDir}/current_wallpaper.png"
    fi
fi

# Панорама по воркспейсам — запускаем сразу, до pywal/превью/SDDM,
# чтобы новые обои появлялись без задержки и без двойного переключения.
[ -x "$HOME/.local/bin/skwd_v2_parallax" ] && \
    "$HOME/.local/bin/skwd_v2_parallax" "$NEW_WALL" "$WALL_TYPE" >/dev/null 2>&1 || true

if [ -n "$TARGET_IMG" ] && [ -f "$TARGET_IMG" ]; then
    # Автоматическая перегенерация цветов (pywal + все приложения + Hyprland).
    "$scripts_dir/pywal.sh" >/dev/null 2>&1 || true

    if [ ! -e "${thmbDir}/${wallName}.sqre" ]; then
        magick "${TARGET_IMG}"[0] -strip -thumbnail 500x500^ -gravity center -extent 500x500 \
            "${thmbDir}/${wallName}.sqre" 2>/dev/null || true
    fi
    if [ ! -e "${thmbDir}/${wallName}.blur" ]; then
        magick "${TARGET_IMG}"[0] -strip -scale 70% -blur 0x10 -resize 100% \
            "${thmbDir}/${wallName}.blur" 2>/dev/null || true
    fi
    if [ ! -e "${thmbDir}/${wallName}.quad" ] && [ -f "${thmbDir}/${wallName}.sqre" ]; then
        magick "${thmbDir}/${wallName}.sqre" \
            \( -size 500x500 xc:white -fill "rgba(0,0,0,0.7)" \
               -draw "polygon 400,500 500,500 500,0 450,0" \
               -fill black \
               -draw "polygon 500,500 500,0 450,500" \) \
            -alpha Off -compose CopyOpacity -composite \
            "${thmbDir}/${wallName}.png" 2>/dev/null && \
            mv "${thmbDir}/${wallName}.png" "${thmbDir}/${wallName}.quad"
    fi
    [ -f "${thmbDir}/${wallName}.blur" ] && cp -f "${thmbDir}/${wallName}.blur" "${cacheDir}/wall.blur"
    [ -f "${thmbDir}/${wallName}.quad" ] && cp -f "${thmbDir}/${wallName}.quad" "${cacheDir}/wall.quad"
fi

"$scripts_dir/sddm_theme.sh" >/dev/null 2>&1 || true
