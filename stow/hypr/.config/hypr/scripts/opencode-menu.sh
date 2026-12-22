#!/usr/bin/env bash

theme="$HOME/.config/rofi/themes/rofi-hypr-menu.rasi"
accent="#edbdcf"
muted="#8e909a"

menu() {
    local prompt="$1" message="$2" items="$3"
    message="<span foreground='$accent' weight='bold'>OPENCODE</span>  <span foreground='$muted'>·  $message</span>"
    printf '%b\n' "$items" | rofi -dmenu -i -no-custom \
        -config "$theme" -p "$prompt" -mesg "$message"
}

fail() {
    rofi -e "$1" -config "$theme"
    exit 1
}

pick_project_dir() {
    local current="$HOME" message choice name dir parent
    local show_hidden=0
    local -a dirs options

    while :; do
        shopt -s nullglob dotglob
        dirs=("$current"/*/)
        shopt -u nullglob dotglob

        options=()
        parent=$(dirname -- "$current")

        for dir in "${dirs[@]}"; do
            name=${dir%/}
            name=${name##*/}
            if (( ! show_hidden )) && [[ "$name" == .* ]]; then
                continue
            fi
            options+=("  $name")
        done

        [[ "$current" == / ]] || options+=("↑  На уровень выше")
        options+=("✓  Выбрать эту папку")

        if (( ! show_hidden )); then
            options+=("Показать скрытые папки")
        else
            options+=("Скрыть скрытые папки")
        fi

        message="Папка: $current  ·  Enter — открыть, Esc — отмена"
        choice=$(printf '%s\n' "${options[@]}" | rofi -dmenu -i -no-custom \
            -config "$theme" -p "Проект" -mesg "$message") || return 1

        case "$choice" in
            "✓  Выбрать эту папку")
                printf '%s\n' "$current"
                return 0
                ;;
            "↑  На уровень выше") current="$parent" ;;
            "Показать скрытые папки") show_hidden=1 ;;
            "Скрыть скрытые папки") show_hidden=0 ;;
            *)
                name=${choice#  }
                [[ -n "$name" && -d "$current/$name" ]] || return 1
                current=$(realpath -- "$current/$name") || return 1
                ;;
        esac
    done
}

for cmd in rofi jq opencode kitty; do
    command -v "$cmd" >/dev/null || fail "Не найдена команда: $cmd"
done

choice=$(menu "OpenCode" "Проекты и сессии" \
    "Новый чат\nПродолжить чат\nУдалить чат\nВыход") || exit 0

session_id=""
case "$choice" in
    "Новый чат")
        project=$(pick_project_dir) || exit 0
        ;;
    "Продолжить чат"|"Удалить чат")
        sessions=$(opencode session list --format json) || fail "Не удалось получить список чатов."
        entries=$(jq -r 'to_entries[] | "\(.key + 1) · \(.value.title // "Без названия" | gsub("[\t\r\n]"; " ")) — \(.value.directory // "папка неизвестна" | gsub("[\t\r\n]"; " "))"' <<< "$sessions") || fail "Не удалось прочитать список чатов."
        [[ -n "$entries" ]] || fail "Сохранённые чаты не найдены."
        mapfile -t session_ids < <(jq -r '.[].id' <<< "$sessions")

        message="<span foreground='$accent' weight='bold'>OPENCODE</span>  <span foreground='$muted'>·  Найдите чат по названию или папке</span>"
        selected=$(printf '%s\n' "$entries" | rofi -dmenu -i -no-custom \
            -config "$theme" -p "Сессии" -mesg "$message") || exit 0
        [[ -n "$selected" ]] || exit 0
        selected_index=${selected%% · *}
        [[ "$selected_index" =~ ^[0-9]+$ ]] || fail "Не удалось определить выбранный чат."
        session_id=${session_ids[selected_index - 1]:-}
        [[ -n "$session_id" ]] || fail "Выбранный чат не найден."

        if [[ "$choice" == "Удалить чат" ]]; then
            title=$(jq -r --arg id "$session_id" '.[] | select(.id == $id) | .title // "Без названия"' <<< "$sessions")
            confirm=$(printf '%s\n' "Оставить" "Удалить чат" | rofi -dmenu -i -no-custom \
                -config "$theme" -p "Подтверждение" \
                -mesg "Удалить сессию «$title»? Это действие нельзя отменить.") || exit 0
            [[ "$confirm" == "Удалить чат" ]] || exit 0
            opencode session delete "$session_id" || fail "Не удалось удалить чат."
            rofi -e "Чат «$title» удалён." -config "$theme"
            exit 0
        fi

        project=$(jq -r --arg id "$session_id" '.[] | select(.id == $id) | .directory // empty' <<< "$sessions")
        [[ -d "$project" ]] || fail "Папка чата недоступна: $project"
        ;;
    *) exit 0 ;;
esac

model_choice=$(menu "Модель" "Выберите модель для сессии" \
    "По умолчанию\nВыбрать модель\nОтмена") || exit 0

args=()
if [[ "$model_choice" == "Выбрать модель" ]]; then
    models=$(opencode models) || fail "Не удалось получить список моделей."
    [[ -n "$models" ]] || fail "Доступные модели не найдены."
    model_message="<span foreground='$accent' weight='bold'>OPENCODE</span>  <span foreground='$muted'>·  Поиск модели по названию или провайдеру</span>"
    model=$(printf '%s\n' "$models" | rofi -dmenu -i -no-custom \
        -config "$theme" -p "Модель" \
        -mesg "$model_message") || exit 0
    [[ -n "$model" ]] || exit 0

    provider=${model%%/*}
    model_id=${model#*/}
    [[ -n "$provider" && "$provider" != "$model" && -n "$model_id" ]] || fail "Не удалось разобрать модель: $model"

    if [[ -n "$session_id" ]]; then
        payload=$(jq -n --arg provider "$provider" --arg id "$model_id" \
            '{model: {providerID: $provider, id: $id}}')
        opencode api post "/api/session/$session_id/model" --data "$payload" >/dev/null \
            || fail "Не удалось выбрать модель для чата."
    else
        payload=$(jq -n --arg dir "$project" --arg provider "$provider" --arg id "$model_id" \
            '{location: {directory: $dir}, model: {providerID: $provider, id: $id}}')
        created=$(opencode api post /api/session --data "$payload") \
            || fail "Не удалось создать чат с выбранной моделью."
        session_id=$(jq -r '.data.id // empty' <<< "$created")
        [[ -n "$session_id" ]] || fail "Не удалось создать чат с выбранной моделью."
    fi
elif [[ "$model_choice" == "Отмена" ]]; then
    exit 0
fi

[[ -z "$session_id" ]] || args+=(--session "$session_id")
exec kitty --title OpenCode --directory "$project" opencode "${args[@]}"
