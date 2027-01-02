#!/usr/bin/env python3
"""合成游戏里的全部声音：噪声、拨弦，和一组组会衰减的正弦，不取自任何录音。

  python3 tools/sound/make.py              全部重做
  python3 tools/sound/make.py bell rain    只做这几样

要有 numpy、scipy 和 ffmpeg。做好的 ogg 放进 assets/08_Sound/，峰值一律齐到 -1 分贝；
放的时候响多重，写在 data/sound/sounds.json，不用重做。
环境声首尾相接，可以一直循环；演出的声音从演出的第 0 秒开始算，和画面的分镜一一对上。
"""
import subprocess
import sys
import zlib
from pathlib import Path

import numpy as np
from scipy.signal import butter, fftconvolve, istft, sosfilt, stft

OUT = Path(__file__).resolve().parent.parent.parent / "assets" / "08_Sound"
ALL = {}
SR = 44100                 # 采样率。每样声音开工前换成自己的
R = np.random.default_rng(0)


def sound(rate=44100, quality=1, loop=False, take=0):
    """登记一样声音。rate 采样率，quality 压缩的细致程度，loop 首尾相接。
    同一样东西敲许多遍，遍遍不同：take 是挑中的第几遍"""
    def keep(make):
        ALL[make.__name__] = (make, rate, quality, loop, take)
        return make
    return keep


# ---------- 小工具 ----------

def clock(sec):
    return np.arange(int(sec * SR)) / SR


def hiss(sec):
    return R.standard_normal(int(sec * SR))


def band(x, lo=None, hi=None, order=2):
    """只留 lo 到 hi 赫兹"""
    hi = None if hi is None or hi >= SR * 0.49 else hi
    if lo and hi: kind, edge = "bandpass", [lo, hi]
    elif lo: kind, edge = "highpass", lo
    elif hi: kind, edge = "lowpass", hi
    else: return x
    return sosfilt(butter(order, edge, kind, fs=SR, output="sos"), x)


def fade(t, rise, fall):
    """rise 秒起来，此后每过 fall 秒弱到三分之一"""
    return np.minimum(t / rise, 1.0) * np.exp(-np.maximum(t - rise, 0.0) / fall)


def ramp(t, a, b):
    k = np.clip((t - a) / (b - a), 0.0, 1.0)
    return k * k * (3 - 2 * k)


def span(t, a, b, edge=0.1):
    return ramp(t, a, a + edge) * (1 - ramp(t, b - edge, b))


def keys(t, points):
    """[[秒, 值], …]，两点之间放缓过渡"""
    y = np.full_like(t, points[0][1], dtype=float)
    for (a, u), (b, v) in zip(points, points[1:]): y = np.where(t >= a, u + (v - u) * ramp(t, a, b), y)
    return y


def tones(sec, rows, rise=0.0008):
    """一组会衰减的正弦：[频率, 多响, 多久弱到三分之一]"""
    t = clock(sec)
    y = np.zeros_like(t)
    for f, a, d in rows:
        if f < SR * 0.47: y += a * np.sin(2 * np.pi * f * t + R.uniform(0, 6.28)) * fade(t, rise, d)
    return y


def grain(lo, hi, count, fall, slope=0.6):
    """一件东西自己的许多固有音，从 lo 到 hi 随机散开；越高的越轻，也散得越快"""
    f = np.exp(R.uniform(np.log(lo), np.log(hi), count))
    return [[g, (lo / g) ** slope * R.lognormal(0, 0.5), fall * (lo / g) ** 0.55 * R.uniform(0.7, 1.3)] for g in f]


def strike(sec, modes, hard=1.0, grit=0.5):
    """敲一下。modes 是这件东西的固有音；hard 是碰着的那一瞬有几毫秒，越短越脆；grit 是碰擦的杂音"""
    y = tones(sec, modes, 0.0003)
    y /= np.abs(y).max() + 1e-9
    n = max(3, int(hard * SR / 1000))
    touch = np.hanning(n + 2)[1:-1]
    rub = np.zeros(len(y))
    m = min(len(y), n * 6)
    rub[:m] = R.standard_normal(m) * np.exp(-np.arange(m) / (n * 1.3)) * grit
    return fftconvolve(y + rub, touch / touch.sum())[:len(y)]


def boom(sec, hi, lo, fall, drop=0.03):
    """鼓、落石那一下低沉的：音高由 hi 滑到 lo"""
    t = clock(sec)
    return np.sin(2 * np.pi * (lo * t + (hi - lo) * drop * (1 - np.exp(-t / drop)))) * fade(t, 0.002, fall)


def string(sec, f, hold, pick=0.17, dark=1.0, stiff=1e-4, bend=0.0, settle=0.07):
    """拨一根弦。pick 拨在几分之几处，dark 越大越闷，bend 刚拨响时高出多少再落回来"""
    t = clock(sec)
    y = np.zeros_like(t)
    glide = t + bend * settle * (1 - np.exp(-t / settle))
    for k in range(1, 48):
        g = k * f * np.sqrt(1 + stiff * k * k)
        if g > SR * 0.46: break
        y += np.sin(np.pi * k * pick) / k ** (1.0 + 0.45 * dark) * np.exp(-t * (1 + 0.10 * dark * k ** 1.35) / hold) * np.sin(2 * np.pi * g * glide)
    tip = band(hiss(0.012), 1200, 6000) * np.exp(-clock(0.012) / 0.003)
    y[:len(tip)] += tip * 0.10
    return y * np.minimum(t / 0.0012, 1.0)


def bowl(sec, f, hold, bright=1.0, beat=0.5):
    """钟、磬、铜碗：泛音不成整倍，每个音分成靠得很近的两半，听起来一荡一荡"""
    rows = [[1.0, 1.0, 1.0], [2.71, 0.55, 0.42], [5.15, 0.30, 0.20], [8.43, 0.15, 0.10], [12.2, 0.07, 0.05]]
    return tones(sec, [[f * r + s * beat * r ** 0.5 / 2, a * bright ** i * 0.5, d * hold] for i, (r, a, d) in enumerate(rows) for s in (-1, 1)], 0.002)


def move(x, gain, win=1024):
    """音色随时间变：gain(t, f) 是第 t 秒、f 赫兹处留多少"""
    f, t, z = stft(x, SR, nperseg=win, noverlap=win * 3 // 4)
    return istft(z * gain(t[None, :], f[:, None]), SR, nperseg=win, noverlap=win * 3 // 4)[1][:len(x)]


def near(f, mid, wide):
    """以 mid 为中心的一段。wide 是宽窄，按倍数算"""
    return np.exp(-(np.log(np.maximum(f, 20.0) / mid) / wide) ** 2)


def put(y, x, at, gain=1.0):
    """把 x 叠进 y 的第 at 秒。y 可以是左右两路，x 是 (左右两路) 或一路"""
    i = int(round(at * SR))
    n = min(x.shape[-1], y.shape[-1] - i)
    if n > 0: y[..., i:i + n] += x[..., :n] * gain
    return y


def wide(x, pan=0.0):
    """一路变两路。pan 由 -1 最左到 1 最右"""
    a = (pan + 1) * np.pi / 4
    return np.array([x * np.cos(a), x * np.sin(a)]) * 1.2


def room(x, long=1.2, wet=0.25, dark=3500.0, ahead=0.012):
    """屋子的回声。long 多久听不见，dark 越小越闷，ahead 隔多久才有第一声"""
    t = clock(long)
    two = x if x.ndim == 2 else np.array([x, x])
    out = []
    for ch in two:
        tail = band(hiss(long), 120, dark, 1) * np.exp(-t * 6.9 / long)
        tail[:int(ahead * SR)] = 0
        tail /= np.sqrt(np.sum(tail ** 2))
        out.append(ch + fftconvolve(ch, tail)[:len(ch)] * wet)
    return np.array(out) if x.ndim == 2 else out[0]


def paper(sec, body, rate=900.0, low=900.0, high=8500.0):
    """纸：许多细小的脆响，底下垫一层摩擦。body 是起伏"""
    n = int(sec * SR)
    snap = np.zeros(n)
    at = R.integers(0, n, int(sec * rate))
    snap[at] = R.standard_normal(len(at)) * R.random(len(at)) ** 3 * 9
    return (band(snap, low, high, 1) * 0.8 + band(hiss(sec), low, high, 1) * 0.35) * body


def chain(sec, often, size=1.0):
    """铁链：often(t) 每秒碰几下。每一环大小不同，声音各异"""
    y = np.zeros(int(sec * SR))
    links = [strike(0.18, grain(2460 / size * R.uniform(0.7, 1.4), 10500, 9, 0.047, 0.5), 0.23, 1.7) for _ in range(17)]
    t = 0.0
    while t < sec - 0.02:
        r = float(often(np.array([t]))[0])
        if r < 1.0: t += 0.01; continue
        t += R.exponential(1.0 / r)
        put(y, links[R.integers(len(links))], t, R.uniform(0.1, 1.0) ** 2.4)
    return y


def crack(sec, hard=1.0, low=1400.0):
    """石头、冰面裂开：几下脆响挨在一起，越到后来越疏"""
    y = np.zeros(int(sec * SR))
    t = 0.0
    step = 0.006
    while t < sec * 0.8:
        put(y, strike(0.06, grain(low * 0.6, 9000, 18, 0.007, 0.2), 0.10, 1.4), t, R.uniform(0.35, 1.0) * np.exp(-t / (sec * 0.35)) * hard)
        t += R.exponential(step)
        step *= 1.22
    return y


def gravel(y, when, long, count, low, high, loud):
    """碎屑落地：先密后疏，一粒一粒都不一样"""
    for _ in range(count):
        x = strike(0.05, grain(R.uniform(low, high), high * 3.0, 7, 0.006, 0.3), 0.15, 1.2)
        put(y, x if y.ndim == 1 else wide(x, R.uniform(-1, 1)), when + R.exponential(long), loud * R.uniform(0.15, 1.0) ** 1.6)
    return y


# ---------- 首尾相接的环境声 ----------

def ring(sec):
    """一圈有多少个采样。取 4096 的整倍数，逐帧改音色时接得上"""
    return max(1, round(sec * SR / 4096)) * 4096


def tint(n, gain):
    """一圈噪声，gain(f) 是各处留多少。在频率上做，首尾天然相接"""
    f = np.fft.rfftfreq(n, 1 / SR)
    return np.fft.irfft(np.fft.rfft(R.standard_normal(n)) * gain(f), n)


def sway(n, top, slope=1.0):
    """一圈缓慢的起伏，零到一。top 是一圈里最多起伏几回"""
    t = np.arange(n) / n
    y = sum(np.cos(2 * np.pi * k * t + R.uniform(0, 6.28)) / k ** slope for k in range(1, top + 1))
    return (y - y.min()) / (y.max() - y.min())


def drop(y, x, at, gain, pan):
    """一点声音落进一圈里，过了末尾就绕回开头"""
    i = (int(at * y.shape[1]) + np.arange(len(x))) % y.shape[1]
    a = (pan + 1) * np.pi / 4
    y[0][i] += x * gain * np.cos(a)
    y[1][i] += x * gain * np.sin(a)


def plip(f, fall, rise):
    """一滴水落进水里：气泡越缩越小，音越来越高"""
    t = clock(fall * 6)
    return np.sin(2 * np.pi * f * (t + rise * t * t / 2)) * fade(t, 0.0008, fall)


def tick(f, fall):
    """一滴水打在硬处"""
    t = clock(fall * 6)
    return (R.standard_normal(len(t)) * 0.6 + np.sin(2 * np.pi * f * t) * 0.8) * fade(t, 0.0003, fall)


def turn(x, gain, win=1024):
    """逐帧改一圈声音的音色，首尾仍然相接"""
    n = len(x)
    return move(np.tile(x, 3), lambda t, f: gain((t * SR / n) % 1.0, f), win)[n:2 * n]


def at(curve, k):
    """一圈起伏在第 k 圈处（零到一）是多少"""
    return curve[(np.asarray(k) * len(curve)).astype(int) % len(curve)]


@sound(24000, 0, True)
def rain():
    """街上的雨：远处一片，近处一点一点"""
    n = ring(7.0)
    veil = lambda f: (f / 811) / (1 + (f / 811) ** 2) ** 0.5 / (1 + (f / 5360) ** 2) ** 0.53
    both = tint(n, veil)
    y = np.array([both * 0.5 + tint(n, veil) * 0.8 for _ in range(2)]) * 0.062 * (0.92 + 0.16 * sway(n, 4))
    for _ in range(int(n / SR * 479)): drop(y, tick(np.exp(R.uniform(6.6, 8.97)), R.uniform(0.001, 0.0018)), R.random(), 0.024 * R.lognormal(0, 0.56), R.uniform(-1, 1))
    for _ in range(int(n / SR * 81)): drop(y, plip(np.exp(R.uniform(7.5, 8.29)), R.uniform(0.004, 0.0098), R.uniform(4, 20)), R.random(), 0.057 * R.lognormal(0, 0.56), R.uniform(-1, 1))
    return y


@sound(22050, 0, True)
def roof():
    """屋里听雨：瓦上一片闷响，檐下一滴一滴"""
    n = ring(8.0)
    veil = lambda f: (f / 385) / (1 + (f / 385) ** 2) ** 0.5 / (1 + (f / 1700) ** 2) ** 0.60
    both = tint(n, veil)
    y = np.array([both * 0.6 + tint(n, veil) * 0.7 for _ in range(2)]) * 0.087 * (0.92 + 0.16 * sway(n, 4))
    for _ in range(int(n / SR * 220)):
        k = clock(R.uniform(0.006, 0.018))
        drop(y, band(R.standard_normal(len(k)), 220, 1990, 1) * fade(k, 0.0006, len(k) / SR / 5), R.random(), 0.086 * R.lognormal(0, 0.78), R.uniform(-1, 1))
    for _ in range(int(n / SR * 1.3)):
        k, pan = R.random(), R.choice([-0.6, 0.35, 0.75])
        for i in range(R.integers(1, 4)): drop(y, plip(R.uniform(1420, 3590), R.uniform(0.004, 0.0095), R.uniform(8, 26)), k + i * 0.02 * SR / n, 0.097 * R.uniform(0.5, 1.0), pan)
    return y


@sound(22050, 0, True)
def wind():
    """山风：一阵紧一阵松，夹着一点哨音"""
    n = ring(9.0)
    gust, flap = sway(n, 6, 0.7), sway(n, 63, 0.2)
    y = []
    for late in (0.0, 0.012):
        def gain(k, f):
            g = at(gust, k + late)
            hush = (f / 90) / (1 + (f / 90) ** 2) ** 0.5 / (1 + (f / (176 + 337 * g)) ** 2) ** 1.19
            howl = near(f, 320 + 168 * g, 0.115) + 0.35 * near(f, 608 + 319 * g, 0.115)
            return ((0.47 + 0.53 * g) * hush + (0.1 + g) ** 1.5 * 0.42 * howl + 0.71 * (0.3 + g) * near(f, 70, 0.6)) * (0.61 + 0.39 * at(flap, k))
        y.append(turn(tint(n, lambda f: 1.0), gain, 2048))
    return np.array(y)


@sound(22050, 0, True, take=1)
def river():
    """桥下的水：水声贴着桥墩起伏，夹着一串串水泡"""
    n = ring(8.0)
    y = np.zeros((2, n))
    for i in range(6):
        for ch in range(2): y[ch] += tint(n, lambda g: near(g, 353 * 1.6 ** i, 0.26)) * (0.25 + sway(n, 55, 0.25)) * 1.6 ** (-0.3 * i)
    y *= 0.26 / np.abs(y).max()
    swell = sway(n, 9, 0.4)
    for _ in range(int(n / SR * 225)):
        k = R.random()
        drop(y, plip(np.exp(R.uniform(5.86, 7.84)), R.uniform(0.011, 0.035), R.uniform(2, 19.5)), k, 0.053 * R.lognormal(0, 0.7) * (0.35 + at(swell, k)), R.uniform(-1, 1))
    return y


# ---------- 远处的更声 ----------

def gong(sec, f, hold, bright=1.0, beat=0.4):
    """铸出来的大钟：嗡音、本音、三度、五度，往上越来越密，每个音都分成靠得很近的两半"""
    rows = [(0.5, 0.45, 1.5), (1.0, 0.8, 1.0), (1.2, 0.75, 0.72), (1.5, 0.45, 0.55), (2.0, 1.0, 0.5), (2.52, 0.45, 0.33), (3.01, 0.5, 0.28), (4.1, 0.45, 0.2), (5.35, 0.35, 0.14), (6.7, 0.28, 0.1), (8.2, 0.2, 0.07), (9.9, 0.15, 0.05)]
    y = tones(sec, [[f * r + s * beat * (0.6 + r / 4), a * 0.5 * (1 if r < 2 else bright), d * hold] for r, a, d in rows for s in (-1, 1)], 0.0015)
    put(y, strike(0.12, grain(f * 3, f * 30, 20, 0.02), 0.6, 1.0), 0, 0.5 * bright)
    return y


@sound(22050, take=56)
def bell():
    """远处的钟，敲一下"""
    return room(band(gong(5.0, 208, 1.7, 0.9), 70, 2600, 1), 2.6, 0.55, 1500, 0.05) * (1 - ramp(clock(5.0), 3.6, 5.0))


@sound(22050, take=120)
def clapper():
    """巷子深处的梆子，敲一下。打几更由 scripts/view/sound.gd 排"""
    y = strike(1.2, [[640, 1.0, 0.030], [1310, 0.7, 0.018], [2080, 0.4, 0.010]] + grain(900, 5000, 14, 0.008), 0.35, 0.8)
    return room(band(y, 200, 4200, 1), 1.1, 0.5, 2200, 0.030)


# ---------- 界面 ----------

@sound(take=132)
def tap():
    """按钮：笔杆在案上轻轻一点"""
    return strike(0.12, grain(1260, 6700, 29, 0.0065, 0.3), 0.25, 1.0) + strike(0.12, [[515, 1.0, 0.005], [1185, 0.5, 0.003]], 0.37, 0.3) * 0.06


@sound(take=211)
def page():
    """翻一页纸"""
    t = clock(0.62)
    bend = 0.9 * span(t, 0.0, 0.30, 0.10) + 1.0 * span(t, 0.22, 0.60, 0.13)
    y = paper(0.62, bend, 700, 700, 7000) + band(hiss(0.62), 300, 2400, 1) * bend * 0.45
    y = move(y, lambda t, f: 0.5 + near(f, keys(t, [[0.0, 1100], [0.28, 3000], [0.6, 1300]]), 0.8))
    return put(y, band(hiss(0.06), 150, 1400) * np.exp(-clock(0.06) / 0.012), 0.44, 0.5)


def drum(hard=1.0):
    """鼓：皮面绷着，底下一声闷的"""
    y = boom(0.55, 150, 68, 0.12) * 1.2
    put(y, strike(0.3, grain(130, 1500, 26, 0.045, 0.8), 1.6, 1.0), 0, 0.8 * hard)
    return y


@sound(take=115)
def word():
    """大字扫出来：一笔浓墨，落定时一声鼓"""
    t = clock(0.7)
    y = move(hiss(0.7), lambda t, f: span(t, 0.0, 0.25, 0.09) * near(f, keys(t, [[0.0, 600], [0.17, 2600], [0.25, 1200]]), 0.8)) * 0.9
    put(y, drum(), 0.165, 1.3)
    return room(y, 0.6, 0.16, 2200) * (1 - ramp(t, 0.5, 0.7))


# ---------- 对决 ----------

@sound(take=29)
def lift():
    """拈起一张牌"""
    t = clock(0.17)
    y = paper(0.17, fade(t, 0.008, 0.035), 1500, 900, 8000) + band(hiss(0.17), 500, 4500, 1) * fade(t, 0.010, 0.030) * 0.5
    return put(y, strike(0.06, grain(700, 6000, 16, 0.005), 0.25, 1.0), 0.072, 0.5)


@sound(take=19)
def place():
    """牌落进卦槽，托盘上添了分量"""
    y = np.zeros(int(0.45 * SR))
    put(y, paper(0.07, fade(clock(0.07), 0.001, 0.012), 4000, 400, 6000), 0, 0.19)
    put(y, strike(0.25, grain(117, 2470, 42, 0.025, 0.7), 1.0, 1.5), 0.003, 1.0)
    return put(y, strike(0.3, grain(317, 1900, 18, 0.037, 0.6), 0.4, 0.4), 0.075, 0.12)


@sound(take=8)
def deal():
    """发五张牌"""
    y = np.zeros(int(0.45 * SR))
    for i in range(5):
        k = clock(0.10)
        body = fade(k, 0.0085, 0.035)
        x = paper(0.10, body, 4000, 1000, 6100) * 0.6 + band(hiss(0.10), 1000, 6100, 1) * body * 0.6
        put(y, move(x, lambda t, f: near(f, 2750 + 3700 * t, 0.58), 256), i * 0.056 + R.uniform(0, 0.012), R.uniform(0.6, 1.0))
        put(y, strike(0.08, grain(640, 3800, 16, 0.010), 0.5, 1.0), i * 0.056 + 0.02, 0.42 * R.uniform(0.6, 1.0))
    return y


@sound(take=53)
def settle():
    """落定：一方重印压下去"""
    y = boom(0.45, 125, 54, 0.085)
    put(y, strike(0.35, grain(85, 1700, 36, 0.055, 0.7), 1.8, 1.2), 0, 1.2)
    put(y, paper(0.10, fade(clock(0.10), 0.001, 0.020), 5000, 300, 4200), 0.002, 0.6)
    return y


@sound(take=4)
def gua():
    """成卦：一爻一声磬。三张牌自左至右各敲一下，阳高阴低，八个卦各有各的调子，由 scripts/view/sound.gd 排"""
    y = bowl(1.5, 440.0, 0.50, 0.7)
    put(y, strike(0.05, grain(900, 7000, 14, 0.006), 0.3, 1.0), 0, 0.30)
    return room(y, 1.2, 0.25, 3800) * (1 - ramp(clock(1.5), 1.0, 1.5))


def bronze(sec, low, count=34, hold=0.4):
    """一大块铜挨了一下"""
    return strike(sec, grain(low, low * 26, count, hold, 0.45), 0.35, 0.7)


@sound(take=25)
def slam():
    """倾覆前那一下：天平先回弹，第 0.26 秒一边砸到底"""
    y = chain(1.1, lambda t: np.where(t < 0.16, 14, np.where(t < 0.50, 50, 0.0))) * 0.30
    put(y, bronze(0.8, 190, 40, 0.34), 0.26, 1.0)
    put(y, boom(0.6, 105, 44, 0.15), 0.26, 1.2)
    put(y, band(hiss(0.1), 100, 3000) * np.exp(-clock(0.1) / 0.014), 0.26, 0.6)
    return room(y, 1.0, 0.18, 3000) * (1 - ramp(clock(1.1), 0.8, 1.1))


@sound(take=71)
def slash():
    """出招：刀锋掠过，第 0.28 秒斩到"""
    t = clock(0.9)
    y = move(hiss(0.9), lambda t, f: keys(t, [[0.02, 0.0], [0.16, 0.55], [0.265, 1.0], [0.34, 0.25], [0.60, 0.0]]) * near(f, keys(t, [[0.02, 480], [0.26, 2440], [0.42, 800], [0.7, 400]]), 0.51)) * 1.77
    put(y, strike(0.3, grain(120, 5100, 40, 0.030, 0.6), 0.6, 2.0), 0.285, 0.84)
    put(y, boom(0.5, 130, 50, 0.11), 0.285, 0.25)
    return room(y, 0.8, 0.16, 3200) * (1 - ramp(t, 0.66, 0.9))


@sound(take=25)
def taiji():
    """太极：先吸一口气，第 0.34 秒一声长磬，不高不低"""
    t = clock(2.2)
    y = move(hiss(2.2), lambda t, f: keys(t, [[0.0, 0.0], [0.30, 0.8], [0.38, 0.0]]) * near(f, keys(t, [[0.0, 350], [0.34, 1900]]), 0.6)) * 0.5
    put(y, bowl(1.86, 146.8, 0.95, 0.8, 1.1), 0.34, 1.0)
    put(y, bowl(1.86, 220.0, 0.75, 0.6, 0.9), 0.34, 0.6)
    put(y, strike(0.1, grain(300, 5000, 18, 0.012), 0.8, 1.0), 0.34, 0.5)
    return room(y, 1.8, 0.28, 3000) * (1 - ramp(t, 1.5, 2.2))


def smash(sec, low, body, debris, count):
    """整块的东西碎开：先裂，再散。low 是裂声多高，body 是它自己的声音从哪到哪，debris 是碎屑的"""
    y = np.zeros(int(sec * SR))
    put(y, crack(0.26, 1.0, low), 0)
    put(y, strike(0.25, grain(*body, 30, 0.028, 0.5), 0.4, 1.5), 0, 1.1)
    return gravel(y, 0.05, 0.10, count, *debris, 0.5)


@sound(take=15)
def shatter():
    """破一枚定印：石印裂开，碎屑落地"""
    return smash(0.7, 660, (244, 4260), (1500, 3900), 34)


@sound(take=33)
def hurt():
    """挨了一下：闷响"""
    y = boom(0.45, 140, 60, 0.09) * 0.44
    put(y, strike(0.3, grain(141, 1065, 48, 0.047, 0.7), 0.7, 1.7), 0, 1.3)
    return np.tanh(y)


@sound(take=232)
def heart():
    """心劫偏移：一声心跳，两下"""
    y = np.zeros(int(0.75 * SR))
    for when, k in ((0.0, 1.0), (0.27, 0.72)):
        put(y, boom(0.3, 105, 56, 0.055, 0.02), when, k)
        put(y, tones(0.2, [[118, 0.5, 0.034], [176, 0.25, 0.022]], 0.004), when, k)
        put(y, band(hiss(0.05), 60, 420) * np.exp(-clock(0.05) / 0.012), when, k * 0.5)
    return np.tanh(y * 1.8)


@sound(take=5)
def press():
    """敌方施压：铜砝码落进托盘"""
    y = np.zeros(int(0.8 * SR))
    for when, k in ((0.10, 1.0), (0.235, 0.30), (0.30, 0.12)):
        put(y, strike(0.45, grain(230, 7000, 46, 0.085, 0.4), 0.3, 1.6), when, k)
        put(y, boom(0.3, 120, 66, 0.07), when, k * 0.7)
    put(y, chain(0.5, lambda t: np.where(t < 0.22, 26, 0.0)), 0.10, 0.12)
    return room(y, 0.6, 0.12, 2600)


@sound(take=19)
def swap():
    """换到另一侧：一阵风从身边绕过去"""
    t = clock(0.75)
    return move(hiss(0.75), lambda t, f: span(t, 0.0, 0.70, 0.26) * near(f, keys(t, [[0.0, 500], [0.28, 2000], [0.68, 380]]), 0.6))


def ash(sec, rate=500.0):
    """化成灰散去"""
    t = clock(sec)
    y = move(hiss(sec), lambda t, f: span(t, 0.0, sec, sec * 0.35) * near(f, keys(t, [[0.0, 500], [sec, 2600]]), 0.9)) * 0.7
    return y + paper(sec, span(t, 0.02, sec * 0.9, sec * 0.3), rate, 1100, 8000) * 0.7


@sound(32000, take=4)
def win():
    """定印尽破：一声大钟，对手化成灰"""
    y = gong(2.5, 316, 1.8, 0.65, 0.19)
    put(y, boom(0.5, 130, 52, 0.12), 0, 0.32)
    put(y, crack(0.2, 0.7, 900), 0, 0.18)
    put(y, ash(1.5), 0.35, 0.26)
    return room(y, 1.8, 0.38, 1750) * (1 - ramp(clock(2.5), 1.7, 2.5))


@sound(32000)
def lose():
    """失魂：心跳慢下来，停住，钟声往下沉"""
    y = np.zeros(int(2.7 * SR))
    for when, k in ((0.0, 1.0), (0.24, 0.7), (0.85, 0.75), (1.12, 0.45)):
        put(y, np.tanh(boom(0.35, 100, 50, 0.07, 0.02) * 1.8), when, k)
    low = gong(2.7, 174.6, 0.9, 0.5, 0.7)
    t = clock(2.7)
    put(y, np.interp(t - 0.018 * t * t, t, low), 0.10, 0.8)
    put(y, ash(1.3, 300), 0.5, 0.3)
    return room(y, 2.0, 0.28, 1500) * (1 - ramp(t, 1.9, 2.7))


# ---------- 探案 ----------

@sound(take=6)
def wire():
    """连一条线：拨一根弦。红线原样放，银线放高五度"""
    y = string(1.2, 293.7, 0.42, 0.14, 0.55, 2e-4, 0.018)
    put(y, strike(0.05, grain(700, 5000, 14, 0.006), 0.4, 1.0), 0, 0.10)
    return room(y, 0.8, 0.14, 4200) * (1 - ramp(clock(1.2), 0.8, 1.2))


@sound(take=84)
def snap():
    """线断了：啪的一声，余下的弦丝一颤"""
    y = np.zeros(int(0.36 * SR))
    put(y, strike(0.12, grain(1350, 7570, 26, 0.008, 0.1), 0.08, 2.56), 0)
    put(y, band(hiss(0.2), 600, 6000, 1) * np.exp(-clock(0.2) / 0.039), 0.004, 0.20)
    return put(y, string(0.32, 1174.7, 0.05, 0.3, 0.6, 8e-4), 0.03, 0.02)


@sound(take=9)
def stamp():
    """落印：铜印砸在纸上"""
    y = boom(0.5, 165, 58, 0.09) * 1.2
    put(y, strike(0.45, grain(95, 3200, 44, 0.060, 0.65), 1.0, 1.4), 0, 1.6)
    put(y, paper(0.2, fade(clock(0.2), 0.002, 0.05), 2600, 700, 7000), 0.01, 0.30)
    return np.tanh(room(y, 0.5, 0.12, 2400) * 1.1)


@sound(take=40)
def truth():
    """得一条真证：一声清磬"""
    y = np.zeros(int(1.5 * SR))
    put(y, bowl(1.5, 880.0, 0.50, 0.6, 1.4), 0, 0.8)
    put(y, bowl(1.4, 1318.5, 0.36, 0.5, 1.8), 0.09, 0.5)
    put(y, strike(0.05, grain(1500, 9000, 14, 0.005), 0.2, 1.0), 0, 0.3)
    return room(y, 1.3, 0.22, 5000) * (1 - ramp(clock(1.5), 1.0, 1.5))


@sound(take=64)
def knock():
    """夜里敲门，三下"""
    y = np.zeros(int(1.0 * SR))
    for when, k in ((0.0, 0.85), (0.25, 1.0), (0.50, 0.8)):
        put(y, strike(0.25, grain(120, 2400, 36, 0.034, 0.75), 0.9, 1.3), when, k)
        put(y, boom(0.15, 150, 110, 0.030), when, k * 0.5)
    return room(y, 0.5, 0.18, 2200)


@sound(take=16)
def door():
    """推开一扇门：门闩一响，门板一沉"""
    y = np.zeros(int(0.7 * SR))
    put(y, strike(0.20, grain(260, 3600, 42, 0.016, 0.5), 0.5, 1.5), 0.02, 0.40)
    put(y, strike(0.30, grain(96, 2300, 44, 0.030, 0.7), 1.0, 1.5), 0.13, 1.0)
    return room(y, 0.5, 0.2, 2200)


# ---------- 演出 ----------

def fire(sec, body):
    """火：低低地吼，噼啪作响。body 是火势起伏"""
    n = int(sec * SR)
    lick = band(hiss(sec), None, 8, 1)
    lick = np.clip(0.75 + 0.35 * lick / np.std(lick), 0.15, 1.7)
    y = np.array([band(hiss(sec), 90, 550, 1) + band(hiss(sec), 550, 4500, 1) * 0.8 for _ in range(2)]) * lick * body * 0.62
    for _ in range(int(sec * 44)):
        i = R.random()
        g = body[int(i * (n - 1))]
        if g < 0.15: continue
        # 一声噼啪是几粒挨着的脆响
        pan, loud = R.uniform(-0.8, 0.8), g * R.lognormal(0, 0.96) * 0.30
        for j in range(R.integers(1, 6)): put(y, wide(strike(0.03, grain(1150, 9500, 9, 0.005, 0.1), 0.08, 2.0), pan), i * sec + j * R.uniform(0.002, 0.012), loud * R.uniform(0.3, 1.0))
    return y


def blow(y, when, metal=None, low=46.0, big=1.0):
    """镜头推到脸上那一下"""
    put(y, wide(boom(0.9, 118, low, 0.20)), when, 1.3 * big)
    put(y, wide(strike(0.4, grain(80, 2400, 36, 0.06, 0.7), 1.4, 1.6)), when, 1.2 * big)
    if metal is not None: put(y, room(wide(metal), 1.5, 0.3, 3200), when, big)


def stage(sec=4.0):
    return np.zeros((2, int(sec * SR))), clock(sec)


@sound(take=3)
def enter_cauldron():
    """赤鼎力士：鼎口轰地烧起来；铁链绷紧；第 2.3 秒鼎身一震"""
    y, t = stage()
    y += fire(4.0, keys(t, [[0.06, 0.0], [0.40, 1.25], [0.9, 0.62], [2.2, 0.55], [2.4, 1.1], [3.3, 0.6], [4.0, 0.0]])) * 0.8
    y += np.array([move(hiss(4.0), lambda t, f: keys(t, [[0.05, 0.0], [0.34, 1.0], [0.95, 0.0]]) * near(f, keys(t, [[0.05, 140], [0.38, 900], [0.9, 260]]), 0.9)) for _ in range(2)]) * 0.9
    c = chain(4.0, lambda t: np.where((t > 1.45) & (t < 2.27), 5 + 46 * np.clip((t - 1.45) / 0.55, 0, 1), 0.0), 1.5)
    y += room(wide(c, 0.25), 0.8, 0.22, 4000) * 0.45
    blow(y, 2.3, gong(1.6, 130.8, 0.7, 0.9, 0.9) + bronze(1.6, 150, 30, 0.4) * 0.5)
    return y * (1 - ramp(t, 3.5, 4.0))


@sound()
def enter_censer():
    """焚香机灯：十八个香头挨个点着；香炉嗡嗡地响起来；第 2.3 秒炉眼睁开"""
    y, t = stage()
    for i in range(18):
        k = clock(0.24)
        pan = np.cos(i * 2 * np.pi / 18 - 1.2) * 0.9
        put(y, wide(band(hiss(0.24), 1500, 8000, 1) * fade(k, 0.008, 0.050), pan), 0.10 + i * 0.045, 0.30)
        put(y, wide(strike(0.04, grain(1500, 8000, 10, 0.004), 0.1, 1.5), pan), 0.10 + i * 0.045, 0.22)
    hum = sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in ((146.8, 1.0, 0.0), (147.7, 0.9, 1.0), (220.6, 0.35, 2.0), (293.9, 0.28, 0.5), (398.0, 0.16, 0.0)))
    y += wide(hum * keys(t, [[0.5, 0.0], [2.1, 0.38], [2.3, 0.15], [4.0, 0.0]]))
    y += np.array([move(hiss(4.0), lambda t, f: (0.5 * span(t, 0.7, 2.5, 0.7) + 0.35 * span(t, 3.0, 4.0, 0.4)) * near(f, keys(t, [[0.7, 2000], [2.3, 480], [3.2, 700], [4.0, 1700]]) * (1 + 0.1 * np.sin(t * 5 + s)), 0.7)) for s in (0, 2)]) * 0.55
    for i in range(6): put(y, wide(strike(0.12, grain(1100 - i * 60, 8000, 14, 0.014, 0.3), 0.15, 0.8), -0.3 + i * 0.12), 2.27 + i * 0.026, 0.40)
    put(y, room(wide(bowl(1.6, 392.0, 0.60, 0.85, 1.2)), 1.5, 0.3, 4200), 2.33, 0.85)
    blow(y, 2.3, None, 50.0, 0.7)
    return y * (1 - ramp(t, 3.5, 4.0))


@sound()
def enter_froststring():
    """霜弦：满桥红灯一齐吹灭，静下来；第 1.5 秒弦响一声；第 2.3 秒竖缝亮起；末了灯又点着"""
    y, t = stage()
    y += np.array([band(hiss(4.0), 120, 900, 1) for _ in range(2)]) * 0.16 * keys(t, [[0.0, 0.7], [0.30, 1.0], [0.42, 0.9], [0.52, 0.0], [3.38, 0.0], [3.5, 0.9], [3.6, 0.3], [3.7, 0.7], [4.0, 0.0]])
    for i in range(9): put(y, wide(band(hiss(0.18), 110, 1500, 1) * fade(clock(0.18), 0.012, 0.034), R.uniform(-1, 1)), 0.41 + R.uniform(0, 0.13), R.uniform(0.5, 1.0))
    tight = clock(0.62)
    put(y, wide(band(hiss(0.62), 1400, 4200) * span(tight, 0.0, 0.60, 0.25) * (0.6 + 0.4 * np.sin(2 * np.pi * np.cumsum(30 + 60 * tight) / SR))), 0.92, 0.05)
    s = string(2.4, 98.0, 1.25, 0.11, 0.15, 3e-4, 0.03, 0.10) + 0.45 * string(2.4, 196.3, 0.9, 0.13, 0.3, 2e-4, 0.02, 0.10)
    put(s, strike(0.08, grain(500, 6000, 18, 0.008), 0.4, 1.0), 0, 0.16)
    put(y, room(wide(s), 2.0, 0.32, 3600), 1.5, 1.15)
    put(y, room(wide(string(1.5, 1174.7, 0.5, 0.5, 0.8, 1e-4) + 0.5 * bowl(1.5, 1760.0, 0.35, 0.5)), 1.4, 0.35, 5000), 2.31, 0.30)
    blow(y, 2.3, None, 52.0, 0.55)
    for when in (3.42, 3.62): put(y, np.array([move(hiss(0.35), lambda t, f: span(t, 0.0, 0.35, 0.12) * near(f, 420 + 900 * t, 0.8)) for _ in range(2)]), when, 0.35)
    return y * (1 - ramp(t, 3.6, 4.0))


@sound()
def enter_wuchang():
    """无常机傀：光轮一圈圈转起来；机关一节节升起；第 2.3 秒银面逼近；第 3.72 秒光轮停住，一声扣死"""
    y, t = stage()
    halt = np.minimum(t, 3.4)
    spin = 3.4 * (halt - 0.32 * np.sin(halt * 1.4)) + 0.5 * ramp(t, 3.4, 3.75)      # 和 entrance.gd 里光轮转的角度是同一个式子
    body = keys(t, [[0.05, 0.0], [0.9, 0.75], [2.2, 1.0], [2.42, 0.45], [3.4, 0.45], [3.72, 0.0]])
    for ch, late in ((0, 0.0), (1, 0.6)):
        blade = (0.5 + 0.5 * np.cos(8 * spin + late)) ** 2
        k = (0.25 + 0.75 * blade) * body
        y[ch] += sum(a * np.sin(2 * np.pi * f * t + p) for f, a, p in ((82.4, 0.9, 0), (123.7, 0.6, 1), (165.1, 0.4, 2), (247.9, 0.25, 0.4), (371.5, 0.12, 1.1))) * k * 0.36
        y[ch] += move(hiss(4.0), lambda t, f: near(f, 1100, 0.9)) * k * blade * 0.40
    k = clock(1.25)
    whine = band(hiss(1.25), 200, 1400, 1) * (0.5 + 0.5 * np.sin(2 * np.pi * np.cumsum(keys(k, [[0.0, 36], [1.15, 110]])) / SR)) * span(k, 0.0, 1.22, 0.2)
    put(y, wide(whine), 1.0, 0.30)
    cogs = [strike(0.12, grain(420, 7000, 20, 0.016, 0.3), 0.18, 1.0) for _ in range(6)]
    when = 1.02
    while when < 2.14:
        put(y, wide(cogs[R.integers(6)], R.uniform(-0.3, 0.3)), when, R.uniform(0.35, 0.6))
        put(y, wide(boom(0.08, 210, 150, 0.018)), when, 0.25)
        when += 0.105 - 0.045 * (when - 1.02) / 1.12
    blow(y, 2.3, bronze(1.5, 430, 34, 0.45) * 0.9, 46.0, 0.95)
    put(y, room(wide(bowl(1.0, 1568.0, 0.4, 0.4, 2.0)), 1.1, 0.35, 6000), 2.5, 0.12)
    put(y, room(wide(strike(0.5, grain(160, 5200, 34, 0.045, 0.5), 0.4, 1.2)), 0.5, 0.3, 3000)[:, :int(0.29 * SR)], 3.70, 1.0)
    return y * (1 - ramp(t, 3.88, 4.0))


@sound(take=4)
def enter_self():
    """织墨行者：镜面泛起微光；左边的人抬手，右边的跟着；他停了，镜里的还在动；第 2.36 秒镜面裂开；第 3.62 秒墨漫过来"""
    y, t = stage()
    lean = ramp(t, 1.05, 2.1)
    glass = lambda f, a, b: np.sin(2 * np.pi * np.cumsum(f * (1 - 0.056 * lean * b)) / SR) * a
    shine = keys(t, [[0.10, 0.0], [0.5, 1.0], [1.05, 0.8], [2.2, 1.3], [2.3, 0.0]])
    y[0] += (glass(1046.5, 0.5, 0) + glass(1569.0, 0.3, 0)) * shine * 0.16
    y[1] += (glass(1049.0, 0.5, 1) + glass(1572.5, 0.3, 1)) * shine * 0.16
    hand = lambda a, b: move(hiss(4.0), lambda t, f: span(t, a, b, (b - a) * 0.45) * near(f, keys(t, [[a, 500], [(a + b) / 2, 1700], [b, 800]]), 0.6))
    y[0] += hand(0.2, 1.1) * 0.55
    y[1] += hand(0.2, 1.1) * 0.55 + hand(1.02, 2.2) * 0.75
    y += wide(np.sin(2 * np.pi * 61.0 * t) * (0.6 + 0.4 * np.sin(2 * np.pi * (3.0 * t + 1.4 * t * t))) * keys(t, [[1.05, 0.0], [2.15, 0.55], [2.3, 0.0]]))
    for when, pan, k in ((2.36, 0.0, 1.0), (2.46, -0.5, 0.6), (2.56, 0.6, 0.5)): put(y, room(wide(smash(0.8, 1260, (355, 2970), (1610, 4860), 26), pan), 1.0, 0.25, 7000), when, k * 1.1)
    blow(y, 2.3, None, 48.0, 0.75)
    for _ in range(30): put(y, wide(tones(0.25, [[R.uniform(2600, 7200), 1, R.uniform(0.02, 0.07)]], 0.0004), R.uniform(-1, 1)), 2.55 + R.exponential(0.28), R.uniform(0.03, 0.12))
    y += np.array([move(hiss(4.0), lambda t, f: span(t, 3.2, 3.98, 0.38) * near(f, keys(t, [[3.2, 150], [3.62, 900], [3.98, 170]]), 0.85)) for _ in range(2)]) * 1.5
    put(y, wide(boom(0.6, 40, 72, 0.3, 0.2)), 3.38, 0.8)
    for _ in range(30): put(y, wide(plip(np.exp(R.uniform(5.8, 7.2)), R.uniform(0.01, 0.03), R.uniform(3, 12)), R.uniform(-0.8, 0.8)), 3.36 + R.random() * 0.42, 0.18)
    return y * (1 - ramp(t, 3.82, 4.0))


@sound(take=9)
def turn_yang():
    """走火入魔：第 0.16 秒面甲裂开，火从里头喷出来"""
    y, t = stage(1.5)
    blow(y, 0.16, bronze(0.6, 240, 24, 0.14) * 0.6, 48.0, 1.0)
    put(y, wide(crack(0.34, 1.0, 900)), 0.20, 1.0)
    y += fire(1.5, keys(t, [[0.24, 0.0], [0.58, 1.6], [1.0, 1.0], [1.5, 0.0]]))
    y += np.array([move(hiss(1.5), lambda t, f: keys(t, [[0.26, 0.0], [0.52, 1.0], [1.2, 0.0]]) * near(f, keys(t, [[0.26, 200], [0.55, 1000], [1.1, 300]]), 0.9)) for _ in range(2)]) * 0.9
    growl = np.tanh(sum(np.sin(2 * np.pi * 46 * k * t + k) / k for k in range(1, 12)) * (1 + 0.5 * band(hiss(1.5), None, 30, 1) * 12))
    y += wide(band(growl, 60, 700, 1)) * keys(t, [[0.28, 0.0], [0.6, 0.32], [1.1, 0.18], [1.45, 0.0]])
    return y * (1 - ramp(t, 1.2, 1.5))


@sound(take=8)
def turn_yin():
    """冰心化傀：第 0.16 秒面甲裂开，霜一层层结上来"""
    y, t = stage(1.5)
    blow(y, 0.16, None, 52.0, 0.9)
    put(y, wide(smash(0.6, 1260, (355, 2970), (1610, 4860), 26)), 0.20, 1.0)
    frost = lambda k: 0.34 + k ** 1.2 * 0.85
    for _ in range(46): put(y, wide(crack(R.uniform(0.03, 0.10), 1.0, R.uniform(1500, 3600)), R.uniform(-1, 1)), frost(R.random()), 0.34 * R.uniform(0.15, 1.0) ** 1.5)
    y += np.array([move(hiss(1.5), lambda t, f: span(t, 0.28, 1.45, 0.45) * near(f, keys(t, [[0.3, 500], [0.9, 1500], [1.4, 700]]), 0.5)) for _ in range(2)]) * 0.75
    y += wide(sum(np.sin(2 * np.pi * f * t) * a for f, a in ((73.4, 0.6), (74.1, 0.5)))) * keys(t, [[0.28, 0.0], [0.7, 0.28], [1.45, 0.0]])
    return y * (1 - ramp(t, 1.2, 1.5))


@sound(take=15)
def downfall():
    """首领落败：第 0.34 秒最后一枚定印碎开，钟声沉下去；第 1.85 秒光灭；人散成灰"""
    y, t = stage(3.0)
    blow(y, 0.34, None, 42.0, 1.1)
    put(y, room(wide(smash(1.1, 1000, (300, 3400), (1400, 4300), 44)), 0.9, 0.2, 5500), 0.34, 1.9)
    put(y, room(wide(gong(2.5, 220, 1.5, 0.5, 0.25)), 2.0, 0.35, 1500), 0.50, 0.45)
    put(y, np.array([band(hiss(0.3), 90, 900, 1) * fade(clock(0.3), 0.03, 0.06) for _ in range(2)]), 1.80, 0.9)
    put(y, wide(ash(1.25)), 1.72, 0.50)
    return y * (1 - ramp(t, 2.5, 3.0))


@sound(24000, take=20)
def sign():
    """定案落笔：第 0.42 秒落笔，第 2.43 秒起是慢慢拖长的末一笔；第 3.13 秒提笔，纸面一震，墨点落回来"""
    y = np.zeros(int(4.0 * SR))
    put(y, brush(1.98, 5.5), 0.42)
    put(y, brush(0.36, 2.0), 2.42, 0.9)
    put(y, strike(0.25, grain(110, 1600, 24, 0.035, 0.7), 1.4, 1.2), 3.13, 0.8)
    put(y, paper(0.14, fade(clock(0.14), 0.002, 0.03), 2600, 500, 6000), 3.13, 0.35)
    for _ in range(26): put(y, strike(0.03, grain(600, 4000, 7, 0.004), 0.3, 1.5), 3.30 + R.random() * 0.34, R.uniform(0.05, 0.22))
    return y


def brush(sec, pace):
    """毛笔擦着纸走。pace 一秒里轻重起伏几回"""
    t = clock(sec)
    press = band(R.standard_normal(len(t)), None, pace, 2)
    press = (press - press.min()) / (press.max() - press.min())
    rough = np.abs(band(R.standard_normal(len(t)), 150, 2060, 1))
    body = (0.35 + 0.65 * press ** 1.8) * (0.9 + 0.1 * rough / rough.mean()) * span(t, 0.0, sec, 0.05)
    return move(band(hiss(sec), 1620, 8200, 1) * body, lambda t, f: near(f, 1660 * (1 + 0.5 * np.sin(2 * np.pi * 3.1 * t)), 1.28), 512)


# ---------- 出成品 ----------

def finish(name):
    """合成一样，去掉听不见的低频，峰值齐到 -1 分贝"""
    global SR, R
    make, SR, quality, loop, take = ALL[name]
    R = np.random.default_rng([zlib.crc32(name.encode()), take])       # 每次做出来都一样
    y = np.atleast_2d(make())
    if loop: y = np.fft.irfft(np.fft.rfft(y) * (np.fft.rfftfreq(y.shape[1], 1 / SR) > 28), y.shape[1])
    else:
        y = sosfilt(butter(2, 28, "highpass", fs=SR, output="sos"), y)
        tail = int(0.012 * SR)
        y[:, -tail:] *= np.linspace(1, 0, tail)
    return y * (10 ** (-1 / 20) / np.abs(y).max()), SR, quality


def write(name):
    y, rate, quality = finish(name)
    OUT.mkdir(parents=True, exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ar", str(rate), "-ac", str(len(y)), "-i", "-", "-map_metadata", "-1", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    "-c:a", "libvorbis", "-q:a", str(quality), str(OUT / f"{name}.ogg")], input=y.T.astype("<f4").tobytes(), check=True)
    return f"{name:18s}{y.shape[1] / rate:5.2f} 秒  {(OUT / f'{name}.ogg').stat().st_size / 1024:6.1f} KB"


if __name__ == "__main__":
    for n in sys.argv[1:] or ALL: print(write(n), flush=True)
