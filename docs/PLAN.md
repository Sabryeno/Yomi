# Yomi (يومي): approved plan

Personal daily-life app for one owner, plus a small family circle.
Android first (Samsung), iOS later. Local first, encrypted, no analytics.

Design: [docs/design/yomi-design.html](design/yomi-design.html) (palette C, olive + gold, 60/30/10).

## Decisions

| Topic | Decision |
|---|---|
| Stack | Flutter (Dart) + small Kotlin modules for SMS, notification listener, widgets, quick-settings tile |
| Database | Drift + SQLCipher, key in Android Keystore |
| App lock | Biometric + PIN; Finance, Family health and Documents lockable separately |
| Languages | English on first launch, Arabic switch (full RTL) |
| Fonts | IBM Plex Sans + IBM Plex Sans Arabic, bundled |
| Colours | 60% ivory `#F7F6F1` / ink `#12150F`, 30% olive `#4B5D3A` / `#A9BE8A`, 10% gold `#D4A017` / `#E0B33A` |
| Calendar | Built-in Personal + Work calendars; Personal syncs two-way with Google via Android CalendarContract |
| AI parsing | Claude Haiku 5.5, user's own key in Keystore, spend limit set in the Anthropic console |
| Speech-to-text | OpenAI `gpt-4o-mini-transcribe` (pluggable; bake-off on real voice notes in Phase 1), queue when offline |
| Prayer times | `adhan` with the Dubai preset (Fajr 18.2°, Isha 18.2°), validated against the official Awqaf timetable, per-prayer minute offsets |
| Hijri | Umm al-Qura with ±1 day adjustment |
| Azkar | Hisn al-Muslim, verbatim, with source reference and repeat count per zikr |
| SMS | `personal` flavour (APK, RECEIVE_SMS + READ_SMS) and `play` flavour (notification listener only). Play does not allow SMS permissions for non-default SMS apps, even on internal testing |
| Bank | ADCB (`ADCBAlert`), SMS and app notifications, deduplicated |
| People | No names built into the app. On first launch each user enters their own name and adds their people (name, relation, optional city). Kids supported |
| Family Circle | People the user invites get a web app (iOS + Android). Daily Salah summary only ("5/5 today"), both ways. Stickers and comments, requests, wishlists, shared plans. Firebase (Analytics off), phone-number sign-in |
| Budget | Month starts on the 1st, week starts Monday, currency AED (EGP etc. per record) |

## Navigation

Today · Plan (Calendar, Tasks, Work, Goals) · Deen · Family (Household, Parents, Family Circle) · Money (Overview, Inbox, Transactions, Budgets, Wishlist, Assets). Gold mic button on every tab. Settings from Today.

## What leaves the phone

| What | Sent to | When |
|---|---|---|
| Audio of one voice note | OpenAI (speech-to-text) | Each voice note |
| Transcript + date/time, timezone, today's prayer times, category names, first names and relations | Anthropic (Claude Haiku 5.5) | Each voice note |
| One unreadable bank SMS, card digits masked | Anthropic | Only if the rules fail and the fallback is on |
| Personal calendar events | Google, via Android's own calendar sync | Continuous |
| Daily Salah/azkar summary, stickers, comments, requests, wishlists, shared plans | Firebase (Family Circle) | Only what you switch on |
| Encrypted backup | Your Google Drive app folder | Only if enabled |

Never sent: the database, transactions, health notes, documents, photos. No analytics, ads or trackers.

## Phases

| Phase | Contents |
|---|---|
| 0 | Repo, CI builds, design, ADCB parser + tests, first-run setup (own name and people) |
| 1 | App shell, EN/AR + RTL, app lock, Today, Deen (prayers, azkar, logs), Goals, Finance (manual, SMS + notification sync, inbox, budgets, alerts), voice for tasks and expenses, mic widget + quick-settings tile, speech-to-text bake-off |
| 2 | Calendar (built-in + Google), Work, Family, Parents, notifications centre, voice for all item types, morning briefing, month-end forecast, money sent home |
| 2.5 | Family Circle + Yomi Family web app |
| 3 | Wishlist + shopping, Assets, backup and export, other widgets |
| 4 | Evening review, habits, Quran wird + Qibla, bills, documents expiry, savings + zakat, weekly insights, lent and borrowed, receipt scan, car file, Friday mode, place reminders, search, monthly PDF report. Later: Health Connect, Ramadan mode, Wear OS |

Each phase ends with an APK, a test list for the phone, and a pause for feedback.
