# FlickRate product scope

## Product promise

FlickRate is an entertainment-first discovery and opinion product. Users find films and series, save them, write a short review and choose a distinctive verdict.

## Verdict vocabulary

| Stable code | UI label | Meaning |
|---|---|---|
| `goated_fr` | GOATED FR 🐐 | All-time legendary |
| `absolute_cinema` | ABSOLUTE CINEMA 🎬 | Exceptional craft |
| `peak_content` | PEAK CONTENT 🔥 | Outstanding entertainment |
| `hidden_gem` | HIDDEN GEM 💎 | Underrated pick |
| `dil_se_recommended` | DIL SE RECOMMENDED ❤️ | Loved and recommended |
| `worth_the_hype` | WORTH THE HYPE 👀 | Lived up to expectations |
| `timepass_pro_max` | TIMEPASS PRO MAX 🍿 | Fun casual watch |
| `one_time_watch` | ONE-TIME WATCH 😐 | Worth watching once |
| `mid_af` | MID AF 🥱 | Average |
| `overhyped_bro` | OVERHYPED BRO 📢 | Hype exceeded quality |
| `disappointing` | KYA HI DEKH LIYA 💀 | Disappointing |
| `skip_kar_bhai` | SKIP KAR BHAI 🚮 | Not recommended |

## Analytics contract

The mobile build only derives analytics from the current device's user-created reviews and watchlist. It does not display invented community totals. Once user accounts and cloud review storage exist, server aggregates should be clearly marked with their calculation window and sample size.

## Current MVP capabilities

- Real title fallback data and TMDB poster image paths.
- Optional live trending/search via a private backend token.
- Local review, watchlist, polling and taste analytics.

## Not yet part of this bundle

- Firebase sign-in and cloud identity.
- Multi-user review publishing, likes, comments, follows and notifications.
- Server-side poll persistence and moderation.
- Full web/SEO application.
