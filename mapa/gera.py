"""Gera o mapa da vila: python3 gera.py [--rojo caminho] [--ver dados.json]
Escreve src/mapa/<Grupo>/<Obra>.rbxm, que o Rojo poe no Workspace."""
import json
import os
import shutil
import subprocess
import sys
import tempfile

import construcoes as K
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
    K.carroca(c, 14, 74, 160, None)
    return obras + [c]


def pronto():
    obras = tudo()
    planos.separar(obras)
    return obras


def rgb(h):
    return [round(int(h[i:i + 2], 16) / 255, 4) for i in (0, 2, 4)]


def instancia(q):
    r, p = q["r"], q["p"]
    pr = {
        "Size": [round(float(v), 3) for v in q["s"]],
        "CFrame": {"CFrame": {"position": [round(float(v), 3) for v in p], "orientation": [[round(float(v), 6) for v in l] for l in r]}},
        "Color": rgb(q["cor"]), "Material": q["mat"], "Anchored": True, "TopSurface": "Smooth", "BottomSurface": "Smooth", "CanTouch": False,
    }
    if q.get("colide") is False:
        pr["CanCollide"], pr["CanQuery"] = False, False
    if q.get("sombra") is False or q.get("invisivel") or q["mat"] == "Neon":
        pr["CastShadow"] = False
    if q.get("invisivel"):
        pr["Transparency"] = 1
    elif q.get("transp"):
        pr["Transparency"] = q["transp"]
    nome = "Bloco"
    filhos = []
    if q.get("agua"):
        nome = "Agua"
    if q.get("eixo"):
        nome = "Eixo"
    if q.get("tag"):
        nome = q["tag"]
        pr["Tags"] = {"Tags": [q["tag"]]}
        pr["Attributes"] = {"Attributes": {"Escala": {"Float64": q["escala"]}}}
    if q.get("luz"):
        cor, brilho, alcance = q["luz"]
        nome = nome if q.get("tag") else "Luz"
        filhos = [{"Name": "Luz", "ClassName": "PointLight", "Properties": {"Color": {"Color3": rgb(cor)}, "Brightness": brilho, "Range": alcance, "Shadows": False}}]
    return {"Name": nome, "ClassName": "WedgePart" if q.get("forma") == "W" else "Part", "Properties": pr, "Children": filhos}


def modelo(o):
    filhos, subs = [], {}
    for q in o.pecas:
        (subs.setdefault(q["sub"], []) if q["sub"] else filhos).append(instancia(q))
    for nome, lista in subs.items():
        filhos.append({"Name": nome, "ClassName": "Model", "Properties": {"Tags": {"Tags": ["VilaPas"]}}, "Children": lista})
    # Persistent: a vila inteira ja esta la quando o jogador aperta PLAY
    return {"Name": o.nome, "ClassName": "Model", "Properties": {"ModelStreamingMode": "Persistent" if o.grupo in ("Vila", "Planicie") else "Default"}, "Children": filhos}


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
    destino = os.path.join(AQUI, "..", "src", "mapa")
    shutil.rmtree(destino, ignore_errors=True)
    with tempfile.TemporaryDirectory() as tmp:
        for o in obras:
            pasta = os.path.join(destino, o.grupo)
            os.makedirs(pasta, exist_ok=True)
            f = os.path.join(tmp, o.nome + ".model.json")
            json.dump(modelo(o), open(f, "w"))
            proj = os.path.join(tmp, o.nome + ".project.json")
            json.dump({"name": o.nome, "tree": {"$path": o.nome + ".model.json"}}, open(proj, "w"))
            subprocess.run([arg("--rojo", "rojo"), "build", proj, "-o", os.path.join(pasta, o.nome + ".rbxm")], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


if __name__ == "__main__":
    main()
