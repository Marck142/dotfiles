#!/bin/bash

display() {
    printf '\n  ╔═╗┌─┐┌─┐┌┐┌╔═╗┌─┐┌┬┐┌─┐\n  ║ ║├─┘├┤ │││║  │ │ ││├┤\n  ╚═╝┴  └─┘┘└┘╚═╝└─┘─┴┘└─┘\n  ──────────────────────────\n\n'
}

fail() {
    printf '\n%s\nНажмите Enter для выхода...' "$1" >&2
    read -r
    exit 1
}

for cmd in gum jq opencode; do
    command -v "$cmd" >/dev/null || fail "Не найдена команда: $cmd"
done

display
choice=$(gum choose --header "Что сделать?" --header.foreground 4 \
    --cursor.foreground 4 "Новый чат" "Существующий чат" "Удалить чат" "Отмена") || exit 0

session_id=""
case "$choice" in
    "Новый чат")
        while :; do
            path=$(gum input --header "Папка проекта (пусто — домашняя папка)" \
                --placeholder "Например: ~/projects/my-app") || exit 0
            case "$path" in
                ""|'~') path="$HOME" ;;
                '~/'*) path="$HOME/${path:2}" ;;
            esac
            if [[ -d "$path" ]]; then
                project=$(realpath -- "$path") || fail "Не удалось определить путь к папке."
                break
            fi
            printf '\nПапка не найдена: %s\n' "$path" >&2
        done
        ;;
    "Существующий чат"|"Удалить чат")
        printf '\nЗагружаю чаты...\n' >&2
        sessions=$(opencode session list --format json) || fail "Не удалось получить список чатов."
        entries=$(jq -r '.[] | [.id, (.title // "Без названия" | gsub("[\t\r\n]"; " ")), (.directory // "" | gsub("[\t\r\n]"; " "))] | @tsv' <<< "$sessions") || fail "Не удалось прочитать список чатов."
        [[ -n "$entries" ]] || fail "Сохранённые чаты не найдены."
        selected=$(gum filter --header "Выберите чат (можно искать по названию или папке)" \
            --header.foreground 4 --indicator.foreground 4 --match.foreground 4 \
            --placeholder "Поиск..." <<< "$entries") || exit 0
        session_id=${selected%%$'\t'*}
        if [[ "$choice" == "Удалить чат" ]]; then
            title=$(jq -r --arg id "$session_id" '.[] | select(.id == $id) | .title // "Без названия"' <<< "$sessions")
            printf '\nЧат: %s\n' "$title"
            gum confirm --default=false "Удалить этот чат?" || exit 0
            opencode session delete "$session_id" || fail "Не удалось удалить чат."
            printf '\nЧат удалён. Нажмите Enter для выхода...'
            read -r
            exit 0
        fi
        project=$(jq -r --arg id "$session_id" '.[] | select(.id == $id) | .directory // empty' <<< "$sessions")
        [[ -d "$project" ]] || fail "Папка чата недоступна: $project"
        ;;
    *) exit 0 ;;
esac

choice=$(gum choose --header "Модель" --header.foreground 4 \
    --cursor.foreground 4 "По умолчанию" "Выбрать модель" "Отмена") || exit 0
args=()
case "$choice" in
    "Выбрать модель")
        printf '\nЗагружаю модели...\n' >&2
        models=$(opencode models) || fail "Не удалось получить список моделей."
        [[ -n "$models" ]] || fail "Доступные модели не найдены."
        model=$(gum filter --header "Выберите модель" --header.foreground 4 \
            --indicator.foreground 4 --match.foreground 4 --placeholder "Поиск модели..." <<< "$models") || exit 0
        args+=(--model "$model")
        ;;
    "Отмена") exit 0 ;;
esac

[[ -z "$session_id" ]] || args+=(--session "$session_id")
cd -- "$project" || fail "Не удалось открыть папку: $project"
exec opencode "${args[@]}"
