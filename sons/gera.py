"""Cria os sons do combate: python3 gera.py
Cada familia vira um arquivo so em assets/sons, com as variacoes em fila (o envio ao Roblox tem limite por mes);
src/shared/SonsLista.luau diz onde comeca e termina cada uma. Depois de mudar um som: enviar o arquivo dele de novo e
trocar o id em ids.json (ver o CLAUDE.md, Sons do combate). Precisa de numpy, scipy e ffmpeg."""
import json, os, subprocess, sys, wave, zlib
import base
from base import *
from sons import LISTA

AQUI = os.path.dirname(os.path.abspath(__file__))
RAIZ = os.path.dirname(AQUI)
SAIDA = os.path.join(RAIZ, 'assets', 'sons')
VAO = .12  # silencio entre as variacoes
ALVO, TETO = .16, .89
TOM = .055  # quanto a altura muda entre as variacoes, para cada lado


def aparar(x):
    """tira o silencio do fim"""
    alto = np.where(np.abs(x) > np.max(np.abs(x)) * .002)[0]
    return x[:alto[-1] + 1]


def variacoes(nome):
    funcao, quantas, _ = LISTA[nome]
    saida = []
    for i in range(quantas):
        base.semente(zlib.crc32(f'{nome}{i}'.encode()))
        x = faixa(funcao(i), 32, 16500)
        if nome not in ('Carga', 'CargaCheia'):  # umas variacoes mais graves e abafadas, outras mais agudas
            passo = 1 + TOM * (2 * i / (quantas - 1) - 1)
            x = np.interp(np.arange(0, len(x) - 1, passo), np.arange(len(x)), x)
            x = x + u(-.35, .5) * faixa(x, 1800, None)
        x = bordas(aparar(x), .0008, .025)
        x *= ALVO / forca(x)
        pico = np.max(np.abs(x))
        if pico > TETO:  # segura so os picos, sem achatar o resto
            x = np.where(np.abs(x) > TETO * .6, np.sign(x) * TETO * (.6 + .4 * np.tanh((np.abs(x) / TETO - .6) / .4)), x)
        saida.append(x)
    return saida


def gravar(caminho, x):
    with wave.open(caminho, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype('<i2').tobytes())


def tudo():
    os.makedirs(SAIDA, exist_ok=True)
    caminho_ids = os.path.join(AQUI, 'ids.json')
    ids = json.load(open(caminho_ids)) if os.path.exists(caminho_ids) else {}
    linhas = []
    for nome, (_, _, pico) in LISTA.items():
        fila, partes = [np.zeros(int(.03 * SR))], []
        for x in variacoes(nome):
            a = sum(map(len, fila)) / SR
            partes.append((a, a + len(x) / SR))
            fila += [x, np.zeros(int(VAO * SR))]
        wav = os.path.join('/tmp', nome + '.wav')
        gravar(wav, np.concatenate(fila))
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', wav, '-c:a', 'libvorbis', '-q:a', '6', '-map_metadata', '-1',
                        '-fflags', '+bitexact', '-flags:a', '+bitexact', os.path.join(SAIDA, nome + '.ogg')], check=True)
        trechos = ', '.join('{ %.3f, %.3f }' % p for p in partes)
        linhas.append(f'\t{nome} = {{ id = {ids.get(nome, 0)}, pico = {pico}, partes = {{ {trechos} }} }},')
    with open(os.path.join(RAIZ, 'src', 'shared', 'SonsLista.luau'), 'w') as f:
        f.write('--!strict\n-- SonsLista: escrito por sons/gera.py, nao editar a mao. Um audio por familia, com as variacoes em fila:\n'
                '-- "partes" = comeco e fim de cada uma, "pico" = quanto depois do comeco o som bate. Segundos.\n\n'
                'return table.freeze({\n' + '\n'.join(linhas) + '\n}) :: { [string]: { id: number, pico: number, partes: { { number } } } }\n')


if __name__ == '__main__':
    tudo()
