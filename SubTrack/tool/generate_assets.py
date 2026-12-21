"""Generates SubTrack's bundled assets.

  py tool/generate_assets.py

- assets/fonts/Inter-*.ttf   (downloaded once from Google Fonts, SIL Open Font License)
- assets/sounds/*.wav        (synthesised UI feedback sounds, no copyright issues)
"""
import math, os, random, re, struct, urllib.request, wave

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FONTS = os.path.join(ROOT, 'assets', 'fonts')
SOUNDS = os.path.join(ROOT, 'assets', 'sounds')
RATE = 44100


# ------------------------------------------------------------------ fonts
def fonts():
    os.makedirs(FONTS, exist_ok=True)
    names = {400: 'Regular', 500: 'Medium', 600: 'SemiBold', 700: 'Bold'}
    if all(os.path.exists(os.path.join(FONTS, f'Inter-{n}.ttf')) for n in names.values()):
        print('fonts: already present')
        return
    req = urllib.request.Request('https://fonts.googleapis.com/css2?family=Inter:wght@400;500;600;700',
                                 headers={'User-Agent': 'Mozilla/4.0'})  # old UA -> TrueType links
    css = urllib.request.urlopen(req, timeout=30).read().decode()
    blocks = re.findall(r'font-weight:\s*(\d+);.*?src:\s*url\((.*?)\)', css, re.S)
    for w, url in blocks:
        w = int(w)
        if w in names:
            data = urllib.request.urlopen(url, timeout=30).read()
            open(os.path.join(FONTS, f'Inter-{names[w]}.ttf'), 'wb').write(data)
            print('font', names[w], len(data))


# ------------------------------------------------------------------ sounds
def write(name, samples):
    os.makedirs(SOUNDS, exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    with wave.open(os.path.join(SOUNDS, name), 'wb') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(b''.join(struct.pack('<h', int(s / peak * 0.85 * 32767)) for s in samples))
    print('sound', name, len(samples))


def env(t, attack, decay):
    a = min(1.0, t / attack) if attack > 0 else 1.0
    return a * math.exp(-t / decay)


def tone(freqs, dur, attack=0.002, decay=0.05, start=0.0, total=None):
    total = total or dur + start
    out = [0.0] * int(total * RATE)
    for i in range(int(dur * RATE)):
        t = i / RATE
        v = sum(amp * math.sin(2 * math.pi * f * t) for f, amp in freqs)
        out[int(start * RATE) + i] += v * env(t, attack, decay)
    return out


def mix(*tracks):
    n = max(len(t) for t in tracks)
    return [sum(t[i] if i < len(t) else 0 for t in tracks) for i in range(n)]


def sounds():
    random.seed(7)
    # soft "tick" for taps
    click = tone([(2100, 1.0), (4200, 0.25)], 0.035, 0.0008, 0.007)
    noise = [random.uniform(-1, 1) * 0.25 * math.exp(-i / (RATE * 0.002)) for i in range(int(0.006 * RATE))]
    write('tap.wav', mix(click, noise))
    # two-step toggle
    write('toggle.wav', mix(tone([(1300, 1)], 0.04, 0.001, 0.01, 0.0, 0.11),
                            tone([(1750, 1)], 0.05, 0.001, 0.012, 0.045, 0.11)))
    # bright two-note success chime (C6 -> G6 with soft overtones)
    write('success.wav', mix(tone([(1046.5, 1), (2093, 0.25)], 0.30, 0.004, 0.10, 0.0, 0.55),
                             tone([(1568, 1), (3136, 0.2)], 0.40, 0.004, 0.14, 0.11, 0.55)))
    # gentle descending tone for cancel / delete
    dur = 0.22
    out = []
    phase = 0.0
    for i in range(int(dur * RATE)):
        t = i / RATE
        f = 620 - 300 * (t / dur)
        phase += 2 * math.pi * f / RATE
        out.append(math.sin(phase) * env(t, 0.004, 0.08))
    write('delete.wav', out)
    # light "pop" for navigation forward
    write('pop.wav', tone([(880, 1), (1760, 0.3)], 0.06, 0.001, 0.016))


if __name__ == '__main__':
    fonts()
    sounds()
