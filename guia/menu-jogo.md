# Menu do M, HUD e guildas

| Arquivo | O que faz |
|---|---|
| `client/Menu`, `client/MenuJogo` | Tecla M; janela, coluna do personagem e `ABAS` |
| `client/EstiloMenu`, `shared/Blocos`, `client/Icones` | Cores e peças do menu; botões em bloco; ícones 9x9 |
| `client/Retrato` | Personagem 3D do menu |
| `client/TelaInventario`, `client/TelaAtributos`, `client/TelaMagias`, `client/TelaGuilda`, `client/TelaConfig` | Uma por aba |
| `client/PecasHud` | Base de todo indicador da tela: escala, quando aparece, letras |
| `client/Hud`, `client/Equipado`, `client/IconeEstilo`, `client/MagiasHud`, `client/ContadorDano`, `client/Chat` | Os indicadores |
| `client/AvisoSave` | Linha no alto quando o save não carregou |
| `shared/Guildas`, `server/GuildaService`, `server/GuildaHandler` | Regras do nome; tudo da guilda; GuildaPedido |

## Receitas
- Aba nova: módulo `Tela<Nome>` com `montar(pagina, largura, altura)` e, se precisar, `abrir`/`fechar` + uma função `montar...` e uma linha em `ABAS` no `MenuJogo`. Modelo menor para copiar: `TelaMagias` ou `TelaGuilda`.
- Indicador novo: `<Nome>.client.luau` com `PecasHud.tela` + opção `Mostrar<Nome>` em `Preferencias` (obrigatório poder desligar). Modelo mais curto: `Equipado`.

## Menu
- `src/client/Menu.client.luau`: tecla. `src/client/MenuJogo.luau`: janela, coluna do personagem e abas INVENTÁRIO, STATUS, MAGIAS, GUILDA e CONFIGURAÇÕES (aba nova = uma linha em `ABAS`). `src/client/TelaInventario.luau`: espacos de equipamento, mochila, arrastar e detalhe. `src/client/EstiloMenu.luau`: cores, letra (Garamond) e pecas. Estilo pedido pelo Samuel: Elden Ring com a nossa cara, em tela cheia, fundo escuro translucido, dourado fino que some nas pontas, sem moldura. `src/client/Retrato.luau`: personagem 3D. `src/client/Icones.luau`: icones em quadradinhos.
- Clique escolhe, dois cliques ou botao direito equipam, e da para arrastar.
- Os numeros vem dos Attributes do Player (StatusService) e se atualizam sozinhos com o menu aberto. O nome em portugues de cada status e o `Nome` no RPGConfig.
- EXP: conta dentro do nivel e recomeca do zero ao subir; `RPGConfig.ExpParaSubir(nivel)` da a meta (curva provisoria). Para dar EXP: `StatusService.AddExp(player, quanto)`, que ja sobe o nivel.
- O jogo nao pausa: da para andar com o menu aberto. `MenuJogo.aberto()` solta o mouse da trava de mira.

## HUD
- HUD: `src/client/Hud.client.luau`. Desenho em quadradinhos, com cara medieval, para casar com o losango da trava de mira (pedido do Samuel: pixelado, nada liso ou HD). Tudo medido em quadradinhos inteiros e um UIScale inteiro (3 pixels cada em 1080p): nao usar Rotation, degrade nem fonte. Os numeros sao desenhados (`LETRAS`).
  - Losango com o nivel no canto de cima a esquerda; a linha que o contorna e o EXP, acende um quadradinho por vez e, ao fechar, sobe o nivel. Os enfeites (`enfeite`) repetem o losango da mira, com as cores do `IconeMira`; os das pontas acendem conforme o EXP passa.
  - Barras de vida (verde), mana (azul) e vigor (amarelo, vermelho quando ofegante), cada uma menor que a de cima; cores em `EstiloMenu.VITAIS`. O fim e reto, sem enfeite (pedido do Samuel). O que a barra perde fica claro um instante e escorre.
  - Some com o menu aberto e no menu inicial. A barra de vida do Roblox fica desligada.
  - `src/client/PecasHud.luau`: tela com escala, quando aparecer, losangos e letras (`NUMEROS` grandes, `LETRAS` de 5 de altura) para qualquer indicador. Indicador novo usa ele e ganha uma opcao em Preferencias: o Samuel exige que todo extra da tela possa ser desligado.
  - `Equipado.client.luau` (canto de baixo, a direita, pequeno): o estilo de luta do que esta nas maos e a tecla de sacar; a moldura acende com a arma em punho. Quatro pixel arts feitas a mao, uma por estilo e nao por item (pedido do Samuel, 30/12/2026): `IconeEstilo.luau`. Estilo novo = um desenho de 20 x 20 la; deixar livre o canto de cima a direita, onde fica a tecla.
  - `ContadorDano.client.luau` (direita, no meio): soma dos golpes seguidos e o ultimo deles; zera depois de 4 s sem acertar. Le o `Acertou` do AtaqueEvent: dano que nao passe pelo Ataques precisa avisar tambem.
  - `Chat.client.luau`: e o chat do Roblox (letra, cores), com um painel nosso atras que segue o lugar e o tamanho dele. A captura do Studio nao mostra o chat; so a da janela.

## Guildas
- Pedido do Samuel (30/12/2026): aba GUILDA no menu, com criar ou entrar a esquerda e o ranking por pontos a direita. O sistema completo (custo, limites, cargos, convites, como ganhar pontos) ele ainda vai decidir: nao inventar regra.
- Por enquanto: criar com um nome livre, entrar direto pelo nome (ou clicando no ranking), sair. Se o lider sai, fica no lugar o membro mais antigo; sem ninguem, a guilda acaba e o nome fica livre.
- `src/shared/Guildas.luau`: regras do nome e recados. `src/server/GuildaService.luau`: tudo o mais (`GuildaHandler` so abre o RemoteFunction `GuildaPedido`). `src/client/TelaGuilda.luau`: a aba, que pede os dados toda vez que abre (`aoAbrir` em `ABAS`).
- DataStores (`_Studio` no Studio): `Guilds_v1` (a guilda e os membros, pela `Guildas.chave` do nome), `PlayerGuild_v1` (em qual guilda procurar o jogador; vale a lista da guilda) e `GuildPoints_v1` (OrderedDataStore, unico lugar dos pontos: ganhar pontos = `IncrementAsync` nele).
- Nome escrito pelo jogador passa pelo filtro do Roblox, no maximo um por minuto de cada jogador (exigencia deles).
