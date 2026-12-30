"""A planicie: chao em blocos com riacho, lago e colinas, caminhos, plantacoes e mato."""
import functools
import math
import random

import numpy as np

from base import C, GRAMA, LISO, MAD, NEON, PANO, SLA, TERRA, Obra

M = 320  # meia largura da area detalhada
CEL = 4  # studs por celula do chao
N = 2 * M // CEL
GRAMAS = ["8CAE42", "96B84B", "83A53C", "A0C054"]
AGUA, LEITO = -1.25, -3.6  # altura da superficie e do fundo
RIO = 7.5  # meia largura do riacho
LAGO = (206, 112, 46, 34)  # centro x, z e raios
NASCENTE = -262
MORRO = (118, -132)  # moinho
RUINA = (-128, 176)
SAIDAS = [(0, 1), (1, -0.02), (-1, -0.30)]  # direcoes por onde as estradas saem


def rio_z(x):
    return 112 + 11 * math.sin(x / 52) * min(1, abs(x) / 40)


def no_lago(x, z, folga=0.0):
    cx, cz, rx_, rz_ = LAGO
    a = math.atan2(z - cz, x - cx)
    onda = 1 + 0.07 * math.sin(3 * a) + 0.05 * math.sin(5 * a + 1)
    return ((x - cx) / (rx_ + folga)) ** 2 + ((z - cz) / (rz_ + folga)) ** 2 < onda ** 2


def na_agua(x, z, folga=0.0):
    if NASCENTE - folga < x < LAGO[0] and abs(z - rio_z(x)) < RIO + folga + 1.2 * math.sin(x / 17):
        return True
    return no_lago(x, z, folga)


# ---- estradas: listas de pontos
ESTRADAS = [
    ([(0, 22), (0, 60), (0, 99)], 11),
    ([(0, 125), (3, 160), (-2, 210), (4, 262), (0, 330)], 10),
    ([(34, -5), (70, -4), (120, -3), (180, -8), (250, -4), (330, -7)], 10),
    ([(-34, -5), (-80, -4), (-130, -14), (-190, -48), (-250, -74), (-330, -99)], 10),
    ([(-30, -4), (-58, -3)], 7),
    ([(30, -46), (44, -58), (46, -66)], 6),
    ([(-30, -46), (-44, -57), (-48, -63)], 6),
    ([(98, -5), (99, -14)], 6),
    ([(80, -4), (80, -44), (100, -46), (104, -47)], 6),
    ([(80, -44), (80, -84), (98, -100), (112, -112), (116, -119)], 6),
    ([(-92, -6), (-98, -14), (-101, -22)], 5),
    ([(-78, -3), (-84, 16), (-90, 30)], 6),
    ([(140, -4), (152, 30), (168, 62), (172, 78)], 6),
    ([(-1, 170), (-40, 172), (-86, 170), (-108, 172)], 5),
    ([(-170, -36), (-166, -66), (-160, -92)], 5),
]


def dist_estrada(x, z, so=None):
    d = 1e9
    for pts, larg in (ESTRADAS if so is None else so):
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            dx, dz = x1 - x0, z1 - z0
            t = max(0, min(1, ((x - x0) * dx + (z - z0) * dz) / (dx * dx + dz * dz)))
            d = min(d, math.hypot(x - x0 - dx * t, z - z0 - dz * t) - larg / 2)
    return d


def suave(a, b, v):
    t = max(0, min(1, (v - a) / (b - a)))
    return t * t * (3 - 2 * t)


def ruido(x, z):
    return (math.sin(x * 0.021 + 1.3) * math.cos(z * 0.024 - 0.4) + 0.6 * math.sin(x * 0.047 + z * 0.031) + 0.4 * math.cos(x * 0.06 - z * 0.052 + 2)) / 2


def altura(x, z):
    """Altura do chao em studs: 0 na planicie, colinas em volta, o morro do moinho e o da ruina."""
    if na_agua(x, z, 5):
        return 0
    r = math.hypot(x, z) ** 1.0
    quad = max(abs(x), abs(z))
    r = 0.6 * r + 0.4 * quad * 1.08
    anel = suave(212, 262, r) * (1 - suave(276, 308, r))
    h = anel * (13 + 8 * ruido(x, z))
    # as estradas atravessam as colinas por baixo
    h *= suave(9, 44, dist_estrada(x, z, ESTRADAS[1:4]))
    # perto da agua o chao desce
    if x > NASCENTE + 12:
        h *= suave(8, 34, abs(z - rio_z(x))) if x < LAGO[0] else 1
    cx, cz, a, b = LAGO
    h *= suave(1.15, 1.7, math.hypot((x - cx) / a, (z - cz) / b))
    if x < NASCENTE - 8:  # a serra de onde o riacho cai
        h = max(h, 25 - 0.85 * max(0, math.hypot(x + 286, (z - rio_z(NASCENTE)) / 1.5) - 9))
    # so 0, 2, 4...: cada degrau da para pular
    h = 2 * round(h / 2)
    d = math.hypot(x - MORRO[0], z - MORRO[1])
    if d < 48:
        h = max(h, min(8, round((46 - d) / 4.2)))
        if 104 < x < 132 and -128 < z < -116:  # terreiro na frente do moinho, onde o Moleiro trabalha
            h = 8
    d = math.hypot(x - RUINA[0], z - RUINA[1])
    if d < 48:
        h = max(h, min(6, round((44 - d) / 4.4)))
    return max(0, int(h))


def juntar(m):
    """Cobre as celulas verdadeiras com o menor numero de retangulos que der: (i0, j0, i1, j1)."""
    m = m.copy()
    saida = []
    for j in range(m.shape[1]):
        i = 0
        while i < m.shape[0]:
            if not m[i, j]:
                i += 1
                continue
            a = i
            while i < m.shape[0] and m[i, j]:
                i += 1
            b = j + 1
            while b < m.shape[1] and m[a:i, b].all():
                b += 1
            m[a:i, j:b] = False
            saida.append((a, j, i, b))
    return saida


@functools.lru_cache
def grade():
    agua, alt = np.zeros((N, N), bool), np.zeros((N, N), int)
    for i in range(N):
        for j in range(N):
            x, z = -M + CEL * (i + 0.5), -M + CEL * (j + 0.5)
            agua[i, j] = na_agua(x, z)
            # as colinas de longe em blocos de 8, os dois morros em blocos de 4
            perto_morro = min(math.hypot(x - MORRO[0], z - MORRO[1]), math.hypot(x - RUINA[0], z - RUINA[1])) < 52
            alt[i, j] = altura(x, z) if perto_morro else altura(-M + 8 * (i // 2) + 4, -M + 8 * (j // 2) + 4)
    alt[agua] = 0
    return agua, alt


def molhado(x, z, raio=0.0):
    """Quanto da volta de (x, z) cai em celula de agua, de 0 a 1. A margem de verdade e a das celulas de 4, nao a curva do na_agua."""
    agua = grade()[0]
    pts = [(x, z)] + [(x + raio * math.cos(k * math.pi / 4), z + raio * math.sin(k * math.pi / 4)) for k in range(8)]
    return sum(bool(agua[int((p + M) // CEL), int((q + M) // CEL)]) for p, q in pts) / len(pts)


def chao(agua, alt):
    o = Obra("Chao", semente=201, grupo="Planicie")

    def ret(q, y, h, cor, mat, **op):
        a, b, c, d = q
        o.b((c - a) * CEL, h, (d - b) * CEL, -M + CEL * (a + c) / 2, y, -M + CEL * (b + d) / 2, cor, mat, **op)
    for q in juntar(~agua):
        ret(q, -1.2, 1.2, GRAMAS[0], GRAMA, sombra=False)
    # barranco de terra em volta da agua e o leito
    perto = np.zeros_like(agua)
    for di in (-1, 0, 1):
        for dj in (-1, 0, 1):
            perto |= np.roll(np.roll(agua, di, 0), dj, 1)
    for q in juntar(perto & ~agua):
        ret(q, -5.2, 4.0, C["terraEscura"], TERRA, sombra=False)
    for q in juntar(agua):
        ret(q, -5.2, 1.6, "A08C66", "Sand", sombra=False)
    # a agua e uma chapa so, que passa por baixo da grama: varias lado a lado mostrariam as emendas
    o.b(524, 2.3, 84, -4, -3.55, 111, C["agua"], LISO, colide=False, transp=0.36, sombra=False, agua=True)
    # fora da area: a mesma grama ate o horizonte
    F = 1024
    for x0, x1, z0, z1 in ((-F, F, -F, -M), (-F, F, M, F), (-F, -M, -M, M), (M, F, -M, M)):
        o.b(x1 - x0, 1.2, z1 - z0, (x0 + x1) / 2, -1.2, (z0 + z1) / 2, GRAMAS[0], GRAMA, sombra=False)
    c = Obra("Colinas", semente=202, grupo="Planicie")
    o2, o = o, c
    y = 0
    niveis = sorted(set(alt.ravel()) - {0})
    for k, n in enumerate(niveis):
        for q in juntar(alt >= n):
            a, b, cc, d = q
            c.b((cc - a) * CEL, n - y, (d - b) * CEL, -M + CEL * (a + cc) / 2, y, -M + CEL * (b + d) / 2,
                GRAMAS[k % 2], GRAMA, sombra=False)
        y = n
    return [o2, c]


class Terreno:
    def __init__(self, agua, alt):
        self.agua, self.alt = agua, alt

    def y(self, x, z):
        i, j = int((x + M) // CEL), int((z + M) // CEL)
        return float(self.alt[i, j]) if 0 <= i < N and 0 <= j < N else 0.0

    def plano(self, x, z, r):
        """O chao tem uma altura so em volta de r?"""
        a = self.y(x, z)
        return all(self.y(x + r * math.cos(t), z + r * math.sin(t)) == a for t in np.linspace(0, 6.28, 9))


def caminhos(T):
    o = Obra("Caminhos", semente=211, grupo="Planicie")
    k = 0
    for pts, larg in ESTRADAS:
        for (x0, z0), (x1, z1) in zip(pts, pts[1:]):
            L = math.hypot(x1 - x0, z1 - z0)
            ang = math.degrees(math.atan2(x1 - x0, z1 - z0))
            n = max(1, round(L / 7))
            for i in range(n):
                f = (i + 0.5) / n
                x, z = x0 + (x1 - x0) * f, z0 + (z1 - z0) * f
                if na_agua(x, z, 2):
                    continue
                y = T.y(x, z)
                w = larg * o.u(0.86, 1.1)
                k += 1
                comp = L / n + o.u(1.2, 3)
                if not T.plano(x, z, larg / 2 + 1):  # na subida: pedras chatas em cada degrau
                    w, comp = 3.4, 2.6
                o.d(w, 0.1, comp, x + o.u(-0.4, 0.4), y - 0.05 + 0.02 * (k % 5), z, C["caminho"], TERRA, a=ang + o.u(-7, 7), sombra=False)
                for l in (-1, 1):  # pedrinhas na beira
                    if o.r.random() < 0.55:
                        a = math.radians(ang)
                        s = larg / 2 + o.u(-0.3, 0.6)
                        px, pz = x + l * s * math.cos(a), z - l * s * math.sin(a)
                        e = o.u(0.5, 1.2)
                        o.d(e, 0.4, e * 0.8, px, T.y(px, pz) - 0.12, pz, C["pedra"], SLA, a=o.u(0, 90), sombra=False)
    return o


# ---- areas ocupadas: (x0, x1, z0, z1)
OCUPADO = [
    (-40, 40, -54, 28), (-26, 31, -90, -40), (38, 74, -56, -12), (-90, -36, -48, -18), (-68, -36, 2, 32), (36, 84, 4, 34),
    (-38, -9, 36, 66), (9, 44, 36, 70), (28, 62, -96, -62), (-64, -32, -92, -60), (-118, -86, -50, -20),
    (84, 124, -42, -12), (80, 124, -84, -44), (122, 164, -100, -12), (100, 136, -152, -112), (-150, -76, 18, 82),
    (-64, 64, 70, 90), (-142, -114, 160, 192), (-178, -142, -126, -90), (-14, 14, 94, 130), (160, 184, 62, 100), (-30, 0, -152, -122), (-300, -250, 88, 136),
]


def livre(x, z, folga=0.0, estrada=2.0):
    if any(a - folga < x < b + folga and c - folga < z < d + folga for a, b, c, d in OCUPADO):
        return False
    return dist_estrada(x, z) > estrada + folga and not na_agua(x, z, 2 + folga) and not molhado(x, z, 1.5 + folga)


def mata(T):
    """Arvores, pedras, arbustos, flores e capim."""
    rng = random.Random(77)
    arv = [Obra(f"Arvores{i}", semente=221 + i, grupo="Natureza") for i in range(4)]
    mato = [Obra(f"Mato{i}", semente=231 + i, grupo="Natureza") for i in range(4)]
    postas = []

    def quad(x, z):
        return (x > 0) + 2 * (z > 0)

    def por(tentativas, limite, aceita, dist, faz):
        n = 0
        for _ in range(tentativas):
            if n >= limite:
                break
            x, z = rng.uniform(-300, 300), rng.uniform(-300, 300)
            if not aceita(x, z) or any((x - p) ** 2 + (z - q) ** 2 < (dist + e) ** 2 / 2 for p, q, e in postas):
                continue
            postas.append((x, z, dist))
            faz(x, z, T.y(x, z))
            n += 1
        return n

    def r(x, z):
        return math.hypot(x, z)

    def longe(x, z):
        return livre(x, z, 5, 4) and T.plano(x, z, 1.6)
    # pinhal nas colinas, fechado no norte e no oeste
    por(9000, 105, lambda x, z: 196 < r(x, z) < 296 and (z < 40 or x < -40) and longe(x, z) and ruido(x * 1.7, z * 1.7) > -0.35, 13,
        lambda x, z, y: arv[quad(x, z)].pinheiro(x, z, rng.uniform(1.0, 1.75), y))
    # carvalhos e betulas pela planicie e nas colinas do sul e leste
    por(9000, 44, lambda x, z: 95 < r(x, z) < 292 and longe(x, z) and (z > -60 or x > 0), 26,
        lambda x, z, y: arv[quad(x, z)].carvalho(x, z, rng.uniform(0.95, 1.45), y))
    por(9000, 30, lambda x, z: 80 < r(x, z) < 285 and longe(x, z), 20,
        lambda x, z, y: arv[quad(x, z)].betula(x, z, rng.uniform(0.9, 1.25), y))
    por(4000, 8, lambda x, z: r(x, z) < 100 and longe(x, z), 22,
        lambda x, z, y: arv[quad(x, z)].carvalho(x, z, rng.uniform(0.8, 1.0), y))
    por(4000, 46, lambda x, z: r(x, z) > 70 and livre(x, z, 2, 2) and T.plano(x, z, 2), 12,
        lambda x, z, y: mato[quad(x, z)].rocha(x, z, rng.uniform(0.6, 1.7), y))
    por(6000, 80, lambda x, z: livre(x, z, 1.5, 1.5) and T.plano(x, z, 1.5) and r(x, z) < 270, 9,
        lambda x, z, y: mato[quad(x, z)].arbusto(x, z, rng.uniform(0.8, 1.4), y, rng.choice([None, None, ["E8C04A"], ["F2EDE0"], ["C98BC0"]])))
    por(6000, 34, lambda x, z: livre(x, z, 1.5, 1) and r(x, z) < 230 and T.plano(x, z, 3), 11,
        lambda x, z, y: mato[quad(x, z)].flores(x, z, 9, 3.2, rng.choice([["E8C04A", "F0D26A"], ["F2EDE0"], ["D9534F", "E8C04A"], ["8E7CC3", "C9B6E0"]]), y))
    por(9000, 330, lambda x, z: livre(x, z, 0.5, 0.4) and r(x, z) < 250, 4,
        lambda x, z, y: mato[quad(x, z)].capim(x, z, y))
    # manchas de grama de outro tom
    m = Obra("Manchas", semente=241, grupo="Natureza")
    for i in range(170):
        x, z = rng.uniform(-240, 240), rng.uniform(-240, 240)
        w, d = rng.uniform(7, 20), rng.uniform(7, 20)
        raio = math.hypot(w, d) / 2
        if any(a - raio < x < b + raio and c - raio < z < e + raio for a, b, c, e in OCUPADO[:1]) or na_agua(x, z, raio + 1) or not T.plano(x, z, raio):
            continue
        m.d(w, 0.06, d, x, T.y(x, z) - 0.05 + 0.006 * (i % 7) + 0.008, z, GRAMAS[1:], GRAMA, a=rng.uniform(0, 90), sombra=False)
    return arv + mato + [m]


def cachoeira():
    """O riacho nasce numa parede de pedra, no oeste."""
    o = Obra("Cachoeira", semente=251, grupo="Arredores")
    pedra = ["7C7974", "8A867F", "6D6A66", "95918A"]
    x0, z0 = NASCENTE + 3.4, rio_z(NASCENTE)
    for i in range(7):
        for j in range(-3, 4):
            if abs(j) <= 1 and i < 6:
                continue
            h = 5.0
            alto = 26 - abs(j) * 4 - o.u(0, 3)
            y = -4 + i * 4.4
            if y > alto:
                continue
            o.c(o.u(9, 13), h, o.u(8.2, 9.6), x0 - 5 + o.u(-1.5, 1.5) + abs(j) * 1.2 - i * 0.5, y + h / 2, z0 + j * 7.6, pedra, SLA, a=o.u(-9, 9), g=o.u(-4, 4))
    for i in range(6):  # fundo atras da agua
        o.b(8, 4.5, 22, x0 - 8 - i * 0.5, -4 + i * 4.3, z0, pedra, SLA)
    o.b(12, 1.4, 11, x0 - 9, 21.6, z0, "A08C66", "Sand")
    o.d(13, 0.9, 10.6, x0 - 8, 23, z0, C["agua"], transp=0.3, sombra=False)
    for i, (w, dz) in enumerate(((3.4, -3.6), (3.8, 0), (3.2, 3.6))):  # veu de agua
        o.d(1.0, 25.0 - i * 0.2, w, x0 - 1.4 + 0.3 * (i % 2), -1.2, z0 + dz, ["7FC0DA", "9AD0E4", "86C6DE"][i], transp=0.25, sombra=False)
        o.d(1.3, 23, 0.5, x0 - 1.4, -1, z0 + dz + 0.6, C["espuma"], transp=0.3, sombra=False)
    for i in range(14):
        o.dc(o.u(1, 2.2), o.u(0.6, 1.3), o.u(1, 2.2), x0 + o.u(-1, 2.6), -1.1, z0 + o.u(-5.4, 5.4), C["espuma"], a=o.u(0, 90), transp=0.15, sombra=False)
    for px, pz, e in ((5, -8.5, 1.3), (7, 9, 1.1), (12, -8, 0.8), (3, 11, 1.5)):
        o.rocha(x0 + px, z0 + pz, e)
    return o


def beira():
    """Pedras, juncos e vitorias-regias do riacho e do lago, e o pier com o barco."""
    o = Obra("BeiraDaAgua", semente=261, grupo="Arredores")
    for _ in range(70):
        x = o.u(NASCENTE + 14, 160)
        if abs(x) < 16:
            continue
        l = o.r.choice((-1, 1))
        z = rio_z(x) + l * (RIO + o.u(0.4, 2.6))
        e = o.u(0.5, 1.25)
        topo, fundo = 0.1 + 0.85 * e, 0.1 - 0.85 * e
        if molhado(x, z, 1.5 * e):  # na beirada ou dentro da agua: vai ate o leito, para nao ficar pendurada
            fundo = LEITO - 0.3
        o.c(2.4 * e, topo - fundo, 2 * e, x, (topo + fundo) / 2, z, ["8B8886", "7E7B7C", "9A958E"], SLA, a=o.u(0, 90), g=o.u(-14, 14) if fundo > LEITO else o.u(-3, 3), sombra=False)

    def junco(x, z):
        """Moita de taboa: nasce no leito, sai da agua e so as mais altas tem a espiga."""
        for k in range(6):
            t, raio = k * 1.05 + o.u(-0.3, 0.3), o.u(0.25, 0.85)
            alto = AGUA - LEITO + (o.u(2.3, 3.3) if k < 3 else o.u(0.9, 1.9))
            with o.em(x + raio * math.cos(t), LEITO - 0.2, z + raio * math.sin(t), b=o.u(-4, 4), c=o.u(-4, 4)):
                o.d(0.2, alto, 0.2, 0, 0, 0, ["5C8A3C", "6B9A48"], LISO, sombra=False)
                if k < 2:
                    o.d(0.42, 1.0, 0.42, 0, alto - 1.35, 0, "6B4327", PANO, sombra=False)

    def ate_a_margem(x, z, dx, dz):
        """Anda do meio da agua para a margem e para onde a moita ainda cabe inteira na agua."""
        ultimo = None
        for _ in range(200):
            if molhado(x, z, 1.35) < 1:
                break
            ultimo = x, z
            x, z = x + dx * 0.25, z + dz * 0.25
        return ultimo
    moitas = []
    for _ in range(26):
        x = o.u(-230, 150)
        if abs(x) >= 16:
            moitas.append(ate_a_margem(x, rio_z(x), 0, o.r.choice((-1, 1))))
    cx, cz, a, b = LAGO
    for i in range(16):
        t = i * 0.39 + 0.2
        if not 3.2 < t % 6.283 < 4.6:
            moitas.append(ate_a_margem(cx, cz, math.cos(t), math.sin(t)))
    feitas = []
    for m in moitas:
        if m and all(math.hypot(m[0] - p, m[1] - q) > 3.5 for p, q in feitas):
            feitas.append(m)
            junco(*m)
    folhas = []
    for _ in range(40):
        t, d = o.u(0, 6.28), o.u(0.35, 0.8)
        x, z = cx + a * d * math.cos(t), cz + b * d * math.sin(t)
        # longe da margem, do pier e do barco, das moitas e umas das outras
        if len(folhas) == 15 or x < 199 and z < 114 or molhado(x, z, 2) < 1 or any(math.hypot(x - p, z - q) < 3.2 for p, q in feitas + folhas):
            continue
        folhas.append((x, z))
        o.d(o.u(1.4, 2.2), 0.12, o.u(1.4, 2.2), x, AGUA - 0.02, z, ["4F8A45", "5E9A50"], LISO, a=o.u(0, 90), sombra=False)
        if o.r.random() < 0.4:
            o.d(0.6, 0.45, 0.6, x, AGUA + 0.08, z, ["F0C6D6", "F6EDF0"], LISO, a=45, sombra=False)
    # pier
    with o.em(174, 0, 77, a=20):
        for i in range(17):
            o.b(6, 0.35, 1.52, o.u(-0.12, 0.12), 0.25, i * 1.6, C["tabua"], MAD)
        for i in range(5):
            for l in (-1, 1):
                o.b(0.7, 7 if i else 5, 0.7, l * 2.7, -5, 1 + i * 6, C["viga"], MAD)
        for l in (-1, 1):
            o.b(0.5, 0.5, 26, l * 2.2, -0.26, 12.6, C["viga"], MAD)
        o.poste_luz(-2.4, 25, 0, 0.6, (0.7, 18))
        o.barril(1.8, 0.6, 3.4)
        o.caixote(1.0, 0.6, 4.4 + 5.6, 2, 12)
        o.d(3.0, 0.1, 2.4, 1.2, 0.62, 16, "B59A6A", PANO, a=20, sombra=False)  # rede
    with o.em(191, AGUA - 0.2, 96, a=70):  # barco: o fundo por dentro fica acima da agua, senao ela aparece no meio dele
        o.b(4, 0.4, 9, 0, 0, 0, C["movel"], MAD)
        for w, zz, d in ((3.5, 4.8, 0.7), (2.4, 5.5, 0.8), (1.2, 6.25, 0.8)):  # fundo da proa
            o.b(w, 0.4, d, 0, 0, zz, C["movel"], MAD)
        for l in (-1, 1):
            o.b(0.35, 1.7, 9, l * 2.1, 0.1, 0, C["movelClaro"], MAD, g=-l * 8)
            o.c(0.35, 1.7, 3.6, l * 1.15, 1.0, 5.8, C["movelClaro"], MAD, a=-l * 37)
        o.b(4.2, 1.7, 0.35, 0, 0.1, -4.5, C["movelClaro"], MAD)
        for zz in (-2, 1.6):
            o.b(3.9, 0.3, 1.1, 0, 1.0, zz, C["movelClaro"], MAD)
        with o.em(1.75, 1.88, -0.6, a=5):  # remo deitado na borda
            o.dc(0.25, 0.25, 7.5, 0, 0, 0, C["vigaClara"], MAD)
            o.dc(0.9, 0.16, 2, 0, 0, 4.3, C["vigaClara"], MAD)
    return o


def plantacao():
    """Trigal, horta com espantalho e as cercas da fazenda."""
    o = Obra("Plantacao", semente=271)
    for x0, z0, w, d in ((126, -52, 34, 34), (126, -96, 34, 34)):
        o.d(w, 0.16, d, x0 + w / 2, -0.02, z0 + d / 2, C["terra"], TERRA, sombra=False)
        n = round(w / 2.6)
        for i in range(n):
            x = x0 + 1.4 + i * (w - 2.8) / (n - 1)
            z = z0 + 0.8
            while z < z0 + d - 1:
                c = min(o.u(3.4, 6), z0 + d - 0.6 - z)
                if c < 0.8:
                    break
                h = o.u(2.3, 3.0)
                o.d(1.2, h, c - 0.12, x + o.u(-0.14, 0.14), 0, z + c / 2, ["C9A24A", "BF9742", "D3AE58"], GRAMA)
                o.d(0.8, 0.6, c - 0.5, x + o.u(-0.14, 0.14), h - 0.05, z + c / 2, ["E0BF6A", "D8B45C"], GRAMA, sombra=False)
                z += c
    o.cerca([(123, -14), (164, -14), (164, -99), (123, -99), (123, -60)])
    o.cerca([(123, -46), (123, -14)])
    with o.em(143, 0, -56.6, a=200):  # espantalho
        o.b(0.5, 7, 0.5, 0, 0, 0, C["viga"], MAD)
        o.d(5, 0.4, 0.4, 0, 4.9, 0, C["viga"], MAD)
        o.d(2, 2.4, 1.1, 0, 3.4, 0, C["azul"], PANO)
        o.d(4.2, 0.9, 0.9, 0, 4.7, 0, C["azul"], PANO)
        o.d(1.4, 1.4, 1.4, 0, 6.0, 0, "D1B15E", PANO)
        o.d(2.6, 0.3, 2.6, 0, 7.2, 0, "8A6A3A", PANO)
        o.d(1.3, 0.9, 1.3, 0, 7.5, 0, "8A6A3A", PANO)
        for l in (-1, 1):
            o.d(0.25, 0.3, 0.1, l * 0.32, 6.8, 0.7, "2A1D14", sombra=False)
            o.d(0.6, 0.5, 0.6, l * 2.4, 4.5, 0, C["palha"], GRAMA, sombra=False)
    # hortas: atras da casa do leste e ao lado da casa do sul

    def horta(x0, z0, w, d, tipos):
        k = round(w / 3)
        for i in range(k):
            x = x0 + 1.5 + i * (w - 3) / max(1, k - 1)
            o.d(1.9, 0.45, d - 1.4, x, -0.05, z0 + d / 2, C["terra"], TERRA, sombra=False)
            tipo = tipos[i % len(tipos)]
            n = int((d - 2) / 2)
            for j in range(n):
                z = z0 + 1.7 + j * (d - 3.4) / max(1, n - 1)
                if tipo == "repolho":
                    o.d(1.2, 0.8, 1.2, x, 0.35, z, ["7FB05A", "8DBD66"], LISO, a=o.u(0, 90))
                    o.d(0.8, 0.95, 0.8, x, 0.4, z, "A9D080", LISO, a=o.u(0, 90), sombra=False)
                elif tipo == "abobora":
                    o.d(1.3, 0.95, 1.3, x, 0.35, z, ["D9762E", "CB6A26"], LISO, a=o.u(0, 90))
                    o.d(0.25, 0.35, 0.25, x, 1.25, z, "5C7A3A", LISO, sombra=False)
                else:
                    for q in (-0.35, 0.35):
                        o.dc(0.22, 1.2, 0.22, x + q, 0.9, z, "5E9A44", LISO, g=-q * 50, sombra=False)
                    o.d(0.5, 0.4, 0.5, x, 0.3, z, "D9762E", LISO, sombra=False)
    horta(66, 8, 15, 20, ["repolho", "cenoura", "abobora"])
    o.cerca([(65, 6), (82, 6), (82, 30), (65, 30)], 2.8, 4.5)
    horta(-36.5, 66.5, 24, 9, ["cenoura", "repolho"])
    horta(112.6, -36, 9.4, 18, ["abobora", "repolho"])
    # varal da casa do sudeste
    with o.em(40, 0, 67.6):
        for l in (-1, 1):
            o.b(0.5, 6.5, 0.5, l * 6, 0, 0, C["viga"], MAD)
        o.d(12, 0.12, 0.12, 0, 6.1, 0, "C9B68A", PANO, sombra=False)
        for i, (w, h, cor) in enumerate(((2.2, 2.6, C["creme"]), (1.6, 3.2, C["azulClaro"]), (2.6, 2.4, "B5563F"), (1.4, 2.9, C["creme"]))):
            o.d(w, h, 0.12, -4.2 + i * 2.8, 6.15 - h, 0, cor, PANO)
    return o


def treino():
    """Clareira cercada onde ficam os bonecos e o Espadachim."""
    o = Obra("CampoDeTreino", semente=281)
    x0, x1, z0, z1 = -146, -80, 24, 78
    o.d(56, 0.08, 44, (x0 + x1) / 2, 0, (z0 + z1) / 2, "C8A672", TERRA, sombra=False)
    for i in range(16):
        o.d(o.u(6, 14), 0.1, o.u(6, 12), (x0 + x1) / 2 + o.u(-22, 22), 0.004 * i, (z0 + z1) / 2 + o.u(-15, 15), ["D4B27E", "BE9C68", "CDAB78"], TERRA, a=o.u(0, 90), sombra=False)
    o.cerca([(-94, z0), (x0, z0), (x0, z1), (x1, z1), (x1, 44), (x1, 34)])
    with o.em(-88, 0, 72.6, a=180):  # suporte com espadas de madeira
        for l in (-1, 1):
            o.b(0.5, 4, 0.7, l * 3, 0, 0, C["viga"], MAD)
        o.b(6.4, 0.35, 0.5, 0, 3.4, 0, C["viga"], MAD)
        o.b(6.4, 0.35, 0.6, 0, 0.9, 0, C["viga"], MAD)
        for i in range(4):
            o.dc(0.35, 3.6, 0.2, -2 + i * 1.3, 2.6, 0.42, C["movelClaro"], MAD, b=-7, sombra=False)
            o.dc(1.0, 0.25, 0.3, -2 + i * 1.3, 3.75, 0.3, C["movel"], MAD, b=-7, sombra=False)
    o.banco(-98, 0, 74.6, 6, 180)
    o.banco(-106, 0, 74.6, 6, 180)
    with o.em(-142, 0, 30, a=45):  # alvo de arco
        o.b(0.5, 6, 0.5, -1.5, 0, -0.5, C["viga"], MAD, b=10)
        o.b(0.5, 6, 0.5, 1.5, 0, -0.5, C["viga"], MAD, b=10)
        for w, d, cor in ((4.4, 0.8, C["palha"][0]), (3.2, 0.96, C["creme"]), (2.1, 1.1, C["vermelho"]), (0.9, 1.24, C["ouro"])):
            o.dc(w, w, d, 0, 4, 0, cor, PANO, g=22.5)
    for px, pz in ((x0, z0), (x0, z1), (x1, z1)):
        with o.em(px, 0, pz):
            o.b(0.7, 9, 0.7, 0, 0, 0, C["viga"], MAD)
            o.d(0.12, 3.4, 2.2, 0, 5.2, 1.3, C["azul"], PANO)
            o.dc(0.24, 0.9, 0.9, 0, 7.1, 1.3, C["ouro"], b=45, sombra=False)
    for px, pz, e in ((-90, 82, 0.8), (-141, 82, 1)):
        o.rocha(px, pz, e)
    return o


def carvalho_velho():
    """A arvore grande ao norte, com um balanco."""
    o = Obra("CarvalhoVelho", semente=291, grupo="Arredores")
    x, z = -15, -138
    with o.em(x, 0, z):
        o.b(4.2, 15, 4.2, 0, -0.5, 0, "5F4129", MAD)
        o.b(4.8, 5, 3.4, 0, -0.5, 0, "6B4A2F", MAD, a=45)
        for a in (10, 80, 150, 225, 300):
            with o.em(a=a):
                o.b(1.8, 1.8, 4.4, 0, -0.5, 2.8, "5F4129", MAD, b=14)
        for a, h, c, g in ((0, 12, 13, 66), (100, 13, 10, 50), (200, 12.5, 11, 55), (290, 14, 9, 40)):
            with o.em(0, h, 0, a=a):
                r = math.radians(g)
                o.c(1.6, c, 1.6, c / 2 * math.sin(r), c / 2 * math.cos(r), 0, "5F4129", MAD, g=-g)
        cores = ["678A2E", "749836", "5B7D28", "82A440"]
        for i in range(13):
            a = i * 2.4
            d = 3 + 9 * math.sqrt(i / 13)
            t = o.u(7, 10)
            o.dc(t, t * 0.72, t, d * math.cos(a), 22 - d * 0.35 + o.u(-1.5, 2), d * math.sin(a), cores, GRAMA, a=o.u(0, 90))
        o.dc(12, 7, 12, 0, 26, 0, cores, GRAMA, a=25)
        # balanco no galho da direita
        for l in (-1, 1):
            o.d(0.14, 13.2, 0.14, 9.2 + l * 1.3, 2.3, 0, "C9B68A", PANO, sombra=False)
        o.b(3.2, 0.3, 1.3, 9.2, 2.1, 0, C["movelClaro"], MAD)
        o.d(3.6, 0.7, 0.7, 9.2, 15.2, 0, "5F4129", MAD)
        o.banco(-6, 0, 7, 5, -30, True)
        o.flores(3, 9, 12, 5, ["F2EDE0", "E8C04A", "C9B6E0"])
    return o
