"""Gera o mapa da vila: python3 gera.py [--ver dados.json]
Escreve src/server/Mapa/<Grupo>/<Obra>.luau; quem monta no jogo e o MapaHandler."""
import json
import math
import os
import shutil
import sys

import construcoes as K
import leve
import natureza as V
import planos

AQUI = os.path.dirname(os.path.abspath(__file__))


def tudo():
    agua, alt = V.grade()
    T = V.Terreno(agua, alt)
    obras = [
        K.praca(), K.feira(), K.portal(), K.taberna(0, -71, 0), K.ferreiro(57, -33, -90), K.capela(-68, -33, 90),
        K.casa("CasaSudoeste", -52, 16, 180, reboco="D8C7A3", telha="telha", folhas="4F6B4A", semente=2, chamine="direita"),
        K.casa("CasaSudeste", 51, 18, -90, reboco="C9A27A", telha="palha", folhas="7D2F2A", semente=3, chamine="direita", cama=K.C["azul"], viga="5A3B26"),
        K.casa("CasaDoSul", -23, 50, 90, reboco="E2D6BC", telha="ardosia", folhas="3F5F7F", semente=4, chamine="esquerda", porta_x=3 - 6, cama=K.C["azul"]),
        K.casa("CasaDaEntrada", 24, 54, -90, reboco="CBB58A", telha="telha", folhas="8A5A2C", semente=5, chamine="esquerda", varanda=True, cama=K.C["verde"], viga="3B2619"),
        K.casa("CasaDoNordeste", 46, -79, 0, reboco="C98F78", telha="ardosia", folhas="E0D3B0", semente=6, chamine="direita", W=24, varanda=True, h=11, viga="402A1D"),
        K.casa("CasaDoNoroeste", -48, -76, 0, reboco="E4D9BE", telha="palha", folhas="4F6B4A", semente=7, chamine="esquerda", cama=K.C["verde"]),
        K.casa("CasaDaFazenda", 98, -26, 0, reboco="DCCBA2", telha="palha", folhas="7D2F2A", semente=8, chamine="esquerda", W=24, varanda=True, viga="5A3B26"),
        K.celeiro(102, -64, 0), K.moinho(V.MORRO[0], 8, V.MORRO[1], 10), K.cemiterio(-102, -35, 0),
        K.ponte(V.rio_z(0), 22), V.plantacao(), V.treino(),
        K.ruina(V.RUINA[0], 6, V.RUINA[1], 90), K.circulo(-160, -108), V.cachoeira(), V.beira(), V.carvalho_velho(),
        *V.chao(agua, alt), V.caminhos(T), *V.mata(T),
    ]
    c = K.Obra("Carrocas", semente=301)
    K.carroca(c, 82, -78, 200, "feno")
    K.carroca(c, 12.4, 76.3, 172, None)
    return obras + [c]


def pronto():
    obras = tudo()
    planos.separar(obras)
    leve.aliviar(obras)
    return obras


def quat(r):
    """Matriz de giro -> quaternion (x, y, z, w)."""
    w = math.sqrt(max(0, 1 + r[0, 0] + r[1, 1] + r[2, 2])) / 2
    x = math.sqrt(max(0, 1 + r[0, 0] - r[1, 1] - r[2, 2])) / 2
    y = math.sqrt(max(0, 1 - r[0, 0] + r[1, 1] - r[2, 2])) / 2
    z = math.sqrt(max(0, 1 - r[0, 0] - r[1, 1] + r[2, 2])) / 2
    m = max(w, x, y, z)
    if m == w:
        q = (r[2, 1] - r[1, 2], r[0, 2] - r[2, 0], r[1, 0] - r[0, 1], 4 * w * w)
    elif m == x:
        q = (4 * x * x, r[0, 1] + r[1, 0], r[0, 2] + r[2, 0], r[2, 1] - r[1, 2])
    elif m == y:
        q = (r[0, 1] + r[1, 0], 4 * y * y, r[1, 2] + r[2, 1], r[0, 2] - r[2, 0])
    else:
        q = (r[0, 2] + r[2, 0], r[1, 2] + r[2, 1], 4 * z * z, r[1, 0] - r[0, 1])
    q = [v / (4 * m) for v in q]
    return tuple(round(v * 1e5) + 0 for v in q)


def modulo(pecas):
    """Um ModuleScript com as pecas em numeros inteiros (milesimos de stud), para o MontarMapa ler."""
    def num(lista, v):
        if v not in lista:
            lista.append(v)
        return lista.index(v) + 1
    cores, mats, giros, linhas, extras = [], [], [], [], []
    for i, q in enumerate(pecas, 1):
        r = quat(q["r"])
        sem = r in ((0, 0, 0, 100000), (0, 0, 0, -100000))
        f = 0
        f |= 1 if q.get("colide") is False else 0
        f |= 2 if q.get("sombra") is False or q.get("invisivel") or q["mat"] == "Neon" else 0
        f |= 4 if q.get("forma") == "W" else 0
        v = [round(float(x) * 1000) for x in (*q["s"], *q["p"])] + [0 if sem else num(giros, r), num(cores, q["cor"]), num(mats, q["mat"]), f]
        linhas.append(",".join(map(str, v)))
        e = []
        if q.get("invisivel") or q.get("transp"):
            e.append(f"transparencia = {1 if q.get('invisivel') else q['transp']}")
        if q.get("agua") or q.get("eixo") or q.get("tag"):
            e.append('nome = "%s"' % ("Agua" if q.get("agua") else "Eixo" if q.get("eixo") else q["tag"]))
        if q.get("tag"):
            e.append(f'tag = "{q["tag"]}", escala = {q["escala"]:g}')
        if q.get("luz"):
            e.append('luz = {{ "{}", {:g}, {:g}, {} }}'.format(*q["luz"][:3], str(q["luz"][3]).lower()))
        if q.get("sub"):
            e.append(f'dentroDe = "{q["sub"]}"' + (f', angulo = {q["angulo"]}' if q.get("angulo") else "")
                     + (", trancada = true" if q.get("trancada") else ""))
        if e:
            extras.append(f"\t\t[{i}] = {{ {', '.join(e)} }},")
    blocos = "\n".join(";".join(linhas[i:i + 6]) + ";" for i in range(0, len(linhas), 6))
    return "\n".join([
        "-- Gerado por mapa/gera.py: nao editar a mao", "return {",
        "\tcores = { " + ", ".join(f'"{c}"' for c in cores) + " },",
        "\tmateriais = { " + ", ".join(f'"{m}"' for m in mats) + " },",
        "\tgiros = [[" + ";".join(",".join(map(str, r)) for r in giros) + "]],",
        "\textras = {", *extras, "\t},", "\tpecas = [[", blocos + "]],", "}", ""])


def main():
    arg = lambda n, p=None: sys.argv[sys.argv.index(n) + 1] if n in sys.argv else p
    obras = pronto()
    print(sum(len(o.pecas) for o in obras), "pecas em", len(obras), "obras")
    if arg("--ver"):
        json.dump([{"o": o.nome, "s": [round(float(v), 3) for v in q["s"]], "p": [round(float(v), 3) for v in q["p"]], "r": [round(float(v), 5) for v in q["r"].ravel()],
                    "c": q["cor"], "m": q["mat"], "t": 1 if q.get("invisivel") else q.get("transp", 0), "w": q.get("forma") == "W", "x": q.get("colide") is not False, "l": q.get("luz"),
                    "f": q.get("tag"), "a": bool(q.get("agua"))}
                   for o in obras for q in o.pecas], open(arg("--ver"), "w"))
        return
    def escrever(pasta, nome, texto):
        os.makedirs(pasta, exist_ok=True)
        assert len(texto) < 190000, (nome, len(texto))  # limite de um script no Roblox: 200 mil letras
        open(os.path.join(pasta, nome + ".luau"), "w", newline="\n").write(texto)

    # o que colide fica no servidor; o resto cada cliente monta em volta de si
    servidor, cliente = (os.path.join(AQUI, "..", "src", lado, "Mapa") for lado in ("server", "shared"))
    for pasta in (servidor, cliente):
        shutil.rmtree(pasta, ignore_errors=True)
    for o in obras:
        solidas = [q for q in o.pecas if leve.do_servidor(q)]
        if solidas:
            escrever(os.path.join(servidor, o.grupo), o.nome, modulo(solidas))
    indice, total = [], 0
    for nome, pecas in leve.regioes(obras):
        a, b = leve.caixa(pecas)
        niveis = []
        for nivel in leve.NIVEIS:
            deste = [q for q in pecas if leve.nivel(q) == nivel]
            if deste:
                escrever(os.path.join(cliente, nivel), nome, modulo(deste))
                niveis.append(f"{nivel} = {len(deste)}")
                total += len(deste)
        v = lambda p: "Vector3.new(" + ", ".join(f"{x:.0f}" for x in p) + ")"
        indice.append(f'\t{{ nome = "{nome}", de = {v(a)}, ate = {v(b)}, {", ".join(niveis)} }},')
    escrever(cliente, "Indice", "\n".join(["-- Gerado por mapa/gera.py: nao editar a mao", "return {", *indice, "}", ""]))
    print(total, "no cliente, em", len(indice), "regioes")


if __name__ == "__main__":
    main()
