"""Confere os sons: python3 confere.py [pasta para os desenhos]. Acusa comeco atrasado, estalo no corte, volume fora e
variacoes iguais demais."""
import os, subprocess, sys
import numpy as np
import gera
from base import *
from sons import LISTA


def ler(nome):
    b = subprocess.run(['ffmpeg', '-loglevel', 'error', '-i', os.path.join(gera.SAIDA, nome + '.ogg'), '-f', 'f32le', '-ac', '1', '-'],
                       capture_output=True, check=True).stdout
    return np.frombuffer(b, dtype='<f4').astype(float)


def bandas(x):
    X = np.abs(np.fft.rfft(x, SR)) ** 2
    lim = np.geomspace(60, 14000, 25)
    return np.array([10 * np.log10(np.sum(X[int(a):int(b) + 1]) + 1e-9) for a, b in zip(lim, lim[1:])])


ruins = 0
print(f'{"som":20s} dur   pico(ms) centro(Hz) grave% forca  parecidas')
for nome, (_, quantas, pico) in LISTA.items():
    todo = ler(nome)
    vs = gera.variacoes(nome)
    pos, partes = .03, []
    for v in vs:
        partes.append(todo[int(pos * SR):int((pos + len(v) / SR) * SR)]); pos += len(v) / SR + gera.VAO
    linha = []
    for p in partes:
        e = np.sqrt(np.convolve(p ** 2, np.ones(220) / 220, 'same'))
        X = np.abs(np.fft.rfft(p)) ** 2; f = np.fft.rfftfreq(len(p), 1 / SR)
        linha.append((len(p) / SR, np.argmax(e) / SR * 1000, np.exp(np.sum(np.log(np.maximum(f, 20)) * X) / X.sum()), 100 * X[f < 200].sum() / X.sum(), forca(p)))
        if np.abs(p[-5:]).max() > .01 or np.abs(p).max() > .995:
            print('  !', nome, 'corte seco ou estourado', np.abs(p).max()); ruins += 1
    m = np.mean(linha, 0)
    b = [bandas(p) for p in partes]
    dif = min(np.mean(np.abs(x - x.mean() - y + y.mean())) for i, x in enumerate(b) for y in b[i + 1:])
    if pico == 0 and nome.startswith(('Acerto', 'Bloq', 'Escud', 'Quebra')) and m[1] > 25:
        print('  !', nome, 'bate tarde'); ruins += 1
    if dif < 1:
        print('  !', nome, 'variacoes parecidas demais'); ruins += 1
    print(f'{nome:20s} {m[0]:.2f}  {m[1]:5.0f}   {m[2]:6.0f}    {m[3]:4.0f}  {m[4]:.3f}  {dif:.1f} dB')
print('problemas:', ruins)

if len(sys.argv) > 1:
    import matplotlib; matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    fig, eixos = plt.subplots(7, 5, figsize=(26, 26))
    for ax, nome in zip(eixos.flat, LISTA):
        ax.specgram(ler(nome) + 1e-6 * rng.standard_normal(len(ler(nome))), NFFT=512, Fs=SR, noverlap=400, vmin=-130, vmax=-35)
        ax.set_yscale('symlog', linthresh=400); ax.set_ylim(40, 16000); ax.set_title(nome)
    plt.tight_layout(); plt.savefig(os.path.join(sys.argv[1], 'sons.png'), dpi=55)
