"""As construcoes da vila. Cada funcao devolve uma Obra com a frente em +Z."""
import math

from base import C, GRAMA, LISO, MAD, NEON, PANO, PARALELO, REBOCO, SLA, TABUA, TERRA, Obra

FLORES = ["D9534F", "E8C04A", "F2EDE0"]


def contorno(W, D):
    """As quatro paredes: frente, direita, fundo e esquerda, sem se cruzarem nos cantos."""
    w, d = W / 2, D / 2
    return dict(frente=(-w, d, w, d), direita=(w, d, w, -d), fundo=(w, -d, -w, -d), esquerda=(-w, -d, -w, d))


def corpo(o, W, D, h, vaos, reboco, viga, base=2.6, t=1.0, piso=0.7, pedra=None, passo=5.0, cruz=True):
    """Casa de enxaimel: alicerce e barra de pedra, reboco e madeira. W x D sao os eixos das paredes.
    vaos[lado] = [(centro, y, largura, altura, 'porta' ou 'janela', opcoes)], centro medido do meio da parede."""
    pedra = pedra or C["pedra"]
    o.b(W + 2.6, 0.9, D + 2.6, 0, -0.5, 0, pedra[2], SLA)
    n = round(D / 1.9)
    for i in range(n):  # assoalho
        dz = (D - t) / n
        o.b(W - t, piso - 0.4 + 0.012 * (i % 2), dz - 0.05, 0, 0.4, -(D - t) / 2 + dz * (i + 0.5), C["tabua"], MAD, sombra=False)
    for lado, (x0, z0, x1, z1) in contorno(W, D).items():
        m, L = o.muro_em(x0, z0, x1, z1)
        lista = [(L / 2 + v[0], v[1], v[2], v[3]) for v in vaos.get(lado, [])]
        ponta = t / 2 if lado in ("frente", "fundo") else -t / 2
        with m:
            # frente e fundo cobrem os cantos; os lados entram entre eles
            with o.em(-ponta):
                vv = [(c + ponta, y, w, a) for c, y, w, a in lista]
                LL = L + 2 * ponta
                o.cheio(LL, 0.4, base - 0.4, t + 0.5, vv, pedra[0], SLA)
                o.cheio(LL, base, h - base, t, vv, reboco, REBOCO)
                o.pedras_soltas(LL, 0.4, base - 0.4, t + 0.5, vv, pedra, int(L / 2.6))
            o.enxaimel(L, base, h - base, t, lista, viga, passo, cruz=cruz)
            for v, (c, y, w, a) in zip(vaos.get(lado, []), lista):
                op = v[5] if len(v) > 5 else {}
                if v[4] == "porta":
                    o.porta(c, w, y + a, t + 0.5, viga, y=piso, **op)
                elif v[4] == "janela":
                    o.janela(c, y, w, a, t, viga, **op)
    for i in (-1, 1):
        for j in (-1, 1):
            o.b(1.7, h - 0.1, 1.7, i * W / 2, 0.4, j * D / 2, o.tom(viga), MAD)


def forro(o, W, D, y, viga, t=1.0, alturas=0.35):
    """Forro de tabuas com vigas aparentes por baixo."""
    n = round(W / 3)
    for i in range(n):
        w = (W - t) / n
        o.b(w, alturas, D - t, -(W - t) / 2 + w * (i + 0.5), y, 0, C["tabua"], MAD, sombra=False)
    k = max(2, round(W / 6))
    for i in range(k):
        o.d(0.8, 0.8, D - t - 0.1, -W / 2 + W * (i + 1) / (k + 1), y - 0.8, 0, viga, MAD, sombra=False)


def degraus(o, x, z, w=5.4, n=1):
    for i in range(n):
        o.b(w + 0.8 * (n - i), 0.4 - 0.02 * i, 1.6, x, -0.02 + 0.38 * i, z + 1.5 * (n - 1 - i), C["pedraClara"], SLA)


def casa(nome, x, z, giro, W=22, D=18, h=10.5, reboco="D8C7A3", viga=None, telha="telha", ang=43, folhas="4F6B4A",
         chamine="direita", semente=1, cama="8E2B2B", porta_x=-3.0, cor_porta=None, horta=False, varanda=False, flor=FLORES, cumeeira=None):
    o = Obra(nome, x, 0, z, giro, semente)
    viga = viga or C["viga"]
    jan = dict(folhas=folhas, flores=flor)
    vaos = dict(
        frente=[(porta_x, 0.7, 4.8, 7.6, "porta", dict(folha=cor_porta, abre=-1)), (5.2, 4.2, 3.8, 3.8, "janela", jan)],
        fundo=[(-4.4, 4.2, 3.4, 3.6, "janela", dict(folhas=folhas)), (5.2, 4.2, 3.4, 3.6, "janela", dict(folhas=folhas))],
    )
    lado_livre = "esquerda" if chamine == "direita" else "direita"
    vaos[lado_livre] = [(0, 4.2, 3.6, 3.8, "janela", jan)]
    if porta_x < -6 or W >= 26:
        vaos["frente"].append((-W / 2 + 4.0 if porta_x > -4 else 0.2, 4.2, 3.2, 3.8, "janela", jan))
    corpo(o, W, D, h, vaos, reboco, viga)
    forro(o, W, D, h, viga)
    yr = o.telhado(W + 1, D + 1, h, ang, 1.0, telha, cor_viga=viga, fecha=(reboco, REBOCO), cumeeira=cumeeira)
    s = 1 if chamine == "direita" else -1
    # janelinha redonda do sotao, no frontao
    for l in (-1, 1):
        with o.em(l * (W / 2 + 0.5), h + 3.2, 0, a=l * 90):
            o.dc(2.3, 2.3, 0.7, 0, 0, 0.1, viga, MAD, g=45)
            o.dc(1.5, 1.5, 0.84, 0, 0, 0.1, C["vidro"], LISO, g=45, sombra=False)
    o.chamine(s * (W / 2 + 2.05), -1.5, 0, yr + 2.6, 3.2, 3.6)
    o.b(4.4, 4.4, 5.4, s * (W / 2 + 2.3), 0, -1.5, C["pedra"][1], SLA)
    o.d(4.1, 0.5, 5.8, s * (W / 2 + 2.3), 4.3, -1.5, C["pedraClara"][0], SLA)
    # dentro
    o.lareira(s * (W / 2 - 0.75), -1.5, -s * 90, 0.7, 6.4, 5.6)
    o.tapete(s * 2.5, 0.7, 0.5, 6, 4.4, cama, "D8C08A")
    o.mesa(s * 1.2, 0.7, 4.6 if porta_x * s < 0 else -5.2, 4.6, 2.8)
    zmesa = 4.6 if porta_x * s < 0 else -5.2
    o.banqueta(s * 1.2 + 3.4, 0.7, zmesa)
    o.banqueta(s * 1.2 - 3.4, 0.7, zmesa) if zmesa < 0 else None
    o.vela(s * 1.2, 3.7, zmesa, 0.7)
    o.caneca(s * 1.2 + 1.2, 3.7, zmesa + 0.4)
    o.d(1.1, 0.5, 0.8, s * 1.2 - 1.2, 3.7, zmesa, "C98F4A", LISO, a=20, sombra=False)
    o.cama(-s * (W / 2 - 3.2), 0.7, -D / 2 + 4.85, 0, cama)
    o.estante(-s * 1.0 if s > 0 else 0.6, 0.7, -D / 2 + 0.8, 0, 3.2, 6, "potes") if W < 24 else o.estante(0, 0.7, -D / 2 + 0.8, 0, 4.4, 6.4, "livros")
    o.bau(-s * (W / 2 - 2.3), 0.7, D / 2 - 5.0, s * 90) if lado_livre == "direita" else o.bau(W / 2 * -1 + 1.9, 0.7, 2.2, 90)
    o.luz(0, h - 2, 0, "FFDDB8", 0.43, 22)
    o.lampiao(0, h, 1.5, 0.9)
    # fora
    degraus(o, porta_x, D / 2 + 2.0)
    with o.em(porta_x, 0, D / 2 + 0.75):
        if varanda:
            for l in (-1, 1):
                o.b(0.6, 8.6, 0.6, l * 3.4, 0.1, 4.2, viga, MAD)
                o.dc(0.4, 2.6, 0.4, l * 2.75, 7.9, 4.2, viga, MAD, g=-l * 40, sombra=False)
            o.d(7.6, 0.6, 0.6, 0, 8.7, 4.2, viga, MAD)
            with o.em(0, 11.0, -0.2, b=24):
                o.c(8.8, 0.3, 5.8, 0, 0, 2.75, C["breu"], MAD)
                for i in range(3):
                    for k in range(3):
                        o.dc(2.92, 0.36, 2.2, -2.96 + 2.96 * k, 0.32 + o.u(0, 0.04), 0.95 + i * 1.9, C[telha if telha != "palha" else "tabua"], SLA if telha != "palha" else MAD, b=-5)
        else:
            with o.em(0, 9.3, -0.1, b=26):
                for k in range(4):
                    o.dc(1.75, 0.4, 3.2, -2.7 + 1.8 * k, 0, 1.5, C[telha if telha != "palha" else "tabua"], SLA if telha != "palha" else MAD)
            for l in (-1, 1):
                o.dc(0.4, 0.4, 3.0, l * 3.0, 7.75, 1.05, viga, MAD, b=-48, sombra=False)
        o.d(0.7, 1.7, 0.75, 3.55, 6.15, -0.36, viga, MAD, sombra=False)  # calco: leva o braco ate a parede
        o.lampiao_parede(3.55, 7.4, 0, (0.5, 12))
    return o


def taberna(x, z, giro):
    """Dois andares: salao com bar e lareira embaixo, tres quartos em cima."""
    o = Obra("Taberna", x, 0, z, giro, 11)
    W, D, h1, y2, h2 = 42, 28, 11.0, 11.8, 9.0
    viga, t = "432A1B", 1.2
    o.b(W + 3.4, 0.9, D + 3.4, 0, -0.5, 0, C["pedra"][2], SLA)
    for i in range(14):
        dz = (D - t) / 14
        o.b(W - t, 0.3 + 0.012 * (i % 2), dz - 0.05, 0, 0.4, -(D - t) / 2 + dz * (i + 0.5), C["tabua"], MAD, sombra=False)
    # ---- terreo de pedra
    vaos = dict(
        frente=[(0, 0.7, 7.4, 8.4), (-13.5, 3.8, 5, 4.6), (13.5, 3.8, 5, 4.6)],
        fundo=[(-15, 4.6, 3.4, 3.4), (15.5, 4.6, 3.4, 3.4)],
        esquerda=[(8, 4.4, 3.4, 3.8)], direita=[(9.4, 4.4, 3.4, 3.8), (-9.4, 4.4, 3.4, 3.8)],
    )
    for lado, (x0, z0, x1, z1) in contorno(W, D).items():
        m, L = o.muro_em(x0, z0, x1, z1)
        ponta = t / 2 if lado in ("frente", "fundo") else -t / 2
        with m:
            vv = [(L / 2 + v[0] + ponta, *v[1:]) for v in vaos[lado]]
            with o.em(-ponta):
                o.cheio(L + 2 * ponta, 0.4, h1 - 0.4, t, vv, "8A8378", SLA)
                o.cheio(L + 2 * ponta, 0.4, 1.5, t + 0.7, vv, C["pedra"][0], SLA)
                o.pedras_soltas(L + 2 * ponta, 2.0, h1 - 2.8, t, vv, C["pedra"] + C["pedraClara"][:2], int(L * 0.75))
            for v in vaos[lado]:
                c = L / 2 + v[0]
                if v[1] < 1:
                    o.porta(c, v[2], v[1] + v[3], t + 0.7, viga, "7A4A2A", y=0.7, dupla=True, aberta=True)
                else:
                    o.janela(c, v[1], v[2], v[3], t, viga, folhas="7D2F2A", flores=FLORES if lado == "frente" else False)
            o.d(L - 0.8, 0.8, t + 0.44, L / 2, h1 - 0.8, 0, viga, MAD)
    for i in (-1, 1):
        for j in (-1, 1):
            for k in range(6):
                o.b(2.1 - 0.16 * (k % 2), 1.75, 2.1 - 0.16 * ((k + 1) % 2), i * W / 2, 0.4 + k * 1.75, j * D / 2, C["pedraClara"], SLA)
    # ---- piso de cima, com o vao da escada (x de -12 a 7, z de -13.4 a -8.6)
    D2 = D + 2.6
    zf = D2 / 2 - 0.5
    for x0, x1, z0, z1 in ((-W / 2 + 0.6, W / 2 - 0.6, -8.6, zf), (-W / 2 + 0.6, -12, -zf, -8.6), (7, W / 2 - 0.6, -zf, -8.6), (-12, 7, -zf, -13.4)):
        n = max(1, round((x1 - x0) / 3))
        for i in range(n):
            w = (x1 - x0) / n
            o.b(w, y2 - h1, z1 - z0, x0 + w * (i + 0.5), h1, (z0 + z1) / 2, C["tabua"], MAD, sombra=False)
    for i in range(7):  # vigas do teto, que saem na fachada e seguram o balanco
        xx = -18 + i * 6
        o.d(0.9, 0.9, D2 / 2 + 8.6 - 0.3, xx, h1 - 0.9, (zf + 0.8 - 8.6) / 2, viga, MAD, sombra=False)
        o.dc(0.5, 0.5, 2.2, xx, h1 - 1.5, D / 2 + 1.15, viga, MAD, b=-45, sombra=False)
        o.d(0.9, 0.9, 1.9, xx, h1 - 0.9, -D / 2 - 0.75, viga, MAD, sombra=False)
    # ---- andar de cima de enxaimel
    vaos2 = dict(
        frente=[(c, y2 + 2.8, 4, 4) for c in (-14, 0, 14)], fundo=[(-15.5, y2 + 2.8, 3.4, 3.8), (-2, y2 + 2.8, 3.4, 3.8), (13, y2 + 2.8, 3.4, 3.8)],
        esquerda=[(6, y2 + 2.8, 3.4, 3.8), (-6, y2 + 2.8, 3.4, 3.8)], direita=[(9, y2 + 2.8, 3.4, 3.8), (-9, y2 + 2.8, 3.4, 3.8)],
    )
    for lado, (x0, z0, x1, z1) in contorno(W, D2).items():
        m, L = o.muro_em(x0, z0, x1, z1)
        ponta = 0.5 if lado in ("frente", "fundo") else -0.5
        lista = [(L / 2 + v[0], *v[1:]) for v in vaos2[lado]]
        with m:
            with o.em(-ponta):
                o.cheio(L + 2 * ponta, h1, h2 + 0.8, 1.0, [(c + ponta, *r) for c, *r in lista], "D9C397", REBOCO)
            o.enxaimel(L, h1, h2 + 0.8, 1.0, lista, viga, 3.6 if lado in ("frente", "fundo") else 5)
            for c, y, w, a in lista:
                o.janela(c, y, w, a, 1.0, viga, folhas="7D2F2A", flores=FLORES if lado == "frente" else False)
    for i in (-1, 1):
        for j in (-1, 1):
            o.b(1.5, h2 + 0.7, 1.5, i * W / 2, h1 + 0.05, j * D2 / 2, viga, MAD)
    topo = h1 + h2 + 0.8
    forro(o, W, D2, topo, viga)
    yr = o.telhado(W + 1, D2 + 1, topo, 44, 1.0, "telha", cor_viga=viga, fecha=("D9C397", REBOCO), beiral=2.0, ponta=1.8)
    # ---- mansardas
    tan = math.tan(math.radians(44))
    for cx in (-12, 0, 12):
        zd = D2 / 2 - 2.4
        yb = yr - 0.4 / math.cos(math.radians(44)) - zd * tan
        with o.em(cx, yb - 0.6, zd):
            o.b(5.4, 5.2, 0.7, 0, 0, 0, "D9C397", REBOCO)
            for l in (-1, 1):
                o.b(0.5, 5.1, 6.0, l * 2.55, 0, -3.3, "CDB78A", REBOCO)
                o.d(0.7, 5.2, 0.9, l * 2.6, 0, 0.1, viga, MAD)
            o.d(4.6, 0.5, 0.96, 0, 4.6, 0.1, viga, MAD)
            with o.em(0, 0, 0):
                o.janela(0, 1.6, 2.8, 2.9, 0.7, viga, flores=False)
            with o.em(0, 0, -2.9, a=90):
                o.telhado(6.6, 5.6, 5.0, 40, 0.6, "telha", beiral=0.9, ponta=0.9, cor_viga=viga, caibros=False, fecha=("D9C397", REBOCO), viga_frontao=False)
    o.chamine(W / 2 + 2.3, 1, 0, yr + 3, 4.2, 5)
    o.b(5.4, 7, 7.4, W / 2 + 2.9, 0, 1, C["pedra"][1], SLA)
    o.d(5.2, 0.6, 7.9, W / 2 + 2.9, 6.9, 1, C["pedraClara"][0], SLA)
    # ---- fachada
    degraus(o, 0, D / 2 + 2.4, 8.4)
    o.placa(-7.2, 9.2, D / 2 + 0.6, [(-0.15, -0.15, 1.3, 1.4, "E2A33C"), (-0.15, 0.72, 1.5, 0.42, "FFF6E3"), (0.8, -0.1, 0.3, 0.9, "E2A33C")], 3.8, 3.4, 5.4)
    o.lampiao_parede(5.4, 8.2, D / 2 + 0.6, (0.8, 18))
    o.lampiao_parede(-5.0, 8.2, D / 2 + 0.6, None)
    o.barril(9.4, 0, D / 2 + 3.4)
    o.barril(-20.4, 0, D / 2 + 3.2)
    o.barril(-18, 0, D / 2 + 3.5)
    o.barril(-19.2, 2.6, D / 2 + 3.3, a=20)
    o.caixote(19.4, 0, D / 2 + 3.3, 2.4, 12)
    for cx in (-13, 14):  # mesas na rua
        # baixas, para quem senta alcancar o chao com os pes (Gestos: 1.15 de assento)
        o.mesa(cx, 0.28, D / 2 + 7.8, 6, 3, h=2.4)
        o.banco(cx, 0.28, D / 2 + 10.3, 5.6, h=1.15)
        o.banco(cx, 0.28, D / 2 + 5.3, 5.6, h=1.15)
        o.caneca(cx + 2.2, 2.68, D / 2 + 8.3)
        if cx > 0:
            o.caneca(cx - 1.6, 2.68, D / 2 + 7.4, 90)
        o.d(1.3, 0.16, 1.3, cx + 0.1, 2.68, D / 2 + 7.8, "D9CBB0", a=30, sombra=False)
        o.d(0.9, 0.5, 0.6, cx + 0.1, 2.83, D / 2 + 7.8, "B5682A", a=15, sombra=False)
    # ---- salao: bar na esquerda
    with o.em(-15.2, 0.7, 1.5, a=90):  # +Z = para o salao
        for i in range(9):
            o.b(1.5, 3.3, 1.6, -6.4 + i * 1.6, 0, 0, C["tabua"], MAD)
        o.b(15, 0.45, 2.6, 0, 3.3, 0, C["movelClaro"], MAD)
        o.d(14.8, 0.35, 0.25, 0, 0.5, 0.9, C["latao"], sombra=False)
        for i in range(5):
            o.banqueta(-6 + i * 3, 0, 2.6)
        o.caneca(-5, 3.75, 0.5)
        o.caneca(1.2, 3.75, 0.6, 40)
        o.caneca(2.1, 3.75, 0.2)
        o.vela(-2, 3.75, -0.3, 0.8)
        o.vela(4.1, 3.75, 0, 0.6)
        o.barril(6.2, 3.75, -0.3, True, 0.6)
    o.b(2.2, 0.9, 8.8, -17.42, 0.7, 0.1, C["movel"], MAD)  # estrado do taberneiro, senao o balcao tapa ele
    with o.em(-W / 2 + 1.0, 0.7, 0, a=90):
        o.estante(4.6, 0, 0, 0, 7, 8, "potes")
        o.estante(-1.6, 0, 0, 0, 5, 8, "potes")
        for i in range(2):
            o.barril(-5.8 - i * 2.4, 0, 1.4)
        o.barril(-7.0, 2.6, 1.4)
    # lareira e mesas
    o.lareira(W / 2 - 0.6, 1, -90, 0.7, 8.6, 6.6)
    with o.em(W / 2 - 1.2, 9.2, 1, a=-90):  # espadas cruzadas em cima
        o.dc(2.4, 2.4, 0.3, 0, 0, 0.1, C["movel"], MAD, g=45, sombra=False)
        for l in (-1, 1):
            o.dc(0.3, 3.6, 0.14, 0, 0, 0.36 + 0.09 * l, C["aco"], g=l * 50, sombra=False)
            o.dc(1.0, 0.26, 0.2, l * 0.92, -0.78, 0.36 + 0.09 * l, C["latao"], g=l * 50, sombra=False)
    o.tapete(13.6, 0.7, 1, 6, 8, C["vermelho"], a=0)
    for mx, mz in ((9.5, 9.2), (-6.5, 7.6), (1.5, -3.2), (8, 0.2)):
        o.mesa(mx, 0.7, mz, 4.4, 4.0)
        for l in (-1, 1):
            o.banqueta(mx + l * 3.3, 0.7, mz, l * 8)
        o.caneca(mx - 1, 3.7, mz + 0.8)
        o.caneca(mx + 1.1, 3.7, mz - 0.8, 70)
        o.vela(mx, 3.7, mz, 0.7)
    for lx, lz in ((8, 5), (-6, 3)):  # lustres de roda
        o.d(0.16, 1.95, 0.16, lx, h1 - 1.95, lz, C["ferro"], sombra=False)
        for l in (-1, 1):
            o.d(4.2, 0.36, 0.42, lx, h1 - 2.0, lz + l * 1.9, viga, MAD, sombra=False)
            o.d(0.42, 0.34, 4.2, lx + l * 1.9, h1 - 1.98, lz, viga, MAD, sombra=False)
            for q in (-1, 1):
                o.vela(lx + l * 1.9, h1 - 1.64, lz + q * 1.9, 0.4)
        o.d(3.8, 0.16, 0.16, lx, h1 - 1.9, lz, C["ferro"], sombra=False)
        o.d(0.16, 0.14, 3.8, lx, h1 - 1.89, lz, C["ferro"], sombra=False)
        o.luz(lx, h1 - 3, lz, "FFDDB8", 0.50, 24)
    # ---- escada junto a parede do fundo
    n = 15
    for i in range(n):
        alto = (y2 - 0.7) * (i + 1) / n
        o.b(1.55, 0.35, 4.6, 9.4 - i * 1.45, 0.7 + alto - 0.35, -11.0, C["movelClaro"], MAD)
        o.b(1.47, alto - 0.35, 4.4, 9.4 - i * 1.45, 0.7, -11.0, C["movel"], MAD, sombra=False)
        if i % 3 == 1:
            o.d(0.3, 3, 0.3, 9.4 - i * 1.45, 0.7 + alto, -8.9, viga, MAD, sombra=False)
    ang = math.degrees(math.atan2((y2 - 0.7) / n, 1.45))
    o.dc(1.45 * (n - 2) / math.cos(math.radians(ang)), 0.35, 0.4, 9.4 - 7 * 1.45, 0.7 + (y2 - 0.7) * 8 / n + 3.1, -8.9, viga, MAD, g=-ang)
    # guarda-corpo em volta do vao
    for gx in range(-12, 8, 3):
        o.b(0.35, 3.2, 0.35, gx + 0.3, y2, -8.4, viga, MAD)
    o.b(19.4, 0.35, 0.5, -2.4, y2 + 3.2, -8.4, C["movel"], MAD)
    o.b(0.5, 0.35, 5, 7.1, y2 + 3.2, -10.9, C["movel"], MAD)
    o.b(0.35, 3.2, 0.35, 7.1, y2, -12.9, viga, MAD)
    # ---- quartos
    zc = -3.6
    portas = [-14.2, 0, 14.2]
    m, L = o.muro_em(-W / 2 + 0.5, zc, W / 2 - 0.5, zc)
    with m:
        vv = [(L / 2 + p, y2, 4.6, 7.4) for p in portas]
        o.cheio(L, y2, topo - y2, 0.7, vv, "CDB78A", REBOCO)
        for c, y, w, a in vv:
            o.porta(c, w, y + a, 0.7, viga, y=y2, abre=1, para=1)
    # porta abre para o corredor: o muro foi desenhado com a frente (+Z) nos quartos
    for xx in (-7.1, 7.1):
        o.b(0.7, topo - y2, zf - zc - 0.35, xx, y2, (zf + zc + 0.35) / 2, "CDB78A", REBOCO)
    for i, cx in enumerate((-14.2, 0, 14.2)):
        cor = [C["vermelho"], C["azul"], C["verde"]][i]
        o.cama(cx - 3.6, y2, 9.4, 180, cor)
        o.bau(cx + 3.4, y2, 12.3, 180)
        o.mesa(cx + 4.4, y2, 4.2, 2.6, 2.4, h=2.7)
        o.vela(cx + 4.4, y2 + 2.7, 4.2)
        o.tapete(cx + 0.4, y2, 4.6, 4.4, 5, cor, "D8C08A")
        o.luz(cx, topo - 2, 5, "FFDDB8", 0.34, 15)
        o.lampiao(cx, topo, 5, 0.8)
    o.luz(-15, topo - 2, -9, "FFDDB8", 0.37, 20)
    o.lampiao(-16, topo, -9, 0.8)
    o.estante(10.6, y2, -zf + 0.3, 0, 5.4, 6.6, "livros")
    return o


def ferreiro(x, z, giro):
    """Oficina: casa de pedra a esquerda e forja coberta, aberta para a rua, a direita."""
    o = Obra("Ferreiro", x, 0, z, giro, 23)
    W, D, h = 34, 22, 11.5
    viga, pedra = "3E2A1E", ["6E6B73", "7B777E", "626068", "86828A"]
    xm = -2.0  # parede entre a casa e a forja
    o.b(W + 2.6, 0.9, D + 2.6, 0, -0.5, 0, pedra[2], SLA)
    # pisos: tabua na casa, laje na forja
    for i in range(11):
        dz = (D - 1.2) / 11
        o.b(xm + W / 2 - 1.2, 0.3, dz - 0.05, (xm - W / 2) / 2, 0.4, -(D - 1.2) / 2 + dz * (i + 0.5), C["tabua"], MAD, sombra=False)
    for i in range(5):
        for j in range(6):
            wx, wz = (W / 2 + 0.9 - xm - 0.6) / 5, (D + 1) / 6
            o.b(wx - 0.1, 0.22 + 0.03 * ((i + j) % 3), wz - 0.1, xm + 0.6 + wx * (i + 0.5), 0.4, -(D - 1.2) / 2 + wz * (j + 0.5) - 0.2, pedra, SLA, sombra=False)
    t = 1.2
    muros = [
        ((-W / 2 - t / 2, D / 2, xm + t / 2, D / 2), [(-3.2, 0.7, 5, 7.8, "p"), (4.4, 4.0, 3.6, 3.8, "j")]),
        ((xm, D / 2 - t / 2, xm, -D / 2 + t / 2), [(-1.6, 0.7, 5, 7.8, "p")]),
        ((W / 2 + t / 2, -D / 2, -W / 2 - t / 2, -D / 2), [(12, 4.4, 3.4, 3.6, "j")]),
        ((-W / 2, -D / 2 + t / 2, -W / 2, D / 2 - t / 2), [(0, 4.2, 3.6, 3.8, "j")]),
    ]
    for k, ((x0, z0, x1, z1), vaos) in enumerate(muros):
        m, L = o.muro_em(x0, z0, x1, z1)
        with m:
            vv = [(L / 2 + v[0], *v[1:4]) for v in vaos]
            o.cheio(L, 0.4, h - 0.4, t, vv, "75717A", SLA)
            o.pedras_soltas(L, 0.6, h - 1.8, t, vv, pedra + ["8F8B90"], int(L * 0.8), dentro=k in (1, 2))
            o.d(L - 0.2, 0.9, t + 0.4, L / 2, h - 0.9, 0, viga, MAD)
            for v, (c, y, w, a) in zip(vaos, vv):
                if v[4] == "p":
                    # a da rua fica trancada (pedido do Samuel): entra-se pela forja
                    o.porta(c, w, y + a, t + 0.2, viga, "5A3B28", y=0.7, abre=1, trancada=k == 0)
                else:
                    o.janela(c, y, w, a, t, viga, folhas="4A4E57")
    for i, j in ((-1, -1), (-1, 1), (1, -1)):
        for k in range(6):
            o.b(2.1 - 0.16 * (k % 2), 1.84, 2.1 - 0.16 * ((k + 1) % 2), i * W / 2, 0.4 + k * 1.84, j * D / 2, C["pedraClara"][2], SLA)
    # pilares de madeira da forja
    for px, pz in ((W / 2, D / 2), (W / 2 - 9, D / 2), (W / 2, 0)):
        o.b(2, 1.4, 2, px, 0.4, pz, pedra, SLA)
        o.b(1.1, h - 1.8, 1.1, px, 1.8, pz, viga, MAD)
    o.b(W / 2 - xm - 0.6, 0.9, 1.0, (W / 2 + xm + 0.6) / 2, h - 0.9, D / 2, viga, MAD)
    o.b(1.0, 0.86, D - 1.2, W / 2, h - 0.88, 0, viga, MAD)
    for px, s in ((W / 2 - 9, -1), (W / 2 - 9, 1), (W / 2, -1)):
        o.dc(0.55, 4.0, 0.55, px + s * 1.4, h - 2.2, D / 2, viga, MAD, g=-s * 45)
    for i in range(3):
        o.d(0.7, 0.7, D - 1.4, xm + 5 + i * 5, h - 0.7, 0, viga, MAD, sombra=False)
    # forro so na casa; a forja mostra o telhado por dentro
    n = 5
    for i in range(n):
        w = (xm + W / 2 - t) / n
        o.b(w, 0.35, D - t, -W / 2 + t / 2 + w * (i + 0.5), h, 0, C["tabua"], MAD, sombra=False)
    yr = o.telhado(W + t, D + t, h, 38, 1.2, "ardosia", cor_viga=viga, fecha=("6A4A32", MAD), beiral=1.9)
    # ---- a forja, no fundo
    fx, fz = 9.6, -D / 2 + 3.6
    for i, (sx, sz) in enumerate(((8, 5.6), (7.8, 5.4), (8, 5.6))):
        o.b(sx, 1.1, sz, fx, 0.6 + i * 1.1, fz, pedra, SLA)
    o.d(8.5, 0.45, 6.1, fx, 3.9, fz, C["pedraClara"][2], SLA)
    o.d(5.4, 0.34, 3.4, fx, 4.12, fz + 0.4, C["breu"])
    for i in range(14):
        o.dc(0.7, 0.5, 0.7, fx + o.u(-2.2, 2.2), 4.5, fz + 0.4 + o.u(-1.2, 1.2), [C["brasa"], "D9481C", "3A2A26", "FFB03A"], NEON if i % 3 else LISO, a=o.u(0, 90), sombra=False)
    o.fogo(fx, 4.7, fz + 0.3, 1.3)
    for l in (-1, 1):
        o.b(1.3, 4.2, 1.6, fx + l * 3.4, 4.3, fz - 1.9, pedra, SLA)
    for i, e in enumerate((1.0, 0.86, 0.7)):  # coifa
        o.b(8.2 * e, 1.3, 5.4 * e, fx, 8.4 + i * 1.3, fz - 2.7 * (1 - e), pedra, SLA)
    o.chamine(fx, fz - 1.2, 12.2, yr + 4, 4, 3, pedra)
    # fole
    with o.em(fx + 6.0, 2.6, fz + 0.4, a=90):
        o.b(1.7, 0.3, 3, 0, 1.6, 0, C["movelClaro"], MAD, b=8)
        o.b(1.5, 1.4, 2.6, 0, 0.3, 0, "5A3A26", PANO)
        o.b(1.7, 0.3, 3, 0, 0, 0, C["movelClaro"], MAD)
        o.d(0.4, 0.4, 1.6, 0, 0.6, -2.0, C["ferro"])
        for i in (-0.6, 0.6):
            o.d(0.3, 2.2, 0.3, i, -2.1, 0.8, viga, MAD)
            o.d(0.3, 2.2, 0.3, i, -2.1, -0.8, viga, MAD)
    # bigorna no cepo, na altura da mao do Ferreiro (a espada em brasa e o martelo sao dele: ver Gestos no cliente)
    with o.em(6.2, 0.62, 2.2, a=25):
        o.b(2.2, 0.92, 2.2, 0, 0, 0, C["vigaClara"], MAD)
        o.d(2.3, 0.25, 2.3, 0, 0.45, 0, C["ferro"])
        o.b(1.7, 0.45, 1.1, 0, 0.92, 0, "4A4C55")
        o.b(0.95, 0.5, 0.75, 0, 1.37, 0, "4A4C55")
        o.b(2.5, 0.65, 1.05, 0, 1.87, 0, "5A5D67")
        o.d(0.9, 0.42, 0.7, 1.6, 2.02, 0, "5A5D67")
        o.d(0.5, 0.25, 0.4, 2.2, 2.12, 0, "5A5D67")
    # tina de tempera, rebolo, bancada, suporte de armas
    with o.em(12.8, 0.62, 3.8):
        for l in (-1, 1):
            o.b(4, 1.9, 0.35, 0, 0, l * 1.05, C["movel"], MAD)
            o.b(0.35, 1.9, 1.75, l * 1.82, 0, 0, C["movel"], MAD)
            o.d(0.26, 2, 2.6, l * 1.2, 0, 0, C["ferro"])
        o.d(3.3, 1.5, 1.75, 0, 0, 0, C["agua"], transp=0.2, sombra=False)
        o.d(3.3, 0.1, 1.75, 0, 0.04, 0, C["breu"], sombra=False)
    with o.em(2.6, 0.62, 7.2, a=35):
        for l in (-1, 1):
            o.b(0.35, 2.4, 0.35, -1, 0, l * 0.75, viga, MAD)
            o.b(0.35, 2.4, 0.35, 1, 0, l * 0.75, viga, MAD)
            o.d(2.6, 0.3, 0.3, 0, 2.2, l * 0.75, viga, MAD)
        for a in (0, 45):
            o.dc(2.2, 2.2, 0.6 + a * 0.001, 0, 2.6, 0, "A8A49C", SLA, g=a)
        o.dc(0.24, 0.24, 2.4, 0, 2.6, 0.1, C["ferro"])
        o.dc(0.2, 1.0, 0.2, 0, 2.2, 1.35, C["ferro"], sombra=False)
    with o.em(xm + 0.6, 0.62, -7.0, a=90):  # bancada na parede da casa
        o.mesa(0, 0, 1.5, 6, 2.4)
        o.d(1.4, 0.35, 0.5, -1.8, 3, 1.4, C["aco"], a=12)
        o.d(0.2, 0.2, 1.6, -0.6, 3, 1.5, C["movelClaro"], MAD, a=40, sombra=False)
        o.d(0.5, 0.42, 0.8, -0.1, 3, 1.0, C["aco"], a=40, sombra=False)
        for i in range(3):
            o.d(1.5, 0.3, 0.6, 1.8, 3 + i * 0.31, 1.4 + 0.1 * i, ["B87A4A", "A9AEB6", "B87A4A"][i], a=i * 6, sombra=False)
        o.d(6, 2.4, 0.2, 0, 5.4, 0.36, C["movel"], MAD)
        for i, alto in enumerate((1.6, 1.3, 1.8, 1.2)):
            o.d(0.18, alto, 0.16, -2.2 + i * 1.45, 5.7, 0.56, C["movelClaro"], MAD, sombra=False)
            o.d(0.75, 0.42, 0.3, -2.2 + i * 1.45, 5.6 + alto, 0.56, C["aco"], sombra=False)
    with o.em(W / 2 - 1.0, 0.62, -4.2, a=-90):  # espadas e escudo prontos
        o.b(6.4, 0.35, 0.5, 0, 1.0, 0, viga, MAD)
        o.b(6.4, 0.35, 0.4, 0, 3.4, -0.1, viga, MAD)
        for l in (-1, 1):
            o.b(0.45, 3.9, 0.7, l * 3.1, 0, 0, viga, MAD)
        for i in range(4):
            xx = -2.2 + i * 1.1
            o.dc(0.34, 3.4, 0.12, xx, 2.5, 0.23, [C["aco"], "C2C6CC"], b=-6, sombra=False)
            o.dc(0.95, 0.2, 0.24, xx, 4.2, 0.05, [C["latao"], C["ferro"]], b=-6, sombra=False)
            o.dc(0.2, 0.8, 0.2, xx, 4.7, -0.01, "5A3A26", b=-6, sombra=False)
        with o.em(2.2, 2.2, 0.55, b=-6):
            o.dc(1.6, 2.2, 0.26, 0, 0, 0, C["azul"], LISO)
            o.dc(1.76, 0.24, 0.34, 0, 1.0, 0, C["aco"], sombra=False)
            o.dc(1.0, 1.0, 0.36, 0, 0, 0, C["ouro"], g=45, sombra=False)
    # carvao, lenha e barris do lado de fora da forja
    with o.em(W / 2 + 3.6, 0, -5.5):
        for l in (-1, 1):
            o.b(4.4, 1.6, 0.4, 0, 0, l * 2, C["movel"], MAD)
        o.b(0.4, 1.6, 3.6, 2, 0, 0, C["movel"], MAD)
        o.b(3.7, 1.0, 3.55, -0.1, 0, 0, "26232A", SLA)
        for i in range(12):
            o.dc(o.u(0.7, 1.2), 0.8, o.u(0.7, 1.2), o.u(-1.4, 1.2), 1.05, o.u(-1.3, 1.3), ["2B282F", "1F1D22", "35323A"], SLA, a=o.u(0, 90), g=o.u(-20, 20), sombra=False)
    o.barril(W / 2 + 3, 0, 1.6)
    o.barril(W / 2 + 3.2, 0, 4.2, a=20)
    with o.em(-W / 2 - 2.6, 0, 3, a=90):  # pilha de lenha
        for k in range(3):
            for i in range(6 - k):
                o.b(0.95, 0.9, 2.6, (i - (5 - k) / 2) * 1.02, k * 0.86, 0, ["7A5234", "8A6040", "6B472D"], MAD)
                o.d(0.6, 0.55, 2.66, (i - (5 - k) / 2) * 1.02, 0.18 + k * 0.86, 0, "C79A66", MAD, sombra=False)
    # ---- casa do ferreiro
    o.cama(-W / 2 + 3.2, 0.7, -D / 2 + 4.7, 0, "5A5D67")
    o.mesa(-7, 0.7, -5.4, 4.4, 3)
    o.banqueta(-7, 0.7, -2.6)
    o.caneca(-6, 3.7, -5)
    o.vela(-7.6, 3.7, -5.4)
    o.estante(-W / 2 + 0.6, 0.7, 6.6, 90, 4.4, 6.4, "potes")
    o.bau(-9.6, 0.7, -D / 2 + 1.9, 0)
    o.tapete(-9.4, 0.7, 2.4, 6, 4.4, "4A5668", "A9AEB6")
    o.lampiao(-9, h, 0, 0.9)
    o.luz(-9, h - 2, 0, "FFDDB8", 0.43, 20)
    # ---- fachada
    degraus(o, -12.7 + 0.0, D / 2 + 1.9)
    o.placa(-5.0, 9.6, D / 2 + 0.6, [(0, 0.55, 2.0, 0.55, "3A3C45"), (0, 0.05, 0.8, 0.5, "3A3C45"), (0, -0.5, 1.5, 0.45, "3A3C45"), (1.2, 0.6, 0.5, 0.3, "3A3C45")], 3.6, 3.0, 5)
    o.lampiao(12.4, h - 0.9, D / 2, 1.0, (0.7, 18))
    return o


def capela(x, z, giro):
    """Nave de pedra clara com torre de sino na frente."""
    o = Obra("Capela", x, 0, z, giro, 31)
    W, D, h, t = 20, 34, 13, 1.4
    pedra, viga = ["B7AFA0", "C2BAAB", "A9A193", "CCC4B4"], "4A3222"
    o.b(W + 3, 0.9, D + 3, 0, -0.5, 0, "8E877B", SLA)
    for i in range(6):
        for j in range(10):
            wx, wz = (W - t) / 6, (D - t) / 10
            o.b(wx - 0.06, 0.3, wz - 0.06, -(W - t) / 2 + wx * (i + 0.5), 0.4, -(D - t) / 2 + wz * (j + 0.5), ["A79F91", "978F82"][(i + j) % 2], SLA, sombra=False)
    vit = [(-10, 4.4, 2.6, 6.6), (-3.4, 4.4, 2.6, 6.6), (3.4, 4.4, 2.6, 6.6), (10, 4.4, 2.6, 6.6)]
    vaos = dict(frente=[(0, 0.7, 6, 8.6)], fundo=[(0, 5, 4, 7)], direita=vit, esquerda=vit)
    cores_vidro = ["C2453F", "3E6FB0", "E0A93A", "4C9A62", "7B4FA0"]

    def vitral(c, y, w, a):
        for l in (-1, 1):
            o.d(0.45, a + 0.5, t + 0.66, c + l * w / 2, y - 0.25, 0, pedra[3], SLA)
        o.d(w + 1.1, 0.5, t + 1.0, c, y - 0.5, 0, pedra[3], SLA)
        o.d(w - 0.45, 0.45, t + 0.6, c, y + a - 0.2, 0, pedra[3], SLA)
        o.dc(1.0, 1.0, t + 0.54, c, y + a + 0.95, 0, pedra[3], SLA, g=45)
        n, m = 2, round(a / 1.05)
        for i in range(n):
            for j in range(m):
                o.b((w - 0.5) / n - 0.08, a / m - 0.1, 0.16, c + (i - 0.5) * (w - 0.5) / n, y + j * a / m, 0, cores_vidro[(i * 2 + j * 3 + round(c)) % 5], LISO, transp=0.25, sombra=False)
        o.b(w - 0.4, a, 0.1, c, y - 0.05, 0, C["ferro"], transp=0.6, sombra=False)

    for lado, (x0, z0, x1, z1) in contorno(W, D).items():
        m, L = o.muro_em(x0, z0, x1, z1)
        ponta = t / 2 if lado in ("frente", "fundo") else -t / 2
        with m:
            lista = [(L / 2 + v[0], *v[1:]) for v in vaos[lado]]
            with o.em(-ponta):
                vv = [(c + ponta, *r) for c, *r in lista]
                o.cheio(L + 2 * ponta, 0.4, h - 0.4, t, vv, pedra[0], SLA)
                o.cheio(L + 2 * ponta, 0.4, 1.8, t + 0.7, vv, pedra[2], SLA)
                o.pedras_soltas(L + 2 * ponta, 2.3, h - 3.6, t, vv, pedra, int(L * 0.6))
            if lado != "frente":
                for c, y, w, a in lista:
                    vitral(c, y, w, a)
            if lado in ("direita", "esquerda"):
                for c in (0.8, L / 2 - 6.7, L / 2, L / 2 + 6.7, L - 0.8):  # contrafortes
                    o.b(1.8, 8.4, 1.9, c, 0, t / 2 + 0.9, pedra, SLA)
                    o.b(1.6, 2.2, 1.0, c, 8.4, t / 2 + 0.5, pedra, SLA)
                    o.d(2.1, 0.4, 2.2, c, 8.2, t / 2 + 1.0, pedra[3], SLA)
                o.d(L - 1, 0.7, t + 0.5, L / 2, h - 0.7, 0, pedra[3], SLA)
    with o.em(a=90):
        yr = o.telhado(D + t, W + t, h, 50, t, "ardosia", cor_viga=viga, fecha=(pedra[0], SLA), viga_frontao=False, beiral=1.6, ponta=0.9)
    # tesouras do telhado, vistas de dentro
    for i in range(5):
        zz = -13 + i * 6.5
        o.d(W - t - 0.1, 0.8, 0.8, 0, h - 0.8, zz, viga, MAD, sombra=False)
        o.d(0.7, 7, 0.7, 0, h, zz, viga, MAD, sombra=False)
        for l in (-1, 1):
            o.dc(0.6, 5, 0.6, l * 2.6, h + 1.8, zz, viga, MAD, g=l * 48, sombra=False)
    # ---- torre
    zt, T = D / 2 + 5.2, 11
    ht = 27
    for lado, (x0, z0, x1, z1) in contorno(T, T).items():
        with o.em(0, 0, zt):
            m, L = o.muro_em(x0, z0, x1, z1)
            ponta = t / 2 if lado in ("frente", "fundo") else -t / 2
            with m:
                vv = {"frente": [(L / 2, 0.7, 6, 8.6)], "fundo": [(L / 2, 0.7, 6, 8.6)]}.get(lado, [(L / 2, 5, 2, 5)])
                sino = [(L / 2, ht - 8, 5, 6.4)]
                with o.em(-ponta):
                    vb = [(c + ponta, *r) for c, *r in vv]
                    vs = [(c + ponta, *r) for c, *r in sino]
                    o.cheio(L + 2 * ponta, 0.4, 14, t, vb, pedra[0], SLA)
                    o.cheio(L + 2 * ponta, 14.4, ht - 14.4, t, vs, pedra[0], SLA)
                    if lado != "fundo":
                        o.cheio(L + 2 * ponta, 0.4, 1.8, t + 0.7, vb, pedra[2], SLA)
                    o.pedras_soltas(L + 2 * ponta, 2.3, 11, t, vb, pedra, 9)
                    o.pedras_soltas(L + 2 * ponta, 14.6, 4, t, [], pedra, 5)
                if lado == "frente":
                    o.porta(L / 2, 6, 9.3, t + 0.7, viga, "6A3F26", y=0.7, dupla=True, aberta=True)
                    o.dc(3.4, 3.4, t + 0.5, L / 2, 13.2, 0, pedra[3], SLA, g=45)
                    o.dc(2.5, 2.5, t + 0.64, L / 2, 13.2, 0, "3E6FB0", LISO, g=45)
                    o.dc(1.2, 1.2, t + 0.76, L / 2, 13.2, 0, C["ouro"], LISO, g=45)
                elif lado != "fundo":
                    vitral(L / 2, 5, 2, 5)
                for l in (-1, 1):
                    o.d(0.6, 6.4, t + 0.5, L / 2 + l * 2.6, ht - 8, 0, pedra[3], SLA)
                o.d(6.6, 0.6, t + 0.9, L / 2, ht - 8.5, 0, pedra[3], SLA)
    with o.em(0, 0, zt):
        o.b(T + 2.6, 0.86, T + 1.2, 0, -0.5, 0.7, "8E877B", SLA)
        for i in range(3):  # piso da torre e da passagem para a nave
            for j in range(4):
                wx, wz = (T - t) / 3, (T - t + 3.4) / 4
                o.b(wx - 0.06, 0.3, wz - 0.06, -(T - t) / 2 + wx * (i + 0.5), 0.4, -(T - t) / 2 - 2.6 + wz * (j + 0.5), ["978F82", "A79F91"][(i + j) % 2], SLA, sombra=False)
        for i in (-1, 1):
            for j in (-1, 1):
                for k in range(13):
                    yy = 0.4 + k * (ht - 0.4) / 13
                    if j < 0 and yy < 12:
                        continue
                    o.b(2.4 - 0.16 * (k % 2), (ht - 0.4) / 13, 2.4 - 0.16 * ((k + 1) % 2), i * T / 2, yy, j * T / 2, pedra, SLA)
        o.d(T + 2.6, 0.8, T + 2.6, 0, 14.6, 0, pedra[3], SLA) if False else None
        o.b(T - t, 0.5, T - t, 0, 14.4, 0, C["tabua"][2], MAD)
        o.b(T - t, 0.5, T - t, 0, ht - 9.2, 0, C["tabua"][1], MAD)
        o.b(T + 3.0, 0.8, T + 3.0, 0, ht, 0, pedra[3], SLA)
        o.b(T + 2.0, 0.6, T + 2.0, 0, ht + 0.8, 0, viga, MAD)
        # sino
        o.d(T - t + 0.2, 0.7, 0.7, 0, ht - 1.6, 0, viga, MAD)
        for w, a, yy in ((1.3, 0.75, -2.3), (1.9, 1.3, -3.5), (2.5, 0.8, -4.2), (3.0, 0.4, -4.6)):
            o.d(w, a, w, 0, ht + yy, 0, C["latao"])
        o.d(0.5, 0.7, 0.5, 0, ht - 5.2, 0, C["ferro"])
        # agulha
        y, w = ht + 1.4, T + 2.8
        for i in range(9):
            o.dc(w, 1.75, w, 0, y + 0.85, 0, C["ardosia"], SLA)
            y += 1.68
            w -= 1.45
        o.d(0.5, 3.4, 0.5, 0, y, 0, C["ferro"])
        o.dc(1.8, 1.8, 0.44, 0, y + 3.6, 0, C["ouro"], g=45)
        o.dc(0.8, 0.8, 0.6, 0, y + 3.6, 0, C["creme"], g=45)
        degraus(o, 0, T / 2 + 2.2, 8, 2)
        for l in (-1, 1):
            with o.em(l * 5.0 * 0.82, 0, T / 2 + 0.7):
                o.lampiao_parede(0, 8, 0, (0.6, 14) if l > 0 else None)
    # ---- dentro
    o.tapete(0, 0.7, 2, 4, 26, C["azul"])
    for i in range(5):
        for l in (-1, 1):
            o.banco(l * 5.4, 0.7, 10 - i * 4, 6, 180, True)
    o.b(13, 0.6, 7, 0, 0.7, -12.6, "A79F91", SLA)
    with o.em(0, 1.3, -12.4):
        o.b(6, 3, 2.4, 0, 0, 0, pedra, SLA)
        o.d(6.6, 0.4, 3, 0, 3, 0, pedra[3], SLA)
        o.d(2.2, 0.06, 3.1, 0, 3.4, 0, C["azul"], PANO, sombra=False)
        o.d(2.2, 1.6, 0.06, 0, 1.86, 1.56, C["azul"], PANO, sombra=False)
        o.dc(0.9, 0.9, 0.06, 0, 2.6, 1.62, C["ouro"], g=45, sombra=False)
        for i, xx in enumerate((-2.6, -2.1, 2.1, 2.6)):
            o.vela(xx, 3.4, 0.2 * (i % 2), 0.9 - 0.3 * (i % 2))
        for l in (-1, 1):
            o.b(0.7, 3.6, 0.7, l * 5, 0, 0.6, C["latao"])
            o.fogo(l * 5, 3.9, 0.6, 0.5, False)
    for zz in (-9, 6):
        o.luz(0, 10, zz, "FFE6C4", 0.45, 24)
    o.luz(0, 8, zt, "FFDDB8", 0.31, 12)
    return o


def octogono(o, r, h, y, cor, mat, t=1.0, vaos=None, viga=None):
    """Anel de oito paredes. vaos[i] = (y, w, h) na parede i (0 = frente)."""
    w = 2 * r * math.tan(math.pi / 8)
    for i in range(8):
        with o.em(a=i * 45):
            with o.em(-w / 2, 0, r):
                v = (vaos or {}).get(i)
                o.cheio(w, y, h, t, [(w / 2, *v)] if v else [], cor, mat)
        if viga:
            with o.em(a=i * 45 + 22.5):
                o.b(1.0, h, 1.0, 0, y, r / math.cos(math.pi / 8) - 0.1, viga, MAD)
    return w


def moinho(x, y, z, giro):
    o = Obra("Moinho", x, y, z, giro, 41)
    pedra, viga = C["pedra"] + C["pedraClara"][:1], "4A3020"
    o.b(21, 1.0, 9, 0, -0.6, 0, pedra[2], SLA)
    o.b(9, 0.98, 21, 0, -0.6, 0, pedra[2], SLA)
    o.b(15.6, 0.96, 15.6, 0, -0.6, 0, pedra[2], SLA)
    w = octogono(o, 9, 11, 0.3, "85807A", SLA, 1.4, {0: (0.7, 5, 7.6), 2: (4.4, 2.8, 3.4), 6: (4.4, 2.8, 3.4)}, None)
    for i in range(8):
        with o.em(a=i * 45):
            with o.em(-w / 2, 0, 9):
                v = {0: [(w / 2, 0.7, 5, 7.6)], 2: [(w / 2, 4.4, 2.8, 3.4)], 6: [(w / 2, 4.4, 2.8, 3.4)]}.get(i, [])
                o.pedras_soltas(w, 0.5, 9.8, 1.4, v, pedra, 6)
                if i == 0:
                    o.porta(w / 2, 5, 8.3, 1.5, viga, "7A4A2A", y=0.7, abre=-1)
                elif v:
                    o.janela(*v[0], 1.4, viga)
        with o.em(a=i * 45 + 22.5):
            o.b(1.7, 11, 1.4, 0, 0.3, 9 / math.cos(math.pi / 8) - 0.1, pedra, SLA)
            o.d(0.5, 0.5, 2.4, 0, 10.7, 9.0, viga, MAD)
    # assoalho e varanda
    for a, (sx, sz) in ((0, (17.6, 7.6)), (0, (7.6, 17.6)), (0, (13.2, 13.2))):
        o.b(sx, 0.3 + 0.001 * sx, sz, 0, 0.4, 0, C["tabua"][1], MAD, sombra=False)
        o.b(sx + 4.6, 0.5 + 0.001 * sx, sz + 3.4 if sx < 8 else sz + 1.8, 0, 11.3, 0, C["tabua"][2], MAD)
    for i in range(8):
        with o.em(a=i * 45 + 22.5):
            o.b(0.4, 2.6, 0.4, 0, 11.8, 10.6, viga, MAD)
        with o.em(a=i * 45):
            o.d(8.3, 0.34, 0.34, 0, 14.2, 9.85, C["movel"], MAD)
            o.d(8.3, 0.26, 0.26, 0, 13.1, 9.85, C["movel"], MAD, sombra=False)
    w2 = octogono(o, 7.2, 10, 11.8, "E2D5B5", REBOCO, 0.9, {0: (12.4, 0.1, 0.1), 1: (15, 2.4, 3), 4: (15, 2.4, 3), 7: (15, 2.4, 3)}, viga)
    for i in (1, 4, 7):
        with o.em(a=i * 45):
            with o.em(-w2 / 2, 0, 7.2):
                o.janela(w2 / 2, 15, 2.4, 3, 0.9, viga)
    for i in range(8):
        with o.em(a=i * 45):
            o.d(w2 - 0.4, 0.7, 1.3, 0, 21.1, 7.2, viga, MAD)
            if i in (0, 2, 3, 5, 6):
                o.dc(9.2, 0.5, 1.12, 0, 16.6, 7.2, viga, MAD, g=62 if i % 2 else -62, sombra=False)
                
    # chapeu
    yy, r = 21.8, 9.0
    for i in range(6):
        for a in (0, 45):
            o.dc(r * 1.7, 1.5, r * 1.7, 0, yy + 0.75 + 0.02 * (a > 0), 0, C["telha"], SLA, a=a)
        yy += 1.42
        r -= 1.42
    o.d(0.5, 2.4, 0.5, 0, yy, 0, C["ferro"])
    o.d(2.4, 0.9, 0.16, 0.9, yy + 1.4, 0, C["vermelho"], PANO)
    # eixo e pas (giram no VilaViva)
    o.dc(1.3, 1.3, 7, 0, 19.2, 8.2, viga, MAD)
    o.sub = "Pas"
    with o.em(0, 19.2, 11.9):
        o.dc(2.2, 2.2, 1.2, 0, 0, 0, C["ferro"], LISO, eixo=True)
        o.dc(1.6, 1.6, 1.5, 0, 0, 0.1, C["vigaClara"], MAD, g=45)
        for i in range(4):
            with o.em(c=i * 90 + 12):
                o.dc(0.6, 13, 0.5, 0, 7.0, 0, viga, MAD)
                o.dc(0.3, 10, 0.3, 3.3, 8.3, 0, C["vigaClara"], MAD, sombra=False)
                for k in range(7):
                    o.dc(3.5, 0.26, 0.24, 1.7, 3.5 + k * 1.6, 0, C["vigaClara"], MAD, sombra=False)
                o.dc(2.7, 9.4, 0.1, 1.8, 8.3, 0.16, C["creme"], PANO)
    o.sub = None
    # dentro: a mo e os sacos
    with o.em(0, 0.72, -2.4):
        for k, (w3, a) in enumerate(((5, 0), (5, 45))):
            o.b(w3 * 0.82, 1.6 + 0.02 * k, w3 * 0.82, 0, 0, 0, pedra[1], SLA, a=a)
            o.b(w3 * 0.7, 0.9 + 0.02 * k, w3 * 0.7, 0, 1.64, 0, "A8A49C", SLA, a=a)
        o.d(0.9, 8.5, 0.9, 0, 2.4, 0, viga, MAD)
        o.d(3.0, 0.9, 0.7, 0, 5.5, 0, C["vigaClara"], MAD)
    for px, pz, a in ((-5.6, 1.6, 20), (-5.9, -0.6, 80), (-4.2, 3.6, 40)):
        o.saco(px, 0.72, pz, a)
    o.saco(5.2, 0.72, 2.6, 30, aberto="F3EAD2")
    o.barril(5.4, 0.72, -2.4)
    o.caixote(4.8, 0.72, -5.0, 2, 30)
    o.luz(0, 8.5, 2, "FFDDB8", 0.43, 18)
    o.lampiao(3, 11.36, 2.4, 0.8)
    # fora
    # os dois estrados entre os quais o Moleiro leva os sacos (que sao dele, nao do mapa: ver Gente.luau)
    with o.em(a=-giro):
        for px in (107.5, 128.5):
            with o.em(px - x, 0, -121.5 - z):
                for pz in (-1.65, 1.65):
                    o.b(2.1, 0.2, 0.36, 0, 0, pz, viga, MAD)
                for k in range(4):
                    o.b(0.46, 0.15, 4.1, -0.84 + 0.56 * k, 0.2, 0, C["movelClaro"], MAD)
        o.barril(130.7 - x, 0, -125.6 - z)
    return o


def celeiro(x, z, giro):
    o = Obra("Celeiro", x, 0, z, giro, 53)
    W, D, h, t = 28, 24, 12, 0.8
    viga, tabuas = "D9CDB4", ["7E3A2C", "8A4332", "733426", "944B38"]
    o.b(W + 1.6, 0.7, D + 1.6, 0, -0.45, 0, C["pedra"][2], SLA)
    o.d(W - 1, 0.08, D - 1, 0, 0.25, 0, "B08F55", TERRA, sombra=False)
    for lado, (x0, z0, x1, z1) in contorno(W, D).items():
        m, L = o.muro_em(x0, z0, x1, z1)
        vaos = {"frente": [(L / 2, 0.2, 10, 9.6)], "esquerda": [(L / 2, 5, 3, 3)], "direita": [(L / 2, 5, 3, 3)]}.get(lado, [])
        ponta = t / 2 if lado in ("frente", "fundo") else -t / 2
        with m:
            n = round((L + 2 * ponta) / 2)
            for i in range(n):  # tabuas em pe
                w = (L + 2 * ponta) / n
                a = -ponta + w * i
                corte = [v for v in vaos if v[0] - v[2] / 2 < a + w - 0.05 and v[0] + v[2] / 2 > a + 0.05]
                cor, tt = o.r.choice(tabuas), t + 0.06 * (i % 2)
                if not corte:
                    o.b(w, h - 0.2, tt, a + w / 2, 0.2, 0, cor, MAD)
                else:
                    v = corte[0]
                    e, d = max(a, v[0] - v[2] / 2), min(a + w, v[0] + v[2] / 2)
                    for p, q in ((a, e), (d, a + w)):
                        if q - p > 0.05:
                            o.b(q - p, h - 0.2, tt, (p + q) / 2, 0.2, 0, cor, MAD)
                    if v[1] > 0.3:
                        o.b(d - e, v[1] - 0.2, tt, (d + e) / 2, 0.2, 0, cor, MAD)
                    o.b(d - e, h - v[1] - v[3], tt, (d + e) / 2, v[1] + v[3], 0, cor, MAD)
            for y in (0.2, h - 0.7) if lado != "frente" else (h - 0.7,):
                o.d(L, 0.7, t + 0.4, L / 2, y, 0, viga, MAD)
            for c, y, w, a in vaos:
                for l in (-1, 1):
                    o.d(0.6, a + 0.3, t + 0.52, c + l * (w / 2 + 0.1), y, 0, viga, MAD)
                o.d(w - 0.4, 0.6, t + 0.48, c, y + a - 0.1, 0, viga, MAD)
                if y > 1:
                    o.d(w - 0.4, 0.4, t + 0.46, c, y - 0.2, 0, viga, MAD)
            if lado == "frente":  # portoes abertos para fora
                for l in (-1, 1):
                    with o.em(L / 2 + l * 5.3, 0.4, 0.75, a=-20 if l > 0 else 200):
                        for i in range(3):
                            o.b(1.6, 9, 0.3, 0.85 + i * 1.65, 0, 0, tabuas, MAD)
                        for yy in (0.5, 7.7):
                            o.d(4.9, 0.6, 0.5, 2.5, yy, 0, viga, MAD)
                        o.dc(7.9, 0.5, 0.44, 2.5, 4.4, 0, viga, MAD, g=53 * l, sombra=False)
    for i in (-1, 1):
        for j in (-1, 1):
            o.b(1.4, h - 0.1, 1.4, i * W / 2, 0.1, j * D / 2, viga, MAD)
    with o.em(a=90):
        yr = o.telhado(D + t, W + t, h, 40, t, "tabua", cor_viga="5A4030", fecha=(tabuas[0], MAD), beiral=1.8, ponta=1.8, viga_frontao=False)
    for l in (-1, 1):  # janela do feno no frontao
        with o.em(0, h + 1.6, l * (D / 2 + 0.2), a=0 if l > 0 else 180):
            o.d(4.2, 4.6, 0.7, 0, 0, 0, viga, MAD)
            o.d(3.2, 3.6, 0.84, 0, 0.5, 0, "4A2A20", MAD)
            if l > 0:
                o.d(0.6, 0.6, 5, 0, 6, 1.8, "5A4030", MAD)
                o.d(0.14, 3, 0.14, 0, 3, 3.8, "B59A6A", PANO, sombra=False)
                o.d(0.5, 0.5, 0.5, 0, 2.6, 3.8, C["ferro"])
    # feno, baias e tralha
    def fardo(px, py, pz, a=0):
        with o.em(px, py, pz, a=a):
            o.b(3.6, 1.9, 2.2, 0, 0, 0, C["palha"], GRAMA)
            for l in (-1, 1):
                o.d(0.16, 1.98, 2.28, l * 0.9, -0.03, 0, "7A5A34", PANO, sombra=False)
    for k, (px, py, pz, a) in enumerate(((-10.6, 0.3, -9.4, 0), (-6.8, 0.3, -9.4, 3), (-10.4, 0.3, -7, -4), (-8.8, 2.2, -9.2, 6), (-6.9, 0.3, -6.9, 0), (-10.2, 0.3, -4.2, 80))):
        fardo(px, py, pz, a)
    fardo(16.8, 0, 9.5, 84)
    fardo(17.0, 0, 5.4, 95)
    fardo(16.9, 1.9, 7.4, 88)
    with o.em(-8.6, 0, 20):  # monte de feno solto: aqui trabalha o Fazendeiro
        o.b(4.2, 0.9, 4.0, 0, 0, 0, C["palha"][0], GRAMA, a=12)
        o.b(3.2, 0.8, 3.0, 0.1, 0.85, 0, C["palha"][1], GRAMA, a=38)
        o.b(1.9, 0.6, 1.8, -0.1, 1.6, 0.1, C["palha"][0], GRAMA, a=5)
    for i in range(3):
        zz = -10.4 + i * 6.4
        o.b(8, 4.4, 0.4, 9.4, 0.3, zz, C["movel"], MAD)
        o.b(0.6, 6, 0.6, 5.3, 0.3, zz, C["viga"], MAD)
    for zz in (-7.2, -0.8):
        o.b(1.6, 1.6, 4.6, 12.4, 0.3, zz, C["movelClaro"], MAD)
        o.d(1.2, 0.3, 4.2, 12.4, 1.75, zz, C["palha"], GRAMA, sombra=False)
        o.d(6, 0.16, 5.4, 9, 0.3, zz, C["palha"][1], GRAMA, sombra=False)
    for i in range(4):
        o.d(W - 1, 0.8, 0.8, 0, h - 0.8, -9 + i * 6, "5A4030", MAD, sombra=False)
    o.luz(0, 9, 0, "FFDDB8", 0.37, 24)
    o.lampiao(0, h - 0.8, 3, 1.0)
    for i, a in enumerate((8, -6)):  # forcado e enxada
        o.dc(0.24, 6, 0.24, -13.05, 3.2, 4 + i * 2, C["movelClaro"], MAD, g=8, sombra=False)
        o.dc(0.24, 0.9, 1.1, -13.4, 6.0, 4 + i * 2, C["ferro"], g=8, sombra=False)
    return o


def carroca(o, x, z, a=0, carga=None):
    with o.em(x, 0, z, a=a):
        o.b(4.6, 0.4, 7, 0, 2.1, 0, C["movel"], MAD)
        o.d(5.8, 0.36, 0.36, 0, 1.32, -0.6, C["viga"], MAD, sombra=False)  # eixo das rodas
        for l in (-1, 1):
            o.d(0.5, 0.6, 1.2, l * 1.5, 1.58, -0.6, C["viga"], MAD, sombra=False)
            o.b(0.3, 1.5, 7, l * 2.3, 2.4, 0, C["movelClaro"], MAD)
            o.d(0.4, 0.4, 5.4, l * 1.5, 1.9, 5.8, C["viga"], MAD, b=9)
            for g in (0, 45, 90, 135):  # quatro faixas cruzadas fecham um octogono
                o.dc(0.42, 3.0, 1.243, l * 2.85, 1.5, -0.6, C["viga"], MAD, b=g)
                o.dc(0.52, 2.2, 0.911, l * 2.85, 1.5, -0.6, C["vigaClara"], MAD, b=g, sombra=False)
                o.dc(0.62, 2.7, 0.2, l * 2.85, 1.5, -0.6, C["viga"], MAD, b=g, sombra=False)
            o.dc(0.8, 0.6, 0.6, l * 2.85, 1.5, -0.6, C["ferro"], sombra=False)
        for l in (-1, 1):
            o.b(4.3, 1.3, 0.3, 0, 2.4, l * 3.35, C["movelClaro"], MAD)
        if carga == "feno":
            o.d(4.2, 2.0, 6.3, 0, 2.45, 0, C["palha"][0], GRAMA)
            o.d(3.2, 1.0, 4.8, 0.2, 4.3, -0.2, C["palha"][2], GRAMA, a=6)
        elif carga:
            for i in range(3):
                o.barril(0, 2.5, -2 + i * 2.1, e=0.75)


def barraca(o, x, z, giro, cores, produtos, y=0.0):
    """Barraca de feira com toldo listrado."""
    with o.em(x, y, z, a=giro):
        W, D = 10, 6
        for i in (-1, 1):
            o.b(0.5, 9.4, 0.5, i * W / 2, 0, -D / 2, C["viga"], MAD)
            o.b(0.5, 7.6, 0.5, i * W / 2, 0, D / 2, C["viga"], MAD)
            o.d(0.36, 0.36, D - 0.5, i * W / 2, 6.4, 0, C["viga"], MAD, sombra=False)
        ang = math.degrees(math.atan2(1.8, D))
        with o.em(0, 8.55, 0, b=ang):
            n = 8
            for i in range(n):
                w = (W + 1.6) / n
                o.dc(w, 0.24, D + 2.2, -(W + 1.6) / 2 + w * (i + 0.5), 0.1, 0.3, cores[i % 2], PANO)
                o.dc(w - 0.06, 1.1, 0.2, -(W + 1.6) / 2 + w * (i + 0.5), -0.36, D / 2 + 1.5, cores[i % 2], PANO, b=-ang, sombra=False)
        o.b(W - 0.6, 2.7, 2.2, 0, 0, D / 2 - 1.2, C["movel"], MAD)
        o.b(W, 0.35, 2.8, 0, 2.7, D / 2 - 1.2, C["movelClaro"], MAD)
        for i in range(5):
            o.d(0.3, 2.6, 0.2, -4 + i * 2, 0.05, D / 2, C["viga"], MAD, sombra=False)
        for i, cor in enumerate(produtos):
            px = -W / 2 + 1.4 + i * (W - 2.8) / max(1, len(produtos) - 1)
            o.caixote(px, 3.05, D / 2 - 1.2, 1.9, o.u(-6, 6), cor)
        o.b(3.4, 1.1, 2.4, 0, 0, -0.9, C["movelClaro"], MAD)  # estrado do feirante
        o.caixote(-3.2, 0, -1.6, 2.2, 10)
        o.saco(2.6, 0, -1.6, 20, aberto=produtos[0][0])


def feira():
    o = Obra("Feira", y=0.28, semente=61)
    barraca(o, 25, 11, -90, (C["vermelho"], C["creme"]), [["B8322C", "C9423A"], ["6E9A3E", "7DAA4A"], ["D9862E", "E39A44"], ["8C4FA0", "7A4390"]])
    barraca(o, -25, 12, 90, (C["azul"], C["creme"]), [["C98F4A", "B87A3A"], ["E3C27A", "D8B262"], ["C98F4A", "A86C30"]])
    barraca(o, -25, -2.5, 90, (C["verde"], C["creme"]), [["9FB4C2", "8AA3B4"], ["7E97A8", "A9BCC8"], ["C97B6A", "B96A5A"]])
    carroca(o, 27.5, -6.6, 20, "barris")
    o.caixote(-29.8, 0, 4.4, 2.4, 14)
    o.caixote(-30.2, 0, 7.6, 2.2, -8, ["6E9A3E", "7DAA4A"])
    o.barril(29.4, 0, 18.6)
    o.saco(27, 0, 19.4, 30)
    return o


def praca():
    """Calcamento, marco de chegada (por cima do SpawnLocation), poco, carvalho, bancos e postes."""
    o = Obra("Praca", semente=71)
    X0, X1, Z0, Z1 = -36, 36, -52.4, 24
    o.b(X1 - X0, 0.4, Z1 - Z0, 0, -0.2, (Z0 + Z1) / 2, C["argamassa"], TERRA, sombra=False)

    def livre(x, z):
        # cantos cortados
        return min(x - X0, X1 - x) + min(z - Z0, Z1 - z) > 9
    z = Z0
    while z < Z1 - 0.5:
        d = min(o.u(3.4, 4.6), Z1 - z)
        if Z1 - z - d < 2:
            d = Z1 - z
        x = X0
        while x < X1 - 0.5:
            w = min(o.u(3.4, 6.6), X1 - x)
            if X1 - x - w < 2.4:
                w = X1 - x
            if not (abs(x + w / 2) < 6 and abs(z + d / 2) < 5) and livre(x + w / 2, z + d / 2):
                o.d(w - 0.22, 0.2 + o.u(0.05, 0.14), d - 0.22, x + w / 2, 0, z + d / 2, C["calcada"], SLA, sombra=False)
            x += w
        z += d
    # marco de chegada: dois degraus com o losango do jogo
    o.b(17, 0.6, 14, 0, 0, 0, C["pedra"][1], SLA)
    o.b(14, 0.58, 17, 0, 0, 0, C["pedra"][1], SLA)
    o.b(14, 0.5, 14, 0, 0.6, 0, C["pedraClara"][0], SLA)
    for i in range(4):
        for j in range(4):
            o.d(3.4, 0.1, 3.4, -5.25 + i * 3.5, 1.05, -5.25 + j * 3.5, C["pedraClara"], SLA, sombra=False)
    for w, a, cor in ((7.4, 0.13, C["pedra"][2]), (6.4, 0.16, C["ouro"]), (5.6, 0.19, C["pedra"][2]), (2.2, 0.22, C["ouro"])):
        o.d(w, a, w, 0, 1.05, 0, cor, SLA if cor != C["ouro"] else LISO, a=45, sombra=False)
    # a espada que ja existia no place fica fincada num bloco
    o.b(3.0, 1.0, 2.6, 9.1, 0, 3.46, C["pedra"], SLA)
    # poco
    with o.em(0, 0, -27):
        for i in range(8):
            with o.em(a=i * 45):
                o.b(3.1, 1.5, 1.3, 0, 0, 3.4, C["pedra"], SLA)
                o.b(2.9, 1.3, 1.2, 0, 1.5, 3.4, C["pedra"], SLA)
                o.d(3.3, 0.4, 1.7, 0, 2.8, 3.4, C["pedraClara"], SLA)
        o.b(5.4, 1.7, 5.4, 0, 0, 0, C["agua"], LISO, a=22.5)
        for l in (-1, 1):
            o.b(0.7, 7.4, 0.7, l * 3.6, 2.4, 0, C["viga"], MAD)
            o.dc(0.4, 2, 0.4, l * 3.0, 9.0, 0, C["viga"], MAD, g=l * 45, sombra=False)
        o.telhado(7.2, 4.4, 9.4, 40, 0.5, "telha", beiral=1.0, ponta=1.0, caibros=False, fecha=(C["movel"], MAD), viga_frontao=False)
        o.d(8.4, 0.5, 0.5, 0, 8, 0, C["vigaClara"], MAD)
        o.d(2.4, 0.9, 0.9, 0, 7.8, 0, "B59A6A", PANO)
        o.d(0.14, 3.6, 0.14, 0.6, 4.4, 0, "B59A6A", PANO, sombra=False)
        o.d(1.2, 1.2, 1.2, 0.6, 3.4, 0, C["movelClaro"], MAD)
        o.d(1.3, 0.2, 1.3, 0.6, 3.9, 0, C["ferro"], sombra=False)
    # carvalho da praca, com canteiro e bancos
    with o.em(-22, 0, -29):
        for s in (0, 90, 180, 270):
            with o.em(a=s):
                o.b(10.4, 1.4, 1.2, -0.6, 0, 4.6, C["pedra"], SLA)
                o.d(10.5, 0.3, 1.5, -0.6, 1.4, 4.6, C["pedraClara"], SLA)
        o.b(8.2, 1.1, 8.2, 0, 0, 0, "86A640", GRAMA)
        o.flores(0, 0, 16, 3.8, ["E8C04A", "F2EDE0", "D9534F"], 1.0, 2.7)
        o.carvalho(0, 0, 1.35, 1.0, ["7A9C36", "88AA40", "6C8E2E"])
        o.banco(0, 0.25, 7.2, 5, 0, True, h=1.15)  # aqui senta o Velho
        o.banco(7.2, 0.25, 0, 5, 90, True)
    # mural de avisos
    with o.em(18, 0.2, -41, a=-20):
        for l in (-1, 1):
            o.b(0.6, 7.4, 0.6, l * 3.2, 0, 0, C["viga"], MAD)
        o.b(6, 4, 0.35, 0, 2.4, 0, C["movel"], MAD)
        with o.em(0, 7.6, 0):
            for s in (0, 180):
                with o.em(a=s, b=32):
                    o.dc(8, 0.3, 2.0, 0, 0, 0.85, C["telha"], SLA)
        for px, py, w, a, g in ((-1.9, 3.4, 1.3, 1.7, 4), (-0.3, 2.9, 1.1, 1.5, -5), (1.2, 3.8, 1.5, 1.8, 3), (2.2, 2.7, 0.9, 1.1, -8), (-1.6, 2.7, 0.9, 0.6, 6)):
            o.d(w, a, 0.08, px, py, 0.2, ["E9DDBE", "DCCDA8", "F1E8D0"], PANO, g=g, sombra=False)
            o.d(0.16, 0.16, 0.16, px, py + a - 0.25, 0.22, C["vermelho"], sombra=False)
    for px, pz, a in ((-32, 18, 45), (32, 18, 135), (32, -40, 215), (-31, -44, -45), (13, -12, 180), (-13, -12, 0)):
        o.poste_luz(px, pz, a, 0.1)
    o.banco(13, 0.25, -22, 5, -60, True)
    o.banco(13.4, 0.25, -32, 5, -120, True)
    for px, pz in ((6.6, -50.2), (-6.6, -50.2)):  # vasos na frente da taberna
        o.b(2.4, 1.6, 2.4, px, 0.2, pz, C["movel"], MAD)
        o.d(2.6, 0.3, 2.6, px, 1.6, pz, C["viga"], MAD)
        o.arbusto(px, pz, 0.8, 1.8, ["D9534F", "F2EDE0"])
    return o


def portal():
    """Entrada da vila, na estrada do sul, com muro baixo dos dois lados."""
    o = Obra("Portal", 0, 0, 82, 0, 81)
    for l in (-1, 1):
        o.b(4.4, 1.2, 4.4, l * 8.6, 0, 0, C["pedra"][2], SLA)
        for k in range(5):
            o.b(3.6 - 0.2 * (k % 2), 1.7, 3.6 - 0.2 * ((k + 1) % 2), l * 8.6, 1.2 + k * 1.7, 0, C["pedra"], SLA)
        o.d(4.2, 0.6, 4.2, l * 8.6, 9.7, 0, C["pedraClara"][0], SLA)
        o.b(1.2, 5.4, 1.2, l * 8.6, 10.3, 0, C["viga"], MAD)
        o.dc(0.7, 4.4, 0.7, l * 6.9, 13.6, 0, C["viga"], MAD, g=-l * 45)
        with o.em(l * 8.6, 0, 1.8):
            o.lampiao_parede(0, 8, 0, (0.7, 18))
        # estandartes
        with o.em(l * 5.2, 0.25, -0.18):
            o.d(2.5, 0.3, 0.36, 0, 14.2, 0.9, C["ouro"], sombra=False)
            o.d(2.2, 4.6, 0.16, 0, 9.7, 0.9, C["vermelho"], PANO)
            for q in (-1, 1):
                o.d(0.7, 0.9, 0.16, q * 0.75, 8.9, 0.9, C["vermelho"], PANO, sombra=False)
            o.dc(1.0, 1.0, 0.26, 0, 12.2, 0.9, C["ouro"], g=45, sombra=False)
            o.dc(0.45, 0.45, 0.34, 0, 12.2, 0.9, C["vermelho"], g=45, sombra=False)
    o.b(22, 1.1, 1.3, 0, 15.6, 0, C["viga"], MAD)
    o.b(20, 0.7, 1.1, 0, 14.4, 0, C["vigaClara"], MAD)
    o.telhado(21, 4, 16.7, 38, 0.5, "telha", beiral=1.2, ponta=1.2, caibros=False, fecha=(C["movel"], MAD), viga_frontao=False)
    # brasao no centro
    with o.em(0, 14.9, 0.9):
        o.dc(3.0, 3.0, 0.5, 0, 0, 0, C["viga"], MAD, g=45)
        o.dc(2.3, 2.3, 0.7, 0, 0, 0, C["ouro"], g=45)
        o.dc(1.6, 1.6, 0.86, 0, 0, 0, C["vermelhoEscuro"], g=45)
        o.dc(0.6, 0.6, 1.0, 0, 0, 0, C["creme"], g=45)
    for l in (-1, 1):
        o.murinho(l * 10.6, 0, l * 32, 0, 3.4, 1.8)
        o.murinho(l * 32, 0, l * 58, -8, 3.0, 1.8)
        o.b(2.8, 4.6, 2.8, l * 32, -0.3, 0, C["pedra"], SLA)
        o.d(3.2, 0.5, 3.2, l * 32, 4.3, 0, C["pedraClara"], SLA)
        o.b(2.8, 4.2, 2.8, l * 58.4, -0.3, -8, C["pedra"], SLA)
        o.d(3.2, 0.5, 3.2, l * 58.4, 3.9, -8, C["pedraClara"], SLA)
    # placa de madeira na chegada
    with o.em(13.5, 0, 7, a=-18):
        o.b(0.6, 6.4, 0.6, 0, 0, 0, C["viga"], MAD)
        for yy, a, w in ((4.9, 6, 4.4), (3.5, -10, 3.8), (2.1, 4, 4.0)):
            with o.em(0, yy, 0.42, a=a):
                o.d(w, 1.0, 0.24, 0.3 if a > 0 else -0.3, 0, 0, C["movelClaro"], MAD)
                o.dc(0.72, 0.72, 0.22, 0.3 + w / 2 if a > 0 else -0.3 - w / 2, 0.5, 0, C["movelClaro"], MAD, g=45, sombra=False)
    return o


def ponte(z, comp):
    """Ponte de pedra em arco sobre o riacho; o caminho corre em Z."""
    o = Obra("Ponte", 0, 0, z, 0, 91)
    n = 11
    L = comp / n
    for i in range(n):
        u = (i - (n - 1) / 2) / ((n - 1) / 2)
        y = 1.9 * (1 - u * u)
        zz = (i - (n - 1) / 2) * L
        fundo = -3.6 + 2.9 * max(0, 1 - (u * 1.35) ** 2)
        if y - 0.1 - fundo > 0.2:
            o.b(12, y + 0.1 - fundo, L + 0.02, 0, fundo, zz, C["pedra"][i % 2], SLA)
        for k in range(3):
            o.d(3.7, 0.16, L - 0.14, (k - 1) * 3.8, y + 0.1 + 0.01 * k, zz, C["calcada"], SLA, sombra=False)
        for l in (-1, 1):
            o.b(1.4, 2.5, L + 0.02, l * 6.0, y + 0.05, zz, C["pedra"][(i + 1) % 2], SLA)
            o.d(1.9, 0.45, L - 0.06, l * 6.0, y + 2.5, zz, C["pedraClara"], SLA)
            o.d(1.62, o.u(0.7, 1), L * 0.6, l * 6.0, y + o.u(0.4, 1.2), zz + o.u(-0.3, 0.3), C["pedra"], SLA, sombra=False)
    for l in (-1, 1):
        for q in (-1, 1):
            zz = q * (comp / 2 + 0.6)
            o.b(2.6, 5.6, 2.6, l * 6.0, -1, zz, C["pedra"], SLA)
            o.d(3.1, 0.5, 3.1, l * 6.0, 4.6, zz, C["pedraClara"][1], SLA)
            o.lampiao(l * 6.0, 6.87, zz, 1.05, (0.7, 18) if l == q else None)
    return o


def cemiterio(x, z, giro):
    o = Obra("Cemiterio", x, 0, z, giro, 101)
    W, D = 26, 22
    o.murinho(-W / 2, D / 2, -3.4, D / 2, 2.2, 1.2)
    o.murinho(3.4, D / 2, W / 2, D / 2, 2.2, 1.2)
    o.murinho(W / 2, D / 2, W / 2, -D / 2, 2.2, 1.2)
    o.murinho(W / 2, -D / 2, -W / 2, -D / 2, 2.2, 1.2)
    o.murinho(-W / 2, -D / 2, -W / 2, D / 2, 2.2, 1.2)
    for l in (-1, 1):
        o.b(1.8, 6, 1.8, l * 3.6, 0, D / 2, C["pedra"], SLA)
        o.d(2.2, 0.5, 2.2, l * 3.6, 6, D / 2, C["pedraClara"], SLA)
        o.d(1.0, 1.0, 1.0, l * 3.6, 6.5, D / 2, C["pedra"], SLA, a=45)
        for k in (-1, 1):
            o.b(1.6, 3.0, 1.6, l * W / 2, -0.2, k * D / 2, C["pedra"], SLA)
            o.d(1.9, 0.4, 1.9, l * W / 2, 2.8, k * D / 2, C["pedraClara"], SLA)
    for i in range(4):
        for j in range(3):
            px, pz = -9 + i * 6, -7.4 + j * 6
            if (i, j) == (3, 0) or (i, j) == (0, 2):
                continue
            with o.em(px + o.u(-0.4, 0.4), 0, pz, a=o.u(-7, 7), b=o.u(-5, 4)):
                o.b(2.2, 2.2, 0.6, 0, -0.2, 0, C["pedra"], SLA)
                if (i + j) % 2:
                    o.d(1.5, 0.7, 0.58, 0, 1.95, 0, C["pedra"], SLA)
                    o.dc(0.7, 0.7, 0.7, 0, 1.3, 0, C["pedraClara"][1], SLA, g=45, sombra=False)
                else:
                    o.dc(1.55, 1.55, 0.56, 0, 2.0, 0, C["pedra"], SLA, g=45)
                    o.d(1.3, 0.16, 0.7, 0, 1.1, 0, C["pedra"][2], SLA, sombra=False)
                o.d(2.2, 0.26, 3.4, 0, -0.02, 2.2, C["terra"], TERRA, sombra=False)
            if o.r.random() < 0.5:
                o.flores(px, pz + 2, 4, 0.8, ["F2EDE0", "C9B6E0", "E8C04A"], 0.2)
    # arvore seca
    with o.em(9.4, 0, -7):
        o.b(1.6, 8, 1.6, 0, -0.4, 0, "5A4B40", MAD)
        for a, h, c, g in ((0, 6.4, 5, 48), (130, 7.4, 4.4, 40), (240, 5.4, 4, 55), (70, 8.4, 3, 22)):
            with o.em(0, h, 0, a=a):
                o.dc(0.6, c, 0.6, c * 0.36, c * 0.32, 0, "5A4B40", MAD, g=-g)
                p, q = math.radians(g), math.radians(g * 0.4)  # o raminho sai da ponta do galho
                o.dc(0.34, c * 0.5, 0.34, c * (0.36 + 0.48 * math.sin(p) - 0.24 * math.sin(q)), c * (0.32 + 0.48 * math.cos(p) + 0.24 * math.cos(q)), 0, "665648", MAD, g=g * 0.4, sombra=False)
    return o


def ruina(x, y, z, giro):
    """Torre de vigia caida, com degraus ate o que sobrou do alto."""
    o = Obra("Ruina", x, y, z, giro, 111, "Arredores")
    pedra = ["7C7974", "8A867F", "6D6A66", "95918A"]
    S, t = 18, 2.0
    o.b(S + 3, 0.8, S + 3, 0, -0.45, 0, pedra[2], SLA)
    alturas = dict(frente=(9, 3), direita=(15, 11), fundo=(19, 14), esquerda=(6, 17))
    for lado, (x0, z0, x1, z1) in contorno(S, S).items():
        m, L = o.muro_em(x0, z0, x1, z1)
        ponta = t / 2 if lado in ("frente", "fundo") else -t / 2
        a, b = alturas[lado]
        with m, o.em(-ponta):
            LL = L + 2 * ponta
            n = 6
            for i in range(n):
                w = LL / n
                topo = a + (b - a) * i / (n - 1) + o.u(-1.4, 1.4)
                if lado == "frente" and i in (2, 3):
                    if i == 2:
                        topo = 0
                    else:
                        topo = 0
                yy = 0.35
                while yy < topo:
                    hh = o.u(1.8, 2.5)
                    o.b(w, hh, t + o.u(-0.25, 0.25), w * (i + 0.5), yy, 0, pedra, SLA)
                    yy += hh
                if topo and o.r.random() < 0.7:
                    o.d(w - 0.3, 0.24, t + 0.2, w * (i + 0.5), yy, 0, C["musgo"], GRAMA, sombra=False)
    # escada junto a parede do fundo e plataforma
    for i in range(12):
        o.b(1.5, 0.9 + i * 0.95, 4, 7 - i * 1.3, 0.35, -5.9, pedra, SLA)
    o.b(6, 1, 9, -5, 10.8, 0.7, C["movel"], MAD)
    for zz in (4.4, -3.0):
        o.b(1, 10.5, 1, -2.7, 0.35, zz, C["viga"], MAD)
    o.bau(-6.4, 11.8, 3, 90)
    o.fogo(0.5, 0.9, 3.4, 0.7)
    for a in range(6):
        with o.em(0.5, 0.35, 3.4, a=a * 60):
            o.d(0.9, 0.6, 0.7, 0, 0, 1.4, pedra, SLA)
    for a in (20, 80, 140):
        o.d(0.4, 0.4, 2.2, 0.5, 0.36 + a * 0.001, 3.4, C["viga"], MAD, a=a, sombra=False)
    for px, pz, e in ((12, 8, 1), (-12, 11, 0.8), (6, 13, 0.6), (13, -4, 0.7)):  # blocos caidos
        o.c(3 * e, 2 * e, 2.4 * e, px, 0.5 * e, pz, pedra, SLA, a=o.u(0, 90), g=o.u(-14, 14))
        o.c(1.8 * e, 1.5 * e, 1.6 * e, px + 2.6 * e, 0.4 * e, pz + 1.4, pedra, SLA, a=o.u(0, 90), b=o.u(-14, 14))
    return o


def circulo(x, z):
    """Circulo de pedras antigas, com o losango do jogo na pedra do meio."""
    o = Obra("CirculoDePedras", x, 0, z, 15, 121, "Arredores")
    pedra = ["8A8D8C", "7A7E7E", "989B98"]
    for i in range(9):
        with o.em(a=i * 40):
            h = o.u(6, 9.5)
            caida = i == 4
            with o.em(0, 0, 14, b=o.u(-5, 5), c=o.u(-4, 4)):
                if caida:
                    o.c(3, 2, 8, 1, 0.8, 2, pedra, SLA, a=30)
                else:
                    o.b(3.2, h, 2, 0, -0.6, 0, pedra, SLA)
                    o.d(2.4, 0.8, 1.6, 0.2, h - 0.7, 0, pedra, SLA)
                    o.d(3.3, 0.9, 2.1, 0, -0.1, 0, C["musgo"], GRAMA, sombra=False)
    for w, a, y in ((9, 0.5, 0), (9, 0.49, 45)):
        o.b(w, a, w, 0, 0, 0, pedra[1], SLA, a=y)
    o.b(4, 1.6, 4, 0, 0.4, 0, pedra[0], SLA, a=45)
    o.b(2.6, 7, 1.8, 0, 1.6, 0, pedra[2], SLA)
    for l in (-1, 1):
        o.dc(1.4, 1.4, 0.2, 0, 6, l * 0.92, C["azulClaro"], NEON, g=45, sombra=False)
        o.dc(0.8, 0.8, 0.3, 0, 6, l * 0.92, pedra[2], SLA, g=45, sombra=False)
    o.luz(0, 6, 2.5, "8FC4E8", 0.8, 14)
    return o
