"""Prévia para ouvir sem o jogo: python3 previa.py <pasta>. todos.mp3 = cada som em ordem; luta.mp3 = uma luta montada."""
import os, re, subprocess, sys
import base, gera
from base import *
from sons import LISTA

luau = open(os.path.join(gera.RAIZ, 'src/client/Sons.luau')).read()
VOLUME = {k: float(v) for k, v in re.findall(r'(\w+) = ([\d.]+)', luau[luau.index('local VOLUME'):luau.index('export type')])}
SONS = {nome: gera.variacoes(nome) for nome in LISTA}
base.semente(3)
conta = {}


def por_(faixa_, t, nome, vol=1.0, tom=1.0):
    conta[nome] = conta.get(nome, -1) + 1
    x = SONS[nome][conta[nome] % len(SONS[nome])]
    p = tom * u(.95, 1.05)
    x = np.interp(np.arange(0, len(x) - 1, p), np.arange(len(x)), x) * VOLUME[nome] * vol
    i = int((t - LISTA[nome][2] / p) * SR)
    faixa_[i:i + len(x)] += x


def salvar(x, nome):
    gera.gravar('/tmp/previa.wav', x / max(np.max(np.abs(x)) / .92, 1e-6))
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', '/tmp/previa.wav', '-b:a', '192k', os.path.join(sys.argv[1], nome)], check=True)


t, pedacos = .5, []
tudo = np.zeros(int(200 * SR))
for nome in LISTA:
    print(f'{int(t // 60)}:{t % 60:04.1f} {nome}')
    for x in SONS[nome]:
        tudo[int(t * SR):int(t * SR) + len(x)] += x
        t += len(x) / SR + .3
    t += .7
salvar(tudo[:int(t * SR)], 'todos.mp3')

L = np.zeros(int(40 * SR))
def ataque(t, vento, acerto, vol=1.0, tom=1.0, ac=1.0):
    por_(L, t, vento, vol, tom)
    if acerto:
        for a in acerto.split('+'):
            por_(L, t + .01, a, ac)
s = .6
por_(L, s, 'Sacar'); s += 1.1
for d, v, a in ((0, 'CorteLeve', 'AcertoLamina'), (.4, 'CorteLeve', 'AcertoLamina'), (.42, 'CorteLeve', 'AcertoLamina'), (.6, 'CorteForte', 'AcertoLaminaForte')):
    s += d; ataque(s, v, a)
s += .9; por_(L, s, 'Passo'); s += .7; por_(L, s, 'Rolamento'); s += 1
por_(L, s, 'ErguerGuarda'); s += .45
for d in (0, .4, .45, .6):
    s += d; ataque(s, 'CorteLeve' if d < .6 else 'CorteForte', 'BloqueioEspada')
s += .8
for d in (0, .42, .5):
    s += d; ataque(s, 'CorteLeve', 'BloqueioEscudoMetal')
s += .8
for d in (0, .42, .5):
    s += d; ataque(s, 'VentoMadeira', 'BloqueioMadeira')
s += .8
for d, a in ((0, 'AcertoPunho'), (.27, 'AcertoPunho'), (.33, 'AcertoPunho'), (.5, 'AcertoPunhoForte')):
    s += d; ataque(s, 'VentoSoco', a)
s += .9
for d in (0, .4, .45):
    s += d; ataque(s, 'CorteLeve', 'AcertoLamina+AcertoCouraca')
s += .8
for d in (0, .42):
    s += d; ataque(s, 'VentoEscudo', 'EscudadaMetal')
s += .9
x = SONS['Carga'][0][:int(1.05 * SR)] * VOLUME['Carga']; x[-int(.09 * SR):] *= np.linspace(1, 0, int(.09 * SR))
L[int(s * SR):int(s * SR) + len(x)] += x
por_(L, s + .9, 'CargaCheia'); s += 1.2; ataque(s, 'CorteForte', 'AcertoLaminaForte+QuebraDefesa', 1.2)
s += 1.1; ataque(s, 'CorteForte', 'AcertoLaminaForte'); por_(L, s + .15, 'Queda')
s += 1.4
for k in range(3):
    por_(L, s, 'Folego'); s += .9
s += .3; por_(L, s, 'Guardar'); s += .8
salvar(L[:int(s * SR)], 'luta.mp3')
print('luta', round(s, 1), 's')
