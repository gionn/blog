---
layout: post
title: My self-hosted running stack, built around a cheap Xiaomi band
permalink: /2026/running-stack/
image: /images/2026/running-stack-hero.png
excerpt: |
    <p>A cheap Xiaomi band, a Raspberry Pi, a self-hosted dashboard, a small Android app and Claude Code: how my running data gets from my wrist to my training plan, and what broke along the way.</p>
tags:
  - android
  - open-source
  - running
  - self-hosted
  - ai
---

I recently started **running**, after a couple of years of just walking. Someone
may call it a mid-life crisis.

Around the same time, I have been living a **self-hosting renaissance** with the
help of Claude. In the past I was hacking things together during weekends, and
it was a constant fight between the time I had and whether it was really worth
it. Now time is not a constraint anymore.

I didn't want to buy a new watch before even reaching my **first 60 km**, so I
kept my cheap Xiaomi Smart Band 7. After a few runs I realized the Mi Fitness
app is a bit crap, and I needed a better way to get my running data and
real-time feedback.

## The whole thing at a glance

```
Smart Band 7 ──> Runner Cues (live heart rate, metronome, on the phone)
     │
     v
Mi Fitness ──> Strava (for fun with friends)
     │
     v
Xiaomi cloud ──> mi-fitness-sync ──> Dreeve ──> Claude Code
                 └──── Raspberry Pi 4 ────┘         │
                                                    v
                                         training plan, calendar
```

- **Mi Fitness** records the workout and syncs it to the Xiaomi cloud. It can
  also upload to Strava, which I only use to share runs with friends.
- [mi-fitness-sync](https://github.com/kevinkwee/Mi-Fitness-Sync) downloads
  workouts from the Xiaomi cloud and generates FIT files.
- [Dreeve](https://github.com/dreeveapp/dreeve) is a self-hosted sports
  dashboard, with an API and an **MCP server**, that can import FIT files.
- **Claude Code** reads my activities from Dreeve via MCP and helps me with the
  running plan.
- [Runner Cues](https://github.com/gionn/runner-cues) is the app I use
  **during the run** for heart rate warnings and a metronome.

My only manual step is starting the workout on the band. The rest is fully
automated (until the Xiaomi login expires for `mi-fitness-sync`, but I have a
quick workaround for that).

## During the run (Runner Cues app)

Mi Fitness has no spoken heart rate warnings. It does have a **metronome**, but
it takes many taps to set up and it lags when music is playing. So I built
Runner Cues, my **first vibecoded** Android app.

![Metronome tab set to 165 BPM](/images/2026/runner-cues/metronome.png){: width="250"}
![Heart rate tab with a maximum of 160 and a minimum of 120](/images/2026/runner-cues/heart_rate.png){: width="250"}
{: .image-row}

The band can **broadcast the heart rate** over Bluetooth, so the app reads it
directly. It says "Slow down" when I'm over my maximum and "Speed up" when I'm
under the minimum. The metronome goes from 120 to 200 BPM and plays over music
and podcasts. Both work with the **screen locked**, and can start by themselves
with a Mi Fitness workout.

![Metronome settings, with a switch to start with Mi Fitness workouts](/images/2026/runner-cues/metronome_settings.png){: width="250"}
![Heart rate settings, with switches for the minimum heart rate and for starting with Mi Fitness workouts](/images/2026/runner-cues/heart_rate_settings.png){: width="250"}
{: .image-row}

When the band stops measuring, it keeps broadcasting the **last value**, and
nothing marks it as old. The app only trusts a heart rate that keeps changing,
and after 30 seconds on the same number it says "Heart rate lost".

It has no ads, no analytics, and not even the **internet permission**. The code
is GPLv3 and the APK is on
[GitHub releases](https://github.com/gionn/runner-cues/releases).

## After the run: getting my data back

I wanted my history on **my own server**, with the heart rate of every point of
the run. The TCX and GPX files exported by the Mi Fitness app don't have it, but the
data in the Xiaomi cloud does.

A timer on the Raspberry Pi runs mi-fitness-sync a few times a day and drops
the new **FIT files** in a folder that Dreeve watches. There is also a "Sync
now" button on my home dashboard, for when I'm too impatient to wait.

[![Dreeve dashboard with my most recent runs and walks and a heatmap of the year](/images/2026/running-stack/dreeve-dashboard.png)](/images/2026/running-stack/dreeve-dashboard.png)

Each run has its heart rate zones and the **splits per kilometer**:

[![Heart rate zones and per-km splits of a run in Dreeve](/images/2026/running-stack/dreeve-run.png)](/images/2026/running-stack/dreeve-run.png)

The sync job also looks for the **walks I forgot to record**. It goes through the
steps of each minute and turns the ones that look like a walk into an activity.
The first version wanted a steady pace throughout, so it missed every city walk
with a few stops. Now slower minutes count too, with some extra checks to leave
out errands and housework. (I haven't open-sourced this, but let me know if you
want it.)

Everything is backed up off-site with restic.

## Planning: Markdown and an agent

My training plan is a **git repository** of Markdown files. It holds the weekly
plan, a few rules, and an `AGENTS.md` that tells the agent how to use them. The
rules are boring on purpose: keep the effort **easy**, never run two days in a
row, and never squeeze the plan to keep a date.

When I ask for a change, Claude Code reads my recent runs from Dreeve through
**MCP**, checks the weather, updates the plan and adds the next sessions to my
calendar. It also looks for sensor dropouts and keeps a list of **bad
recordings**, so a loose strap doesn't end up breaking the heart rate analysis.

[![Claude Code reviewing my last five runs from Dreeve, with pace, heart rate and splits](/images/2026/running-stack/claude-last-runs.png)](/images/2026/running-stack/claude-last-runs.png)

[![Claude Code planning my next runs, after checking Dreeve, the calendar and the weather](/images/2026/running-stack/claude-plan.png)](/images/2026/running-stack/claude-plan.png)

## What broke along the way

- The Xiaomi cloud has a **page size limit** that made the exporter fail. I
  [reported it](https://github.com/kevinkwee/Mi-Fitness-Sync/issues/5) and the
  fix is merged.
- Distance is stored as the **difference from the previous second**, in
  decimetres. Read it wrong and the splits for each kilometer disappear. The
  fix is in [my fork](https://github.com/gionn/Mi-Fitness-Sync), with a
  [pull request](https://github.com/kevinkwee/Mi-Fitness-Sync/pull/9) open
  upstream.
- The band's **cadence** reads about 10% low, while its step count is right.
- Xiaomi **sessions expire**, and a new login may ask for a captcha or an email
  code. When an export fails, the server now shows me a login page, and a good
  login restarts the export.

## Is it worth it?

Runner Cues, Dreeve and mi-fitness-sync are all **open source**, and I pay no
license for any of them. The scripts that glue them together are still in a
private repository.

The weak point is the **Xiaomi cloud**. The exporter uses an unofficial API, so
it can stop working any day. If it does, Strava still gets a copy of my
workouts, and the history I already have stays on the Pi.

Yes, buying a Garmin would probably have been **much less work**.
