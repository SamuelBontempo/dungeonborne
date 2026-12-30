"""Base do gerador do mapa: molduras (posicao + giro), blocos e as pecas que se repetem nas construcoes.

Medidas em studs. Dentro de uma Obra tudo e escrito em volta da origem dela: +X direita, +Y cima e +Z a FRENTE.
O personagem tem 5 de altura; porta de 8 x 4.6 e teto a partir de 10 deixam a camera caber.
"""
import math
import random

import numpy as np

MAD, SLA, LISO, PANO, GRAMA, NEON = "Wood", "Slate", "SmoothPlastic", "Fabric", "Grass", "Neon"
TERRA, REBOCO, PARALELO, TABUA = "Ground", "Sandstone", "Cobblestone", "WoodPlanks"

C = dict(
    viga="4A3020", vigaClara="6A472C", movel="7A4D2C", movelClaro="946038", porta="6B4327",
    pedra=["77737A", "85807F", "6B6870", "8E8984"], pedraClara=["A39C90", "B0A99B", "979086", "BBB3A4"],
    calcada=["8F887E", "9C9488", "837C74", "A79F91", "8A8580"], argamassa="6A6156",
    tabua=["7C5434", "88603C", "70492C", "8F6741"],
    ferro="2B2C34", aco="A9AEB6", latao="B98A3C", ouro="D9A441",
    telha=["8C4630", "9A5038", "7E3D2A", "A55B40"], ardosia=["4C5666", "566173", "434C5B", "606C7E"],
    palha=["DDA73F", "CF9936", "E6B44E", "BF8B30"], musgo="7E9238",
    vermelho="8E2B2B", vermelhoEscuro="6B1F22", azul="35567E", azulClaro="5C82A8", verde="4C6B3C", creme="E6D8B8",
    cera="F0E3C4", brasa="FF7A24", luz="FFA23A", vidro="F2C879", breu="1C1512",
    terra="8A6040", terraEscura="553A27", caminho=["C29A68", "B68E5D", "CBA573", "AD8556"],
    agua="3E8CAE", espuma="E8F6FA",
)


def rx(a):
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def ry(a):
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def rz(a):
    c, s = math.cos(math.radians(a)), math.sin(math.radians(a))
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def objeto(f):
    """Marca as pecas de um movel ou de uma planta como um objeto so."""
    def g(self, *a, **k):
        if self.obj:
            return f(self, *a, **k)
        self.quantos += 1
        self.obj = f"{f.__name__}{self.quantos}"
        try:
            return f(self, *a, **k)
        finally:
            self.obj = None
    return g


class Obra:
    """Um Model do mapa. `em` abre uma moldura nova dentro da atual."""

    def __init__(self, nome, x=0.0, y=0.0, z=0.0, giro=0.0, semente=1, grupo="Vila"):
        self.nome, self.grupo, self.pecas = nome, grupo, []
        self.pilha = [(np.array([x, y, z], float), ry(giro))]
        self.r = random.Random(semente)
        self.sub, self.portas = None, 0  # nome do Model de dentro (pas do moinho, portas)
        self.obj, self.quantos = None, 0  # objeto a que a peca pertence (mesa 3...): o confere.py usa

    # ---- molduras
    def em(self, x=0.0, y=0.0, z=0.0, a=0.0, b=0.0, c=0.0):
        p, r = self.pilha[-1]
        self.pilha.append((p + r @ np.array([x, y, z], float), r @ ry(a) @ rx(b) @ rz(c)))
        return self

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.pilha.pop()

    # ---- pecas
    def c(self, sx, sy, sz, x, y, z, cor, mat=LISO, a=0, b=0, g=0, **op):
        """Bloco pelo centro. a, b, g = giro em Y, X e Z."""
        if isinstance(cor, (list, tuple)):
            cor = self.r.choice(cor)
        p, r = self.pilha[-1]
        q = dict(s=(sx, sy, sz), p=p + r @ np.array([x, y, z], float), r=r @ ry(a) @ rx(b) @ rz(g),
                 cor=cor, mat=mat, sub=self.sub, obj=self.obj)
        q.update(op)
        assert min(sx, sy, sz) >= 0.05, (self.nome, sx, sy, sz)
        self.pecas.append(q)
        return q

    def b(self, sx, sy, sz, x, y, z, cor, mat=LISO, **op):
        """Bloco apoiado: y e a face de baixo."""
        return self.c(sx, sy, sz, x, y + sy / 2, z, cor, mat, **op)

    def d(self, *a, **op):
        """Detalhe apoiado: nao colide."""
        return self.b(*a, colide=False, **op)

    def dc(self, *a, **op):
        return self.c(*a, colide=False, **op)

    def cunha(self, sx, sy, sz, x, y, z, cor, mat=LISO, **op):
        """Cunha apoiada: alta no lado +Z."""
        return self.b(sx, sy, sz, x, y, z, cor, mat, forma="W", **op)

    def u(self, a, b):
        return self.r.uniform(a, b)

    def tom(self, cor, quanto=0.06):
        """A mesma cor um pouco mais clara ou escura."""
        f = 1 + self.u(-quanto, quanto)
        return "".join(f"{max(0, min(255, round(int(cor[i:i + 2], 16) * f))):02X}" for i in (0, 2, 4))

    def luz(self, x, y, z, cor="FFCB98", brilho=0.8, alcance=18, sombra=True):
        """sombra=False: so para as de fora, onde nao ha parede que precise segurar a luz."""
        return self.c(0.2, 0.2, 0.2, x, y, z, cor, colide=False, invisivel=True, luz=(cor, brilho, alcance, sombra))

    def fogo(self, x, y, z, escala, luz=True):
        """Chama de cubinhos; quem anima e o VilaViva, no cliente."""
        return self.c(0.2, 0.2, 0.2, x, y, z, C["brasa"], colide=False, invisivel=True, tag="VilaFogo",
                      escala=escala, luz=("FF9A4A", 1.0, 20, True) if luz else None)

    def fumaca(self, x, y, z, escala=1.0):
        return self.c(0.2, 0.2, 0.2, x, y, z, "B8B4B0", colide=False, invisivel=True, tag="VilaFumaca", escala=escala)

    # ---- paredes
    def muro_em(self, x0, z0, x1, z1, y=0.0):
        """Moldura de parede: x corre de (x0,z0) a (x1,z1) e +Z e o lado de fora (contorno anti-horario visto de cima)."""
        dx, dz = x1 - x0, z1 - z0
        return self.em(x0, y, z0, a=math.degrees(math.atan2(-dz, dx))), math.hypot(dx, dz)

    def cheio(self, L, y0, h, t, vaos, cor, mat, de=0.0):
        """Parede com vaos [(centro, y, largura, altura)], em pecas que nao se cruzam."""
        x = de
        for cx, vy, vw, vh in sorted(vaos):
            if vy >= y0 + h - 0.01 or vy + vh <= y0 + 0.01:
                continue
            a, b = cx - vw / 2, cx + vw / 2
            if a - x > 0.05:
                self.b(a - x, h, t, (a + x) / 2, y0, 0, cor, mat)
            if vy - y0 > 0.05:
                self.b(vw, vy - y0, t, cx, y0, 0, cor, mat)
            if y0 + h - vy - vh > 0.05:
                self.b(vw, y0 + h - vy - vh, t, cx, vy + vh, 0, cor, mat)
            x = b
        if L - x > 0.05:
            self.b(L - x, h, t, (L + x) / 2, y0, 0, cor, mat)

    def pedras_soltas(self, L, y0, h, t, vaos, cores, quantas, mat=SLA, dentro=False):
        """Pedras que saltam um pouco da parede, para ela nao ser uma chapa lisa."""
        feitas = []
        for _ in range(quantas * 6):
            if len(feitas) >= quantas:
                break
            w, a = self.u(1.3, 2.6), self.u(0.7, 1.15)
            if h < a + 0.3 or L < w + 0.6:
                return
            x, y = self.u(w / 2 + 0.2, L - w / 2 - 0.2), y0 + self.u(0.1, h - a - 0.1)
            if any(abs(x - v[0]) < v[2] / 2 + w / 2 + 0.8 and y < v[1] + v[3] + 1 and y + a > v[1] - 0.8 for v in vaos):
                continue
            if any(abs(x - q[0]) < (w + q[2]) / 2 + 0.15 and abs(y - q[1]) < 1.2 for q in feitas):
                continue
            feitas.append((x, y, w))
            salto = self.u(0.12, 0.3)
            if dentro:
                self.d(w, a, t + 2 * salto, x, y, 0, cores, mat, sombra=False)
            else:
                self.d(w, a, 0.5, x, y, t / 2 - 0.25 + salto, cores, mat, sombra=False)

    def enxaimel(self, L, y0, h, t, vaos, cor, passo=5.0, meio=None, x_de=0.0, cruz=True):
        """Madeira aparente: postes, travessas e escoras. Aparece dos dois lados da parede."""
        n = max(1, round((L - x_de) / passo))
        xs = [x_de + (L - x_de) * i / n for i in range(n + 1)]
        livres = [x for x in xs[1:-1] if all(abs(x - v[0]) > v[2] / 2 + 0.75 for v in vaos)]
        for x in livres:
            self.d(0.75, h, t + 0.4, x, y0, 0, self.tom(cor), MAD)
        for y in (y0, y0 + h - 0.8):
            x = x_de
            for v in sorted(vaos) + [(L + 99, 0, 0, 0)]:
                fim = min(L, v[0] - v[2] / 2)
                if v[1] < y + 0.8 and v[1] + v[3] > y or v[0] > L:
                    if fim - x > 0.1:
                        self.d(fim - x, 0.8, t + 0.52, (x + fim) / 2, y, 0, cor, MAD)
                    x = v[0] + v[2] / 2
        if not cruz:
            return
        bordas = sorted([x_de, L] + livres + [v[0] - v[2] / 2 for v in vaos] + [v[0] + v[2] / 2 for v in vaos])
        for i, (a, b) in enumerate(zip(bordas, bordas[1:])):
            meio_x, w = (a + b) / 2, b - a
            if not 2.4 < w < 7 or any(abs(meio_x - v[0]) < v[2] / 2 for v in vaos):
                continue
            lado = 1 if meio_x < L / 2 else -1
            alto = h - 1.6
            ang = math.degrees(math.atan2(alto, w))
            comp = math.hypot(alto, w) - 0.7
            self.dc(comp, 0.55, t + 0.24, meio_x, y0 + h / 2, 0, self.tom(cor), MAD, g=lado * ang, sombra=False)

    @objeto
    def janela(self, x, y, w, h, t, cor, folhas=None, flores=False, aceso=True):
        """Preenche um vao de janela: moldura, vidro, cruzeta, peitoril, folhas abertas e floreira."""
        p = t + 0.62
        for l in (-1, 1):
            self.d(0.4, h + 0.4, p, x + l * (w / 2), y - 0.2, 0, cor, MAD)
        self.d(w - 0.4, 0.4, p - 0.06, x, y + h - 0.2, 0, cor, MAD)
        self.d(w + 1, 0.4, p + 0.5, x, y - 0.35, 0.1, cor, MAD)
        self.b(w - 0.4, h - 0.2, 0.14, x, y, 0, C["vidro"] if aceso else "9CB4C0", LISO, transp=0.35 if aceso else 0.45, sombra=False)
        self.d(0.2, h - 0.2, 0.34, x, y, 0, cor, MAD, sombra=False)
        self.d(w - 0.4, 0.2, 0.3, x, y + h * 0.5, 0, cor, MAD, sombra=False)
        if folhas:
            fw = w / 2 + 0.05
            for l in (-1, 1):
                fx = x + l * (w / 2 + 0.25 + fw / 2)
                self.d(fw, h + 0.3, 0.22, fx, y - 0.15, t / 2 + 0.38, self.tom(folhas), MAD)
                for yy in (0.35, h - 0.65):
                    self.d(fw - 0.2, 0.3, 0.16, fx, y + yy, t / 2 + 0.52, C["vigaClara"], MAD, sombra=False)
        if flores:
            zf = t / 2 + 0.95
            self.d(w + 0.5, 0.75, 0.9, x, y - 1.1, zf, C["movel"], MAD)
            self.d(w + 0.2, 0.2, 0.6, x, y - 0.45, zf, C["terraEscura"], TERRA, sombra=False)
            for i in range(int(w / 0.62)):
                fx = x - w / 2 + 0.35 + i * 0.66
                alto = self.u(0.3, 0.6)
                self.d(0.5, alto, 0.5, fx, y - 0.3, zf, ["6E9034", "7C9E3C"], GRAMA, sombra=False)
                self.d(0.36, 0.3, 0.36, fx, y - 0.35 + alto, zf, flores, LISO, a=self.u(0, 45), sombra=False)

    @objeto
    def porta(self, x, w, h, t, cor, folha=None, y=0.0, abre=1, angulo=100, dupla=False, fechada=False):
        """Batentes e folha aberta para dentro. O vao da parede tem o mesmo w e h.
        fechada = porta de verdade: comeca fechada no meio do vao e o jogador abre com a tecla (ver Portas.luau)."""
        for l in (-1, 1):
            self.b(0.6, h - y, t + 0.72, x + l * (w / 2 + 0.05), y, 0, cor, MAD)
        self.b(w + 1.4, 0.9, t + 0.84, x, h - 0.15, 0, cor, MAD)
        folha = folha or C["porta"]
        if fechada:  # o eixo fica na borda da folha; ela abre para +Z da moldura
            self.portas += 1
            self.sub = f"Porta{self.portas}"
            fw, alto = w - 0.72, h - y - 0.24
            with self.em(x + w / 2 - 0.45, y + 0.06, 0, a=180):
                self.c(0.2, 0.2, 0.2, 0, alto / 2, 0, folha, colide=False, invisivel=True, eixo=True, angulo=88)
                pw = (fw + 0.17) / 4
                for i in range(4):
                    self.b(pw, alto, 0.3 - 0.05 * (i % 2), -0.17 + pw * (i + 0.5), 0, 0, self.tom(folha), MAD, sombra=False)
                for yy in (1.1, alto - 1.7):
                    self.d(fw - 0.3, 0.35, 0.42, fw / 2 - 0.05, yy, 0, C["ferro"], LISO, sombra=False)
                self.d(0.3, 0.5, 0.75, fw - 0.5, alto * 0.45, 0, C["latao"], LISO, sombra=False)
            self.sub = None
            return
        fw = (w - 0.7) / (2 if dupla else 1)
        for lado in ((-1, 1) if dupla else (abre,)):
            with self.em(x + lado * (w / 2 - 0.35), y + 0.1, -t / 2 - 0.2, a=angulo if lado < 0 else 180 - angulo):
                n = 4 if fw > 3 else 3
                pw = fw / n
                for i in range(n):
                    self.d(pw, h - y - 0.35, 0.3 - 0.05 * (i % 2), pw * (i + 0.5), 0, 0, self.tom(folha), MAD, sombra=False)
                for yy in (1.1, h - y - 2.1):
                    self.d(fw - 0.1, 0.35, 0.42, fw / 2, yy, 0, C["ferro"], LISO, sombra=False)
                self.d(0.3, 0.5, 0.75, fw - 0.5, (h - y) * 0.45, 0, C["latao"], LISO, sombra=False)

    # ---- telhado de duas aguas, cumeeira em X
    @objeto
    def telhado(self, W, D, y, ang, t, tipo="telha", beiral=1.8, ponta=1.6, cor_viga=None, cumeeira=None, caibros=True, fecha=None, viga_frontao=True):
        """W x D = contorno das paredes (por fora); y = topo delas. Devolve a altura da cumeeira."""
        cv = cor_viga or C["viga"]
        cores = {"telha": C["telha"], "ardosia": C["ardosia"], "palha": C["palha"], "tabua": C["tabua"]}[tipo]
        mat = {"telha": SLA, "ardosia": SLA, "palha": GRAMA, "tabua": MAD}[tipo]
        tan, cos = math.tan(math.radians(ang)), math.cos(math.radians(ang))
        yr = y + D / 2 * tan + 0.4 / cos
        L = (D / 2 + beiral) / cos
        larg = W + 2 * ponta
        fila, gross = (2.6, 0.95) if tipo == "palha" else (1.9, 0.42)
        n = max(3, round(L / fila))
        fila = L / n
        for s in (0, 180):
            with self.em(0, yr, 0, a=s, b=ang):
                self.c(larg - 0.3, 0.4, L - 0.1, 0, -0.2, L / 2 - 0.05, C["breu"] if tipo != "palha" else cores[3], MAD if tipo != "palha" else GRAMA)
                for i in range(n):
                    partes = max(2, round(larg / (7.5 if tipo != "palha" else 9)))
                    cortes = [0] + sorted((k + self.u(-0.28, 0.28)) / partes for k in range(1, partes)) + [1]
                    for a, b in zip(cortes, cortes[1:]):
                        w = (b - a) * larg
                        self.dc(w - 0.07, gross + self.u(0, 0.06), fila + 0.55 + (self.u(0, 0.3) if tipo == "palha" else self.u(0, 0.12)),
                                -larg / 2 + a * larg + w / 2, gross / 2 + 0.04 + self.u(0, 0.05), fila * (i + 0.5) + 0.1,
                                cores, mat, b=-5 if tipo != "palha" else -7)
                for l in (-1, 1):  # tabua da ponta
                    self.dc(0.42, 1.1, L + 0.35, l * (larg / 2 + 0.12), 0.05 if tipo != "palha" else 0.2, L / 2 + 0.05, cv, MAD)
                if caibros:
                    k = max(3, round(W / 3.4))
                    for i in range(k):
                        self.dc(0.5, 0.5, beiral / cos + 0.3, -W / 2 + 0.7 + (W - 1.4) * i / (k - 1), -0.64, L - beiral / cos / 2 - 0.45, cv, MAD, sombra=False)
        alto = 0.7 if tipo != "palha" else 1.0
        for i in range(max(3, round(larg / 4))):
            m = max(3, round(larg / 4))
            self.dc(larg / m - 0.06, alto + self.u(0, 0.1), alto * 1.5, -larg / 2 + larg / m * (i + 0.5), yr + 0.3 + (0.35 if tipo == "palha" else 0), 0,
                    cumeeira or cores[2], mat)
        if fecha:
            cor, matp = fecha
            H = D / 2 * tan
            for l in (-1, 1):
                x = l * (W / 2 - t / 2)
                self.cunha(t, H, D / 2, x, y, -D / 4, cor, matp)
                self.cunha(t, H, D / 2, x, y, D / 4, cor, matp, a=180)
                if viga_frontao:
                    self.d(t + 0.44, 0.8, D - 0.1, x, y - 0.3, 0, cv, MAD)
                    self.d(t + 0.34, H - 1.1, 0.8, x, y + 0.45, 0, cv, MAD)
                    for s in (-1, 1):
                        xx = H * 0.5
                        self.dc(t + 0.26, xx, 0.6, x, y + xx * 0.42 + 0.2, s * D * 0.15, cv, MAD, b=s * 38, sombra=False)
        return yr

    @objeto
    def chamine(self, x, z, y0, y1, w=3.0, d=3.0, cores=None, fumaca=True):
        cores = cores or C["pedra"]
        y, i = y0, 0
        while y < y1 - 0.2:
            h = min(self.u(1.3, 2.0), y1 - y)
            if y1 - y - h < 0.5:
                h = y1 - y
            f = 0.12 if i % 2 else 0.0
            self.b(w - f, h, d - f, x, y, z, cores, SLA)
            y += h
            i += 1
        self.d(w + 0.7, 0.6, d + 0.7, x, y1, z, cores[0], SLA)
        self.d(w - 0.6, 0.12, d - 0.6, x, y1 + 0.56, z, C["breu"], LISO)
        for l in (-1, 1):
            self.d(0.6, 0.8, 0.6, x + l * (w / 2 - 0.2), y1 + 0.6, z + l * (d / 2 - 0.2), cores[1], SLA)
        if fumaca:
            self.fumaca(x, y1 + 1.2, z, w / 3)

    # ---- moveis e objetos
    @objeto
    def lareira(self, x, z, giro, y=0.0, w=7.0, h=6.0):
        """Encostada na parede; +Z da moldura e a sala."""
        with self.em(x, y, z, a=giro):
            for l in (-1, 1):
                yy = 0
                for k in range(3):
                    self.b(1.5 - 0.06 * (k % 2), h * 0.7 / 3, 2.4 - 0.08 * (k % 2), l * (w / 2 - 0.75), yy, 1.2, C["pedra"], SLA)
                    yy += h * 0.7 / 3
            self.b(w + 0.5, 0.6, 2.9, 0, h * 0.7, 1.35, C["viga"], MAD)
            self.b(w - 1.2, h * 0.3 + 1.6, 1.7, 0, h * 0.7 + 0.6, 0.9, C["pedra"], SLA)
            self.d(w - 3, h * 0.7, 0.3, 0, 0, 0.16, C["breu"], LISO)
            self.d(w - 3, 0.25, 2.2, 0, 0, 1.3, C["pedra"][2], SLA)
            for l in (-0.8, 0, 0.8):
                self.d(0.55, 0.55, 1.7, l, 0.25, 1.3, C["viga"], MAD, a=l * 14)
            self.d(1.8, 0.14, 1.1, 0, 0.27, 1.3, C["brasa"], NEON)
            self.fogo(0, 0.8, 1.3, 1.0)
            self.vela(-w / 2 + 0.8, h * 0.7 + 0.6, 1.9, 0.7)
            self.vela(-w / 2 + 1.4, h * 0.7 + 0.6, 2.1, 0.45)
            self.caneca(w / 2 - 0.9, h * 0.7 + 0.6, 2.0)

    @objeto
    def vela(self, x, y, z, h=0.7):
        self.d(0.24, h, 0.24, x, y, z, C["cera"], sombra=False)
        self.d(0.16, 0.3, 0.16, x, y + h, z, C["luz"], NEON, a=45, sombra=False)

    @objeto
    def caneca(self, x, y, z, a=0):
        with self.em(x, y, z, a=a):
            self.d(0.55, 0.65, 0.55, 0, 0, 0, C["movelClaro"], MAD, sombra=False)
            self.d(0.61, 0.12, 0.61, 0, 0.14, 0, C["ferro"], sombra=False)
            self.d(0.45, 0.14, 0.45, 0, 0.61, 0, "FFF6E3", sombra=False)
            self.d(0.14, 0.36, 0.18, 0.36, 0.14, 0, C["movelClaro"], MAD, sombra=False)

    @objeto
    def barril(self, x, y, z, deitado=False, e=1.0, a=0):
        with self.em(x, y + (1.15 * e if deitado else 1.3 * e), z, a=a, b=90 if deitado else 0):
            self.c(2 * e, 2.6 * e, 2 * e, 0, 0, 0, C["movel"], MAD)
            self.dc(2.3 * e, 1.3 * e, 2.3 * e, 0, 0, 0, self.tom(C["movel"]), MAD)
            for yy in (-0.85, 0.85):
                self.dc(2.12 * e, 0.22 * e, 2.12 * e, 0, yy * e, 0, C["ferro"], sombra=False)

    @objeto
    def caixote(self, x, y, z, e=2.2, a=0, cheio=None):
        with self.em(x, y, z, a=a):
            h = e * (0.5 if cheio else 0.9)
            self.b(e, h, e, 0, 0, 0, self.tom(C["movelClaro"]), MAD)
            for l in (-1, 1):
                self.d(0.26, h + 0.08, e + 0.16, l * (e / 2 - 0.1), 0, 0, C["movel"], MAD, sombra=False)
                self.d(e - 0.4, 0.24, e + 0.12, 0, 0.04 + (h - 0.3) * (l + 1) / 2, 0, C["movel"], MAD, sombra=False)
            if cheio:
                m = 3
                for i in range(m):
                    for j in range(m):
                        k = (e - 0.7) / m
                        self.d(k * 0.86, k * self.u(0.6, 0.95), k * 0.86, (i - 1) * k, h - 0.05, (j - 1) * k, cheio, LISO, a=self.u(-14, 14), sombra=False)

    @objeto
    def saco(self, x, y, z, a=0, cor="B59A6A", aberto=None):
        with self.em(x, y, z, a=a):
            self.b(1.7, 1.5, 1.3, 0, 0, 0, self.tom(cor), PANO)
            self.d(1.3, 0.45, 1.0, 0, 1.5, 0, self.tom(cor), PANO, sombra=False)
            if aberto:
                self.d(1.0, 0.2, 0.75, 0, 1.86, 0, aberto, LISO, sombra=False)
            else:
                self.d(0.6, 0.3, 0.5, 0, 1.95, 0, C["movel"], PANO, sombra=False)
                self.d(0.9, 0.3, 0.7, 0, 2.2, 0, self.tom(cor), PANO, sombra=False)

    @objeto
    def mesa(self, x, y, z, w=5.0, d=3.2, a=0, h=3.0):
        with self.em(x, y, z, a=a):
            self.b(w, 0.4, d, 0, h - 0.4, 0, C["movelClaro"], MAD)
            for i in (-1, 1):
                self.b(0.5, h - 0.4, 0.5, i * (w / 2 - 0.6), 0, d / 2 - 0.6, C["viga"], MAD)
                self.b(0.5, h - 0.4, 0.5, i * (w / 2 - 0.6), 0, -d / 2 + 0.6, C["viga"], MAD)
            self.d(w - 1.4, 0.35, 0.3, 0, 0.8, 0, C["viga"], MAD, sombra=False)
            for i in (-1, 1):  # prende os pes de cada ponta e segura a travessa
                self.d(0.3, 0.35, d - 1.6, i * (w / 2 - 0.6), 0.8, 0, C["viga"], MAD, sombra=False)

    @objeto
    def banco(self, x, y, z, w=4.0, a=0, encosto=False, h=1.7):
        with self.em(x, y, z, a=a):
            self.b(w, 0.35, 1.3, 0, h - 0.35, 0, C["movel"], MAD)
            for i in (-1, 1):
                self.b(0.4, h - 0.35, 1.1, i * (w / 2 - 0.55), 0, 0, C["viga"], MAD)
            if encosto:
                for i in (-1, 1):
                    self.d(0.4, 2.0, 0.3, i * (w / 2 - 0.55), h - 0.3, -0.62, C["viga"], MAD)
                self.d(w, 0.55, 0.24, 0, h + 0.9, -0.58, C["movel"], MAD)
                self.d(w, 0.4, 0.24, 0, h + 0.25, -0.58, C["movel"], MAD)

    @objeto
    def banqueta(self, x, y, z, a=0):
        with self.em(x, y, z, a=a):
            self.b(1.5, 0.35, 1.5, 0, 1.5, 0, C["movel"], MAD)
            for i in (-0.5, 0.5):
                for j in (-0.5, 0.5):
                    self.d(0.28, 1.5, 0.28, i, 0, j, C["viga"], MAD, sombra=False)

    @objeto
    def cama(self, x, y, z, a=0, cor=None, w=4.0):
        cor = cor or C["vermelho"]
        with self.em(x, y, z, a=a):  # cabeceira em -Z
            self.b(w, 0.9, 7, 0, 0.4, 0, C["movel"], MAD)
            self.b(w + 0.4, 3.6, 0.4, 0, 0, -3.55, C["viga"], MAD)
            self.b(w + 0.4, 2.2, 0.4, 0, 0, 3.55, C["viga"], MAD)
            self.b(w - 0.3, 0.55, 6.6, 0, 1.3, 0, C["creme"], PANO)
            self.d(w - 0.1, 0.62, 4.4, 0, 1.36, 1.0, cor, PANO)
            self.d(w - 0.06, 0.66, 0.6, 0, 1.36, -1.3, C["creme"], PANO, sombra=False)
            self.d(w - 1.2, 0.5, 1.3, 0, 1.75, -2.6, "F3EBDA", PANO, b=-8)

    @objeto
    def estante(self, x, y, z, a=0, w=5.0, h=6.5, coisas="livros"):
        with self.em(x, y, z, a=a):  # encosta em -Z
            for l in (-1, 1):
                self.b(0.35, h, 1.5, l * (w / 2 - 0.18), 0, 0.75, C["viga"], MAD)
            self.d(w - 0.7, h - 0.3, 0.16, 0, 0.1, 0.1, C["movel"], MAD)
            for k in range(4):
                yy = 0.3 + k * (h - 0.6) / 3
                self.b(w - 0.7, 0.26, 1.36, 0, yy, 0.76, C["movelClaro"], MAD)
                if k == 3:
                    break
                xx = -w / 2 + 0.6
                while xx < w / 2 - 0.7:
                    if coisas == "livros":
                        lw = self.u(0.25, 0.42)
                        if self.r.random() < 0.85:
                            self.d(lw - 0.03, self.u(1.0, 1.45), 0.9, xx + lw / 2, yy + 0.26, 0.7, ["8E2B2B", "35567E", "4C6B3C", "B98A3C", "5B3A5E", "7A4D2C"], LISO, sombra=False)
                    else:
                        lw = self.u(0.7, 0.95)
                        cor = self.r.choice(["3F7D5A", "8C3A3A", "3E6C9C", "C08A2E", "D9CBB0", "8A6440"])
                        ha = self.u(0.6, 1.1)
                        self.d(0.5, ha, 0.5, xx + lw / 2, yy + 0.26, 0.76, cor, LISO, sombra=False)
                        self.d(0.24, 0.26, 0.24, xx + lw / 2, yy + 0.22 + ha, 0.76, C["movelClaro"], MAD, sombra=False)
                    xx += lw

    @objeto
    def bau(self, x, y, z, a=0):
        with self.em(x, y, z, a=a):
            self.b(3, 1.3, 1.9, 0, 0, 0, C["movel"], MAD)
            self.d(3.1, 0.7, 2.0, 0, 1.3, 0, C["movelClaro"], MAD)
            for l in (-1, 1):
                self.d(0.3, 2.06, 2.1, l * 1.0, 0, 0, C["ferro"], sombra=False)
            self.d(0.5, 0.6, 0.2, 0, 1.0, 1.0, C["latao"], sombra=False)

    @objeto
    def tapete(self, x, y, z, w, d, cor, borda=None, a=0):
        with self.em(x, y, z, a=a):
            self.d(w, 0.08, d, 0, 0, 0, borda or C["ouro"], PANO, sombra=False)
            self.d(w - 0.6, 0.12, d - 0.6, 0, 0, 0, cor, PANO, sombra=False)
            self.d(w * 0.3, 0.15, w * 0.3, 0, 0, 0, borda or C["ouro"], PANO, a=45, sombra=False)

    @objeto
    def lampiao(self, x, y, z, e=1.0, luz=None):
        """y = topo, de onde ele pende."""
        self.d(0.12, 0.5 * e, 0.12, x, y - 0.5 * e, z, C["ferro"], sombra=False)
        self.d(1.0 * e, 0.24 * e, 1.0 * e, x, y - 0.74 * e, z, C["ferro"], sombra=False)
        self.d(0.5 * e, 0.75 * e, 0.5 * e, x, y - 1.5 * e, z, C["luz"], NEON, sombra=False)
        for i in (-1, 1):
            for j in (-1, 1):
                self.d(0.13 * e, 0.8 * e, 0.13 * e, x + i * 0.36 * e, y - 1.52 * e, z + j * 0.36 * e, C["ferro"], sombra=False)
        self.d(0.95 * e, 0.2 * e, 0.95 * e, x, y - 1.7 * e, z, C["ferro"], sombra=False)
        if luz:
            self.luz(x, y - 1.2 * e, z, "FFC088", luz[0], luz[1], sombra=False)

    @objeto
    def lampiao_parede(self, x, y, z, luz=(0.6, 14)):
        """Braco de ferro saindo da parede em +Z."""
        self.d(0.5, 1.2, 0.2, x, y - 1, z + 0.1, C["ferro"], sombra=False)
        self.d(0.2, 0.2, 1.5, x, y, z + 0.75, C["ferro"], sombra=False)
        self.lampiao(x, y, z + 1.3, 0.9, luz)

    @objeto
    def placa(self, x, y, z, desenho, w=3.4, h=3.0, comp=4.6):
        """Placa pendurada num braco que sai da parede em +Z; o desenho aparece dos dois lados."""
        self.d(0.35, 0.35, comp, x, y, z + comp / 2, C["ferro"])
        self.dc(0.25, 0.25, comp * 0.62, x, y - 0.75, z + comp * 0.24, C["ferro"], b=-33, sombra=False)
        with self.em(x, y - 0.5 - h, z + comp - w / 2 - 0.3, a=90):
            for l in (-1, 1):
                self.d(0.12, 0.62, 0.12, l * (w / 2 - 0.5), h - 0.02, 0, C["ferro"], sombra=False)
            self.d(w, h, 0.3, 0, 0, 0, C["movel"], MAD)
            for l in (-1, 1):
                self.d(0.3, h + 0.16, 0.44, l * (w / 2 - 0.05), -0.08, 0, C["viga"], MAD, sombra=False)
                self.d(w - 0.4, 0.3, 0.42, 0, -0.1 + (h - 0.1) * (l + 1) / 2, 0, C["viga"], MAD, sombra=False)
            for px, py, pw, ph, cor in desenho:
                self.d(pw, ph, 0.56, px, h / 2 + py, 0, cor, sombra=False)

    def cerca(self, pontos, h=3.4, passo=5.0, y=0.0):
        """Cerca de madeira por uma lista de (x, z)."""
        for (x0, z0), (x1, z1) in zip(pontos, pontos[1:]):
            L = math.hypot(x1 - x0, z1 - z0)
            n = max(1, round(L / passo))
            ang = math.degrees(math.atan2(-(z1 - z0), x1 - x0))
            for i in range(n):
                f = i / n
                self.b(0.55, h + self.u(-0.15, 0.2), 0.55, x0 + (x1 - x0) * f, y - 0.3, z0 + (z1 - z0) * f, self.tom(C["vigaClara"]), MAD, a=ang)
            for yy in (h * 0.3, h * 0.68):
                for i in range(max(1, round(L / 10))):
                    m = max(1, round(L / 10))
                    f = (i + 0.5) / m
                    self.c(L / m + 0.2, 0.4, 0.26, x0 + (x1 - x0) * f, y + yy + self.u(-0.08, 0.08), z0 + (z1 - z0) * f,
                           self.tom(C["movelClaro"]), MAD, a=ang, g=self.u(-0.7, 0.7))
        x, z = pontos[-1]
        self.b(0.55, h, 0.55, x, y - 0.3, z, C["vigaClara"], MAD)

    def murinho(self, x0, z0, x1, z1, h=2.6, t=1.6, y=0.0):
        """Muro baixo de pedra, com capa."""
        m, L = self.muro_em(x0, z0, x1, z1, y)
        with m:
            n = max(1, round(L / 5.5))
            for i in range(n):
                w = L / n
                hh = h + self.u(-0.12, 0.12)
                self.b(w, hh + 0.4, t, w * (i + 0.5), -0.4, 0, C["pedra"], SLA)
                self.d(w - 0.1, 0.4, t + 0.4, w * (i + 0.5), hh, 0, C["pedraClara"], SLA)
            self.pedras_soltas(L, 0, h, t, [], C["pedra"], int(L / 4), dentro=True)

    @objeto
    def poste_luz(self, x, z, a=0, y=0.0, luz=(0.7, 20)):
        with self.em(x, y, z, a=a):
            self.b(1.5, 0.7, 1.5, 0, 0, 0, C["pedra"], SLA)
            self.b(0.6, 9, 0.6, 0, 0.7, 0, C["viga"], MAD)
            self.d(2.9, 0.4, 0.4, 0.9, 9.0, 0, C["viga"], MAD)
            self.dc(1.7, 0.3, 0.3, 0.75, 8.5, 0, C["viga"], MAD, g=45, sombra=False)
            self.lampiao(1.9, 9.02, 0, 1.0, luz)

    def flores(self, x, z, n, raio, cores, y=0.0, vazio=0.0):
        for _ in range(n):
            a, d = self.u(0, 360), max(vazio, raio * math.sqrt(self.r.random()))
            fx, fz, h = x + d * math.cos(a), z + d * math.sin(a), self.u(0.5, 1.1)
            self.d(0.14, h, 0.14, fx, y, fz, "4F7A3A", LISO, sombra=False)
            self.d(0.46, 0.26, 0.46, fx, y + h - 0.05, fz, cores, LISO, a=self.u(0, 90), sombra=False)

    @objeto
    def arbusto(self, x, z, e=1.0, y=0.0, flor=None):
        cores = ["678C30", "759B38", "5B7E2A"]
        self.d(2.6 * e, 1.7 * e, 2.4 * e, x, y - 0.2, z, cores, GRAMA, a=self.u(0, 90))
        self.d(1.7 * e, 1.5 * e, 1.8 * e, x + self.u(-1, 1) * e, y - 0.1, z + self.u(-1, 1) * e, cores, GRAMA, a=self.u(0, 90))
        if flor:
            for _ in range(4):
                self.d(0.34, 0.34, 0.34, x + self.u(-1, 1) * e, y + 1.35 * e, z + self.u(-0.9, 0.9) * e, flor, LISO, a=self.u(0, 90), sombra=False)

    @objeto
    def carvalho(self, x, z, e=1.0, y=0.0, cores=None):
        cores = cores or self.r.choice([["6C9130", "7AA038", "5F832A"], ["7C9A32", "8AA83C", "6F8C2C"], ["5A832F", "688F37", "4E7529"]])
        with self.em(x, y, z, a=self.u(0, 360)):
            h = self.u(7, 9.5) * e
            self.b(1.9 * e, h, 1.9 * e, 0, -0.5, 0, ["5F4129", "6B4A2F"], MAD)
            for a in (20, 140, 260):
                with self.em(a=a):
                    self.d(1.0 * e, 1.3 * e, 1.8 * e, 0, -0.4, 1.1 * e, "5F4129", MAD, sombra=False)
            self.dc(0.9 * e, 4 * e, 0.9 * e, 1.3 * e, h - 0.6 * e, 0, "5F4129", MAD, g=-38)
            self.dc(0.9 * e, 4 * e, 0.9 * e, -1.2 * e, h - 0.9 * e, 0.3 * e, "6B4A2F", MAD, g=42)
            self.dc(8 * e, 5 * e, 8 * e, 0, h + 3 * e, 0, cores, GRAMA)
            for i in range(5):
                a = i * 72 + self.u(-15, 15)
                t = self.u(3.8, 5.6) * e
                self.dc(t, t * 0.85, t, 4 * e * math.cos(math.radians(a)), h + self.u(0.8, 3.4) * e, 4 * e * math.sin(math.radians(a)), cores, GRAMA, a=self.u(0, 90))
            self.dc(5.4 * e, 3.6 * e, 5.4 * e, self.u(-1, 1) * e, h + 6.2 * e, self.u(-1, 1) * e, cores, GRAMA, a=30)

    @objeto
    def pinheiro(self, x, z, e=1.0, y=0.0):
        cores = ["446F33", "4F7C3A", "3B632C"]
        with self.em(x, y, z, a=self.u(0, 360)):
            self.b(1.3 * e, 5 * e, 1.3 * e, 0, -0.5, 0, "553A26", MAD)
            yy, w = 2.8 * e, 8.4 * e
            for i in range(5):
                self.dc(w, 2.5 * e, w, 0, yy + 1.2 * e, 0, cores, GRAMA, a=i * 26, b=self.u(-3, 3))
                yy += 2.35 * e
                w *= 0.76
            self.d(w * 0.55, 2.2 * e, w * 0.55, 0, yy - 0.1, 0, cores, GRAMA, a=20)

    @objeto
    def betula(self, x, z, e=1.0, y=0.0):
        cores = ["B3B03C", "C0BC48", "A3A234"]
        with self.em(x, y, z, a=self.u(0, 360)):
            self.b(1.1 * e, 11 * e, 1.1 * e, 0, -0.5, 0, "D9D5CA", LISO)
            for i in range(5):
                self.d(1.16 * e, 0.28, 0.5 * e, 0, (1.4 + i * 1.7) * e, self.u(-0.25, 0.25) * e, "3E3A36", LISO, sombra=False)
            for i, (w, yy) in enumerate(((5.6, 8.0), (6.4, 10.2), (4.6, 13))):
                self.dc(w * e, 3 * e, w * 0.9 * e, self.u(-0.7, 0.7) * e, yy * e, self.u(-0.7, 0.7) * e, cores, GRAMA, a=i * 31)
            self.dc(2.6 * e, 2 * e, 2.6 * e, 2.6 * e, 8 * e, 1.4 * e, cores, GRAMA, a=20)

    @objeto
    def rocha(self, x, z, e=1.0, y=0.0):
        cores = ["7E7B7C", "8B8886", "716E71"]
        with self.em(x, y, z, a=self.u(0, 360)):
            self.c(3 * e, 2.4 * e, 2.6 * e, 0, 0.6 * e, 0, cores, SLA, b=self.u(-12, 12), g=self.u(-14, 14))
            self.c(1.8 * e, 1.5 * e, 1.7 * e, 1.7 * e, 0.35 * e, 0.6 * e, cores, SLA, a=30, g=self.u(-20, 20))
            if self.r.random() < 0.5:
                self.dc(1.6 * e, 0.3, 1.4 * e, -0.2 * e, 1.85 * e, 0, C["musgo"], GRAMA, sombra=False)

    @objeto
    def capim(self, x, z, y=0.0):
        cor = ["8DB040", "9ABD4A", "80A238"]
        with self.em(x, y, z, a=self.u(0, 180)):
            self.dc(0.3, self.u(1.1, 1.9), 0.3, 0, 0.5, 0, cor, LISO, b=self.u(-14, 14), sombra=False)
            self.dc(0.3, self.u(0.8, 1.4), 0.3, 0.4, 0.35, 0.15, cor, LISO, g=-18, sombra=False)
            self.dc(0.28, self.u(0.8, 1.3), 0.28, -0.35, 0.35, -0.2, cor, LISO, g=18, sombra=False)
