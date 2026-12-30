"""Ferramentas para criar os sons por conta (nada e gravado): ruido moldado, modos de metal e madeira, sala."""
import numpy as np
from scipy.signal import fftconvolve, butter, sosfilt, sosfiltfilt

SR = 44100
rng = np.random.default_rng(7)


def semente(n):
    global rng
    rng = np.random.default_rng(n)


def u(a, b):
    return float(rng.uniform(a, b))


def tempo(dur):
    return np.arange(int(dur * SR)) / SR


def soma(*partes):
    """partes: (som, instante, ganho) ou so o som. A mistura muda um pouco a cada vez, para as variacoes nao sairem iguais"""
    lista = [(p, 0, 1) if isinstance(p, np.ndarray) else (tuple(p) + (1,))[:3] for p in partes]
    n = max(int(t * SR) + len(s) for s, t, _ in lista)
    saida = np.zeros(n)
    for s, t, g in lista:
        i = int(t * SR)
        saida[i:i + len(s)] += s * g * 10 ** (u(-2.2, 2.2) / 20)
    return saida


def env(dur, ataque, queda, curva=1.0):
    """sobe em 'ataque' s e cai em exponencial (queda = s para cair 60 dB)"""
    t = tempo(dur)
    e = np.minimum(t / max(ataque, 1e-4), 1) ** curva
    e *= np.exp(-6.9 * np.maximum(t - ataque, 0) / queda)
    return e


def ruido(dur, forma):
    """ruido branco com o espectro moldado no tempo: forma(t, f) = ganho, t em s e f em Hz"""
    n = int(dur * SR)
    N, H = 512, 128
    x = rng.standard_normal(n + 2 * N)
    jan = np.hanning(N + 1)[:-1]
    f = np.fft.rfftfreq(N, 1 / SR)
    y = np.zeros(len(x))
    for i in range(0, len(x) - N, H):
        t = (i + N / 2 - N) / SR
        y[i:i + N] += np.fft.irfft(np.fft.rfft(x[i:i + N] * jan) * forma(max(t, 0), f)) * jan
    return y[N:N + n] / 1.5


def sino(f, centro, oitavas):
    """ganho em volta de uma frequencia, em oitavas"""
    return np.exp(-0.5 * (np.log2(np.maximum(f, 20) / centro) / oitavas) ** 2)


def faixa(x, a, b, ordem=2):
    """so as frequencias entre a e b"""
    if a and a > 0:
        x = sosfilt(butter(ordem, a, 'high', fs=SR, output='sos'), x)
    if b:
        x = sosfilt(butter(ordem, min(b, SR * .49), 'low', fs=SR, output='sos'), x)
    return x


def modos(freqs, quedas, ganhos, dur):
    """soma de sinos amortecidos: a voz de um objeto que levou uma pancada (queda = s para cair 60 dB)"""
    t = tempo(dur)
    y = np.zeros(len(t))
    for f, q, g in zip(freqs, quedas, ganhos):
        if f < SR * .45:
            y += g * np.exp(-6.9 * t / q) * np.sin(2 * np.pi * f * t + u(0, 6.28))
    return y


def lamina(base, dur=1.0, brilho=1.0, abafa=1.0):
    """resposta de uma lamina de aco: barra livre (1, 2.76, 5.4...) com pares quase iguais, que batem entre si"""
    fs, qs, gs = [], [], []
    for i, r in enumerate([1, 2.756, 5.404, 8.933, 13.34, 18.64, 24.8]):
        f = base * r * u(.985, 1.015)
        g = u(.6, 1) * (1 if i else .55) * brilho ** i / (1 + .16 * i)
        q = abafa * .75 / (1 + (f / 4200) ** 1.1) * u(.8, 1.2)
        fs += [f, f * u(1.002, 1.008)]
        qs += [q, q * u(.7, 1)]
        gs += [g, g * u(.4, .8)]
    for _ in range(9):  # modos de torcao, soltos
        f = base * u(3, 17)
        fs.append(f); qs.append(abafa * u(.06, .3)); gs.append(u(.15, .45) * brilho ** 2)
    return modos(fs, qs, gs, dur)


def chapa(base, dur=.8, quantos=34, queda=.4, teto=5200):
    """chapa de metal (escudo, couraca): muitos modos juntos, o grave dura mais"""
    fs = base * np.sort(rng.uniform(1, teto / base, quantos)) ** 1.0
    fs[0] = base
    qs = [queda * u(.6, 1.2) / (1 + (f / 1500) ** 1.2) for f in fs]
    gs = [u(.4, 1) / (1 + (f / 1300) ** 1.1) for f in fs]
    return modos(fs, qs, gs, dur)


def tabua(base, dur=.35, queda=.11):
    """madeira: poucos modos, que morrem depressa"""
    rs = [1, 1.62, 2.41, 3.3, 4.7, 6.3, 8.8]
    fs = [base * r * u(.94, 1.06) for r in rs]
    return modos(fs, [queda * u(.7, 1.2) / (1 + i * .32) for i in range(7)], [u(.6, 1) / (1 + i * .42) for i in range(7)], dur)


def grave(f0, f1, dur, queda, ataque=.002, cai=.03):
    """baque: um grave que desce de f0 a f1"""
    t = tempo(dur)
    f = f1 + (f0 - f1) * np.exp(-t / cai)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(dur, ataque, queda)


def estalo(dur, a, b, queda, ataque=.0006):
    return faixa(rng.standard_normal(int(dur * SR)), a, b) * env(dur, ataque, queda)


def por(excita, resposta):
    """a excitacao tocando o objeto"""
    y = fftconvolve(excita, resposta)
    return y / (np.max(np.abs(y)) + 1e-9)


def n(x):
    return x / (np.max(np.abs(x)) + 1e-9)


def satura(x, quanto):
    return np.tanh(n(x) * quanto) / np.tanh(quanto)


def sala(x, quanto=.12, dur=.3, claro=3800):
    """um pouco do lugar em volta, para o som nao parecer colado no ouvido"""
    t = tempo(dur)
    ir = faixa(rng.standard_normal(len(t)) * np.exp(-6.9 * t / dur), 180, claro)
    ir[:int(.006 * SR)] = 0
    ir /= np.sqrt(np.sum(ir ** 2))
    molhado = fftconvolve(x, ir)
    seco = np.concatenate([x, np.zeros(len(molhado) - len(x))])
    return seco + quanto * molhado


def bordas(x, entra=.001, sai=.02):
    a, b = max(int(entra * SR), 1), int(sai * SR)
    x = x.copy()
    x[:a] *= np.linspace(0, 1, a)
    x[-b:] *= np.linspace(1, 0, b) ** 2
    return x


def ouvido(x):
    """peso aproximado do ouvido (perto da curva A), para medir o volume que se percebe"""
    X = np.fft.rfft(x, len(x) + 4096)
    f = np.maximum(np.fft.rfftfreq(len(x) + 4096, 1 / SR), 1)
    a = (12194 ** 2 * f ** 4) / ((f ** 2 + 20.6 ** 2) * np.sqrt((f ** 2 + 107.7 ** 2) * (f ** 2 + 737.9 ** 2)) * (f ** 2 + 12194 ** 2)) * 1.26
    return np.fft.irfft(X * np.sqrt(a))[:len(x)]  # meio caminho: o grave tambem conta


def forca(x):
    """volume percebido nos 60 ms mais fortes"""
    y = ouvido(x) ** 2
    k = int(.06 * SR)
    if len(y) < k:
        y = np.pad(y, (0, k))
    return np.sqrt(np.max(np.convolve(y, np.ones(k) / k, 'valid')))
