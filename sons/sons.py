"""Cada funcao faz uma variacao de um som. i = numero da variacao."""
from base import *


# ---------------------------------------------------------------- cortes no ar
def vento(dur, pico, f0, f1, larg, aco=0.0, corpo=.35, agudo=.25, tremor=.12):
    """o ar cortado: o tom sobe com a velocidade da lamina e cai mais depressa depois que ela passa"""
    s1, s2 = pico * .42, (dur - pico) * .30
    vel = lambda t: np.exp(-.5 * ((t - pico) / (s1 if t < pico else s2)) ** 2)
    fase = u(0, 6)

    def forma(t, f):
        v = vel(t)
        c = f0 + (f1 - f0) * v * (1 if t < pico else .82)
        g = sino(f, c, larg) + corpo * sino(f, c * .42, larg * 1.2) + agudo * v * sino(f, c * 2.7, .55)
        return g * v ** 1.5 * (1 + tremor * np.sin(2 * np.pi * 31 * t + fase))
    y = n(ruido(dur, forma))
    if aco > 0:  # o fio "canta": um assobio fino e desafinado dentro do ar
        t = tempo(dur)
        v = np.exp(-.5 * ((t - pico) / np.where(t < pico, s1, s2)) ** 2)
        f = (f0 + (f1 - f0) * v) * 1.55 * np.where(t < pico, 1, .93)
        chiado = np.cumsum(rng.standard_normal(len(t))) * .035
        y += aco * v ** 3 * np.sin(2 * np.pi * np.cumsum(f) / SR + chiado)
    return y


def corte_leve(i):
    f1 = [2300, 2750, 2050, 2500, 1900, 2950][i]
    return vento(.30 + u(-.02, .03), .11, 420, f1, .50, aco=.10, corpo=.4)


def corte_forte(i):
    f1 = [1500, 1750, 1300, 1620][i]
    return soma(vento(.46, .17, 200, f1, .62, aco=.09, corpo=.8, agudo=.3),
                (vento(.46, .19, 90, 420, .6, agudo=0), 0, .55))


def estocada(i):
    f1 = [3100, 3500, 2800][i]
    return vento(.22, .075, 700, f1, .42, aco=.14, corpo=.3, agudo=.35)


def vento_madeira(i):
    f1 = [1250, 1450, 1080, 1350][i]
    return vento(.29, .11, 260, f1, .6, corpo=.6, agudo=.12, tremor=.2)


def vento_soco(i):
    f1 = [900, 1080, 780, 980][i]
    pano = ruido(.2, lambda t, f: sino(f, 2600, .7) * np.exp(-((t - .06) / .02) ** 2) * .5)
    return soma(n(vento(.21, .08, 220, f1, .65, corpo=.7, agudo=.08, tremor=.25)), (n(pano), 0, .16))


def vento_escudo(i):
    f1 = [560, 660, 490, 610][i]
    return vento(.38, .14, 110, f1, .75, corpo=.9, agudo=.10, tremor=.22)


# ---------------------------------------------------------------- acertos no corpo
def carne(forca_, umido=.6):
    """pano, couro e corpo: baque curto e abafado, com um pouco de umidade no meio"""
    d = .26
    miolo = ruido(d, lambda t, f: (sino(f, 620 * (1 + 1.4 * np.exp(-t / .02)), .75)) * np.exp(-t / (.028 + .014 * forca_)))
    moles = np.zeros(int(d * SR))
    for _ in range(int(7 * umido) + 2):  # graozinhos irregulares
        k, tam = int(u(.004, .075) * SR), int(u(.003, .010) * SR)
        g = faixa(rng.standard_normal(tam), 500, 3200) * np.hanning(tam)
        moles[k:k + tam] += g * u(.3, 1)
    return soma((grave(170 + 30 * forca_, 62 - 8 * forca_, d, .13 + .06 * forca_), 0, .55),
                (n(miolo), 0, 1.2), (n(moles), 0, .5 * umido))


def fatia(dur, f, q):
    """o fio entrando: um rasgo agudo que desce"""
    return n(ruido(dur, lambda t, x: sino(x, f * (.55 + .45 * np.exp(-t / .03)), .62) * min(t / .004, 1) * np.exp(-t / q)))


def acerto_lamina(i):
    y = soma((estalo(.02, 2500, 11000, .012), 0, .7), (fatia(.2, u(4000, 6200), .040), .002, 1.15),
             (carne(.25, .8), .004, .8), (lamina(u(1050, 1300), .3, .8, .22), 0, .07))
    return sala(satura(y, 1.6), .08)


def acerto_lamina_forte(i):
    y = soma((estalo(.03, 1800, 10000, .016), 0, .6), (fatia(.3, u(3200, 4600), .06), .003, 1.2),
             (fatia(.2, u(2000, 2900), .045), .035, .6), (carne(1, 1), .006, 1.0),
             (grave(120, 42, .4, .32, cai=.05), .004, .5), (lamina(u(760, 900), .4, .8, .3), 0, .06))
    return sala(satura(y, 2.0), .10, .35)


def acerto_madeira(i):
    y = soma((tabua(u(320, 460), .2, .07), 0, .8), (estalo(.02, 900, 5200, .014), 0, .7), (carne(.35, .15), .002, 1))
    return sala(satura(y, 1.5), .08)


def acerto_madeira_forte(i):
    y = soma((tabua(u(230, 310), .28, .10), 0, 1), (estalo(.03, 700, 5000, .02), 0, .95), (carne(1, .2), .002, 1.1),
             (grave(115, 44, .35, .28, cai=.05), 0, .42))
    return sala(satura(y, 1.9), .10, .35)


def acerto_punho(i):
    c = u(1350, 1850)
    tapa = ruido(.09, lambda t, f: sino(f, c, .8) * np.exp(-t / .010))
    return sala(satura(soma((n(tapa), 0, 1.2), (carne(.2, .1), .001, 1)), 1.7), .07)


def acerto_punho_forte(i):
    tapa = ruido(.12, lambda t, f: sino(f, 1150, .95) * np.exp(-t / .017))
    y = soma((n(tapa), 0, 1.3), (carne(1, .15), .001, 1.1), (grave(130, 45, .36, .27, cai=.045), 0, .45))
    return sala(satura(y, 2.2), .10, .35)


def acerto_couraca(i):
    """por cima do acerto, quando o alvo veste armadura pesada"""
    bate = estalo(.03, 700, 9000, .012)
    y = soma((por(bate, chapa(u(330, 460), .5, 38, .26)), 0, 1), (por(bate, lamina(u(900, 1200), .4, .8, .35)), .001, .35),
             (grave(180, 90, .15, .1), 0, .4))
    return sala(satura(y, 1.4), .10)


def acerto_boneco(i):
    palha = np.zeros(int(.3 * SR))
    for _ in range(34):
        k, tam = int(abs(rng.normal(0, .06)) * SR), int(u(.0015, .006) * SR)
        if k + tam < len(palha):
            palha[k:k + tam] += faixa(rng.standard_normal(tam), 1800, 8000) * np.hanning(tam) * u(.2, 1)
    y = soma((tabua(u(150, 195), .4, .15), 0, .9), (tabua(u(420, 520), .2, .06), .001, .35), (n(palha), .004, .28),
             (carne(.3, 0), 0, .5), (estalo(.015, 900, 6000, .01), 0, .6))
    return sala(satura(y, 1.5), .08)


def escudada_madeira(i):
    y = soma((tabua(u(135, 175), .4, .14), 0, .9), (tabua(u(380, 460), .2, .07), .002, .4), (carne(.8, .1), 0, .9),
             (estalo(.02, 600, 4500, .015), 0, .8))
    return sala(satura(y, 1.8), .10)


def escudada_metal(i):
    bate = estalo(.03, 300, 7000, .013)
    y = soma((por(bate, chapa(u(190, 250), .7, 36, .45)), 0, 1.4), (carne(.9, .1), 0, 1), (grave(140, 60, .25, .18), 0, .25))
    return sala(satura(y, 1.7), .11)


# ---------------------------------------------------------------- defesa
def choque(a, b, abafa, repique):
    """duas laminas: batem, escorregam um fio e batem de novo"""
    dur = .9
    r1, r2 = lamina(a, dur, 1.0, abafa), lamina(b, dur, .95, abafa * .8)
    bate = estalo(.02, 1200, 14000, .008)
    atrito = ruido(.09, lambda t, f: sino(f, 5200, .7) * np.exp(-t / .03))
    return soma((por(bate, r1), 0, 1), (por(bate, r2), .0015, .8), (por(estalo(.012, 2500, 14000, .006), r2), repique, .32),
                (por(estalo(.01, 2500, 14000, .005), r1), repique * 2.1, .14), (por(atrito, r1), .004, .28),
                (estalo(.015, 2000, 12000, .008), 0, .5), (grave(210, 110, .12, .08), 0, .45))


def bloqueio_espada(i):
    a = [610, 700, 560, 760, 655][i]
    return sala(satura(choque(a, a * u(1.17, 1.4), 1.15, u(.022, .034)), 1.5), .13, .45, 5000)


def bloqueio_escudo_metal(i):
    bate = estalo(.03, 500, 9000, .011)
    b = [205, 240, 180, 225, 260][i]
    y = soma((por(bate, chapa(b, .9, 44, .7)), 0, 1.25), (por(bate, lamina(u(820, 1050), .7, .85, .6)), .001, .5),
             (grave(150, 72, .25, .17), 0, .5), (por(estalo(.01, 1500, 9000, .006), chapa(b * 1.5, .4, 24, .2)), u(.024, .04), .22))
    return sala(satura(y, 1.6), .12, .4)


def bloqueio_madeira(i):
    b = [230, 270, 205, 250, 295][i]
    y = soma((tabua(b, .4, .13), 0, 1), (tabua(b * 2.3, .2, .06), .001, .45), (estalo(.02, 900, 7000, .011), 0, .55),
             (grave(140, 78, .18, .12), 0, .55), (tabua(b * 1.2, .2, .07), u(.026, .04), .2))
    return sala(satura(y, 1.6), .10)


def bloqueio_punho(i):
    c = u(800, 1150)
    seco = ruido(.09, lambda t, f: sino(f, c, .7) * np.exp(-t / .013))
    return sala(satura(soma((n(seco), 0, 1.2), (grave(190, 95, .16, .1), 0, .7)), 1.5), .07)


def quebra(i):
    """a guarda se abre: pancada funda, estalo e um resto que desaba"""
    b = [150, 128, 170][i]
    cacos = np.zeros(int(.6 * SR))
    for _ in range(26):
        k, tam = int((.02 + abs(rng.normal(0, .13))) * SR), int(u(.003, .014) * SR)
        if k + tam < len(cacos):
            cacos[k:k + tam] += faixa(rng.standard_normal(tam), 500, 5200) * np.hanning(tam) * u(.15, 1) * np.exp(-k / SR / .15)
    bate = estalo(.05, 250, 8000, .02)
    y = soma((grave(210, 38, .7, .5, cai=.05), 0, .7), (por(bate, chapa(b, .9, 40, .6, 4200)), 0, 1.2), (n(cacos), 0, .9),
             (estalo(.04, 800, 9000, .025), 0, .7), (vento(.5, .05, 150, 900, .9, agudo=0), .01, .35))
    return sala(satura(y, 2.3), .16, .55)


# ---------------------------------------------------------------- sacar, guardar, erguer
def raspa(dur, f0, f1, a, forca_env):
    """aco correndo na boca da bainha"""
    grao = ruido(dur, lambda t, f: sino(f, f0 + (f1 - f0) * min(t / dur, 1), .75) * forca_env(t))
    k = np.repeat(rng.uniform(.45, 1, int(dur * 260) + 2), SR // 260 + 1)[:len(grao)]
    grao = grao * k
    return soma((n(grao), 0, .6), (por(grao, lamina(a, .5, 1.0, .5)), 0, .75))


def sacar(i):
    a = [820, 930, 760][i]
    y = soma((estalo(.02, 700, 4500, .012), 0, .25),
             (raspa(.21, 3000, 6800, a, lambda t: (t / .16) ** 1.3 if t < .16 else np.exp(-(t - .16) / .018)), .005, .8),
             (por(estalo(.01, 2500, 13000, .006), lamina(a, .9, .95, 1.0)), .172, .34))
    return sala(y, .13, .45, 5500)


def guardar(i):
    a = [760, 850, 700][i]
    y = soma((raspa(.17, 6000, 2600, a, lambda t: min(t / .02, 1) * (1 - .55 * t / .17)), 0, .5),
             (tabua(u(260, 320), .2, .07), .135, .75), (grave(170, 90, .12, .08), .135, .5),
             (por(estalo(.01, 1500, 9000, .006), lamina(a * 1.3, .3, .8, .2)), .137, .3))
    return sala(y, .09)


def sacar_madeira(i):
    roca = ruido(.2, lambda t, f: sino(f, 1500 + 2500 * t / .2, .8) * (t / .15 if t < .15 else np.exp(-(t - .15) / .015)))
    return sala(soma((n(roca), 0, .7), (tabua(u(520, 640), .2, .07), .15, .3)), .08)


def guardar_madeira(i):
    roca = ruido(.15, lambda t, f: sino(f, 3300 - 1900 * t / .15, .8) * min(t / .02, 1) * (1 - .5 * t / .15))
    return sala(soma((n(roca), 0, .5), (tabua(u(250, 310), .22, .08), .135, .9), (grave(150, 85, .1, .07), .135, .4)), .08)


def pano(dur, f, golpes):
    """roupa que estica: sopros curtos de ruido macio"""
    def forma(t, x):
        return sino(x, f, .85) * sum(g * np.exp(-((t - c) / l) ** 2) for c, l, g in golpes)
    return n(ruido(dur, forma))


def punhos(i):
    return soma((pano(.24, u(1500, 2100), [(.05, .02, 1), (.13, .025, .8)]), 0, .8), (grave(150, 90, .08, .06), .12, .35))


def pegar_escudo(i):
    y = soma((pano(.34, 1300, [(.05, .03, .8), (.2, .03, 1)]), 0, .55), (tabua(u(200, 240), .2, .08), .2, .7),
             (por(estalo(.01, 800, 6000, .008), chapa(420, .25, 20, .14)), .203, .2), (estalo(.02, 500, 3000, .012), .06, .3))
    return sala(y, .08)


def erguer(i):
    y = soma((pano(.18, u(1700, 2300), [(.035, .018, 1), (.08, .02, .5)]), 0, .8), (tabua(u(420, 520), .1, .04), .055, .3),
             (grave(160, 100, .08, .06), .05, .35))
    return y


# ---------------------------------------------------------------- pesado carregando
def carga(i):
    """tensao que cresce ate 0.9 s e segura ate 1.75 s; o jogo corta quando o golpe sai"""
    d = 1.85
    cresce = lambda t: min(t / .9, 1) ** 1.6
    ar = ruido(d, lambda t, f: (sino(f, 260 + 520 * cresce(t), .5) + .25 * sino(f, 2400 + 1600 * cresce(t), .4) * cresce(t))
               * (.06 + cresce(t)) * (1 + .22 * cresce(t) * np.sin(2 * np.pi * 9.5 * t)))
    t = tempo(d)
    k = np.minimum(t / .9, 1) ** 1.6
    fundo = np.sin(2 * np.pi * np.cumsum(58 + 26 * k) / SR + .5 * np.sin(2 * np.pi * 9.5 * t) * k) * k
    return bordas(soma((n(ar), 0, 1), (fundo, 0, .1)), .02, .12)


def carga_cheia(i):
    """a ponta acende: um brilho curto de aco, com o fundo que confirma"""
    a = [1480, 1660][i]
    y = soma((por(estalo(.012, 2500, 14000, .008), lamina(a, .9, .9, 1.2)), 0, 1), (grave(130, 70, .25, .2, .004), 0, .3),
             (n(ruido(.3, lambda t, f: sino(f, 7000, .5) * np.exp(-t / .05))), 0, .22))
    return sala(y, .16, .5, 6500)


# ---------------------------------------------------------------- corpo
def terra(dur, golpes):
    """pe e corpo no chao: baque macio e areia"""
    y = np.zeros(int(dur * SR))
    for c, q, g in golpes:
        a = u(1500, 2300)
        areia = n(ruido(.12, lambda t, f: sino(f, a, .95) * min(t / .003, 1) * np.exp(-t / q)))
        parte = soma((grave(120 + 30 * g, 58, .13, .09), 0, .6), (areia, .001, .8)) * g
        k = int(c * SR)
        parte = parte[:len(y) - k]
        y[k:k + len(parte)] += parte
    return y


def passo(i):
    y = soma((terra(.42, [(.012, .024, 1), (.27 + u(-.01, .02), .018, .55)]), 0, 1),
             (vento(.34, .09, 180, u(620, 800), .75, corpo=.6, agudo=.05), 0, .38),
             (pano(.3, u(1700, 2300), [(.05, .03, 1), (.24, .025, .6)]), 0, .22))
    return sala(y, .06)


def rolamento(i):
    arrasta = ruido(.62, lambda t, f: (sino(f, 950, .9) + .4 * sino(f, 3000, .7)) * np.exp(-((t - .33) / .12) ** 2) * (1 + .5 * np.sin(2 * np.pi * 17 * t)))
    y = soma((terra(.78, [(.01, .02, .5), (.22 + u(-.01, .01), .03, .95), (.33, .03, .5), (.56 + u(-.01, .02), .026, .8)]), 0, 1),
             (n(arrasta), 0, .34), (vento(.6, .2, 140, u(480, 600), .8, corpo=.7, agudo=0), 0, .4),
             (pano(.7, 1900, [(.1, .04, .7), (.3, .05, 1), (.55, .04, .7)]), 0, .22))
    return sala(y, .07)


def queda(i):
    y = soma((terra(.9, [(.0, .03, .6), (.17 + u(-.02, .02), .05, 1.25), (.36 + u(-.03, .03), .03, .5)]), 0, 1),
             (grave(95, 40, .4, .3, cai=.06), .17, .4), (pano(.7, 1300, [(.05, .05, .7), (.2, .06, 1), (.4, .06, .5)]), 0, .25))
    return sala(satura(y, 1.5), .09)


def folego(i):
    """uma respiracao de quem zerou o vigor: puxa o ar e solta"""
    k = [1, 1.07, .94, 1.02][i]
    puxa = ruido(.36, lambda t, f: (sino(f, 1500 * k, .30) + .7 * sino(f, 2900 * k, .28) + .3 * sino(f, 5200, .5)) * np.sin(np.pi * min(t / .36, 1)) ** 1.4)
    solta = ruido(.42, lambda t, f: (sino(f, 720 * k, .36) + .6 * sino(f, 1350 * k, .30) + .22 * sino(f, 2700 * k, .4))
                  * min(t / .05, 1) * np.exp(-t / .15))
    return soma((n(puxa), 0, .55), (n(solta), .40, .9))


# ---------------------------------------------------------------- fogo (magia)
def crepita(dur, quantos, forma=lambda t: 1):
    """estalinhos de lenha: secos, curtos e sem compasso"""
    y = np.zeros(int(dur * SR))
    for _ in range(quantos):
        t, tam = u(0, dur - .03), u(.0015, .008)
        a = u(900, 3200)
        x = n(estalo(tam * 3, a, a * u(2, 4), tam)) * u(.12, 1) ** 1.8 * forma(t)
        k = int(t * SR)
        x = x[:len(y) - k]
        y[k:k + len(x)] += x
    return y


def labareda(dur, forma, tom=1.0, bate=9):
    """o corpo do fogo: um sopro grave que treme sem compasso, com ar por cima"""
    k = np.interp(np.linspace(0, 1, 400), np.linspace(0, 1, int(dur * bate) + 2), rng.uniform(.45, 1.15, int(dur * bate) + 2))
    treme = lambda t: k[min(int(t / dur * 400), 399)]
    return n(ruido(dur, lambda t, f: (sino(f, 210 * tom, .75) + .42 * sino(f, 620 * tom, .8) * treme(t) + .12 * sino(f, 2600, .9)) * treme(t) * forma(t)))


def fogo_acende(i):
    """o fogo pega: puxa o ar e abre numa labareda"""
    k = [1, 1.12, .9][i]
    puxa = ruido(.3, lambda t, f: sino(f, 380 * k + 2600 * (t / .2) ** 2, .5) * min(t / .16, 1) ** 2 * (1 if t < .19 else np.exp(-(t - .19) / .02)))
    abre = labareda(.62, lambda t: min(t / .03, 1) * np.exp(-t / .2), k * 1.25)
    y = soma((n(puxa), 0, .5), (abre, .13, 1), (grave(120 * k, 55, .3, .25, .012, .06), .14, .5),
             (crepita(.7, 26, lambda t: np.exp(-t / .3)), .14, .5))
    return sala(y, .08, .4)


def fogo_chama(i):
    """na palma da mao: um trecho entra por cima do fim do outro"""
    k = [1, 1.35, .78, 1.6][i]
    dur = 1.7
    borda = lambda t: min(t / .12, 1, max(dur - t, 0) / .12)
    return soma((labareda(dur, borda, k * 1.15, 11), 0, .8), (crepita(dur, [30, 18, 40, 24][i], borda), 0, .75))


def fogo_lanca(i):
    """sai da mao: o sopro da labareda por cima do ar cortado"""
    k = [1, 1.12, .9][i]
    foge = lambda t: min(t / .07, 1) * np.exp(-max(t - .09, 0) / .17)
    return sala(soma((labareda(.75, foge, 1.7 * k, 16), 0, 1), (vento(.5, .13, 170, 900 * k, .8, corpo=.7, agudo=.12), 0, .7),
                     (grave(95 * k, 48, .3, .22, .03, .08), .04, .4), (crepita(.7, 16, foge), .05, .35)), .09, .4)


def fogo_explode(i):
    """a explosao: estouro seco, um grave que desce e o fogo que rola e se desfaz em brasa"""
    k = [1, 1.3, .8][i]
    estoura = estalo(.16, 90, [7500, 5200, 9500][i], .11)
    rola = labareda(1.35, lambda t: min(t / .012, 1) * (np.exp(-t / .22) + .25 * np.exp(-t / .5)), .8 * k, 13)
    y = soma((grave(150 * k, 36, .95, .7, .003, .07), 0, .8), (n(estoura), 0, .95), (rola, .008, [1.5, 1.9, 1.3][i]),
             (vento(.7, .07, 110, 700 * k, 1, corpo=.9, agudo=.1), 0, .4), (crepita(1.5, 60, lambda t: min(t / .1, 1) * np.exp(-t / .55)), .06, .42))
    return sala(satura(y, 2.1), .2, .9, 2600)


def circulo_arcano(i):
    """o circulo se abre: um zumbido grave de duas notas que sobe com ele, sinos longe, e o ar puxado para dentro no fim"""
    k, dur = [1, 1.06][i], 1.12
    cresce = lambda t: min(t / .12, 1) * (.35 + .65 * (t / dur) ** 1.6) * min(max(dur - t, 0) / .03, 1)
    t = np.arange(int(dur * SR)) / SR
    fase = 2 * np.pi * np.cumsum(74 * k * (1 + .5 * (t / dur) ** 2)) / SR
    env = np.array([cresce(x) for x in t])
    zumbe = sum(np.sin(fase * m + d) * a for m, a, d in ((1, 1, 0), (1.5, .55, 1), (2.01, .5, 2), (3.02, .22, .5), (4.5, .1, 0)))
    zumbe *= env * (1 + .3 * np.sin(2 * np.pi * (7 + 9 * t / dur) * t))
    sinos = np.zeros(len(t))
    for j in range(7):
        a = int((.05 + j * .13) * SR)
        x = t[:len(t) - a]
        sinos[a:] += np.sin(2 * np.pi * 523 * k * [1, 1.189, 1.498, 1.782, 2, 2.378, 2.997][j] * x) * np.exp(-x / .16) * np.minimum(x / .004, 1)
    puxa = ruido(dur, lambda s, f: sino(f, 300 * k + 3200 * (s / dur) ** 3, .6) * (s / dur) ** 2.2 * min(max(dur - s, 0) / .03, 1))
    return sala(soma((n(zumbe), 0, 1), (n(sinos), 0, .16), (n(puxa), 0, .6), (crepita(dur, 24, cresce), 0, .25)), .12, .5)


def fogo_pilar(i):
    """o pilar: um estouro fundo e o rugido da coluna, que se segura mais de um segundo e desaba"""
    k, dur = [1, 1.18, .88][i], 2.1
    arde = lambda t: min(t / .015, 1) * (1 if t < 1 else np.exp(-(t - 1) / .28)) * (.75 + .5 * np.exp(-t / .15))
    y = soma((grave(135 * k, 30, 1.1, .8, .003, .1), 0, .9), (n(estalo(.18, 80, 6500 * k, .12)), 0, .85),
             (labareda(dur, arde, .62 * k, 15), .005, 1.5), (labareda(dur, arde, 1.5 * k, 22), .03, .55),
             (vento(1.5, .16, 130, 1100 * k, 1.6, corpo=.9, agudo=.12), 0, .5), (crepita(dur, 70, lambda t: min(t / .1, 1) * np.exp(-max(t - .9, 0) / .4)), .05, .4))
    return sala(satura(y, 2), .2, .9, 2600)



# ---------------------------------------------------------------- arco e flecha
def arco_puxa(i):
    """a corda vindo ate o rosto: a madeira range em estalinhos cada vez mais juntos e agudos, e a corda estica"""
    dur, k = .36, [1, 1.12, .9][i]
    y = np.zeros(int((dur + .15) * SR))
    c = .015
    while c < dur:
        q = c / dur
        e = tabua(u(300, 360) * k * (1 + .5 * q), .07, .035) * (.35 + .65 * q) * u(.5, 1)
        a = int(c * SR)
        y[a:a + len(e)] += e
        c += (.034 - .019 * q) * u(.7, 1.3)
    fio = ruido(dur, lambda t, f: sino(f, (900 + 900 * t / dur) * k, .35) * np.sin(np.pi * min(t / dur, 1)) ** .8)
    return sala(soma((n(y), 0, .8), (n(fio), 0, .35), (pano(.3, 1700, [(.08, .05, 1)]), 0, .2)), .06)


def arco_solta(i):
    """a corda bate no lugar: um tapa seco, a corda vibrando grave por um instante e a flecha indo embora"""
    k = [1, 1.09, .92, 1.04][i]
    t = tempo(.3)
    f = 118 * k * (1 + .10 * np.exp(-t / .02))  # comeca esticada, um pouco mais aguda
    fase = 2 * np.pi * np.cumsum(f) / SR
    corda = sum(np.sin(h * fase + u(0, 6)) * np.exp(-6.9 * t / (.24 / h ** .5)) / h ** .9 for h in range(1, 9))
    sopro = ruido(.34, lambda t, f: sino(f, 3400 * k * np.exp(-t / .22), .6) * min(t / .02, 1) * np.exp(-t / .07))
    y = soma((n(corda), .002, .75), (estalo(.02, 900, 7000, .012), 0, .6), (tabua(430 * k, .16, .06), .001, .6),
             (grave(150, 75, .1, .07), 0, .4), (n(sopro), .008, .42))
    return sala(y, .1)


def flecha_acerta(i):
    """a ponta entra no corpo: baque curto e seco, com a haste que ainda treme"""
    k = [1, 1.1, .92, 1.05][i]
    y = soma((carne(.8, .5), 0, .9), (estalo(.012, 1200, 8000, .008), 0, .5), (tabua(640 * k, .16, .07), .003, .45),
             (n(fatia(.07, 3000, .03)), .001, .3))
    return sala(y, .07)


def flecha_crava(i):
    """no chao ou na madeira: a ponta finca e a haste vibra"""
    k = [1, 1.14, .9, 1.06][i]
    t = tempo(.24)
    treme = np.sin(2 * np.pi * 205 * k * t) * (.6 + .4 * np.sin(2 * np.pi * 34 * t)) * np.exp(-6.9 * t / .2)
    y = soma((tabua(300 * k, .25, .09), 0, .9), (estalo(.015, 900, 6000, .01), 0, .55), (grave(170, 80, .12, .08), 0, .5), (treme, .004, .4))
    return sala(y, .09)


# nome: (funcao, quantas variacoes, instante em que o golpe do som acontece)
LISTA = {
    'CorteLeve': (corte_leve, 6, .11), 'CorteForte': (corte_forte, 4, .17), 'Estocada': (estocada, 3, .075),
    'VentoMadeira': (vento_madeira, 4, .11), 'VentoSoco': (vento_soco, 4, .08), 'VentoEscudo': (vento_escudo, 4, .14),
    'AcertoLamina': (acerto_lamina, 5, 0), 'AcertoLaminaForte': (acerto_lamina_forte, 4, 0),
    'AcertoMadeira': (acerto_madeira, 4, 0), 'AcertoMadeiraForte': (acerto_madeira_forte, 3, 0),
    'AcertoPunho': (acerto_punho, 5, 0), 'AcertoPunhoForte': (acerto_punho_forte, 3, 0),
    'AcertoCouraca': (acerto_couraca, 4, 0), 'AcertoBoneco': (acerto_boneco, 5, 0),
    'EscudadaMadeira': (escudada_madeira, 4, 0), 'EscudadaMetal': (escudada_metal, 4, 0),
    'BloqueioEspada': (bloqueio_espada, 5, 0), 'BloqueioEscudoMetal': (bloqueio_escudo_metal, 5, 0),
    'BloqueioMadeira': (bloqueio_madeira, 5, 0), 'BloqueioPunho': (bloqueio_punho, 4, 0),
    'QuebraDefesa': (quebra, 3, 0),
    'Sacar': (sacar, 3, 0), 'Guardar': (guardar, 3, .135), 'SacarMadeira': (sacar_madeira, 3, 0), 'GuardarMadeira': (guardar_madeira, 3, .135),
    'Punhos': (punhos, 3, 0), 'PegarEscudo': (pegar_escudo, 3, 0), 'ErguerGuarda': (erguer, 4, 0),
    'Carga': (carga, 2, 0), 'CargaCheia': (carga_cheia, 2, 0),
    'Passo': (passo, 4, 0), 'Rolamento': (rolamento, 3, 0), 'Queda': (queda, 3, 0), 'Folego': (folego, 4, 0),
    'FogoAcende': (fogo_acende, 3, 0), 'FogoChama': (fogo_chama, 4, 0), 'FogoLanca': (fogo_lanca, 3, 0), 'FogoExplode': (fogo_explode, 3, 0),
    'CirculoArcano': (circulo_arcano, 2, 0), 'FogoPilar': (fogo_pilar, 3, 0),
    'ArcoPuxa': (arco_puxa, 3, 0), 'ArcoSolta': (arco_solta, 4, 0), 'FlechaAcerta': (flecha_acerta, 4, 0), 'FlechaCrava': (flecha_crava, 4, 0),
}
