"""Acha (e separa) faces de cores diferentes no mesmo plano: no jogo elas piscam uma sobre a outra."""
import collections
import random

import numpy as np

CEL = 6
FOLGA = 0.008  # distancia entre faces que ainda conta como mesmo plano
P = S = C = R = EXT = W = OP = None
casas, grandes = {}, []


def montar(obras):
    global P, S, C, R, EXT, W, OP, casas, grandes
    P = [(o.nome, q) for o in obras for q in o.pecas if not q.get("invisivel")]
    S = np.array([q["s"] for _, q in P], float) / 2
    C = np.array([q["p"] for _, q in P], float)
    R = np.array([q["r"] for _, q in P], float)
    W = np.array([q.get("forma") == "W" for _, q in P])
    OP = np.array([not q.get("transp") for _, q in P])
    EXT = np.einsum("nij,nj->ni", abs(R), S)
    casas, grandes = collections.defaultdict(list), []
    for i in range(len(P)):
        a, b = np.floor((C[i] - EXT[i] - .1) / CEL).astype(int), np.floor((C[i] + EXT[i] + .1) / CEL).astype(int)
        if np.prod(b - a + 1) > 600:
            grandes.append(i)
            continue
        for x in range(a[0], b[0] + 1):
            for y in range(a[1], b[1] + 1):
                for z in range(a[2], b[2] + 1):
                    casas[x, y, z].append(i)
    return P, S, C, R, EXT


def perto(p):
    return casas.get(tuple(np.floor(p / CEL).astype(int)), []) + grandes


def dentro(ids, p, folga=0.0):
    ids = np.asarray(ids)
    l = np.einsum("nji,nj->ni", R[ids], p - C[ids])
    ok = (abs(l) <= S[ids] + folga).all(1)
    w = W[ids]
    if w.any():
        ok &= ~w | (l[:, 1] / S[ids][:, 1] <= l[:, 2] / S[ids][:, 2] + folga)
    return ids[ok]


def pontos(k, e, s, m=7):
    u, v = [x for x in range(3) if x != e]
    f = np.linspace(-.94, .94, m)
    loc = np.zeros((m * m, 3))
    loc[:, e] = s * S[k][e]
    loc[:, u], loc[:, v] = np.repeat(f, m) * S[k][u], np.tile(f, m) * S[k][v]
    return C[k] + loc @ R[k].T


def cabem(i, pts, folga):
    l = (pts - C[i]) @ R[i]
    ok = (abs(l) <= S[i] + folga).all(1)
    if W[i]:
        ok &= l[:, 1] / S[i][1] <= l[:, 2] / S[i][2] + folga
    return ok


def brigam():
    """[(peca menor, eixo, lado, peca maior)] de cada par a vista."""
    faces = collections.defaultdict(list)
    N = np.round(np.swapaxes(R, 1, 2), 2) + 0.0  # N[i][e] = eixo e da peca i
    D = np.einsum("nej,nj->ne", np.swapaxes(R, 1, 2), C)
    for i in range(len(P)):
        if P[i][1].get("sub"):
            continue
        for e in range(3):
            for s in (-1, 1):
                if W[i] and (e, s) in ((1, 1), (2, -1)):
                    continue
                faces[tuple(N[i][e] * s + 0.0)].append((s * D[i][e] + S[i][e], i, e, s))
    achados = []
    for n, l in faces.items():
        l.sort()
        d = np.array([f[0] for f in l])
        idx = np.array([f[1] for f in l])
        fim = np.searchsorted(d, d + FOLGA, "right")
        for a in range(len(l)):
            if fim[a] - a < 2:
                continue
            i = idx[a]
            js = np.arange(a + 1, fim[a])
            js = js[(abs(C[idx[js]] - C[i]) <= EXT[idx[js]] + EXT[i]).all(1)]
            for b in js:
                j = idx[b]
                qi, qj = P[i][1], P[j][1]
                if i == j or (qi["cor"], qi["mat"]) == (qj["cor"], qj["mat"]):
                    continue
                (_, _, e, s), (_, _, e2, s2) = l[a], l[b]
                menor = np.prod(S[i]) / S[i][e] < np.prod(S[j]) / S[j][e2]
                k, ek, sk, o = (i, e, s, j) if menor else (j, e2, s2, i)
                pts = pontos(k, ek, sk)
                pts = pts[cabem(o, pts, .012) & cabem(k, pts, .012)]
                for p in pts:
                    q = p + R[k][:, ek] * sk * .03
                    t = [x for x in perto(q) if OP[x]]
                    if not t or not len(dentro(t, q)):
                        achados.append((k, ek, sk, o))
                        break
    return achados


def separar(obras, voltas=9):
    """Poe um tico para fora a face da peca que e detalhe (ou da menor), ate nada mais brigar."""
    rng = random.Random(5)
    for v in range(voltas):
        montar(obras)
        l = brigam()
        if not l:
            break
        feitos = set()
        for k, e, s, o in l:
            eixo = R[k][:, e] * s
            if P[k][1].get("colide") is not False and P[o][1].get("colide") is False and not W[o]:
                # o detalhe e o maior dos dois: e ele que sai
                proj = R[o].T @ eixo
                e, s = int(abs(proj).argmax()), int(np.sign(proj[abs(proj).argmax()]))
                k = o
            if (k, e, s) in feitos:
                continue
            feitos.add((k, e, s))
            q, quanto = P[k][1], rng.choice((.016, .024, .032, .04))
            t = list(q["s"])
            if v > 3 and rng.random() < .5 and t[e] > .3:
                quanto = -quanto
            t[e] += quanto
            q["s"] = tuple(t)
            q["p"] = q["p"] + q["r"][:, e] * s * quanto / 2
    return len(l)
