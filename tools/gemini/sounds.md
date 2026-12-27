# CC0 Music, City Sounds, and Tone.js Sound-Making Guide

This file gives you **two verified options**:

1. **Ready-made CC0 recordings from Freesound.org** (best for lifelike Rotterdam city sounds like seagulls, trams, crowds, harbour water, and bike tyres).
2. **Custom music and simple effects made with Tone.js** (`https://github.com/Tonejs/Tone.js`, MIT licence), which is often **better for the 5 calm early-2000s console-style music loops** and simple effects like the **bike bell**.

---

## Option A: Ready-Made CC0 Audio on Freesound.org

All 5 calm music tracks and 8 city sounds below were verified directly on Freesound.org under the **Creative Commons 0 (CC0)** public domain licence. Because no audio files were downloaded or played during this research, please preview each sound on its page before downloading to make sure its length and tone fit your game.

### 5 Calm Music Tracks (CC0 Only)

1. **City Dreams Guitar [100bpm B min]** (by `deadrobotmusic`)
   - **Page link:** https://freesound.org/people/deadrobotmusic/sounds/699041/
   - **Licence shown on page:** Creative Commons 0 ("You can copy, modify, distribute and perform the sound, even for commercial purposes, all without the need of asking permission to the author.")

2. **Chill Lofi Melody Loop 95 BPM.wav** (by `holizna`)
   - **Page link:** https://freesound.org/people/holizna/sounds/629147/
   - **Licence shown on page:** Creative Commons 0 (CC0 / Public Domain Dedication; author also writes "CC0, you do not need to credit me" on the page).

3. **Easy Going Music Loop** (by `Seth_Makes_Sounds`)
   - **Page link:** https://freesound.org/people/Seth_Makes_Sounds/sounds/691837/
   - **Licence shown on page:** Creative Commons 0 ("You can copy, modify, distribute and perform the sound, even for commercial purposes, all without the need of asking permission to the author.")

4. **Lofi Beat [67bpm]** (by `Seth_Makes_Sounds`)
   - **Page link:** https://freesound.org/people/Seth_Makes_Sounds/sounds/709598/
   - **Licence shown on page:** Creative Commons 0 (CC0 / Public Domain).

5. **Guitar and Piano Loop** (by `EEE3333E`)
   - **Page link:** https://freesound.org/people/EEE3333E/sounds/850206/
   - **Licence shown on page:** Creative Commons 0 ("You can copy, modify, distribute and perform the sound, even for commercial purposes, all without the need of asking permission to the author.")

### 8 City Sounds (CC0 Only)

1. **Tram — Tram Sound** (by `MinhSais`)
   - **Page link:** https://freesound.org/people/MinhSais/sounds/838203/
   - **Licence shown on page:** Creative Commons 0 ("You can copy, modify, distribute and perform the sound, even for commercial purposes, all without the need of asking permission to the author.")

2. **Seagulls — Seagull on beach** (by `squashy555`)
   - **Page link:** https://freesound.org/people/squashy555/sounds/353416/
   - **Licence shown on page:** Creative Commons 0 (CC0 1.0 Universal).

3. **Bike bell — Traditional Bicycle Bell.wav** (by `trpete`)
   - **Page link:** https://freesound.org/people/trpete/sounds/688055/
   - **Licence shown on page:** Creative Commons 0 (CC0 1.0 Universal).

4. **Harbour — harbour, seagulls-48k.wav** (by `Further_Roman`)
   - **Page link:** https://freesound.org/people/Further_Roman/sounds/208074/
   - **Licence shown on page:** Creative Commons 0 (CC0 1.0 Universal).

5. **Rain — Soft rain in the city at night ambience** (by `mihnelis`)
   - **Page link:** https://freesound.org/people/mihnelis/sounds/868297/
   - **Licence shown on page:** Creative Commons 0 (CC0 1.0 Universal).

6. **Crowd — Busy Room Ambience / Small crowd / People talking in background** (by `Breviceps`)
   - **Page link:** https://freesound.org/people/Breviceps/sounds/457043/
   - **Licence shown on page:** Creative Commons 0 ("You can copy, modify, distribute and perform the sound, even for commercial purposes, all without the need of asking permission to the author.")

7. **Wind — a gentle breeze, wind 6** (by `mario1298`)
   - **Page link:** https://freesound.org/people/mario1298/sounds/184518/
   - **Licence shown on page:** Creative Commons 0 (CC0 1.0 Universal).

8. **Bike tyres — Bicycle Pedalling Rolling Braking_01** (by `Rudmer_Rotteveel`)
   - **Page link:** https://freesound.org/people/Rudmer_Rotteveel/sounds/719482/
   - **Licence shown on page:** Creative Commons 0 (CC0 / Public Domain — no attribution required).

---

## Option B: Using Tone.js for Music and Simple Sounds

### How Tone.js Works With Godot 4.8 (Plain English)

1. **What it is:** Tone.js (https://github.com/Tonejs/Tone.js) is a free, open-source JavaScript library under the **MIT License** that builds synthesizers and music in a web browser using the browser's Web Audio API.
2. **Does it run directly inside desktop Godot 4.8?** No. Desktop Godot games use Godot's own audio engine and play `.wav` or `.ogg` audio files, not browser JavaScript.
3. **How you use it for this game:** You open a small Tone.js web page in your browser, let Tone.js generate your music or sound effects faster than real time using `Tone.Offline` (or record them with `Tone.Recorder`), download the `.wav` files, and drop them straight into your Godot project.
4. **Best mix for this game:**
   1. **Use Tone.js for the 5 calm music tracks and the bike bell** — it matches an early-2000s console soundtrack (warm electric piano, soft pads, clean bass), loops cleanly with exact bar lengths, and you own 100% of what you generate.
   2. **Keep real CC0 Freesound recordings for lifelike Rotterdam ambience** — real recordings of **seagulls, trams, crowds, harbour water, and bike tyres** sound much more natural than synthesized noises.
   3. **Optional Tone.js extras:** Soft **wind** and gentle **rain** also work nicely as subtle retro layers using Tone.js `Noise` + `Filter`.

### 5 Ready-to-Build Tone.js Music Track Ideas (Early-2000s Chill Vibe)

Claude (or a small standalone browser page using Tone.js) can turn these 5 recipes directly into seamless `.wav` loops for Godot:

1. **Morning on the Maas (78 BPM, C major 7)** — Warm electric-piano chords using `Tone.PolySynth` + `Tone.FMSynth` through a gentle `Tone.Reverb`, plus a soft low sine bassline.
2. **Oude Haven Sunset (84 BPM, F major 7)** — Slow dreamy synth chords (`Tone.PolySynth`) with a soft `Tone.Filter` sweeping slowly open and closed, like a calm early-2000s menu screen.
3. **Rainy Brick Quays (72 BPM, D minor 9)** — Mellow plucked chords (`Tone.PolySynth` + `Tone.FMSynth`) layered with whisper-quiet pink `Tone.Noise` through a soft low-pass `Tone.Filter`.
4. **Crossing the Swan (92 BPM, G major 7)** — Light, breezy cruising beat with soft bell-like high notes (`Tone.FMSynth`), warm bass, and subtle filtered clicks for a gentle rhythm.
5. **Noordereiland Night Cruise (68 BPM, A minor 9)** — Slow, floaty ambient pads (`Tone.PolySynth` + `Tone.Reverb`) with sparse soft notes for peaceful late-evening riding.

### 3 Simple Tone.js Sound Effect Recipes

1. **Bike bell:** Two quick high metallic pings using `Tone.MetalSynth` (or two bright `Tone.FMSynth` bell tones 0.12 seconds apart) for a classic Dutch *ring-ring*.
2. **Gentle river wind:** Pink `Tone.Noise` routed through a low-pass `Tone.Filter` whose cutoff frequency slowly rises and falls like gusts over Erasmusbrug.
3. **Soft rain loop:** White `Tone.Noise` routed through a soft band-pass `Tone.Filter` plus `Tone.Reverb` for a calm, steady drizzle layer.

### Confirmed Tone.js Sources

1. **Tone.js GitHub Repository (MIT License):** https://github.com/Tonejs/Tone.js
2. **Tone.js `PolySynth` docs:** https://tonejs.github.io/docs/14.7.58/PolySynth.html
3. **Tone.js `FMSynth` docs:** https://tonejs.github.io/docs/14.7.58/FMSynth.html
4. **Tone.js `MetalSynth` docs:** https://tonejs.github.io/docs/14.7.58/MetalSynth.html
5. **Tone.js `Noise` docs:** https://tonejs.github.io/docs/14.7.58/Noise.html
6. **Tone.js `Filter` docs:** https://tonejs.github.io/docs/14.7.58/Filter.html
7. **Tone.js `Reverb` docs:** https://tonejs.github.io/docs/14.7.58/Reverb.html
8. **Tone.js `Offline` renderer docs:** https://tonejs.github.io/docs/14.7.58/functions/Offline.html
