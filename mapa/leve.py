"""Deixa o mapa leve: tira o que ninguem ve, guarda sombra so para quem faz diferenca e divide as pecas entre
servidor (o que colide) e cliente (o resto, por regiao e por tamanho: peca pequena so existe de perto)."""
import collections
import math

import numpy as np

import planos

NIVEIS = ("Longe", "Medio", "Perto")  # distancias no MapaDetalhes.client.luau
CELULA = 96  # studs de cada regiao, para o que se espalha pelo mapa
SALTO = 0.45  # quanto uma peca precisa sair das outras para merecer sombra propria


def tem_sombra(q):
    return not (q.get("sombra") is False or q.get("invisivel") or q["mat"] == "Neon")


def do_servidor(q):
    return q.get("colide") is not False or (q.get("sub") or "").startswith("Porta")


def nivel(q):
    if q.get("sub") or q.get("agua") or q.get("tag") == "VilaFumaca":
        return "Longe"
    if q.get("invisivel"):
        return "Perto"  # luz e fogo
    a, b = sorted(q["s"])[1:]
    tamanho = math.sqrt(a * b)
    return "Longe" if tamanho >= 2.6 else "Medio" if tamanho >= 1.0 else "Perto"


def caixa(pecas):
    m = [abs(q["r"]) @ (np.array(q["s"]) / 2) for q in pecas]
    return np.min([q["p"] - e for q, e in zip(pecas, m)], 0), np.max([q["p"] + e for q, e in zip(pecas, m)], 0)


def regioes(obras):
    """[(nome, pecas do cliente)]: cada construcao e uma regiao; o que ocupa muito chao e cortado em quadrados."""
    r = collections.defaultdict(list)
    for o in obras:
        pecas = [q for q in o.pecas if not do_servidor(q)]
        if not pecas:
            continue
        a, b = caixa(pecas)
        for q in pecas:
            if max(b[0] - a[0], b[2] - a[2]) < 80:
                nome = o.nome
            elif max(q["s"]) > 150:
                nome = "Enormes"
            else:
                nome = "Area_%d_%d" % (math.floor(q["p"][0] / CELULA), math.floor(q["p"][2] / CELULA))
            r[nome.replace("-", "m")].append(q)
    return sorted(r.items())


def cobertas(i, quem, folga, m):
    """Toda a superficie da peca i esta dentro (com folga) de alguma peca de quem?"""
    for e in range(3):
        for s in (-1, 1):
            for p in planos.pontos(i, e, s, m):
                ids = [j for j in planos.perto(p) if j != i and quem[j]]
                if not ids or not len(planos.dentro(ids, p, folga)):
                    return False
    return True


def aliviar(obras):
    P, S, C, R, EXT = planos.montar(obras)
    n = len(P)
    ordem = np.argsort(np.prod(S, 1))
    # ---- enterradas em outras: ninguem ve
    opacas = planos.OP.copy()
    fora = set()
    for i in ordem:
        q = P[i][1]
        if q.get("colide") is not False or q.get("sub") or q.get("tag") or q.get("transp"):
            continue
        if cobertas(i, opacas, 0.0, 5):
            opacas[i] = False
            fora.add(id(q))
    # ---- sombra: so quem sai de verdade do contorno das outras
    faz = np.array([tem_sombra(q) and id(q) not in fora for _, q in P])
    antes = int(faz.sum())
    for i in ordem:
        if not faz[i] or P[i][1].get("sub"):
            continue
        chata = C[i][1] + EXT[i][1] < 0.45 and C[i][1] + EXT[i][1] > -.5  # deitada no chao
        if chata or max(P[i][1]["s"]) < 0.6 or cobertas(i, faz, SALTO, 4):
            faz[i] = False
    # ---- debaixo de teto o sol nao chega
    tetos = np.array([j for j in range(n) if faz[j] and sorted(S[j])[1] > 1.2 and C[j][1] > 5])
    direcoes = [np.array(d, float) / np.linalg.norm(d) for d in ((0, 1, 0), (1, 1.6, 0), (-1, 1.6, 0), (0, 1.6, 1), (0, 1.6, -1))]
    Rt, Ct, St = R[tetos], C[tetos], S[tetos]
    for i in range(n):
        if not faz[i] or P[i][1].get("sub") or max(P[i][1]["s"]) > 9:
            continue
        o = np.einsum("nji,nj->ni", Rt, C[i] - Ct)
        for d in direcoes:
            l = np.einsum("nji,j->ni", Rt, d)
            l = np.where(abs(l) < 1e-9, 1e-9, l)
            t1, t2 = (-St - o) / l, (St - o) / l
            entra, sai = np.minimum(t1, t2).max(1), np.maximum(t1, t2).min(1)
            if not ((sai > entra) & (entra > 0.6) & (tetos != i)).any():
                break
        else:
            faz[i] = False
    # ---- mas chao, parede e forro em volta de uma luz seguram ela dentro de casa: sem sombra, a luz vaza para fora
    luzes = [(o.nome, q["p"], q["luz"][2]) for o in obras for q in o.pecas if q.get("luz") and q["luz"][3]]
    seguram = 0
    for i in range(n):
        o, q = P[i]
        if faz[i] or id(q) in fora or not tem_sombra(q) or q.get("transp") or sorted(q["s"])[1] < 2.4:
            continue
        for dona, p, alcance in luzes:
            if dona is o and np.linalg.norm(np.maximum(abs(R[i].T @ (p - C[i])) - S[i], 0)) < alcance * .8:
                faz[i] = True
                seguram += 1
                break
    print(f"{seguram} pecas com sombra so para segurar luz")
    for i in range(n):
        if tem_sombra(P[i][1]) and not faz[i]:
            P[i][1]["sombra"] = False
    for o in obras:
        o.pecas = [q for q in o.pecas if id(q) not in fora]
    print(f"{len(fora)} pecas escondidas a menos; sombra em {int(faz.sum())} de {antes}")
