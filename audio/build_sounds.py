"""Oyunun bütün seslerini sıfırdan üretir; hiçbir kayıt ya da örnek kullanmaz.
Çalıştırma: python audio/build_sounds.py game/assets/sounds
"""
import sys
import wave
from pathlib import Path

import numpy as np

SR = 44100
OUT = Path(sys.argv[1])
rng = np.random.default_rng(20261230)


def save(name, x, sr=SR, rms=None, peak=None):
    x = np.asarray(x, float)
    if rms is not None:
        x = x * 10 ** (rms / 20) / np.sqrt(np.mean(x ** 2))
        top = np.abs(x).max()
        x = np.tanh(x / 0.8) * 0.8 if top > 0.7 else x      # Tek tük tepeler yumuşasın
    else:
        x = x * 10 ** (peak / 20) / np.abs(x).max()
    data = (np.clip(x, -1, 1) * 32767).round().astype("<i2")
    with wave.open(str(OUT / f"{name}.wav"), "wb") as f:
        f.setnchannels(1 if x.ndim == 1 else x.shape[1])
        f.setsampwidth(2)
        f.setframerate(sr)
        f.writeframes(data.tobytes())


# ------------------------------------------------------------ yapı taşları

def band(n, low, high, tilt=0.0, sr=SR):
    """Dikişsiz dönen süzülmüş gürültü: tayfı kurup geri çevirince uçları kendiliğinden birleşir."""
    f = np.fft.rfftfreq(n, 1 / sr)
    f[0] = 1e-6
    shape = 1 / (1 + (low / f) ** 4) / (1 + (f / high) ** 4) * (f / 1000) ** tilt
    shape[0] = 0
    x = np.fft.irfft(shape * np.exp(2j * np.pi * rng.uniform(0, 1, f.size)), n)
    return x / x.std()


def sway(n, low, high, depth):
    """Yavaş, dikişsiz genlik dalgalanması (0..1 çevresinde)."""
    return np.clip(1 + depth * band(n, low, high), 0.05, 3)


def scatter(n, count, grain):
    """Kısa parçaları döngüye rastgele serper; sondan taşan başa sarar."""
    x = np.zeros(n)
    for _ in range(count):
        g = grain()
        np.add.at(x, (rng.integers(n) + np.arange(g.size)) % n, g)
    return x


def chirp(a, b, seconds, decay, bend=1.0):
    t = np.arange(int(seconds * SR)) / SR
    k = (t / seconds) ** bend
    phase = 2 * np.pi * np.cumsum(a * (b / a) ** k) / SR
    return np.sin(phase) * np.exp(-t / decay) * np.minimum(t / 0.002, 1) * np.minimum((seconds - t) / 0.01, 1)


def puff(seconds, low, high, decay):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    return band(n, low, high) * np.exp(-t / decay) * np.minimum(t / 0.001, 1) * np.minimum((seconds - t) / 0.01, 1)


def bell(freq, seconds, decay, partials=((1, 1.0), (2.0, 0.25), (3.01, 0.10), (5.4, 0.03))):
    t = np.arange(int(seconds * SR)) / SR
    x = sum(a * np.sin(2 * np.pi * freq * k * t) * np.exp(-t * k ** 0.7 / decay) for k, a in partials)
    return x * np.minimum(t / 0.004, 1) * np.minimum((seconds - t) / 0.05, 1)


def mix(seconds, *parts):
    x = np.zeros(int(seconds * SR))
    for at, gain, p in parts:
        i = int(at * SR)
        m = min(p.size, x.size - i)
        x[i:i + m] += gain * p[:m]
    fade = int(0.01 * SR)
    x[-fade:] *= np.linspace(1, 0, fade)
    return x


# ------------------------------------------------------------ sürekli sesler (hareketle açılıp kısılır)
N = 3 * SR

# Islak maske: yumuşak sürtünme ve minik kabarcıklar
wet = scatter(N, 90, lambda: rng.uniform(0.3, 1) * chirp(rng.uniform(350, 700), rng.uniform(800, 1500), 0.022, 0.008))
save("surme", band(N, 260, 1500, -0.5) * sway(N, 4, 12, 0.35) + 1.1 * wet, rms=-27)
# Kıl fırça: kuru, ince hışırtı
save("firca", band(N, 1300, 5200, -0.6) * sway(N, 25, 70, 0.35) * sway(N, 3, 8, 0.25) + 0.35 * band(N, 200, 700), rms=-30)
# Yelpaze: alçak hava uğultusu
save("yelpaze", band(N, 170, 950, -0.6) * sway(N, 6, 14, 0.18), rms=-25)
# Soyma: ince çıtırtı ve yapışkan sürtünme
crackle = scatter(N, 260, lambda: rng.uniform(0.2, 1) ** 2 * puff(0.012, 1200, 5200, 0.0022))
save("soyma", 1.5 * crackle * sway(N, 3, 9, 0.4) + 0.35 * band(N, 500, 2400) * sway(N, 8, 22, 0.5), rms=-28)
# Sünger: boğuk, ıslak sürtünme
squish = scatter(N, 40, lambda: rng.uniform(0.3, 1) * chirp(rng.uniform(500, 800), rng.uniform(220, 380), 0.05, 0.02))
save("sunger", band(N, 330, 1900, -0.4) * sway(N, 2.5, 7, 0.45) + 0.7 * squish, rms=-28)
# Rulo: taşın yumuşak yuvarlanması; üç saniyede tam 24 tur vuruşu
t = np.arange(N) / SR
turn = 0.7 + 0.3 * np.sin(2 * np.pi * 8 * t) ** 2
stone = sum(a * np.sin(2 * np.pi * round(f * 3) / 3 * t) for f, a in ((1460, 0.05), (2310, 0.03)))
save("rulo", band(N, 90, 420, -0.3) * turn + stone * sway(N, 5, 15, 0.6), rms=-28)

# ------------------------------------------------------------ tek seferlik sesler
save("batir", mix(0.42, (0, 1.0, chirp(330, 150, 0.20, 0.07)), (0.05, 0.6, chirp(240, 480, 0.09, 0.035)),
                  (0, 0.10, puff(0.25, 250, 1400, 0.05)), (0.17, 0.3, chirp(420, 760, 0.05, 0.018))), peak=-13)
save("damla", mix(0.32, (0, 1.0, chirp(620, 1350, 0.13, 0.035, 0.6)), (0.045, 0.35, chirp(900, 1900, 0.10, 0.03, 0.6)),
                  (0, 0.05, puff(0.03, 1500, 5000, 0.004))), peak=-14)
save("emilme", mix(0.30, (0, 1.0, chirp(760, 330, 0.20, 0.06)), (0.02, 0.10, puff(0.2, 400, 1800, 0.05))), peak=-18)
save("tut", mix(0.09, (0, 1.0, chirp(2500, 1900, 0.05, 0.008)), (0, 0.15, puff(0.03, 1500, 5000, 0.004))), peak=-20)
save("kopma", mix(0.38, (0, 0.45, puff(0.10, 700, 4200, 0.014)), (0, 1.0, chirp(260, 95, 0.22, 0.05)),
                  (0.03, 0.18, puff(0.22, 500, 2600, 0.05))), peak=-11)
tt = np.arange(int(0.55 * SR)) / SR
wob = np.sin(2 * np.pi * np.cumsum(210 - 90 * tt / 0.55 + 55 * np.exp(-tt / 0.2) * np.sin(2 * np.pi * 13 * tt)) / SR)
save("kopma_jole", mix(0.6, (0, 0.35, puff(0.08, 500, 3000, 0.012)), (0, 1.0, wob * np.exp(-tt / 0.14) * np.minimum(tt / 0.003, 1))), peak=-11)
metal = ((1, 1.0), (2.76, 0.55), (5.40, 0.28), (8.93, 0.12))
save("tepsi", mix(1.3, (0, 1.0, bell(612, 1.3, 0.34, metal)), (0.085, 0.35, bell(655, 1.1, 0.24, metal)),
                  (0, 0.5, chirp(170, 110, 0.12, 0.03))), peak=-15)
save("temiz", mix(1.2, (0, 0.8, bell(784, 1.2, 0.32)), (0.11, 0.8, bell(1175, 1.0, 0.32))), peak=-17)
save("tik", mix(0.07, (0, 1.0, chirp(1250, 820, 0.045, 0.009)), (0, 0.5, chirp(320, 240, 0.04, 0.010))), peak=-19)
notes = (523.25, 659.26, 783.99, 1174.66)
save("bitis", mix(3.0, *((0.16 * i, 0.8, bell(f, 3.0 - 0.16 * i, 0.75)) for i, f in enumerate(notes))), peak=-14)

# ------------------------------------------------------------ ortam: dört yavaş akor, çok hafif oda havası
ASR, LONG = 22050, 40
n = ASR * LONG
t = np.arange(n) / ASR
CHORDS = ((174.61, 261.63, 329.63, 392.00), (146.83, 220.00, 329.63, 349.23),
          (130.81, 246.94, 293.66, 392.00), (116.54, 220.00, 293.66, 349.23))
sides = []
for side in (0, 1):
    x = np.zeros(n)
    for c, chord in enumerate(CHORDS):
        # Akorlar birbirine geçer; zaman döngüde sarıldığı için baş ve son da birleşir
        d = (t - (c + 0.5) * LONG / 4 + LONG / 2) % LONG - LONG / 2
        env = np.cos(np.clip(np.abs(d) / (LONG / 4), 0, 1) * np.pi / 2) ** 2
        for k, f in enumerate(chord):
            for h, a in ((1, 1.0), (2, 0.16), (3, 0.05)):
                detune = 0.13 * (1 if side else -1) * (k % 2 * 2 - 1)
                whole = round((f * h + detune) * LONG) / LONG       # Döngüye tam sığan sıklık
                x += env * a / (k + 1.5) * np.sin(2 * np.pi * whole * t + rng.uniform(0, 6.28))
    breath = 1 + 0.10 * np.sin(2 * np.pi * 4 / LONG * t + side)
    x = x / x.std() * breath + 0.045 * band(n, 150, 900, -0.8, ASR)
    for at, f in ((3.1, 783.99), (9.4, 659.26), (13.2, 880.0), (18.7, 587.33), (24.5, 783.99), (29.9, 659.26), (35.6, 698.46)):
        age = (t - at) % LONG
        x += (0.20 if (f > 700) == bool(side) else 0.13) * np.sin(2 * np.pi * round(f * LONG) / LONG * t) * np.exp(-age / 1.4) * np.minimum(age / 0.02, 1)
    sides.append(x)
save("ortam", np.stack(sides, 1), sr=ASR, rms=-27)

# ------------------------------------------------------------ kaş ve kirpik
save("cek", mix(0.10, (0, 1.0, chirp(1700, 700, 0.03, 0.006)), (0, 0.45, puff(0.03, 1800, 6500, 0.003)), (0.004, 0.5, chirp(300, 180, 0.05, 0.012))), peak=-15)
save("yapis", mix(0.12, (0, 1.0, chirp(520, 760, 0.05, 0.014)), (0, 0.12, puff(0.04, 1500, 5000, 0.006))), peak=-19)
save("ped", mix(0.22, (0, 1.0, chirp(210, 130, 0.12, 0.035)), (0, 0.25, puff(0.12, 300, 2200, 0.025))), peak=-15)
# Ağda bandı: hızlanan yırtılma ve sonda tok bir kopuş
rip = np.random.default_rng(77)
rn = int(0.24 * SR)
rt = np.arange(rn) / SR
tear = np.diff(rip.standard_normal(rn + 1)) * (0.35 + 0.65 * (rip.random(rn // 60 + 1).repeat(60)[:rn] > 0.45)) * np.minimum(rt / 0.02, 1) * np.exp(-np.maximum(rt - 0.15, 0) / 0.022)
save("bant", mix(0.34, (0, 0.5, tear), (0.15, 1.0, chirp(230, 90, 0.14, 0.035))), peak=-12)

# Beyaz kalem: ciltte ince, kuru sürtünme (döngü). Makas: iki ağzın kayması ve kapanış tıkırtısı
rng = np.random.default_rng(91)
save("kalem", band(N, 1800, 6200, -0.4) * sway(N, 18, 46, 0.45) + 0.30 * band(N, 400, 1100), rms=-34)
slide = np.diff(rng.standard_normal(int(0.07 * SR) + 1)) * np.linspace(0.15, 1, int(0.07 * SR)) ** 2
save("makas", mix(0.20, (0, 0.16, slide), (0.062, 1.0, bell(3150, 0.10, 0.016)), (0.062, 0.6, bell(4700, 0.08, 0.010)), (0.064, 0.7, chirp(900, 420, 0.04, 0.008))), peak=-17)

# Şekillendirici: motorun ince vınlaması ve sıcak havanın hışırtısı; üç saniyede tam tur
clock = np.arange(N) / SR
motor = sum(a * np.sin(2 * np.pi * round(f * 3) / 3 * clock + p_) for f, a, p_ in ((236, 0.10, 0), (472, 0.06, 1), (1180, 0.022, 2), (3540, 0.008, 3)))
save("hava", band(N, 260, 3800, -0.75) * sway(N, 3, 9, 0.10) + motor * 0.55, rms=-30)
# Saç fırçası: teller arasından geçen dişler
save("tarama", band(N, 900, 4200, -0.5) * sway(N, 14, 40, 0.55) + 0.5 * crackle * sway(N, 4, 10, 0.5), rms=-31)
# Topuz lastiği
save("lastik", mix(0.26, (0, 0.5, chirp(300, 620, 0.12, 0.05)), (0.11, 1.0, chirp(520, 190, 0.07, 0.016)), (0.11, 0.25, puff(0.05, 900, 4200, 0.008))), peak=-16)
# Sivilce: önce yumuşak bir gerilme, sonra küçük, ıslak bir "pıt"
rng = np.random.default_rng(143)
save("patla", mix(0.20, (0, 0.10, puff(0.05, 500, 2400, 0.020)), (0.030, 1.0, chirp(360, 980, 0.045, 0.011)), (0.034, 0.30, puff(0.05, 1200, 5200, 0.006)), (0.060, 0.35, chirp(620, 300, 0.05, 0.012))), peak=-14)
# Burundaki küçük gözenek: aynı sesin incesi
save("pit", mix(0.07, (0, 1.0, chirp(900, 1700, 0.022, 0.005)), (0.002, 0.25, puff(0.02, 2000, 6000, 0.003))), peak=-21)
