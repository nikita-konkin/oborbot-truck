# 2033 — Груз ответственности

Зимнее приключение за рулём ЗИЛа на берегах Невской губы. Впереди у Михи и Оборбота 12 рейсов, а в накладной на заказ ЕЛ-000007 — ёлка весом 7,6 тонны.

[Трейлер, скриншоты и инструкции](https://konkin-nikita.ru/projects/oborbot/) · [English](https://konkin-nikita.ru/en/projects/oborbot/) · [Сообщить об ошибке](https://github.com/nikita-konkin/oborbot-truck/issues/new)

## Скачать игру

| Платформа | Готовая сборка |
| --- | --- |
| Windows x86_64 | [EXE · 659 МБ](https://disk.konkin-nikita.ru/s/EYqPtEGD7Q3ZykC/download) |
| macOS 11+, Intel и Apple Silicon | [ZIP · 504 МБ](https://disk.konkin-nikita.ru/s/w24SCf7NSBe5Kr2/download) |
| Linux Mint x86_64, тестовая версия | [TAR.GZ · 473 МБ](https://disk.konkin-nikita.ru/s/xSekxkaDd8LYJ7L/download) |
| Android 10+, ARM64 и Vulkan, тестовая версия | [APK · 603 МБ](https://disk.konkin-nikita.ru/s/ngigjGjiWEjwHqe/download) |

Версия для macOS не проходила нотариальное заверение Apple. Если возникла проблема с запуском, укажите в сообщении об ошибке версию ОС, видеокарту и текст ошибки. Удалите из журналов ключи, имена пользователей и личные пути.

## Исходный код

Снимок проекта для Godot 4.8. В нём есть игровые сценарии, шейдеры, сцены, тесты и данные мира. Модели, озвучка, музыка, звуковые эффекты, большая часть графики и шрифт Orbita VR Sino в публикацию не входят. Для запуска основной сцены, экспорта игры и тестов мира нужны эти ресурсы. При импорте без них Godot сообщит о недостающих файлах.

- [Главная сцена](game/scenes/main.tscn) и [начало игры](game/scripts/main.gd)
- [Построение мира](game/scripts/world_builder.gd) и [данные](game/data)
- [Логика игры и шейдеры](game/scripts)
- [Тесты](game/tests)

## Проверка без игровых ресурсов

Установите Godot 4.8 и Python 3.10 или новее. Добавьте Godot в PATH под именем godot или укажите путь к исполняемому файлу в переменной окружения GODOT. Из корня репозитория выполните:

```sh
python check.py
```

Скрипт создаёт временный проект и запускает три теста. Они проверяют фильтр сообщений и обработку чатов RUTUBE и YouTube. Тест YouTube использует локальный HTTP-сервер. Ключи API не нужны.

## Авторство и условия

Отдельная лицензия на исходный код игры пока не выбрана. У сторонних материалов свои условия.

- © OpenStreetMap contributors · [ODbL 1.0](https://www.openstreetmap.org/copyright) · [Источники карты и рельефа](game/data/README.txt) · [Архив данных](https://disk.konkin-nikita.ru/s/YSXKAcpRPAz7iKg/download)
- [Каталог HYG 4.1](game/assets/sky/CREDITS.md) · CC BY-SA 4.0
- [IBM Plex Mono](game/assets/fonts/ibmplexmono-OFL.txt) и [Tektur](game/assets/fonts/tektur-OFL.txt) · SIL Open Font License
