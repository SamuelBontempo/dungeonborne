# Arco e flecha

| Arquivo | O que faz |
|---|---|
| `shared/Arco` | Regras e números do tiro |
| `client/Arqueiro` | Comandos, mira e as flechas no ar |
| `client/ArcoMao` | Arco, flecha, corda e corpo de quem mira |
| `client/PosesArco` | Poses e golpes de perto |
| `server/ArcoHandler`, `server/ArcoService` | Pedidos (ArcoEvent); confere e dá o dano |

Mudar dano, cadência ou queda da flecha: só `shared/Arco`.

## Regras
- Pedido do Samuel (31/12/2026): arma de duas maos (ocupa MaoDireita e MaoEsquerda). Segurar o botao do pesado = mirar; com ele preso, o esquerdo solta a flecha. Sem mirar, o esquerdo e um combo corpo a corpo inspirado no Arqueiro Verde, MUITO mais fraco de proposito: e so saida para luta apertada, o foco e a longa distancia. Por enquanto so um arco, `ArcoCaca`.
- `src/shared/Arco.luau`: todas as regras do tiro (dano, SP, tempos, velocidade e queda da flecha), iguais no cliente e no servidor. Arco novo = item com `duasMaos = true` e `arco = { flecha, aljava }`, mais os modelos (gerador em `arco/gera.py` nos arquivos do projeto).
- `duasMaos` no item: equipar tira o escudo, equipar escudo tira a arma, e no menu o arco aparece apagado no espaco esquerdo (`Inventario.ocupa`). Espada de duas maos no futuro usa o mesmo campo.
- `src/client/ArcoMao.luau`: arco, flecha, aljava, corda e o corpo de quem mira, de qualquer jogador; as maos chegam ao lugar por conta (`maos`, lido pelo Esqueleto). Vem depois do Conjuro no `Animacoes`. Poses em `PosesArco`. Quem mexer na pose do tronco pergunta a `ArcoMao.peso`.
- `src/client/Arqueiro.client.luau`: comandos, mira e as flechas de todos no ar. A trava de mira liga sozinha enquanto mira e a camera chega um pouco. A flecha so sai com a corda inteira puxada, e o clique antes disso fica guardado. O tiro sai ao SOLTAR o botao: é ai que se sabe se era clique ou carga.
- `src/server/ArcoService.luau`: pedidos em ordem Mirar, Atirar, Cravou; confere cadencia, SP, curva da flecha e paredes. O dano passa pelo `Combate.causarDano` (bloqueio e vila segura valem). A flecha interrompe o golpe de quem leva, sem prender ate a proxima.
- Golpes `Arco1` a `Arco4` (haste para um lado, para o outro, flecha na mao como punhal, chute que afasta): `arco = true` em Golpes, o servidor so aceita com arco. Somam 19 de dano, contra 42 do combo da espada.
- Inimigo acertado de longe vai atras ate 180 studs (`CACA` no Inimigo).
- Ver sem Studio e lutas simuladas: `arco/sim/` nos arquivos do projeto.
- Pedidos do Samuel (31/12/2026, polimento): uma flecha a cada 1,25 s (era 1,1 e depois 1,2; `ENTRE`, a soma dos tempos do `Arco`; a primeira sai rápido porque a flecha já está na corda), arco maior (4,9 studs, quase a altura do personagem) e um lugar melhor nas costas.
- Nas costas (`Porte.arcoNasCostas` e `aljavaNasCostas`): aljava rente e em diagonal, com a boca acima do ombro direito; o arco cruza por cima dela na outra diagonal. Rolando ou sentado ele deita na largura do corpo (`deita`), senão finca no chão.
- Os dois encostam na roupa que há embaixo deles (`Porte.encostos` mede ao longo de cada peça e acompanha a inclinação da capa), não na peça mais saliente das costas: antes sobrava um vão e o Samuel viu o arco "levitando" (31/12/2026). Prefere que entrem um pouco na capa ou na gola a ficarem longe. Capa, cabelo ou armadura nova: `arco/costas.py` nos arquivos do projeto desenha o arco com ela.
- No rolamento o arco deita na largura do corpo (nas costas e na mão) e volta em 0,45 s, começando antes de o corpo ficar em pé (`TEMPO_LEVANTA`, `VOLTA_ROLANDO` no ArcoMao). Voltar junto com o peso do rolamento (0,12 s) dava um tranco que o Samuel notou (31/12/2026).
- Mudou o tamanho do arco no gerador: acertar `FIO`, `PONTA_FIO`, `BRACO` e o 1.86 do `vestir` no ArcoMao, e a caixa `ARCO` do Ataque.
- Tiro carregado (pedido do Samuel, 31/12/2026): mirando, segurar o esquerdo puxa a corda mais um pouco; solto depois de `CARGA` (0,9 s) quebra a defesa (`pesado` no Combate), antes disso é um tiro comum. Números `CARGA_...` no `Arco`: 1,9x o dano, com o mesmo dano por segundo que os tiros comuns. Rolar, levar golpe ou bloquear perde a carga. O servidor mede o tempo e se o corpo ficou parado (`Carregar` antes de `Atirar`; Attribute `ArcoCarga` para os outros verem).
- Esquiva (Q) com o arco na mão é sempre o rolamento, nunca o passo (pedido do Samuel, no `Dash`); por isso não há passos no `PosesArco`. Rolando, arco e flecha deitam na largura do corpo (`estado.rolando` no ArcoMao).
- Nerf (pedido do Samuel, 31/12/2026: em luta real era só atirar e correr): em TODO tiro, até no clique, os pés ficam presos do botão descer até `PRESO` (0,45 s) depois da flecha (`firmar` no Arqueiro). Só o rolamento, a guarda ou um golpe tiram dali. Entre um tiro e outro ainda se anda devagar mirando.
- SP do tiro: 24, e 38 o carregado, com `FOLEGO` (1,1 s) sem o SP voltar depois de cada um. Sem o `FOLEGO` o intervalo entre flechas paga o tiro, por mais caro que seja, quando a recuperação geral sobe.
