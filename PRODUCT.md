# Product

<!-- impeccable:product-schema 1 -->

## Platform

web (the GitHub Pages site in `docs/`). The product itself is a native macOS app (SwiftUI, macOS 14+); it shares one visual world with the site.

## Users

Pete's coworkers: people at desk jobs on a Mac, mostly not developers, who get the link from Pete. Many have never used a kettlebell. They decide on the page whether to install it, then install it without git. Pete (2026-12-10): the simplest install is a prompt they hand to their own AI assistant (Claude, ChatGPT, Codex…), which runs the one-line installer or walks them through it; the Terminal one-liner and the .dmg stay as alternatives.

## Product Purpose

Kettlebell Buddy is a macOS menu bar app that gets you off your chair and swinging a kettlebell during the workday, and teaches you how if you've never touched one. On the schedule you set (default: every hour 9 to 5 on weekdays, or any interval or exact times) it reminds you to do a 2 to 5 minute session: kettlebell strength, upper-back and neck mobility, leg mobility, or technique practice. Success for the site: a coworker understands what it does and installs it. (Source: README.md.)

## Positioning

A coach that lives on the Mac you already sit at: it interrupts at the right moment, then teaches each move with a 3D mannequin you can rotate and slow down, real-person video, spoken cues and big countdowns, and adapts the plan to how your body feels that morning, down to which side hurts. Free and open source (MIT). (Source: README.md, code.)

## Operating Context

- Reminder: notification first; if unanswered within a few minutes the session window opens without stealing focus. Start, snooze, minimize to the Dock, or skip with a reason. Pause reminders for an hour, the rest of the day, or until turned back on.
- Session window: ordinary Mac window, readable from across the room while you stand next to the desk with a bell.
- Morning check-in: energy plus a front/back body map; pain per area and side (mild, moderate, severe) and a sharp/nerve-pain flag.
- Dashboard tabs: Today, Progress, History, Plan & settings, Exercises (library).
- Equipment: the Yes4All 7.8–40 lb adjustable bell (plate diagram per session) or any set of separate bells in lb or kg.

## Capabilities and Constraints

- 55 moves, each with a 3D mannequin animation (SceneKit), a short real-person video, cues, common mistakes, safety notes and a muscle map; about half have start/end photos.
- Phased beginner program: fundamentals first, swings from week 3. Per-move "too easy / too hard" rating changes weight, reps or both.
- Check-in tailoring: lighter weights, swapped moves or mobility only; one-sided moves run on the good side when one side is moderate or worse; stretches add a set on a mildly sore side.
- Updates install themselves from GitHub releases (from 1.4.0); `make release VERSION=x.y.z` publishes.
- Not signed with an Apple Developer ID: first launch needs System Settings › Privacy & Security › Open Anyway.
- Web app for phones (2026-12-13): https://petermiles.github.io/kettlebuddy/app/, built from `web/` into `docs/app/`. Same program and screens minus reminders; data in the browser's local storage in the Mac's log.json format, merged both ways by import/export (the Mac copies its log to iCloud Drive › Kettlebell Buddy, and Session › Import Log… merges a phone export).
- macOS 14 or later, Apple silicon and Intel. Data stays local (`~/Library/Application Support/KettlebellCoach/`), plus finished sessions written to the user's own iCloud Drive for an optional Apple Health shortcut; the only network call is the GitHub update check.
- Terminology: "sessions" (never "snacks"), "check-in", "Plan & settings".
- App redesign scope (Pete, 2026-12-10): new visual look only (color, type, components, body map, coach screen); screens and flows stay.

## Brand Commitments

- Name: Kettlebell Buddy (executable, bundle id and data folder keep "KettlebellCoach").
- App icon: `support/AppIcon.icns` (orange tile, black kettlebell). The old look of the site and app is evidence, not a commitment; Pete asked for an entirely new design.
- Voice on the site: Pete, first person. He gave no backstory; keep "I" to plain facts (I made it, it's free, ask me) and invent no motivation.

## Evidence on Hand

- App screenshots: `docs/media/*.webp`, `media/screens/*.png`; debug flags render any screen (`--session`, `--checkin`, `--pain`, `--stage`, `--dashboard --tab N`, `--window-size`).
- Tour video: `docs/media/tour.mp4` (made 2026-12-10; its slides use the old look).
- No testimonials, user counts, press or ratings exist. Do not invent any.

## Product Principles

1. Get people moving with the least friction: short sessions, honest defaults, easy to snooze or skip.
2. Teach, don't assume: every move is shown, cued and explained for someone who has never held a kettlebell.
3. Respect the body: adapt to pain and energy, and say plainly when to see a professional.
4. Stay out of the way: no focus stealing, no accounts, no tracking.

## Accessibility & Inclusion

The app already avoids color-only pain levels (numerals on badges) and gives VoiceOver an adjustable row per body area and side. Keep both.
