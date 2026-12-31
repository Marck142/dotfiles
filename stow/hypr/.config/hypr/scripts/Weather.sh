#!/usr/bin/env bash
# Погода для Waybar через Open-Meteo (без API-ключа).
# Настройка: ~/.config/waybar/weather.conf
#   WEATHER_CITY="Москва"
set -u

CONF="${XDG_CONFIG_HOME:-$HOME/.config}/waybar/weather.conf"
if [[ -f "$CONF" ]]; then
    # shellcheck disable=SC1090
    source "$CONF"
fi
WEATHER_CITY="${WEATHER_CITY:-Москва}"

CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/waybar-weather"
CACHE_FILE="$CACHE_DIR/last.json"
GEO_CACHE="$CACHE_DIR/geo.json"
mkdir -p "$CACHE_DIR"

CURL=(curl -s --max-time 10 --retry 2 --retry-delay 1)

emit() { # text alt tooltip
    jq -cn --arg t "$1" --arg a "$2" --arg tip "$3" \
        '{text:$t, alt:$a, tooltip:$tip}' | tee "$CACHE_FILE"
}

fail() {
    if [[ -s "$CACHE_FILE" ]]; then
        jq -c '.text += " ⚠"' "$CACHE_FILE" 2>/dev/null || \
            jq -cn '{text:"--", alt:"Ошибка", tooltip:"Нет данных о погоде"}'
    else
        jq -cn '{text:"--", alt:"Ошибка", tooltip:"Нет данных о погоде"}'
    fi
    exit 0
}

fmt_temp() {
    local t
    t=$(LC_ALL=C printf '%.0f' "$1" 2>/dev/null) || { echo "$1"; return; }
    (( t > 0 )) && echo "+$t" || echo "$t"
}

wind_dir() {
    local dirs=(С СВ В ЮВ Ю ЮЗ З СЗ)
    echo "${dirs[$(( ( ${1%.*} + 22 ) % 360 / 45 ))]}"
}

# --- Геокодирование города (с кэшем по названию) ---
LAT=""
LON=""
CITY_LABEL="$WEATHER_CITY"
if [[ -s "$GEO_CACHE" ]] && jq -e --arg city "$WEATHER_CITY" '.query == $city and (.lat|numbers) and (.lon|numbers)' "$GEO_CACHE" >/dev/null 2>&1; then
    LAT=$(jq -r '.lat' "$GEO_CACHE")
    LON=$(jq -r '.lon' "$GEO_CACHE")
    CITY_LABEL=$(jq -r '.name // $city' --arg city "$WEATHER_CITY" "$GEO_CACHE")
fi

if [[ -z "$LAT" || -z "$LON" ]]; then
    geo=$("${CURL[@]}" --get "https://geocoding-api.open-meteo.com/v1/search" \
        --data-urlencode "name=$WEATHER_CITY" \
        --data "count=1&language=ru&format=json") || fail
    LAT=$(jq -r '.results[0].latitude // empty' <<<"$geo" 2>/dev/null)
    LON=$(jq -r '.results[0].longitude // empty' <<<"$geo" 2>/dev/null)
    [[ -n "$LAT" && -n "$LON" ]] || fail
    FOUND_NAME=$(jq -r '.results[0].name // empty' <<<"$geo" 2>/dev/null)
    [[ -n "$FOUND_NAME" ]] && CITY_LABEL="$FOUND_NAME"
    jq -n --arg query "$WEATHER_CITY" --argjson lat "$LAT" --argjson lon "$LON" --arg name "$CITY_LABEL" \
        '{query:$query, lat:$lat, lon:$lon, name:$name}' > "$GEO_CACHE" 2>/dev/null || true
fi

# --- Текущая погода Open-Meteo ---
r=$("${CURL[@]}" "https://api.open-meteo.com/v1/forecast?latitude=$LAT&longitude=$LON&current=temperature_2m,apparent_temperature,relative_humidity_2m,surface_pressure,weather_code,wind_speed_10m,wind_direction_10m&wind_speed_unit=ms&timezone=auto") || fail
jq -e '.current.temperature_2m' <<<"$r" >/dev/null 2>&1 || fail

TEMP=$(jq -r '.current.temperature_2m' <<<"$r")
FEELS=$(jq -r '.current.apparent_temperature' <<<"$r")
HUM=$(jq -r '.current.relative_humidity_2m' <<<"$r")
PRESS=$(jq -r '(.current.surface_pressure * 0.75006) | round' <<<"$r")
WIND="$(jq -r '.current.wind_speed_10m' <<<"$r") м/с, $(wind_dir "$(jq -r '.current.wind_direction_10m' <<<"$r")")"
CODE=$(jq -r '.current.weather_code' <<<"$r")

case "$CODE" in
    0)              DESC="Ясно";                  ICON="☀️";;
    1)              DESC="Преимущественно ясно"; ICON="🌤️";;
    2)              DESC="Переменная облачность"; ICON="⛅";;
    3)              DESC="Пасмурно";              ICON="☁️";;
    45|48)          DESC="Туман";                 ICON="🌫️";;
    51|53|55|56|57) DESC="Морось";               ICON="🌦️";;
    61|63|65|66|67) DESC="Дождь";                ICON="🌧️";;
    71|73|75|77)    DESC="Снег";                 ICON="🌨️";;
    80|81|82)       DESC="Ливень";               ICON="🌧️";;
    85|86)          DESC="Снегопад";             ICON="🌨️";;
    95|96|99)       DESC="Гроза";                ICON="⛈️";;
    *)              DESC="Нет данных";           ICON="🌡️";;
esac

T=$(fmt_temp "$TEMP")
F=$(fmt_temp "$FEELS")

tooltip="${CITY_LABEL}
${DESC}, ${T}°C (ощущается как ${F}°C)
Ветер: ${WIND}
Влажность: ${HUM}%
Давление: ${PRESS} мм рт. ст."

emit "${T}°C" "$DESC" "$tooltip"
