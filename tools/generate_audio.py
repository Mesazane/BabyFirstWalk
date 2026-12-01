#!/usr/bin/env python3
"""Deterministic procedural WAV synthesizer for Baby First Step (D-012).
Generates 16-bit mono 22050 Hz WAV files under assets/audio/ using Python stdlib only.
Run: python3 tools/generate_audio.py
"""

import math
import os
import random
import struct
import wave

SAMPLE_RATE = 22050
OUT_DIR = os.path.join(
    os.path.dirname(os.path.abspath(__file__)), "..", "assets", "audio"
)


def write_wav(filename: str, samples: list[float]) -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, filename)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        frames = bytearray()
        for s in samples:
            clamped = max(-0.98, min(0.98, s))
            frames.extend(struct.pack("<h", int(clamped * 32767.0)))
        wf.writeframes(bytes(frames))


def note_freq(midi: int) -> float:
    return 440.0 * (2.0 ** ((midi - 69) / 12.0))


def envelope(t: float, attack: float, decay: float, sustain: float = 0.0) -> float:
    if t < 0.0:
        return 0.0
    if t < attack and attack > 0.0:
        return t / attack
    t_rel = t - attack
    if decay <= 0.0:
        return sustain
    return sustain + (1.0 - sustain) * math.exp(-t_rel / decay)


def synth_pluck(samples: list[float], start_sec: float, freq: float, dur: float, amp: float) -> None:
    start_idx = int(start_sec * SAMPLE_RATE)
    n = int(dur * SAMPLE_RATE)
    total = len(samples)
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 6.5) * min(1.0, t / 0.008)
        val = (
            0.70 * math.sin(2.0 * math.pi * freq * t)
            + 0.22 * math.sin(2.0 * math.pi * freq * 2.0 * t)
            + 0.08 * math.sin(2.0 * math.pi * freq * 3.0 * t)
        )
        samples[(start_idx + i) % total] += amp * env * val


def synth_music_layers() -> None:
    # 8.0 seconds exact loop (120 BPM = 0.5s per beat, 16 beats = 4 bars of 4/4)
    dur = 8.0
    n = int(SAMPLE_RATE * dur)
    bed = [0.0] * n
    hall = [0.0] * n
    kitch = [0.0] * n

    # Chords: C major, G major, A minor, F major (2 seconds per bar)
    chords = [
        (60, 64, 67),  # C4 E4 G4
        (55, 59, 62),  # G3 B3 D4
        (57, 60, 64),  # A3 C4 E4
        (53, 57, 60),  # F3 A3 C4
    ]
    melody = [
        72, 76, 79, 76, 74, 71, 74, 79,
        76, 72, 74, 76, 77, 76, 74, 72,
    ]
    bass = [48, 48, 43, 43, 45, 45, 41, 41]

    # Bedroom layer: warm music-box / ukulele arpeggio
    for bar_idx, chord in enumerate(chords):
        bar_t = bar_idx * 2.0
        for step in range(8):
            t_note = bar_t + step * 0.25
            midi = chord[step % 3] + (12 if step in (3, 7) else 0)
            synth_pluck(bed, t_note, note_freq(midi), 0.45, 0.20)
    for idx, midi in enumerate(melody):
        synth_pluck(bed, idx * 0.5, note_freq(midi), 0.55, 0.16)

    # Hallway layer: light wooden shaker + soft woodblock beat
    rng = random.Random(42)
    for beat in range(32):
        t_b = beat * 0.25
        start_idx = int(t_b * SAMPLE_RATE)
        is_down = (beat % 2 == 0)
        p_dur = 0.07 if is_down else 0.045
        p_len = int(p_dur * SAMPLE_RATE)
        for i in range(p_len):
            t = i / SAMPLE_RATE
            env = math.exp(-t * (55.0 if is_down else 90.0))
            if is_down and beat % 4 == 2:
                tone = math.sin(2.0 * math.pi * 620.0 * t) * 0.22
            else:
                tone = (rng.uniform(-1.0, 1.0)) * (0.14 if is_down else 0.08)
            hall[(start_idx + i) % n] += env * tone

    # Kitchen layer: warm bouncy bassline + bright upper sparkle
    for idx, midi in enumerate(bass):
        t_b = idx * 1.0
        start_idx = int(t_b * SAMPLE_RATE)
        b_len = int(0.85 * SAMPLE_RATE)
        f = note_freq(midi)
        for i in range(b_len):
            t = i / SAMPLE_RATE
            env = min(1.0, t / 0.015) * math.exp(-t * 2.8)
            val = 0.8 * math.sin(2.0 * math.pi * f * t) + 0.2 * math.sin(2.0 * math.pi * f * 2.0 * t)
            kitch[(start_idx + i) % n] += 0.26 * env * val
    for idx, midi in enumerate(melody):
        if idx % 2 == 1:
            synth_pluck(kitch, idx * 0.5 + 0.25, note_freq(midi + 12), 0.35, 0.12)

    # Gentle crossfade at loop boundaries (first/last 20ms)
    fade_n = int(0.02 * SAMPLE_RATE)
    for arr in (bed, hall, kitch):
        for i in range(fade_n):
            w = i / fade_n
            arr[i] *= w
            arr[n - 1 - i] *= w

    write_wav("music_layer_bedroom.wav", bed)
    write_wav("music_layer_hallway.wav", hall)
    write_wav("music_layer_kitchen.wav", kitch)


def gen_noise_burst(dur: float, f_low: float, f_high: float, decay: float, amp: float, seed: int) -> list[float]:
    rng = random.Random(seed)
    n = int(dur * SAMPLE_RATE)
    out = []
    lp = 0.0
    hp_prev_x = 0.0
    hp_prev_y = 0.0
    rc_low = 1.0 / (2.0 * math.pi * max(1.0, f_high))
    dt = 1.0 / SAMPLE_RATE
    alpha_low = dt / (rc_low + dt)
    rc_high = 1.0 / (2.0 * math.pi * max(1.0, f_low))
    alpha_high = rc_high / (rc_high + dt)
    for i in range(n):
        t = i / SAMPLE_RATE
        x = rng.uniform(-1.0, 1.0)
        lp += alpha_low * (x - lp)
        hp = alpha_high * (hp_prev_y + lp - hp_prev_x)
        hp_prev_x = lp
        hp_prev_y = hp
        env = min(1.0, t / 0.004) * math.exp(-t / decay)
        out.append(amp * env * hp)
    return out


def synth_sfx() -> None:
    # Step crawl: soft warm pat
    pat = gen_noise_burst(0.11, 120.0, 900.0, 0.028, 0.45, 1)
    for i in range(len(pat)):
        t = i / SAMPLE_RATE
        pat[i] += 0.32 * math.exp(-t / 0.025) * math.sin(2.0 * math.pi * (170.0 - 70.0 * t * 8.0) * t)
    write_wav("step_crawl.wav", pat)

    # Step stand: crisp pit-pat
    stand = gen_noise_burst(0.10, 220.0, 1400.0, 0.022, 0.38, 2)
    for i in range(len(stand)):
        t = i / SAMPLE_RATE
        stand[i] += 0.35 * math.exp(-t / 0.022) * math.sin(2.0 * math.pi * (280.0 - 90.0 * t * 10.0) * t)
    write_wav("step_stand.wav", stand)

    # Step walk: wooden floor tap
    walk = gen_noise_burst(0.09, 300.0, 2200.0, 0.018, 0.35, 3)
    for i in range(len(walk)):
        t = i / SAMPLE_RATE
        walk[i] += 0.38 * math.exp(-t / 0.018) * math.sin(2.0 * math.pi * (420.0 * math.exp(-t * 14.0)) * t)
    write_wav("step_walk.wav", walk)

    # Step bad (same_hand / too_fast / early / late dull thud)
    bad = []
    for i in range(int(0.15 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        f = 150.0 - 60.0 * min(1.0, t / 0.12)
        bad.append(0.45 * math.exp(-t / 0.045) * math.sin(2.0 * math.pi * f * t))
    write_wav("step_bad.wav", bad)

    # Fall boing
    boing = []
    for i in range(int(0.36 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        f = 160.0 + 180.0 * math.exp(-t * 8.0) + 28.0 * math.sin(2.0 * math.pi * 16.0 * t)
        env = min(1.0, t / 0.01) * math.exp(-t / 0.14)
        boing.append(0.55 * env * math.sin(2.0 * math.pi * f * t))
    write_wav("fall_boing.wav", boing)

    # Bonk (soft cartoon wood bump)
    bonk = []
    for i in range(int(0.22 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        f = 240.0 * math.exp(-t * 10.0) + 90.0
        env = min(1.0, t / 0.005) * math.exp(-t / 0.07)
        bonk.append(0.6 * env * (math.sin(2.0 * math.pi * f * t) + 0.3 * math.sin(4.0 * math.pi * f * t)))
    write_wav("bonk.wav", bonk)

    # Spin (vacuum / cat dizzy whir)
    spin = []
    for i in range(int(0.42 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        f = 340.0 + 180.0 * math.sin(2.0 * math.pi * 8.5 * t)
        env = min(1.0, t / 0.02) * math.exp(-t / 0.18)
        spin.append(0.45 * env * math.sin(2.0 * math.pi * f * t))
    write_wav("spin.wav", spin)

    # Milk pop (cheerful ascending bubble pop + chime)
    milk = []
    for i in range(int(0.28 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        if t < 0.09:
            f = 380.0 + 520.0 * (t / 0.09)
            env = min(1.0, t / 0.006) * math.exp(-t / 0.045)
            milk.append(0.5 * env * math.sin(2.0 * math.pi * f * t))
        else:
            t2 = t - 0.09
            env = math.exp(-t2 / 0.07)
            milk.append(0.35 * env * (math.sin(2.0 * math.pi * 880.0 * t2) + 0.5 * math.sin(2.0 * math.pi * 1320.0 * t2)))
    write_wav("milk_pop.wav", milk)

    # Giggle (baby happy 3-note chirp)
    giggle = [0.0] * int(0.36 * SAMPLE_RATE)
    for idx, f in enumerate((620.0, 740.0, 880.0)):
        offset = int(idx * 0.10 * SAMPLE_RATE)
        for i in range(int(0.09 * SAMPLE_RATE)):
            t = i / SAMPLE_RATE
            env = math.sin(math.pi * t / 0.09)
            giggle[offset + i] += 0.42 * env * math.sin(2.0 * math.pi * (f + 60.0 * math.sin(2.0 * math.pi * 12.0 * t)) * t)
    write_wav("giggle.wav", giggle)

    # Yawn (Sleepy descending gentle sigh)
    yawn = []
    for i in range(int(0.75 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        f = 420.0 - 200.0 * (t / 0.75)
        env = math.sin(math.pi * t / 0.75)
        yawn.append(0.38 * env * (0.75 * math.sin(2.0 * math.pi * f * t) + 0.25 * math.sin(2.0 * math.pi * f * 2.0 * t)))
    write_wav("yawn.wav", yawn)

    # Lane shift swoosh
    lane_shift = gen_noise_burst(0.14, 350.0, 2000.0, 0.045, 0.35, 11)
    write_wav("lane_shift.wav", lane_shift)

    # Brace sit cushion thump
    brace = []
    for i in range(int(0.14 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        f = 190.0 - 80.0 * (t / 0.14)
        brace.append(0.45 * math.exp(-t / 0.045) * math.sin(2.0 * math.pi * f * t))
    write_wav("brace_sit.wav", brace)

    # Event tick / fail / complete
    tick = [0.38 * math.exp(-(i / SAMPLE_RATE) / 0.03) * math.sin(2.0 * math.pi * 660.0 * (i / SAMPLE_RATE)) for i in range(int(0.10 * SAMPLE_RATE))]
    write_wav("event_tick.wav", tick)

    ev_fail = [0.42 * math.exp(-(i / SAMPLE_RATE) / 0.07) * math.sin(2.0 * math.pi * (240.0 - 90.0 * (i / SAMPLE_RATE) / 0.18) * (i / SAMPLE_RATE)) for i in range(int(0.18 * SAMPLE_RATE))]
    write_wav("event_fail.wav", ev_fail)

    ev_done = [0.0] * int(0.48 * SAMPLE_RATE)
    for idx, f in enumerate((523.25, 659.25, 783.99, 1046.5)):
        off = int(idx * 0.08 * SAMPLE_RATE)
        for i in range(int(0.18 * SAMPLE_RATE)):
            if off + i < len(ev_done):
                t = i / SAMPLE_RATE
                ev_done[off + i] += 0.28 * math.exp(-t / 0.07) * math.sin(2.0 * math.pi * f * t)
    write_wav("event_complete.wav", ev_done)

    # Camera flash click + chime
    flash = gen_noise_burst(0.08, 1200.0, 6000.0, 0.015, 0.55, 22)
    for i in range(len(flash)):
        t = i / SAMPLE_RATE
        flash[i] += 0.30 * math.exp(-t / 0.03) * math.sin(2.0 * math.pi * 1400.0 * t)
    write_wav("camera_flash.wav", flash)

    # Hazard tells
    # Ball rumble
    ball = []
    for i in range(int(0.40 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * t / 0.40)
        ball.append(0.45 * env * (math.sin(2.0 * math.pi * 82.0 * t) + 0.5 * math.sin(2.0 * math.pi * 124.0 * t)))
    write_wav("tell_ball.wav", ball)

    # Vacuum hum
    vac = []
    for i in range(int(0.45 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * t / 0.45)
        vac.append(0.32 * env * (0.6 * math.sin(2.0 * math.pi * 140.0 * t) + 0.3 * math.sin(2.0 * math.pi * 280.0 * t)))
    write_wav("tell_vacuum.wav", vac)

    # Cat meow
    cat = []
    for i in range(int(0.38 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        f = 520.0 + 260.0 * math.sin(math.pi * t / 0.38)
        env = min(1.0, t / 0.04) * math.sin(math.pi * t / 0.38)
        cat.append(0.45 * env * (0.7 * math.sin(2.0 * math.pi * f * t) + 0.25 * math.sin(2.0 * math.pi * 2.0 * f * t)))
    write_wav("tell_cat.wav", cat)

    # Puddle splash
    puddle = gen_noise_burst(0.18, 400.0, 3200.0, 0.055, 0.45, 33)
    write_wav("tell_puddle.wav", puddle)


def synth_parent_calls() -> None:
    # 6 warm melodic gibberish-friendly voice calls (2-syllable and 3-syllable contours)
    contours = [
        [(230.0, 290.0, 0.24), (290.0, 350.0, 0.28)],
        [(260.0, 320.0, 0.20), (310.0, 260.0, 0.22), (280.0, 360.0, 0.28)],
        [(160.0, 210.0, 0.25), (210.0, 260.0, 0.30)],  # Papa warm register
        [(250.0, 340.0, 0.22), (340.0, 310.0, 0.26)],
        [(170.0, 220.0, 0.18), (220.0, 190.0, 0.20), (210.0, 270.0, 0.28)],
        [(270.0, 360.0, 0.30), (340.0, 400.0, 0.26)],
    ]
    for idx, syllables in enumerate(contours, start=1):
        out = []
        for f0, f1, dur in syllables:
            n = int(dur * SAMPLE_RATE)
            for i in range(n):
                t = i / SAMPLE_RATE
                p = t / dur
                f = f0 + (f1 - f0) * p
                env = min(1.0, t / 0.025) * math.sin(math.pi * p)
                # Warm vowel-like harmonic blend
                sig = (
                    0.55 * math.sin(2.0 * math.pi * f * t)
                    + 0.30 * math.sin(2.0 * math.pi * 2.0 * f * t)
                    + 0.15 * math.sin(2.0 * math.pi * 3.0 * f * t)
                )
                out.append(0.45 * env * sig)
            out.extend([0.0] * int(0.05 * SAMPLE_RATE))
        write_wav(f"parent_call_{idx}.wav", out)


def main() -> None:
    synth_music_layers()
    synth_sfx()
    synth_parent_calls()
    files = sorted(f for f in os.listdir(OUT_DIR) if f.endswith(".wav"))
    total_bytes = sum(os.path.getsize(os.path.join(OUT_DIR, f)) for f in files)
    print(f"Generated {len(files)} WAV files in {OUT_DIR} ({total_bytes / 1024:.1f} KiB)")


if __name__ == "__main__":
    main()
