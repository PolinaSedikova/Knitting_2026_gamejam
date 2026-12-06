#!/usr/bin/env python3
"""Generate placeholder sound effects (16-bit mono WAV, 22050 Hz).

These are only placeholders so the game has sound out of the box.
Replace the WAVs with your own files, keeping the file names.

Usage:
    python3 tools/generate_placeholder_sounds.py

No third-party dependencies: WAVs are written with the standard `wave`
module.
"""

import math
import os
import random
import struct
import wave

RATE = 22050
OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")


def write_wav(name, samples, peak=0.8):
    """Normalize to the given peak and write a 16-bit mono WAV."""
    top = max(1e-9, max(abs(s) for s in samples))
    gain = peak / top
    frames = bytearray()
    for s in samples:
        value = int(max(-1.0, min(1.0, s * gain)) * 32767)
        frames += struct.pack("<h", value)
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(RATE)
        out.writeframes(bytes(frames))
    print("wrote %s (%.2fs)" % (path, len(samples) / RATE))


def noise(count, rng):
    return [rng.uniform(-1.0, 1.0) for _ in range(count)]


def lowpass(signal, cutoff):
    alpha = 1.0 - math.exp(-2.0 * math.pi * cutoff / RATE)
    state = 0.0
    out = []
    for value in signal:
        state += alpha * (value - state)
        out.append(state)
    return out


def highpass(signal, cutoff):
    alpha = 1.0 - math.exp(-2.0 * math.pi * cutoff / RATE)
    state = 0.0
    previous = 0.0
    out = []
    for value in signal:
        state = alpha * (state + value - previous)
        previous = value
        out.append(state)
    return out


def bandpass(signal, low, high):
    return highpass(lowpass(signal, high), low)


def hann(length):
    if length <= 1:
        return [1.0]
    return [0.5 - 0.5 * math.cos(2.0 * math.pi * i / (length - 1)) for i in range(length)]


def seamless(signal, fade_seconds):
    """Turn a signal into a loop: blend the tail into the head."""
    fade = int(fade_seconds * RATE)
    loop_length = len(signal) - fade
    out = list(signal[:loop_length])
    for i in range(fade):
        weight = i / max(1, fade)
        out[i] = signal[i] * weight + signal[loop_length + i] * (1.0 - weight)
    # Сшивка: конец и начало цикла должны совпадать.
    out[-1] = out[0]
    return out


def footstep(seed):
    """Crunchy snow under a boot: short noise grains plus a low thump."""
    rng = random.Random(seed)
    duration = rng.uniform(0.22, 0.30)
    count = int(RATE * duration)
    times = [i / RATE for i in range(count)]

    crunch = bandpass(noise(count, rng), 900.0, 8500.0)
    envelope = [math.exp(-t / 0.075) * min(1.0, t / 0.004) for t in times]
    body = [c * e for c, e in zip(crunch, envelope)]

    # Отдельные «крупинки» снега.
    for _ in range(rng.randint(6, 10)):
        start = rng.randrange(int(0.008 * RATE), int(min(0.17, duration - 0.03) * RATE))
        length = int(rng.uniform(0.006, 0.022) * RATE)
        grain = bandpass(noise(length, rng), 1400.0, 9000.0)
        shape = hann(length)
        amplitude = rng.uniform(0.25, 0.7)
        for i, value in enumerate(grain):
            index = start + i
            if index < count:
                body[index] += value * shape[i] * amplitude

    # Мягкий удар подошвы.
    thump = [
        math.sin(2.0 * math.pi * 92.0 * t) * math.exp(-t / 0.045) * 0.35
        for t in times
    ]
    mixed = [b + t for b, t in zip(body, thump)]
    return [math.tanh(value * 1.4) for value in mixed]


def wind():
    """Quiet looped wind: deep rumble, airy hiss and slow gusts."""
    rng = random.Random(11)
    duration = 8.0
    fade = 1.5
    count = int(RATE * (duration + fade))
    times = [i / RATE for i in range(count)]
    source = noise(count, rng)

    deep = lowpass(lowpass(source, 180.0), 180.0)
    air = lowpass(source, 900.0)
    hiss = bandpass(source, 1800.0, 7000.0)
    out = []
    for i, t in enumerate(times):
        gust = 0.55 + 0.30 * math.sin(2.0 * math.pi * 0.071 * t)
        gust += 0.15 * math.sin(2.0 * math.pi * 0.13 * t + 1.7)
        gust += 0.08 * math.sin(2.0 * math.pi * 0.29 * t + 0.4)
        out.append(deep[i] * 1.5 * gust + air[i] * 0.35 * gust + hiss[i] * 0.05 * gust)
    return seamless(out, fade)


def leaf_rustle():
    """Dry leaves rustling: many tiny high grains."""
    rng = random.Random(23)
    duration = 0.85
    count = int(RATE * duration)
    times = [i / RATE for i in range(count)]
    base = bandpass(noise(count, rng), 1600.0, 7500.0)
    envelope = [0.0] * count
    for _ in range(160):
        start = rng.randrange(0, int((duration - 0.06) * RATE))
        length = int(rng.uniform(0.008, 0.045) * RATE)
        amplitude = rng.uniform(0.08, 0.55)
        shape = hann(length)
        for i, value in enumerate(shape):
            index = start + i
            if index < count:
                envelope[index] += value * amplitude
    fade_out = [min(1.0, (duration - t) / 0.25) for t in times]
    fade_in = [min(1.0, t / 0.02) for t in times]
    out = [
        base[i] * min(1.0, envelope[i]) * fade_in[i] * fade_out[i]
        for i in range(count)
    ]
    return out


def log_pickup():
    """Short wooden knock with a low thud when a log is picked up."""
    rng = random.Random(31)
    duration = 0.5
    count = int(RATE * duration)
    times = [i / RATE for i in range(count)]

    thump = []
    phase = 0.0
    for t in times:
        frequency = 135.0 - 65.0 * min(1.0, t / 0.18)
        phase += 2.0 * math.pi * frequency / RATE
        thump.append(math.sin(phase) * math.exp(-t / 0.085) * 0.8)

    knock = bandpass(noise(count, rng), 650.0, 3200.0)
    knock = [v * math.exp(-t / 0.028) for v, t in zip(knock, times)]

    # Сухой скрип волокон дерева.
    creak = [
        math.sin(2.0 * math.pi * (310.0 + 60.0 * math.sin(2.0 * math.pi * 9.0 * t)) * t)
        * math.exp(-t / 0.09)
        * 0.06
        for t in times
    ]
    mixed = [thump[i] + knock[i] * 0.7 + creak[i] for i in range(count)]
    return [math.tanh(value * 1.3) for value in mixed]


def thread_pull():
    """Loopable soft friction of a thread being pulled through the board."""
    rng = random.Random(41)
    duration = 1.6
    fade = 0.35
    count = int(RATE * (duration + fade))
    times = [i / RATE for i in range(count)]
    source = noise(count, rng)

    friction = bandpass(source, 900.0, 5200.0)
    out = []
    for i, t in enumerate(times):
        tremolo = 0.62 + 0.38 * math.sin(2.0 * math.pi * 7.5 * t + math.sin(2.0 * math.pi * 0.7 * t))
        creak = math.sin(2.0 * math.pi * (520.0 + 18.0 * math.sin(2.0 * math.pi * 1.3 * t)) * t) * 0.07
        out.append(friction[i] * 0.9 * tremolo + creak * tremolo)
    return seamless(out, fade)


def layer_complete():
    """Ready carpet layer: soft chime with a warm sparkle."""
    rng = random.Random(53)
    duration = 1.8
    count = int(RATE * duration)
    times = [i / RATE for i in range(count)]

    # Мягкий колокольчик: основа и обертоны с затуханием.
    notes = [(523.25, 0.0), (783.99, 0.06), (1046.5, 0.12)]
    chime = [0.0] * count
    for frequency, delay in notes:
        start = int(delay * RATE)
        for i in range(start, count):
            t = (i - start) / RATE
            envelope = math.exp(-t / 0.55) * min(1.0, t / 0.006)
            value = math.sin(2.0 * math.pi * frequency * t)
            value += 0.35 * math.sin(2.0 * math.pi * frequency * 2.01 * t)
            value += 0.12 * math.sin(2.0 * math.pi * frequency * 3.02 * t)
            chime[i] += value * envelope * 0.45

    # Тёплый «вдох» и лёгкий шорох шерсти.
    breath = lowpass(noise(count, rng), 1400.0)
    breath = [v * math.exp(-t / 0.4) * min(1.0, t / 0.05) * 0.25 for v, t in zip(breath, times)]
    wool = bandpass(noise(count, rng), 2000.0, 6500.0)
    wool = [v * math.exp(-t / 0.25) * 0.06 for v, t in zip(wool, times)]

    out = [chime[i] + breath[i] + wool[i] for i in range(count)]
    return [math.tanh(value * 1.1) for value in out]


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    for index in range(1, 5):
        write_wav("footstep_snow_%d.wav" % index, footstep(index), peak=0.85)
    write_wav("ambient_wind.wav", wind(), peak=0.75)
    write_wav("leaf_rustle.wav", leaf_rustle(), peak=0.8)
    write_wav("log_pickup.wav", log_pickup(), peak=0.85)
    write_wav("thread_pull.wav", thread_pull(), peak=0.65)
    write_wav("layer_complete.wav", layer_complete(), peak=0.8)


if __name__ == "__main__":
    main()
