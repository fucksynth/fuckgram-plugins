# fuckgram plugins

These are the official plugins of [fuckgram](https://github.com/fucksynth/fuckgram).
The client uses this repository as a verified source for its plugin catalog
(Settings → Plugins → Plugin catalog), and the channel
[@fuckgramplugins](https://t.me/fuckgramplugins) has one post per plugin.

## The plugins

| Plugin | What it does |
|---|---|
| Material Player | the music player as a Material 3 card over the window, with the track cover |
| Pixel Cat | a pixel cat of 8 breeds walks around the window; pet it, carry it with the mouse |
| Snowfall | snow over the window that piles up at the bottom; the mouse knocks it off |
| Reminders | `/remind 18:30 call mom`, with snooze buttons |
| Pomodoro | a round focus timer over the window |
| Text Tools | `/up`, `/mock`, `/flip`, `/spoiler` and neat typography |
| Dice | `/roll 2d6+3`, `/coin`, `/pick`, `/8ball` |
| Garland | a string of lights along the top of the window |
| Fireflies | glowing fireflies wander over the window |
| Sparkles | little stars trail behind the mouse |
| Confetti | a burst of confetti, also when someone congratulates you |
| Link Cleaner | strips trackers (`utm_*`, `fbclid`, `si`…) from links you send |
| Calculator | `2+2*2=` is sent as `2+2*2 = 6` |
| Exchange Rates | `/cur 100 usd rub` sends the amount at today's rate |
| Keyboard Layout | fixes text typed in the wrong keyboard layout |
| Auto-Reply | answers private chats while you are away |
| API Showcase | every kind of page, menu and drawing a plugin can make |

Material Player 1.3 and Snowfall 1.2 need fuckgram 7.4.7 or newer (the
track cover and the mouse). The client updates itself, so just let it.

## How it's organized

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

| Плагин | Что делает |
|---|---|
| Плеер Material | музыкальный плеер карточкой Material 3 поверх окна, с обложкой трека |
| Пиксельный котик | по окну гуляет пиксельный котик 8 пород, его можно погладить и перенести мышью |
| Снегопад | снег поверх окна копится сугробом внизу, мышью его можно сбить |
| Напоминания | `/напомни 18:30 позвонить маме`, с кнопками «отложить» |
| Помодоро | круглый таймер фокуса поверх окна |
| Работа с текстом | `/up`, `/mock`, `/flip`, `/spoiler` и аккуратная типографика |
| Кубики | `/кубик 2d6+3`, `/монетка`, `/выбери`, `/шар` |
| Гирлянда | огоньки вдоль верха окна |
| Светлячки | светящиеся светлячки бродят по окну |
| Искры | за мышкой тянется шлейф звёздочек |
| Конфетти | залп конфетти, в том числе когда вас поздравляют |
| Чистые ссылки | убирает метки (`utm_*`, `fbclid`, `si`…) из отправляемых ссылок |
| Калькулятор | `2+2*2=` уходит как `2+2*2 = 6` |
| Курсы валют | `/cur 100 usd rub` отправляет сумму по сегодняшнему курсу |
| Раскладка | исправляет текст, набранный не в той раскладке |
| Автоответчик | отвечает в личных чатах, пока вас нет |
| Витрина API | все виды страниц, меню и отрисовки, доступные плагину |

Плееру Material 1.3 и Снегопаду 1.2 нужен fuckgram 7.4.7 или новее
(обложка трека и мышь). Клиент обновляется сам, так что ничего делать не нужно.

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
