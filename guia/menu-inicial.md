# Menu inicial, logo e taverna

| Arquivo | O que faz |
|---|---|
| `gui/MainMenuGui/MenuController` | Câmera, botões, PLAY e ida e volta da customização |
| `gui/MainMenuGui/Cena` | Base dos cenários |
| `gui/MainMenuGui/Cenario`, `gui/MainMenuGui/Letras` | Portão da masmorra; letras em cubos |
| `gui/MainMenuGui/Porta`, `gui/MainMenuGui/Taverna` | Passagem; cenário da customização |
| `gui/MainMenuGui/Customizar` | Interface da customização |
| `client/MenuInicial` | Diz se o menu inicial está aberto |
| `server/MenuInicialHandler` | Personagem fora do mapa até o PLAY (`NoMenu`) |

## Menu inicial e logo
- `src/gui/MainMenuGui/` (texto, nao e mais .rbxm). `Letras.luau`: alfabeto em cubos da logo e do PLAY. `Cenario.luau`: cenario 3D (portao da masmorra, fogo, logo, heroi). `MenuController.client.luau`: camera, botoes e passagem para o jogo.
- O cenario so existe no cliente, em (0, 2000, 0), e e destruido no PLAY. A noite tambem e so no cliente: `Iluminacao.cena("Portao")`, e `"Mapa"` no PLAY.
- O heroi do menu e uma copia do personagem do jogador, entao mostra a aparencia atual dele.
- A espada fincada ao lado do heroi e a `EspadaMedieval` do jogo (`Cenario:colocarHeroi`). A que sublinha a logo e desenho da logo.
- `src/server/MenuInicialHandler.server.luau`: quem esta no menu inicial (Attribute `NoMenu` do Player) fica com o personagem ancorado em (0, 6000, 0), fora da vista, e o Combate nao da dano nele. No PLAY volta para onde nasceu.
- O MenuInicial sabe que o menu esta aberto pela existencia do `MainMenuGui` no PlayerGui. Nao mudar o nome.
- `Cena.luau` e a base dos dois cenarios (blocos, fogo, copia do personagem). `src/shared/Blocos.luau`: botoes e textos em bloco (tambem usado no menu do jogo).

## Customização
- CUSTOMIZE: `Porta.luau` monta uma porta de tabuas na frente da camera, o cenario e trocado atras dela e ela abre em `Taverna.luau`. A volta faz o contrario.
- A taverna fica logo atras da camera do portao de proposito: longe, o Roblox demora cerca de 1 s para acender as luzes na troca.
- `Customizar.luau` e so a interface (abas, miniaturas, cores; layout proprio para tela em pe). Camera e personagem ficam no MenuController (`FOCOS` = enquadramento de cada categoria).
- PRONTO salva; VOLTAR descarta. Traits e sorteio de raca ficaram de fora por enquanto, a pedido do Samuel.
- Logo em imagem, fundo transparente: `assets/logo-dungeonborne.png`.
