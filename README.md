# fuckgram plugins

These are the official plugins of [fuckgram](https://github.com/fucksynth/fuckgram).
The client uses this repository as a verified source for its plugin catalog
(Settings → Plugins → Plugin catalog), and the channel
[@fuckgramplugins](https://t.me/fuckgramplugins) has one post per plugin.

What's where:

- `plugins/<name>/` has the sources: `manifest.json`, `init.lua`,
  `locales/`, `resources/`. The plugin API is described in
  [docs/plugins.md](https://github.com/fucksynth/fuckgram/blob/release/docs/plugins.md).
- `dist/<id>.flua` are the packages built from those sources.
- `index.json` lists the packages, newest first, with their sizes and
  SHA-256. A file that doesn't match is not shown.
- `index.signed.json` is the same index with its Ed25519 signature. This is
  how the client knows the list really comes from us.
- `channel.json` keeps track of the plugin posts in the channel.

## Releasing a plugin

Change the sources, bump `version` in `manifest.json` and push to `main`.
The "Publish plugins" workflow takes it from there:

1. It packs the plugins whose sources changed (`tools/build.py`), updates
   `index.json` and signs it into `index.signed.json` (`tools/sign.py`).
   The catalog picks up the new version within minutes.
2. It posts a new plugin to the channel. For an updated one it replaces the
   file and the caption in its post and sends a short
   "updated: id 1.1 -> 1.2" message, so the channel never keeps old
   versions (`tools/telegram.py`). Posts are in English and stick to the
   technical details: name, id, version, api, permissions, categories,
   languages, size, SHA-256.
3. It commits `dist/`, `index.json`, `index.signed.json` and
   `channel.json` back, so pull before your next push.

Signing needs the secret `CATALOG_SIGNING_KEY` (an Ed25519 key in PEM).
Without it the run fails before anything is posted.

Posting to Telegram needs the repository variable `TELEGRAM_POSTING` = `on`
(nothing is posted without it) and the secret `TELEGRAM_BOT_TOKEN` for a
bot that is an admin of the channel and may post, edit and delete messages.
Two variables are optional: `TELEGRAM_CHAT` (default `@fuckgramplugins`)
and `TELEGRAM_NOTIFY` (`no` turns off the "updated" messages). A bot can
only delete messages younger than 48 hours, so if a plugin is removed later,
its post has to be deleted by hand. The workflow log says which one.

---

Официальные плагины [fuckgram](https://github.com/fucksynth/fuckgram).
Клиент берёт отсюда проверенный каталог плагинов, а в канале
[@fuckgramplugins](https://t.me/fuckgramplugins) у каждого плагина свой пост.

Исходники лежат в `plugins/`, собранные пакеты в `dist/`. Список пакетов с
размерами и SHA-256 — в `index.json`, а `index.signed.json` — тот же список
с подписью Ed25519: по ней клиент понимает, что каталог настоящий.

Чтобы выпустить плагин, поменяйте исходники и `version` в манифесте и
запушьте в `main`. Дальше всё делает workflow «Publish plugins»: соберёт
пакеты, обновит и подпишет индекс (каталог увидит новую версию через пару
минут), выложит новый плагин в канал или заменит файл и подпись в посте
обновлённого и напишет короткое «updated: id 1.1 -> 1.2». Старых версий в
канале не остаётся. Посты только на английском и только с техническими
данными (id, версия, права, размер, SHA-256).

Для подписи нужен секрет `CATALOG_SIGNING_KEY` (ключ Ed25519 в PEM), без
него запуск останавливается до публикации. Для канала нужны переменная
репозитория `TELEGRAM_POSTING` = `on` (без неё в канал ничего не уходит) и
секрет `TELEGRAM_BOT_TOKEN`: бот должен быть админом канала с правом
публиковать, редактировать и удалять сообщения.
