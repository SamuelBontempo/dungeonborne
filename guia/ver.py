"""Resumo de um script sem abrir ele inteiro, sempre tirado do codigo de agora.

python3 guia/ver.py Saque [Golpe ...]   para que serve, quem ele usa, quem usa ele e as funcoes com a linha
python3 guia/ver.py confere             acusa script fora dos guias, nome que nao existe mais e texto grande demais"""
import glob
import os
import re
import sys

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
os.chdir(RAIZ)
GERADOS = ("src/server/Mapa/", "src/shared/Mapa/")
TETO_CLAUDE, TETO_GUIA = 9000, 11000  # letras: o CLAUDE.md entra em toda thread, o guia so quando o assunto e dele


def ler(caminho):
    with open(caminho, encoding="utf8") as f:
        return f.read()


def nome(caminho):
    return os.path.basename(caminho).split(".")[0]


def scripts():
    todos = sorted(glob.glob("src/**/*.luau", recursive=True))
    return [c.replace(os.sep, "/") for c in todos if not c.replace(os.sep, "/").startswith(GERADOS)]


def usa(texto):
    achados = re.findall(r'require\([^\n]*?(\w+)"?\)+', texto)
    return sorted(set(achados) - {"ReplicatedStorage"})


def resumo(pedido):
    donos = [c for c in scripts() if nome(c).lower() == pedido.lower()]
    if not donos:
        parecidos = [nome(c) for c in scripts() if pedido.lower() in nome(c).lower()]
        print(f"{pedido}: nao existe. Parecidos: {', '.join(parecidos) or 'nenhum'}")
    for caminho in donos:
        texto = ler(caminho)
        linhas = texto.split("\n")
        print(f"\n== {caminho} ({len(linhas)} linhas)")
        for linha in linhas:
            if linha.startswith("--!"):
                continue
            if not linha.startswith("--"):
                break
            print(linha[2:].strip())
        print("usa:", ", ".join(usa(texto)) or "nada")
        print("usado por:", ", ".join(nome(c) for c in scripts() if c != caminho and nome(caminho) in usa(ler(c))) or "ninguem")
        antes = ""
        for i, linha in enumerate(linhas, 1):
            if re.match(r"(local )?function |[A-Za-z.]+ = function|export type ", linha):
                curta = re.sub(r"^(local )?function ", "", linha)
                nota = f"   -- {antes[2:].strip()[:90]}" if antes.startswith("-- ") else ""
                print(f"{i}: {curta}{nota}")
            # O comentario que vale e a primeira linha do bloco logo acima da funcao
            antes = (antes or linha) if linha.startswith("-- ") else ""


def confere():
    erros = []
    guias = {g.replace(os.sep, "/"): ler(g) for g in sorted(glob.glob("guia/*.md"))}
    claude = ler("CLAUDE.md")
    tudo = "\n".join(guias.values())
    citados = set(re.findall(r"`(?:src/)?((?:client|server|shared|gui|character)/[\w/]+)(?:\.\w+)*/?`", tudo))
    for caminho in scripts():
        if re.sub(r"^src/|(\.\w+)+$", "", caminho) not in citados:
            erros.append(f"{caminho}: nenhum guia fala dele")
    for citado in sorted(citados):
        if not glob.glob(f"src/{citado}") and not glob.glob(f"src/{citado}.*"):
            erros.append(f"{citado}: esta em um guia, mas nao existe")
    for g, texto in guias.items():
        if g not in claude:
            erros.append(f"{g}: fora do indice do CLAUDE.md")
        if len(texto) > TETO_GUIA:
            erros.append(f"{g}: {len(texto)} letras, o teto e {TETO_GUIA}: dividir por assunto")
    for g in set(re.findall(r"guia/[\w-]+\.(?:md|py)", claude + tudo)):
        if not os.path.exists(g):
            erros.append(f"{g}: citado, mas nao existe")
    if len(claude) > TETO_CLAUDE:
        erros.append(f"CLAUDE.md: {len(claude)} letras, o teto e {TETO_CLAUDE}: mover detalhe para o guia do assunto")
    print("\n".join(erros) or f"Tudo certo: {len(scripts())} scripts, {len(guias)} guias.")
    return 1 if erros else 0


if __name__ == "__main__":
    if len(sys.argv) < 2:
        print(__doc__)
    elif sys.argv[1] == "confere":
        sys.exit(confere())
    else:
        for pedido in sys.argv[1:]:
            resumo(pedido)
