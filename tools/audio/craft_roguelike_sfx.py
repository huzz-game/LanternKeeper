#!/usr/bin/env python3
"""Studio-grade hybrid physical-modeling & filtered-noise SFX generator for Lantern Keeper.

Follows action-roguelike / survivors-like sound design standards:
- Attack (0-35ms crisp transient) + Body (elemental/physical texture) + Short controlled Tail
- Combat cast/hit SFX are dry, short, non-melodic, and gently rolled off above ~5.5kHz to prevent ear fatigue
- Reward / purification / ultimate chimes are harmonically locked to D minor pentatonic (D, F, G, A, C)
  so they harmonize seamlessly with the D minor BGM tracks.
"""

from __future__ import annotations

import math
import os
import random
import struct
import wave
from pathlib import Path

SR = 44100
OUT_DIR = Path(__file__).resolve().parents[2] / "assets" / "audio" / "sfx"


class Biquad:
    """Direct Form II Transposed biquad filter supporting LP, HP, BP."""

    def __init__(self) -> None:
        self.b0 = 1.0
        self.b1 = 0.0
        self.b2 = 0.0
        self.a1 = 0.0
        self.a2 = 0.0
        self.z1 = 0.0
        self.z2 = 0.0

    def set_lowpass(self, freq: float, q: float = 0.707) -> None:
        freq = max(20.0, min(SR * 0.46, freq))
        w0 = 2.0 * math.pi * freq / SR
        c = math.cos(w0)
        s = math.sin(w0)
        alpha = s / (2.0 * max(0.1, q))
        a0 = 1.0 + alpha
        self.b0 = ((1.0 - c) * 0.5) / a0
        self.b1 = (1.0 - c) / a0
        self.b2 = ((1.0 - c) * 0.5) / a0
        self.a1 = (-2.0 * c) / a0
        self.a2 = (1.0 - alpha) / a0

    def set_highpass(self, freq: float, q: float = 0.707) -> None:
        freq = max(20.0, min(SR * 0.46, freq))
        w0 = 2.0 * math.pi * freq / SR
        c = math.cos(w0)
        s = math.sin(w0)
        alpha = s / (2.0 * max(0.1, q))
        a0 = 1.0 + alpha
        self.b0 = ((1.0 + c) * 0.5) / a0
        self.b1 = (-(1.0 + c)) / a0
        self.b2 = ((1.0 + c) * 0.5) / a0
        self.a1 = (-2.0 * c) / a0
        self.a2 = (1.0 - alpha) / a0

    def set_bandpass(self, freq: float, q: float = 1.5) -> None:
        freq = max(25.0, min(SR * 0.46, freq))
        w0 = 2.0 * math.pi * freq / SR
        c = math.cos(w0)
        s = math.sin(w0)
        alpha = s / (2.0 * max(0.15, q))
        a0 = 1.0 + alpha
        self.b0 = alpha / a0
        self.b1 = 0.0
        self.b2 = -alpha / a0
        self.a1 = (-2.0 * c) / a0
        self.a2 = (1.0 - alpha) / a0

    def step(self, x: float) -> float:
        y = self.b0 * x + self.z1
        self.z1 = self.b1 * x - self.a1 * y + self.z2
        self.z2 = self.b2 * x - self.a2 * y
        return y


def soft_clip(x: float, drive: float = 1.2) -> float:
    return math.tanh(x * drive) / math.tanh(drive)


def ad_env(t: float, attack: float, decay: float, curve: float = 1.0) -> float:
    if t < 0.0:
        return 0.0
    if attack > 0.0 and t < attack:
        return (t / attack) ** 0.7
    dt = t - attack
    if dt >= decay or decay <= 0.0:
        return 0.0
    return max(0.0, 1.0 - dt / decay) ** curve


def exp_decay(t: float, attack: float, tau: float) -> float:
    if t < 0.0:
        return 0.0
    if attack > 0.0 and t < attack:
        return t / attack
    return math.exp(-(t - attack) / max(1e-4, tau))


def karplus_harp(freq: float, dur: float, amp: float, brightness: float, rng: random.Random) -> list[float]:
    """Warm plucked concert-harp / celesta physical string model."""
    n = int(SR * dur)
    delay_len = max(8, int(round(SR / freq)))
    # Warm plucked excitation: low-passed short noise burst.
    buf = [0.0] * delay_len
    lp = Biquad()
    lp.set_lowpass(min(6000.0, freq * (2.5 + brightness * 4.0)), 0.7)
    for i in range(delay_len):
        w = math.sin(math.pi * i / delay_len)
        buf[i] = lp.step(rng.uniform(-1.0, 1.0) * w)
    out = [0.0] * n
    damp = 0.9945 + 0.004 * brightness
    idx = 0
    prev = buf[-1]
    for i in range(n):
        cur = buf[idx]
        nxt = damp * (0.52 * cur + 0.48 * prev)
        buf[idx] = nxt
        prev = cur
        idx = (idx + 1) % delay_len
        t = i / SR
        fade = 1.0 if i < n - 800 else (n - i) / 800.0
        # Gentle warmth blend with fundamental sine for body.
        body = math.sin(2.0 * math.pi * freq * t) * math.exp(-t / (dur * 0.45)) * 0.22
        out[i] = (cur * 0.78 + body) * amp * fade
    return out


def add_into(dst: list[float], src: list[float], offset_s: float = 0.0) -> None:
    off = int(offset_s * SR)
    for i, val in enumerate(src):
        j = off + i
        if 0 <= j < len(dst):
            dst[j] += val


def master_and_write(name: str, samples: list[float], peak_db: float = -3.0, lpf_hz: float = 8500.0) -> None:
    n = len(samples)
    if n == 0:
        return
    # Remove DC offset.
    mean = sum(samples) / n
    out = [x - mean for x in samples]
    # Gentle ear-fatigue high-end polish.
    if lpf_hz > 0.0:
        lp = Biquad()
        lp.set_lowpass(lpf_hz, 0.65)
        out = [lp.step(x) for x in out]
    # Tiny 2ms fade-in & 8ms fade-out to guarantee zero clicks/pops.
    fi = min(n, int(SR * 0.002))
    fo = min(n, int(SR * 0.008))
    for i in range(fi):
        out[i] *= i / max(1, fi)
    for i in range(fo):
        out[n - 1 - i] *= i / max(1, fo)
    # Soft saturation + peak normalization.
    out = [soft_clip(x, 1.15) for x in out]
    peak = max((abs(x) for x in out), default=1e-6)
    target = 10.0 ** (peak_db / 20.0)
    gain = target / max(peak, 1e-6)
    pcm = bytearray(n * 2)
    for i, x in enumerate(out):
        s = max(-32767, min(32767, int(round(x * gain * 32767.0))))
        struct.pack_into("<h", pcm, i * 2, s)
    path = OUT_DIR / name
    with wave.open(str(path), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        wf.writeframes(bytes(pcm))


def make_wpn_firefly() -> list[float]:
    """Soft living firefly spark launch: gentle flame puff + tiny glowing flutter (0.14s)."""
    rng = random.Random(101)
    n = int(SR * 0.145)
    out = [0.0] * n
    bp = Biquad()
    phase = 0.0
    for i in range(n):
        t = i / SR
        # Sweeping airy flame puff (1900 -> 620 Hz)
        f_bp = 620.0 + 1300.0 * math.exp(-t / 0.032)
        if i % 8 == 0:
            bp.set_bandpass(f_bp, 1.8)
        puff = bp.step(rng.uniform(-1.0, 1.0)) * exp_decay(t, 0.004, 0.034)
        # Tiny flutter modulation on airy warmth
        flutter = 0.72 + 0.28 * math.sin(2.0 * math.pi * 34.0 * t)
        # Subtle warm non-melodic pitch drop body (720 -> 390 Hz)
        f_body = 390.0 + 340.0 * math.exp(-t / 0.025)
        phase += 2.0 * math.pi * f_body / SR
        body = math.sin(phase) * exp_decay(t, 0.003, 0.026) * 0.24
        out[i] = puff * 0.95 * flutter + body
    return out


def make_hit() -> list[float]:
    """Punchy Hades-style hit impact: tight sub-thump + brief fiery shadow crunch (0.095s)."""
    rng = random.Random(202)
    n = int(SR * 0.095)
    out = [0.0] * n
    bp = Biquad()
    bp.set_bandpass(2100.0, 1.2)
    hp = Biquad()
    hp.set_highpass(900.0, 0.7)
    phase = 0.0
    for i in range(n):
        t = i / SR
        # Visceral sub-punch drop (175 -> 56 Hz)
        f_sub = 56.0 + 125.0 * math.exp(-t / 0.014)
        phase += 2.0 * math.pi * f_sub / SR
        thump = math.sin(phase) * exp_decay(t, 0.0015, 0.026) * 0.85
        # Crisp tactile snap transient (first 25ms)
        raw = rng.uniform(-1.0, 1.0)
        snap = bp.step(raw) * exp_decay(t, 0.001, 0.012) * 0.55
        sizzle = hp.step(raw) * exp_decay(t, 0.003, 0.022) * 0.16
        out[i] = soft_clip(thump + snap + sizzle, 1.45)
    return out


def make_wpn_pulse() -> list[float]:
    """Warm lantern shockwave pulse: deep air boom + outward radiant flame rush (0.36s)."""
    rng = random.Random(303)
    n = int(SR * 0.36)
    out = [0.0] * n
    bp = Biquad()
    phase_sub = 0.0
    for i in range(n):
        t = i / SR
        # Deep expanding air thump (118 -> 46 Hz)
        f_sub = 46.0 + 74.0 * math.exp(-t / 0.045)
        phase_sub += 2.0 * math.pi * f_sub / SR
        sub = math.sin(phase_sub) * exp_decay(t, 0.006, 0.085) * 0.65
        # Outward sweeping flame whoosh (320 -> 1650 -> 460 Hz)
        swell = math.sin(min(1.0, t / 0.16) * math.pi)
        f_whoosh = 420.0 + 1250.0 * swell * math.exp(-t / 0.22)
        if i % 12 == 0:
            bp.set_bandpass(f_whoosh, 1.9)
        whoosh = bp.step(rng.uniform(-1.0, 1.0)) * ad_env(t, 0.022, 0.32, 1.8) * 0.95
        # Soft warm D-minor lantern glass overtone (subtle, -14dB under whoosh)
        shimmer = (
            math.sin(2.0 * math.pi * 293.66 * t) * 0.10
            + math.sin(2.0 * math.pi * 440.0 * t) * 0.06
        ) * exp_decay(t, 0.015, 0.11)
        out[i] = sub + whoosh + shimmer
    return out


def make_wpn_star() -> list[float]:
    """Spinning starlight boomerang slicing night air: cyclic blade whoosh + crisp flick (0.21s)."""
    rng = random.Random(404)
    n = int(SR * 0.21)
    out = [0.0] * n
    bp = Biquad()
    hp = Biquad()
    hp.set_bandpass(3400.0, 2.4)
    phase = 0.0
    for i in range(n):
        t = i / SR
        spin = 0.58 + 0.42 * math.sin(2.0 * math.pi * 29.0 * t)
        f_cut = 850.0 + 1850.0 * math.exp(-t / 0.055)
        if i % 8 == 0:
            bp.set_bandpass(f_cut, 2.2)
        raw = rng.uniform(-1.0, 1.0)
        whoosh = bp.step(raw) * ad_env(t, 0.008, 0.19, 1.6) * spin * 0.9
        # Crisp initial metallic flick
        flick = hp.step(raw) * exp_decay(t, 0.002, 0.022) * 0.45
        f_whir = 520.0 + 480.0 * math.exp(-t / 0.04)
        phase += 2.0 * math.pi * f_whir / SR
        whir = math.sin(phase) * exp_decay(t, 0.004, 0.045) * 0.16 * spin
        out[i] = whoosh + flick + whir
    return out


def make_wpn_prism() -> list[float]:
    """Focused light beam refracting through crystal: crisp energy zap + glass crackle (0.20s)."""
    rng = random.Random(505)
    n = int(SR * 0.20)
    out = [0.0] * n
    bp = Biquad()
    phase = 0.0
    for i in range(n):
        t = i / SR
        # Rapid focused light-zap transient (2900 -> 880 Hz)
        f_zap = 880.0 + 2100.0 * math.exp(-t / 0.016)
        phase += 2.0 * math.pi * f_zap / SR
        zap = math.sin(phase) * exp_decay(t, 0.001, 0.028) * 0.42
        # Electric crystal crackle noise bursts
        if i % 8 == 0:
            bp.set_bandpass(1600.0 + 2200.0 * math.exp(-t / 0.045), 2.5)
        crackle_gate = 1.0 if rng.random() < 0.35 or t < 0.02 else 0.35
        crackle = bp.step(rng.uniform(-1.0, 1.0)) * crackle_gate * exp_decay(t, 0.001, 0.055) * 0.85
        # Delicate high crystal harmonic shimmer (D5 + A5)
        glass = (
            math.sin(2.0 * math.pi * 587.33 * t) * 0.12
            + math.sin(2.0 * math.pi * 880.0 * t) * 0.08
            + math.sin(2.0 * math.pi * 1174.66 * t) * 0.05
        ) * exp_decay(t, 0.002, 0.058)
        out[i] = zap + crackle + glass
    return out


def make_wpn_dandelion() -> list[float]:
    """Dandelion seed pod blooming in a warm breeze: airy poof + floral pollen rustle (0.28s)."""
    rng = random.Random(606)
    n = int(SR * 0.28)
    out = [0.0] * n
    bp = Biquad()
    lp = Biquad()
    lp.set_lowpass(1800.0, 0.8)
    phase = 0.0
    for i in range(n):
        t = i / SR
        # Soft pillow pop (230 -> 92 Hz)
        f_pop = 92.0 + 145.0 * math.exp(-t / 0.022)
        phase += 2.0 * math.pi * f_pop / SR
        pop = math.sin(phase) * exp_decay(t, 0.003, 0.042) * 0.48
        # Airy petal breeze expanding
        if i % 12 == 0:
            bp.set_bandpass(750.0 + 1400.0 * math.exp(-t / 0.09), 1.4)
        breeze = bp.step(rng.uniform(-1.0, 1.0)) * ad_env(t, 0.015, 0.24, 1.8) * 0.82
        # Delicate rustling pollen sparkles
        grain = (1.0 if rng.random() < 0.04 else 0.0) * rng.uniform(-1.0, 1.0)
        pollen = lp.step(grain) * ad_env(t, 0.03, 0.23, 1.4) * 1.4
        out[i] = pop + breeze + pollen
    # Add two whisper-soft D-minor high bloom notes (A5, D6)
    add_into(out, karplus_harp(880.0, 0.18, 0.14, 0.35, rng), 0.025)
    add_into(out, karplus_harp(1174.66, 0.18, 0.11, 0.35, rng), 0.065)
    return out


def make_wpn_beacon_stake() -> list[float]:
    """Wooden-brass lantern stake planted into earth + warm flame igniting (0.22s)."""
    rng = random.Random(707)
    n = int(SR * 0.22)
    out = [0.0] * n
    bp_wood = Biquad()
    bp_wood.set_bandpass(420.0, 3.2)
    bp_fire = Biquad()
    phase = 0.0
    for i in range(n):
        t = i / SR
        # Beat 1 (0-60ms): solid wooden stake thud in mossy earth
        f_thud = 68.0 + 135.0 * math.exp(-t / 0.016)
        phase += 2.0 * math.pi * f_thud / SR
        thud = math.sin(phase) * exp_decay(t, 0.0015, 0.032) * 0.72
        wood = bp_wood.step(rng.uniform(-1.0, 1.0)) * exp_decay(t, 0.001, 0.024) * 0.85
        # Beat 2 (30-210ms): warm lantern wick catching flame
        tf = t - 0.028
        flame = 0.0
        if tf > 0.0:
            if i % 10 == 0:
                bp_fire.set_bandpass(580.0 + 1150.0 * math.exp(-tf / 0.055), 1.5)
            flame = bp_fire.step(rng.uniform(-1.0, 1.0)) * ad_env(tf, 0.015, 0.17, 1.8) * 0.78
        out[i] = thud + wood + flame
    return out


def make_wpn_beacon_loop() -> list[float]:
    """Signature purification loop closing: sweeping golden fire seal + radiant D-minor bloom (0.76s)."""
    rng = random.Random(808)
    n = int(SR * 0.76)
    out = [0.0] * n
    bp = Biquad()
    phase_sub = 0.0
    for i in range(n):
        t = i / SR
        # Satisfying sub-boom seal at loop closure
        f_sub = 52.0 + 95.0 * math.exp(-t / 0.065)
        phase_sub += 2.0 * math.pi * f_sub / SR
        sub = math.sin(phase_sub) * exp_decay(t, 0.006, 0.16) * 0.55
        # Sweeping golden fire ignition surge
        swell = math.sin(min(1.0, t / 0.24) * math.pi)
        if i % 12 == 0:
            bp.set_bandpass(360.0 + 1850.0 * swell, 1.6)
        flame = bp.step(rng.uniform(-1.0, 1.0)) * ad_env(t, 0.025, 0.48, 2.0) * 0.78
        out[i] = sub + flame
    # Warm D-minor9 blooming harp cascade (D4 -> A4 -> D5 -> E5 -> F5 -> A5)
    notes = [(293.66, 0.02, 0.30), (440.0, 0.06, 0.28), (587.33, 0.10, 0.28),
             (659.25, 0.145, 0.24), (698.46, 0.19, 0.25), (880.0, 0.24, 0.26)]
    for freq, off, amp in notes:
        add_into(out, karplus_harp(freq, 0.48, amp, 0.55, rng), off)
    return out


def make_flare() -> list[float]:
    """Ah Ying active skill [Lantern Flare]: explosive warm flame surge + radiant shockwave (0.54s)."""
    rng = random.Random(909)
    n = int(SR * 0.54)
    out = [0.0] * n
    bp1 = Biquad()
    bp2 = Biquad()
    phase_sub = 0.0
    for i in range(n):
        t = i / SR
        # Deep punchy ignition crack + sub bloom
        f_sub = 44.0 + 120.0 * math.exp(-t / 0.042)
        phase_sub += 2.0 * math.pi * f_sub / SR
        sub = math.sin(phase_sub) * exp_decay(t, 0.003, 0.14) * 0.80
        # Dual-layer roaring flame rush
        raw = rng.uniform(-1.0, 1.0)
        if i % 10 == 0:
            bp1.set_bandpass(280.0 + 1100.0 * math.exp(-t / 0.13), 1.2)
            bp2.set_bandpass(900.0 + 2100.0 * math.exp(-t / 0.08), 1.8)
        roar = bp1.step(raw) * ad_env(t, 0.012, 0.48, 1.9) * 0.95
        crackle = bp2.step(raw) * exp_decay(t, 0.003, 0.12) * 0.65
        out[i] = soft_clip(sub + roar + crackle, 1.35)
    # Subtle warm heroic D5+A5 glow tail
    add_into(out, karplus_harp(587.33, 0.36, 0.18, 0.4, rng), 0.04)
    add_into(out, karplus_harp(880.0, 0.36, 0.14, 0.4, rng), 0.08)
    return out


def make_awaken() -> list[float]:
    """Ah Ying Ultimate [Little Sun] & Evolution Awakening: solar fire bloom + grand D-minor resonance (1.28s)."""
    rng = random.Random(1010)
    n = int(SR * 1.28)
    out = [0.0] * n
    bp = Biquad()
    phase_sub = 0.0
    for i in range(n):
        t = i / SR
        # Warm rising anticipation (0-0.16s) -> grand solar bloom at 0.16s
        if t < 0.16:
            frac = t / 0.16
            if i % 12 == 0:
                bp.set_bandpass(320.0 + 1600.0 * frac * frac, 1.8)
            out[i] = bp.step(rng.uniform(-1.0, 1.0)) * (frac * frac) * 0.55
        else:
            tb = t - 0.16
            f_sub = 48.0 + 82.0 * math.exp(-tb / 0.09)
            phase_sub += 2.0 * math.pi * f_sub / SR
            sub = math.sin(phase_sub) * exp_decay(tb, 0.008, 0.28) * 0.58
            if i % 14 == 0:
                bp.set_bandpass(420.0 + 1800.0 * math.exp(-tb / 0.24), 1.4)
            surge = bp.step(rng.uniform(-1.0, 1.0)) * exp_decay(tb, 0.01, 0.26) * 0.65
            # Warm sunlit pad shimmer (D3, A3, D4, F4, A4, D5)
            pad = (
                math.sin(2.0 * math.pi * 146.83 * tb) * 0.16
                + math.sin(2.0 * math.pi * 220.0 * tb) * 0.13
                + math.sin(2.0 * math.pi * 293.66 * tb) * 0.14
                + math.sin(2.0 * math.pi * 349.23 * tb) * 0.11
                + math.sin(2.0 * math.pi * 440.0 * tb) * 0.10
                + math.sin(2.0 * math.pi * 587.33 * tb) * 0.08
            ) * ad_env(tb, 0.06, 1.02, 1.9) * (0.92 + 0.08 * math.sin(2.0 * math.pi * 5.2 * tb))
            out[i] = sub + surge + pad
    # Radiant ascending D-minor golden harp arpeggio at ignition
    arp = [(293.66, 0.16, 0.24), (349.23, 0.21, 0.22), (440.0, 0.26, 0.24),
           (587.33, 0.31, 0.26), (698.46, 0.37, 0.22), (880.0, 0.43, 0.24), (1174.66, 0.50, 0.20)]
    for freq, off, amp in arp:
        add_into(out, karplus_harp(freq, 0.68, amp, 0.62, rng), off)
    return out


def make_player_hurt() -> list[float]:
    """Urgent but non-grating player damage: low body impact + brief glass lantern rattle (0.28s)."""
    rng = random.Random(1111)
    n = int(SR * 0.28)
    out = [0.0] * n
    bp = Biquad()
    bp.set_bandpass(950.0, 1.4)
    phase = 0.0
    for i in range(n):
        t = i / SR
        f_sub = 48.0 + 105.0 * math.exp(-t / 0.028)
        phase += 2.0 * math.pi * f_sub / SR
        thud = math.sin(phase) * exp_decay(t, 0.002, 0.065) * 0.90
        crunch = bp.step(rng.uniform(-1.0, 1.0)) * exp_decay(t, 0.002, 0.035) * 0.55
        # Two quick damped glass-lantern clinks (0ms and 44ms)
        clink1 = (math.sin(2.0 * math.pi * 1420.0 * t) + 0.6 * math.sin(2.0 * math.pi * 2170.0 * t)) * exp_decay(t, 0.001, 0.022) * 0.22
        t2 = t - 0.044
        clink2 = 0.0
        if t2 > 0.0:
            clink2 = (math.sin(2.0 * math.pi * 1580.0 * t2) + 0.5 * math.sin(2.0 * math.pi * 2390.0 * t2)) * exp_decay(t2, 0.001, 0.026) * 0.16
        out[i] = soft_clip(thud + crunch + clink1 + clink2, 1.5)
    return out


def make_shield_break() -> list[float]:
    """Magical lantern glass barrier shattering into sparkling shards (0.36s)."""
    rng = random.Random(1212)
    n = int(SR * 0.36)
    out = [0.0] * n
    hp = Biquad()
    hp.set_highpass(1400.0, 0.9)
    phase = 0.0
    for i in range(n):
        t = i / SR
        # Sharp fracture pop
        f_pop = 110.0 + 260.0 * math.exp(-t / 0.012)
        phase += 2.0 * math.pi * f_pop / SR
        pop = math.sin(phase) * exp_decay(t, 0.001, 0.022) * 0.50
        burst = hp.step(rng.uniform(-1.0, 1.0)) * exp_decay(t, 0.001, 0.032) * 0.78
        out[i] = pop + burst
    # 8 staggered crisp glass shard tinkles
    shards = [
        (0.005, 2420.0, 0.045, 0.26), (0.018, 3180.0, 0.050, 0.22),
        (0.034, 1980.0, 0.055, 0.20), (0.052, 3760.0, 0.042, 0.18),
        (0.075, 2790.0, 0.060, 0.16), (0.105, 4120.0, 0.048, 0.13),
        (0.140, 2240.0, 0.055, 0.11), (0.185, 3450.0, 0.050, 0.08),
    ]
    for off, f0, tau, amp in shards:
        start = int(off * SR)
        seg_n = min(n - start, int(tau * 5.0 * SR))
        for k in range(max(0, seg_n)):
            tk = k / SR
            val = (math.sin(2.0 * math.pi * f0 * tk) + 0.45 * math.sin(2.0 * math.pi * f0 * 1.47 * tk))
            out[start + k] += val * exp_decay(tk, 0.001, tau) * amp
    return out


def make_boss_alert() -> list[float]:
    """Ominous dark-fantasy night boss emergence: deep D2 brass horn + shadow wind rumble (1.45s)."""
    rng = random.Random(1313)
    n = int(SR * 1.45)
    out = [0.0] * n
    lp_horn = Biquad()
    bp_wind = Biquad()
    phase1 = 0.0
    phase2 = 0.0
    for i in range(n):
        t = i / SR
        env = ad_env(t, 0.16, 1.24, 1.6)
        # Subtle menacing pitch sag on deep D2 (73.42 Hz) + A2 (110 Hz) saw-rich brass
        bend = 1.0 - 0.025 * smoothstep(0.55, 1.35, t)
        f1 = 73.42 * bend
        f2 = 110.0 * bend
        phase1 += 2.0 * math.pi * f1 / SR
        phase2 += 2.0 * math.pi * f2 / SR
        # Warm brass harmonic stack
        brass = (
            math.sin(phase1) * 0.55
            + math.sin(phase1 * 2.0) * 0.38
            + math.sin(phase1 * 3.0) * 0.24
            + math.sin(phase1 * 4.0) * 0.14
            + math.sin(phase2) * 0.28
            + math.sin(phase2 * 2.0) * 0.16
        )
        if i % 16 == 0:
            lp_horn.set_lowpass(240.0 + 780.0 * env, 1.4)
            bp_wind.set_bandpass(280.0 + 460.0 * env, 1.8)
        horn = lp_horn.step(soft_clip(brass, 1.4)) * env * 0.78
        wind = bp_wind.step(rng.uniform(-1.0, 1.0)) * ad_env(t, 0.10, 1.30, 1.4) * 0.55
        out[i] = horn + wind
    return out


def smoothstep(e0: float, e1: float, x: float) -> float:
    t = max(0.0, min(1.0, (x - e0) / max(1e-6, e1 - e0)))
    return t * t * (3.0 - 2.0 * t)


def make_shoot() -> list[float]:
    """Quick gentle ember toss (used for beacon throw / general light cast, 0.14s)."""
    rng = random.Random(1414)
    n = int(SR * 0.14)
    out = [0.0] * n
    bp = Biquad()
    phase = 0.0
    for i in range(n):
        t = i / SR
        if i % 8 == 0:
            bp.set_bandpass(540.0 + 1200.0 * math.exp(-t / 0.028), 1.7)
        air = bp.step(rng.uniform(-1.0, 1.0)) * exp_decay(t, 0.003, 0.032) * 0.85
        f_pop = 260.0 + 240.0 * math.exp(-t / 0.018)
        phase += 2.0 * math.pi * f_pop / SR
        pop = math.sin(phase) * exp_decay(t, 0.002, 0.022) * 0.34
        out[i] = air + pop
    return out


def make_pickup() -> list[float]:
    """Street lamp lit chime: warm D-minor ascending fifth lantern bell + tiny wick puff (0.42s)."""
    rng = random.Random(1515)
    n = int(SR * 0.42)
    out = [0.0] * n
    add_into(out, karplus_harp(587.33, 0.32, 0.50, 0.55, rng), 0.005)  # D5
    add_into(out, karplus_harp(880.0, 0.36, 0.52, 0.60, rng), 0.055)   # A5
    return out


def make_card_select() -> list[float]:
    """Warm walnut-harp confirmation in D minor pentatonic (0.38s)."""
    rng = random.Random(1616)
    n = int(SR * 0.38)
    out = [0.0] * n
    add_into(out, karplus_harp(440.0, 0.28, 0.46, 0.50, rng), 0.004)   # A4
    add_into(out, karplus_harp(587.33, 0.32, 0.54, 0.58, rng), 0.048)  # D5
    return out


def make_level_up() -> list[float]:
    """Joyful warm lantern level-up harp arpeggio locked to D minor / F major pentatonic (0.86s)."""
    rng = random.Random(1717)
    n = int(SR * 0.86)
    out = [0.0] * n
    notes = [
        (293.66, 0.005, 0.34),  # D4
        (349.23, 0.065, 0.34),  # F4
        (440.0, 0.125, 0.38),   # A4
        (587.33, 0.185, 0.44),  # D5
        (880.0, 0.255, 0.36),   # A5
    ]
    for freq, off, amp in notes:
        add_into(out, karplus_harp(freq, 0.55, amp, 0.62, rng), off)
    return out


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    jobs = [
        ("wpn_firefly.wav", make_wpn_firefly, -4.5, 5200.0),
        ("hit.wav", make_hit, -3.5, 5400.0),
        ("wpn_pulse.wav", make_wpn_pulse, -2.5, 5800.0),
        ("wpn_star.wav", make_wpn_star, -3.5, 6200.0),
        ("wpn_prism.wav", make_wpn_prism, -3.5, 6800.0),
        ("wpn_dandelion.wav", make_wpn_dandelion, -3.5, 6000.0),
        ("wpn_beacon_stake.wav", make_wpn_beacon_stake, -3.0, 5600.0),
        ("wpn_beacon_loop.wav", make_wpn_beacon_loop, -2.0, 7200.0),
        ("flare.wav", make_flare, -2.0, 6500.0),
        ("awaken.wav", make_awaken, -1.8, 7600.0),
        ("player_hurt.wav", make_player_hurt, -2.0, 5800.0),
        ("shield_break.wav", make_shield_break, -2.2, 7400.0),
        ("boss_alert.wav", make_boss_alert, -2.0, 5200.0),
        ("shoot.wav", make_shoot, -4.5, 5400.0),
        ("pickup.wav", make_pickup, -3.5, 7200.0),
        ("card_select.wav", make_card_select, -3.0, 7200.0),
        ("level_up.wav", make_level_up, -2.2, 7600.0),
    ]
    for filename, fn, peak_db, lpf_hz in jobs:
        samples = fn()
        master_and_write(filename, samples, peak_db=peak_db, lpf_hz=lpf_hz)
        print(f"crafted {filename:24s} {len(samples)/SR:.3f}s peak={peak_db:+.1f}dB lpf={lpf_hz:.0f}Hz")


if __name__ == "__main__":
    main()
