"""Confere o mapa sem abrir o Studio: python3 confere.py [piscam] [encaixa] [anda]
piscam = duas faces de cores diferentes no mesmo plano, a vista
encaixa = pecas soltas no ar e moveis ou plantas atravessando outra coisa
anda   = da para ir a pe do marco de chegada ate dentro de cada construcao?"""
import collections
import itertools
import math
import re
import sys

import numpy as np

import gera

obras = gera.pronto()
import planos  # noqa: E402

P, S, C, R, EXT = planos.montar(obras)
perto, dentro = planos.perto, planos.dentro


def piscam():
    l = planos.brigam()
    for i, e, s, o in l[:40]:
        print(P[i][0], P[i][1]['cor'], P[o][1]['cor'], np.round(2 * S[i], 2), np.round(2 * S[o], 2), np.round(C[i], 1), 'eixo', e, s)
    print('faces que piscam:', len(l))


def funda(i, j):
    """Quanto uma peca entra na outra (caixas giradas); negativo = separadas."""
    d, m = C[j] - C[i], 1e9
    eixos = [R[i][:, k] for k in range(3)] + [R[j][:, k] for k in range(3)]
    for a, b in itertools.product(range(3), repeat=2):
        c = np.cross(R[i][:, a], R[j][:, b])
        if np.linalg.norm(c) > 1e-3:
            eixos.append(c / np.linalg.norm(c))
    for x in eixos:
        m = min(m, (abs(x @ R[i]) * S[i]).sum() + (abs(x @ R[j]) * S[j]).sum() - abs(d @ x))
        if m <= -.06:
            break
    return m


def encaixa():
    """Arvore no canteiro, vaso com planta e tapete debaixo de cama aparecem aqui e estao certos."""
    n, pares = len(P), set()
    for l in planos.casas.values():
        pares.update((min(a, b), max(a, b)) for a, b in itertools.combinations(l, 2))
    for g in planos.grandes:
        pares.update((min(g, k), max(g, k)) for k in range(n) if k != g)
    pares = np.array(sorted(pares))
    a, b = pares.T
    pares = pares[(abs(C[a] - C[b]) <= EXT[a] + EXT[b] + .05).all(1)]
    pai = list(range(n))

    def raiz(x):
        while pai[x] != x:
            pai[x] = x = pai[pai[x]]
        return x
    parte = {"janela", "porta", "telhado", "chamine", "lareira", "placa", "lampiao", "lampiao_parede", "poste_luz", "tapete", ""}
    cruzam = {}
    for a, b in pares:
        p = funda(a, b)
        if any(P[i][1].get("agua") and P[j][1]["s"][1] > .5 for i, j in ((a, b), (b, a))):
            continue  # so folha e barco boiam; o resto precisa chegar ao leito
        if p > -.05:
            pai[raiz(a)] = raiz(b)
        qa, qb = P[a][1], P[b][1]
        mesma = P[a][0] == P[b][0]
        if p < .1 or mesma and qa["obj"] == qb["obj"] or not mesma and {P[a][0], P[b][0]} & {"Chao", "Colinas", "Caminhos", "Manchas"}:
            continue
        if mesma and all(re.sub(r"\d+$", "", q["obj"] or "") in parte for q in (qa, qb)):
            continue
        k = tuple(sorted(f"{P[i][0]}:{P[i][1]['obj'] or P[i][1]['mat'] + ' ' + P[i][1]['cor']}" for i in (a, b)))
        if p > cruzam.get(k, (0,))[0]:
            cruzam[k] = p, np.round(C[a], 1)
    for i in range(n):
        if P[i][1].get("agua"):  # o que boia esta apoiado
            pai[raiz(i)] = raiz(next(k for k in range(n) if P[k][0] == "Chao" and k != i))
    chao = raiz(next(i for i in range(n) if P[i][0] == "Chao"))
    soltas = {raiz(i): i for i in range(n) if raiz(i) != chao}
    for i in soltas.values():
        print("solta", P[i][0], P[i][1]["obj"], P[i][1]["cor"], np.round(2 * S[i], 2), np.round(C[i], 1))
    for k, (p, onde) in sorted(cruzam.items(), key=lambda t: -t[1][0]):
        print(f"entra {p:.2f}", *k, onde)
    print("soltas:", len(soltas), "| atravessam:", len(cruzam))


def anda():
    A, G = 200, 0.5
    n = int(2 * A / G)
    cols = [[] for _ in range(n * n)]
    trancadas = {(o.nome, q["sub"]) for o in obras for q in o.pecas if q.get("trancada")}  # as outras abrem
    for i in range(len(P)):
        q = P[i][1]
        if q.get("colide") is False or (q.get("sub") or "").startswith("Porta") and (P[i][0], q["sub"]) not in trancadas:
            continue
        a = np.clip(np.floor((C[i] - EXT[i] + A) / G).astype(int), 0, n)
        b = np.clip(np.ceil((C[i] + EXT[i] + A) / G).astype(int), 0, n)
        if a[0] >= b[0] or a[2] >= b[2]:
            continue
        X, Z = np.meshgrid(-A + G * (np.arange(a[0], b[0]) + .5), -A + G * (np.arange(a[2], b[2]) + .5), indexing="ij")
        o = np.stack([X - C[i][0], np.full_like(X, -C[i][1]), Z - C[i][2]], -1) @ R[i]
        d = R[i][1]
        lo, hi = np.full(X.shape, -1e9), np.full(X.shape, 1e9)
        ok = np.ones(X.shape, bool)
        for e in range(3):
            if abs(d[e]) < 1e-6:
                ok &= abs(o[..., e]) <= S[i][e]
            else:
                t1, t2 = (-S[i][e] - o[..., e]) / d[e], (S[i][e] - o[..., e]) / d[e]
                lo, hi = np.maximum(lo, np.minimum(t1, t2)), np.minimum(hi, np.maximum(t1, t2))
        ok &= hi > lo
        for u, v in zip(*np.nonzero(ok)):
            cols[(a[0] + u) * n + a[2] + v].append((lo[u, v], hi[u, v]))
    andares = []
    for c in cols:
        c.sort()
        m = []
        for lo, hi in c:
            if m and lo <= m[-1][1] + .05:
                m[-1][1] = max(m[-1][1], hi)
            else:
                m.append([lo, hi])
        andares.append(m)
    disco = [(i, j) for i in range(-2, 3) for j in range(-2, 3) if i * i + j * j <= 4]

    def cabe(i, j, y):  # corpo de 2 de largura e 5.2 de altura, ignorando degraus de ate 1.25
        for di, dj in disco:
            if not (0 <= i + di < n and 0 <= j + dj < n):
                return False
            for lo, hi in andares[(i + di) * n + j + dj]:
                if lo < y + 5.2 and hi > y + 1.25:
                    return False
        return True

    def solo(i, j, y):  # onde o pe fica nesta coluna, vindo da altura y
        viz = [(i, j)] + [(a, b) for a, b in ((i - 1, j), (i, j - 1)) if a >= 0 and b >= 0]  # frestas entre tabuas nao contam
        m = [hi for a, b in viz for lo, hi in andares[a * n + b] if hi <= y + 1.25]
        return max(m) if m else None
    ini = (int(A / G), int((A + 10) / G))
    y0 = solo(*ini, 1.5)
    vis = {(ini[0], ini[1], round(y0, 1)): None}
    fila = collections.deque([(ini[0], ini[1], y0)])
    while fila:
        i, j, y = fila.popleft()
        for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = i + di, j + dj
            if not (0 <= a < n and 0 <= b < n):
                continue
            s = solo(a, b, y)
            if s is None or (a, b, round(s, 1)) in vis or not cabe(a, b, s):
                continue
            vis[a, b, round(s, 1)] = 1
            fila.append((a, b, s))
    porxz = collections.defaultdict(list)
    for a, b, s in vis:
        porxz[a, b].append(s)
    alvos = []
    for o in obras:
        for nome, pts in ALVOS.get(o.nome, {}).items():
            p, r = o.pilha[0]
            alvos.append((o.nome, nome, p + r @ np.array(pts, float)))
    alvos += [("Ponte", "outro lado", np.array([0, .1, 135])), ("Planicie", "leste", np.array([190, 0, -5])), ("Treino", "meio", np.array([-112, 0, 50])),
              ("Lago", "ponta do pier", np.array([174 + 24 * math.sin(math.radians(20)), .6, 77 + 24 * math.cos(math.radians(20))]))]
    for ob, nome, p in alvos:
        i, j = int((p[0] + A) / G), int((p[2] + A) / G)
        achou = [s for a in range(-3, 4) for b in range(-3, 4) for s in porxz.get((i + a, j + b), []) if abs(s - p[1]) < 1.3]
        print("ok  " if achou else "NAO ", ob, nome, np.round(p, 1))
    return porxz, andares, n, A, G


casa = {"centro": (-1, .7, 1.5), "cama": (0, .7, -4)}
ALVOS = {"Taberna": {"salao": (3, .7, 5), "balcao": (-11, .7, 2), "alto da escada": (-15, 11.8, -9), "corredor": (10, 11.8, -6), "quarto 1": (-13.5, 11.8, 2), "quarto 2": (1, 11.8, 2), "quarto 3": (15, 11.8, 0)},
         "Ferreiro": {"casa": (-9, .7, 2), "forja": (9, .6, 4), "bancada": (3.5, .6, -2)}, "Capela": {"torre": (0, .7, 22), "altar": (0, 1.3, -10.5)},
         "Moinho": {"mo": (0, .7, 3), "varanda": (0, 0, 13)}, "Celeiro": {"meio": (0, .3, 0)}, "Cemiterio": {"meio": (0, 0, 2)}, "Ruina": {"plataforma": (-5, 11.8, 0), "patio": (1, .35, 6)}}
for o in obras:
    if o.nome.startswith("Casa"):
        ALVOS[o.nome] = casa
if "piscam" in sys.argv or len(sys.argv) == 1:
    piscam()
if "encaixa" in sys.argv or len(sys.argv) == 1:
    encaixa()
if "anda" in sys.argv or len(sys.argv) == 1:
    anda()
