# SP, status, níveis e vida

| Arquivo | O que faz |
|---|---|
| `shared/Status` | Todas as contas: curvas, marcos, requisitos, dano da arma |
| `shared/Shared/RPGConfig` | Lista e textos dos status, nível máximo, EXP |
| `shared/CustosVigor` | Quanto SP cada ação gasta e como volta |
| `server/RPG/StatusService` | Valores de cada jogador; publica os Attributes |
| `server/RPG/DataService`, `server/RPG/Bootstrap` | Save dos status; entrada e saída |
| `server/StatusHandler` | Pedidos da aba (StatusEvent) |
| `server/VigorService`, `client/Vigor` | SP no servidor; desconto na hora no cliente |
| `server/VidaService`, `character/Health` | Regeneração fora de combate; Health vazio de propósito |
| `server/Recompensas` | EXP ao matar inimigo |
| `client/TelaAtributos` | Aba STATUS |
| `client/Cansaco`, `client/PoucaVida`, `client/BordasTela` | Bordas amarelas e vermelhas da tela |

## Receitas
- Ação nova que gasta SP: custo em `CustosVigor`, `Vigor.pode`/`gastar` no cliente e `VigorService.gastar` no servidor.
- Dar EXP: `StatusService.AddExp`. Curar: `StatusService.Add(jogador, "HP", quanto)`.
- Marco novo: linha em `Status.MARCOS` + `Status.marco(...)` onde ele age.

## SP
- `src/shared/CustosVigor.luau`: custos e recuperacao. O custo de cada golpe e o `vigor` em Golpes; o de segurar um golpe e SP por ponto de dano: 1 com o que nao foi feito para bloquear, ou o `escudo.vigor` do item na mao esquerda.
- **Intencao (Samuel, 31/12/2026, troca a antiga de gasto punitivo):** o SP so existe para impedir combo infinito ou longo demais. Numa luta normal ninguem para por falta dele, e Resistencia continua um must-have: mais SP = pressao mais longa. Medida: com a barra inicial, uns 4 combos completos de espada (16 golpes) sem parar; com 80 de Resistencia (211 de SP), uns 8. A barra nao volta enquanto o combo segue (`ESPERA`), e e isso que o limita. A volta (`CustosVigor.volta`) cresce com o SP maximo.
- `src/server/VigorService.luau`: gasta e recupera; quem manda e o servidor. A corrida e medida pela velocidade do corpo (acima de 15): quando a armadura tiver peso, esse limite precisa acompanhar. `src/client/Vigor.luau`: desconta na hora para o comando responder sem esperar o servidor.
- Com 1 de SP ou mais a acao sai, mesmo custando mais. Bloqueando, o SP volta a 35%.
- Zerou = ofegante por 2.5 s (eram 4; a pose e a regra sao pedido do Samuel): so da para andar. Comeca quando a acao que gastou o resto termina. O servidor poe o Attribute `Ofegante` no personagem; `src/client/Ofegante.luau` faz a pose (respiracao, espada apoiada no chao), `Cansaco.client.luau` as laterais amarelas da tela e trava o pulo, e o Hud pinta a barra de vermelho. Comando novo que nao seja andar pergunta a `Vigor.pode()` ou `Vigor.ofegante()`.
- Custo de golpe novo: leve uns 5 a 8, pesado uns 14, aereo 13. O terceiro parametro do `VigorService.gastar` (segundos ate o SP voltar) e o que segura o tiro do arco: nao tirar.

## Status e níveis
- Pedido do Samuel (29/12/2026): jogo de grind com PvP e PvE fortes, nem dificil como Deepwoken nem facil de grindar. Proposta com a pesquisa: https://claude.ai/artifact/4p5hQcrfdgNfdMJMDu24Qo
- `src/shared/Status.luau`: todas as contas (curvas, marcos, requisitos, dano da arma). Le os Attributes do Player ou do Model do inimigo; quem nao tem vale 10. `RPGConfig` so tem a lista e os textos.
- Vitalidade (VIT) = vida, Resistencia (END) = SP, Forca (STR) = armas pesadas, Destreza (DEX) = armas leves e dash barato (absorveu a Agilidade), Inteligencia (INT) = mana e armas magicas, Sorte (LCK) = fechada (`FECHADOS`) ate existir loot. O peso de armadura entra na Forca quando houver armadura.
- Nivel maximo 100 por enquanto (Samuel): `RPGConfig.NivelMaximo`. Nele o EXP para de contar.
- 3 pontos por nivel, base 10, maximo 80; o ganho cai em 30 e em 50. Marcos (`MARCOS`): bonus pequenos em 30 e 50, ideia do Samuel. Marco novo = linha em `MARCOS` + `Status.marco(quem, atributo, valor)` onde ele age.
- `StatusService`: os maximos de vida, SP e mana saem dos atributos (nao gravar MaxHP direto). `Distribuir`, `Redistribuir` (de graca por enquanto, so fora de luta) e `aoMudar`. Publica `<ATRIBUTO>Base` (sem equipamento) e `Pontos`. Os pontos livres nao sao salvos: saem do nivel menos o que foi gasto.
- Arma: `dano` (vezes o dano dos golpes), `escala` (nota A a D por atributo) e, em qualquer item, `nivel` e `requer`. Sem cumprir nao equipa; bonus de item nao conta para requisito. Quem deixa de cumprir tem o item guardado na mochila (`conferirEquipados`).
- `src/server/Recompensas.luau`: EXP de quem tirou 20% ou mais da vida do inimigo. O Espadachim da 50. Inimigo novo chama `Recompensas.pagar(modelo, exp)` ao morrer. Matar jogador nao da EXP.
- Tela: `src/client/TelaAtributos.luau` (previa com + e -, segurar repete cada vez mais rapido, Confirmar). Pedidos: `StatusHandler` (`StatusEvent`). O comando de ADM `/nivel 20` (guia/adm.md) muda o nivel e devolve os pontos.

## Regeneração
- `src/server/VidaService.luau`: a vida volta 1% por segundo so fora de combate; em combate, nada (pedido do Samuel: no futuro so com pocoes e magias). Combate = levou ou acertou golpe ha menos de 8 s, ou um inimigo esta atras dele. Golpe ou perigo novo que nao passe pelo Combate chama `VidaService.lutou(jogador)`.
- `src/character/Health.server.luau` e vazio de proposito: desliga a regeneracao padrao do Roblox. Nao apagar.
