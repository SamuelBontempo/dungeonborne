# Magias

| Arquivo | O que faz |
|---|---|
| `shared/Magias` | `LISTA` com os números de cada magia e as regras das casas |
| `shared/MiraChao` | Acha o ponto do chão e as paredes |
| `client/Magia` | Teclas, mira, bolas e círculos de todos |
| `client/Conjuro`, `client/PosesMagia` | Corpo de quem lança e a magia na mão; as poses por forma |
| `client/Fogo`, `client/PilarDeFogo` | Só o desenho do fogo; o desenho do círculo e do pilar |
| `client/Grimorio` | Casas, recarga e recusa no cliente |
| `client/TelaMagias`, `client/PreviaMagia`, `client/IconeMagia`, `client/MagiasHud` | Aba do menu, prévia, desenhos e canto da tela |
| `server/MagiaHandler`, `server/MagiaService` | Pedidos (MagiaEvent) e save; regras e dano |

## Receitas
- Magia de forma que já existe (`bola` ou `pilar`): entrada em `Magias.LISTA` + desenho no `IconeMagia`. Com outra aparência, um módulo de desenho como `PilarDeFogo`, com as peças de `Fogo.pecas`.
- Forma nova: também um grupo no `PosesMagia` e um ramo em `Magia`, `Conjuro`, `MagiaService` e `PreviaMagia`. Exemplo inteiro: `git show 5ba5e5c -- <arquivo>`.
- Balancear: só `Magias.LISTA`.

## Regras
- Pedido do Samuel (30/12/2026): aba MAGIAS no menu (lista rolando a esquerda, previa no meio, ficha a direita), magias equipadas nas teclas de 1 a 9 e mostradas no canto, depois do quadrado do R, com o desenho e o numero em cima. Todas liberadas para todos por enquanto: `BolaDeFogo` e `PilarDeFogo`. A bola tem que ser bonita: segurar = parado, mirando, com o fogo na mao; soltar = arremessa, com uma explosao em area.
- `src/shared/Magias.luau`: `LISTA` (numeros de cada uma) e regras das casas. Magia nova = entrada la + desenho no `IconeMagia` (20 x 20, livre no canto de cima a direita). O campo `forma` diz como ela funciona: `bola` (voa e explode) ou `pilar` (circulo no chao). Forma nova precisa de poses (um grupo no `PosesMagia`), visual, regra no MagiaService, ramo no `Magia` e na `PreviaMagia`.
- `src/server/MagiaService.luau`: mana, recarga, alcance e o dano da explosao, sempre pelo `Combate.causarDano` (bloqueio e vila segura valem). Pedidos em ordem: Conjurar, Soltar, Lancar, Estourar. O cliente de quem lanca diz onde a bola bateu, dentro do que a trajetoria permite. A mana so sai quando a bola sai da mao. A mana volta 4% por segundo. `MagiaHandler`: DataStore `PlayerSpells_v1` e Attribute `Magias` do Player (JSON).
- `src/client/Conjuro.luau`: corpo de quem lanca, de qualquer jogador, e a bola na mao (poses em `PosesMagia`). Sempre a mao esquerda; o escudo vai para as costas enquanto isso. Comando novo que mexa no corpo pergunta a `Conjuro.ocupado`. O Q desiste da magia sem gastar nada; levar um golpe tambem a desfaz.
- `src/client/Magia.client.luau`: teclas, mira (o que esta embaixo do mouse, com o corpo virado para la; com a trava de mira ligada, o centro da tela. Pedido do Samuel, 31/12/2026: a trava NUNCA e obrigatoria nas magias, so no arco) e as bolas de todos no ar. `src/client/Fogo.luau`: so o desenho, em cubos Neon, no mundo ou numa vitrine do menu; segue a opcao Particulas. O anel da explosao para exatamente no raio do dano.
- Pedido do Samuel (30/12/2026): explosao "sensacionalista", efeitos BEM fortes, na estetica do jogo mas puxando para o realismo e a "RTX"; e tudo ganha peso com a Inteligencia (dano, um POUCO de raio e o visual). `Magias.poder(quem)` (0 a 1) e esse peso: raio 8.5 mais ate 20% (`raioCresce`), e no `Fogo` muda tamanho, quantidade, cor (fraco = avermelhado), coluna, cupula, luz, tremor e clarao da tela. Magia nova usa o mesmo `poder`. Sem marca no chao: as rachaduras e a mancha queimada ele mandou tirar.
  - Neon em excesso vira mancha chapada: o que da o realismo e o contraste, com o fogo que esfria virando casca escura (`APAGA`), a fumaca de particulas e a luz com sombra (`LuzAvancada`). `workspace:IsDescendantOf(workspace)` e falso: comparar com `==`.
  - `Iluminacao.clarao(forca)`: clarao curto na tela, segue "Brilho e raios de sol". O tremor segue "Tremor da camera".
- `PilarDeFogo` (pedido do Samuel, 30/12/2026): a mao toca o chao, um circulo arcano vermelho aparece onde ele mira, gira e dele sai o pilar. Tem cast-time e e mais forte que a bola; com pouca Inteligencia comeca menor e mais fraco, com muita mostra todo o potencial.
  - Segurar = agachado, mirando, com o circulo apagado que so ele ve; soltar = a mao bate no chao, a mana sai e o circulo se acende para todos; `brota` (1.1 s) depois sai o fogo. Ate la quem lanca fica preso, e levar golpe, Q ou morte apagam o circulo sem devolver a mana. Quebra a defesa (`pesado`). Quem entrar enquanto ele arde (`queima`) tambem leva, uma vez.
  - Avisos do servidor aos outros: `Riscou`, `Brotou`, `Cancelou`. `src/shared/MiraChao.luau` acha o ponto do chao (e as paredes), igual no cliente e no servidor.
  - `src/client/PilarDeFogo.luau`: so o desenho, com as pecas do `Fogo` (`Fogo.pecas`). O anel de fora e o raio do dano. As pecas nascem na hora de cada uma, nao todas no estouro.
- `src/client/Grimorio.luau`: o que esta em cada casa, recarga e recusa, no cliente. `TelaMagias` (aba), `PreviaMagia` (a cena, com as poses e o fogo do jogo), `MagiasHud` (canto da tela). O quadrado do R anda para a esquerda para dar lugar.
- Ver sem Studio: `magia/` nos arquivos do projeto (menu.sh = aba e canto da tela, luta.sh = lancamento inteiro com rede e poses; pilar.luau = as situacoes do pilar; baixo.py = mao, pe ou arma dentro do chao).
