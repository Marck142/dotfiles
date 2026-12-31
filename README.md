# dotfiles — Hyprland на Arch Linux

Мои конфиги: Hyprland (Lua), Waybar, Rofi, SwayNC, Kitty, Fish + Starship, pywal, SDDM, GRUB.
*My Hyprland rice for Arch Linux: configs + a one-shot dependency installer.*

<!-- Вставьте сюда скриншот: ![screenshot](screenshot.png) -->

## Установка

Нужна свежая установка Arch Linux (например, через `archinstall`) и обычный пользователь с sudo.

```bash
sudo pacman -S --needed git
git clone https://github.com/ВАШ_ЛОГИН/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh --dry-run      # посмотреть, что будет сделано
./install.sh                # пакеты (pacman + AUR) и раскладка конфигов
```

Опции: `--no-pkgs`, `--no-aur`, `--no-links`, `--system` (системные файлы из `system/`: тема SDDM и GRUB).

Конфиги из `stow/<приложение>/` и `copy/` копируются в домашнюю папку.
Заменяемые файлы и ссылки переносятся в `~/.dotfiles-backup-*`.
Неразрешимые исходные ссылки пропускаются с предупреждением.
Перед коммитом или перезаходом в сессию можно проверить конфиги: `./check.sh` (bash/luac, `Hyprland --verify-config`, `install.sh --dry-run`, сверка `.keybinds` с `keybinds.lua`).

## После установки
1. Положите обои в `~/Pictures/Wallpapers`: при выборе обоев (пикер `Super+Shift+W`) цвета обновятся автоматически.
2. Перезагрузитесь, выберите сессию Hyprland. Во время установки также ставятся и включаются плагины `hyprfocus`, `dynamic-cursors`, `omarchy-fx`, `hyprglass` и `hyprexpo` через `hyprpm`. `omarchy-fx` устанавливается из [Marck142/omarchy-fx](https://github.com/Marck142/omarchy-fx), `hyprexpo` — из [sandwichfarm/hyprexpo](https://github.com/sandwichfarm/hyprexpo) (обзор воркспейсов на `Super+Tab`).

## Что подправить под себя
- Видеодрайвер, микрокод процессора (`intel-ucode`/`amd-ucode`) и прочее железо в списки не входят.
- Раскладка, мониторы, автозапуск: `~/.config/hypr`.
- Погода для Waybar: укажите город в `~/.config/waybar/weather.conf` (`WEATHER_CITY="Москва"`), API-ключ не нужен (Open-Meteo).

## Заметки
- Цвета pywal копируются скриптом `pywal.sh` после генерации, поэтому повторно запускайте его при смене палитры.
- Фон SDDM и обои не входят в репозиторий.
- Обои: Skwd v2 (`skwd-wall-v2`, `skwd-deck`, `skwd-paper` из AUR) — сервис `skwd-walld.service`, пикер на `Super+Shift+W`, случайные обои на `Super+W`. Конфиг: `~/.config/skwd-wall-v2/config.json` (`display.fillMode: "span"` для двух мониторов). Смена обоев сама перегенерирует цвета через `postProcessing` → `skwd_v2_callback.sh` → `pywal.sh`.
- Панорама по воркспейсам на одном мониторе: лёгкий слой `scrollwall` (`~/.local/bin/skwd_v2_parallax`, собирается `~/.local/bin/rebuild-scrollwall`). На двух мониторах и для видео он отключается, работает штатный span/видео-рендер Skwd.
- Старый v1-стек (`skwd_callback.sh`, `skwd-span-apply` / `skwd-span-boot` / `skwd-span-watchdog`, `stow/quickshell/`) оставлен для отката: достаточно вернуть бинды/`exec.lua` на `skwd-daemon` и запустить `systemctl --user disable --now skwd-walld && systemctl --user enable --now skwd-daemon`.
- Установка Skwd v2 без root (если нет pacman/AUR-пакетов): `~/.local/bin/setup-skwd-v2-local` распакует релиз в `~/.local/share/skwd-v2/root` и сделает симлинки в `~/.local/bin`.
- Уведомление о 80% памяти вынесено в systemd-таймер `hypr-mem-warn.timer` (без вечного цикла `system.sh`).
- Погода работает через Open-Meteo без API-ключа: достаточно указать город в локальном `~/.config/waybar/weather.conf` (`WEATHER_CITY="Москва"`, файл в `.gitignore`). `install.sh` спрашивает город при установке, по умолчанию — Москва.
- Локальный `hyprexpo.so` можно пересобрать после обновления Hyprland командой `~/.local/bin/rebuild-hyprexpo`.
- После обновления Hyprland повторите `hyprpm update`, чтобы пересобрать плагины под новый ABI.
