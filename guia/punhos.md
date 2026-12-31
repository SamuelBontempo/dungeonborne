# Combate desarmado

Arquivos: `client/PosesPunhos` (guarda, bloqueio, passos e `GOLPES`), `comPunhos` no `client/Saque`, golpes `Soco...` em `shared/Golpes`. Todo o resto é o mesmo da espada: guia/combate.md.

## Regras
- Pedido do Samuel: R sem arma na mao direita = guarda com os punhos, com tudo o que a espada tem (F bloqueia, Q vira passo com as mesmas regras de direcao), combo de 4 socos no esquerdo (`Soco1` a `Soco4`: jab, direto, gancho, de baixo para cima) e `SocoPesado` no direito, que carrega e quebra a defesa.
- Usa o mesmo Attribute `EspadaSacada`; o que diz se e desarmado e o `Arma` ser nil (`Saque.desarmado`). Equipar ou desequipar em combate baixa a guarda. O servidor so aceita soco sem arma e golpe de espada com arma.
- Poses em `src/client/PosesPunhos.luau` (guarda, bloqueio, passos e `GOLPES`); a mistura e o `comPunhos` do Saque. `puxaR` e `puxaL` deslizam o braco no proprio eixo (positivo = para tras do ombro). Usar pouco e quase sempre negativo: recuado, o ombro sai pelas costas, e o Samuel achou bizarro.
- Alcance (30/12/2026, pedido do Samuel: nao precisar "beijar" o inimigo): o braco e curto, entao quem cobre a distancia e o corpo. Os socos avancam mais que os golpes de espada e, sem espada e com um alvo na frente, o golpe avanca inteiro mesmo parado (`assumir` no Ataque). A caixa de acerto nao cresceu: o punho encosta de verdade. O combo inteiro pega um alvo parado a ate 7 studs. Medir golpe novo com `alcance/` nos arquivos do projeto (alc.sh e cor.sh).
- Em Golpes, `punho` = braco que acerta (o acerto varre uma caixa em volta da mao) e `fecha` = ultimo do combo, depois dele vem a pausa. Correndo ou saindo do passo saem os mesmos socos, no embalo: nao ha versao propria.
