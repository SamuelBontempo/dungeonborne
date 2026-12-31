# Golpes, dano e bloqueio

| Arquivo | O que faz |
|---|---|
| `shared/Golpes` | Números de cada golpe: tempos, dano, SP, impulso. O tipo no topo explica cada campo |
| `shared/Cadencia` | De quanto em quanto tempo dá para atacar |
| `shared/Impulso` | Velocidade que o golpe e o passo dão ao corpo |
| `shared/ZonaSegura` | Onde jogador não machuca jogador |
| `client/Ataque` | Cliques, escolha do golpe (`escolherBase`), impulso (`mover`), acerto (`varrer`, `cortar`, `levar`) |
| `client/Golpe` | Qual golpe cada personagem está dando, em que instante, e a pose dele |
| `client/PosesGolpe` | Quadros dos golpes de espada |
| `client/Bloqueio` | Tecla F |
| `client/Impactos`, `client/Rastro`, `client/BrilhoEspada` | Lascas e tremor; risco da lâmina; brilho do pesado |
| `server/AtaqueHandler` | Recebe os pedidos do AtaqueEvent |
| `server/Ataques` | Confere o golpe e chama o Combate |
| `server/Combate` | Único lugar que dá dano: bloqueio, quebra, tranco, empurrão, armadura |
| `server/Andamentos` | O golpe de cada um visto pelo servidor; interrupção e tranco |

## Caminho de um golpe
Clique > `Teclas` > `Ataque.comecar` (`Golpe.iniciar`, SP no `Vigor`) > AtaqueEvent `Golpe` > `Ataques.comecar`. A lâmina encosta > `Acertou` > `Ataques.acertar` > `Combate.causarDano` > Attributes no alvo (`Atingido`, `ImpactoBloqueio`, `DefesaQuebrada`) > aviso `Acertou` para todos > `Impactos`, `Sons` e `ContadorDano`.

## Receitas
- Golpe novo: entrada em `Golpes` + quadros no arquivo de poses do estilo (`PosesGolpe`, `PosesPunhos`, `PosesEscudo`, `PosesArco`, `PosesFoice`). Só mexer no `Ataque` se um comando novo o escolhe. O som sai sozinho, menos estocada (`doVento` no Sons).
- Fonte nova de dano: sempre `Combate.causarDano(alvo, dano, origem, pesado, tranco, atacante, repele)`; para dar EXP, também `Recompensas.acertou`.
- Balancear: só `Golpes` (e `dano` do item, que no arco também muda a flecha). Em 31/12/2026 o Samuel pediu dano corpo a corpo um pouco menor: tudo caiu uns 15%, e o combo de espada (36 no total) precisa de umas três voltas para matar 100 de vida. Depois, lutas simuladas (`articulacoes/duelo/` nos arquivos do projeto).

## Ataques
- Clique esquerdo: combo `Leve1` a `Leve4` (eram 5; ideia de um comentário no DevLog, aprovada pelo Samuel): os cortes comuns de espada (diagonal, diagonal de volta, horizontal e de cima para baixo), cada um nascendo de onde o anterior parou; o último é o `fecha`. Direito: `Pesado`. Correndo: `Corrida` e `PesadoCorrida`. Esquerdo durante o passo (Q): `Estocada` para a frente, `Recuo` para tras: um movimento so, corta enquanto o passo ainda leva o corpo (nunca um segundo salto).
- Golpe aereo (pulo + esquerdo, com espada ou so com o escudo; os punhos nao tem): `Aereo`. A espada sobe na hora e espera no alto, no instante `carga`, ate faltarem `queda` segundos para o chao (`cair` no Ataque); assim o corte chega junto com o corpo de qualquer altura. Usa os mesmos avisos `Carregar` e `Soltar` do pesado, sem ganhar dano. Mantem a velocidade do pulo ate pousar (`embala`). De proposito caro em SP e lento para se recompor no chao (nem o dash corta antes de `encadeia`), para o PvP nao virar so pulo. Clicar ate 0.1 s antes de pular tambem vale. Desnivel de menos de 1 stud nao conta como ar.
- Direcao: `Golpe.iniciar(personagem, id, frente, lado)`. O golpe anda para onde o jogador anda sem virar o corpo; `direcionar` (Golpe) adapta as pernas de lado e de costas, e `Golpe.velocidade` aproveita a velocidade que o corpo trazia. `Corrida` e `PesadoCorrida` so para a frente.
- Andando de lado ou de costas (trava ligada) a espada fica na frente (`alerta` no Saque); para tras do corpo, so correndo para a frente.
- Passo para a frente vindo da corrida: a espada continua para tras do corpo (`leva` no Saque) e a corrida reassume sem trazer a lamina para a frente. Pedido do Samuel.
- Pausas em `src/shared/Cadencia.luau` (cliente e servidor): depois do golpe que fecha o combo (ou de 5 leves seguidos, contando os do passo), 0.45 s sem atacar; entre pesados, 0.6 s.
- Pesado carregado: segurar o botao direito prende o golpe no instante `carga` (Golpes). Dano ate 1.8x em 0.9 s; sai sozinho em 1.7 s; o dash cancela. O servidor mede o tempo (`Carregar` e `Soltar`). `src/client/BrilhoEspada.luau`: o vinco da lamina acende da guarda ate a ponta, e a ponta da um lampejo fino na carga maxima e antes do golpe. Rastro de todos os golpes: `src/client/Rastro.luau` (claro nos leves, vermelho nos pesados), um arco curvo de Beams (o Trail liga os quadros com retas e o arco virava poligono). O Samuel pediu esse efeito sutil: nao aumentar.
- Q ate 0.12 s depois do clique vira o golpe do passo.
- Estilo pedido pelo Samuel: espada de UMA mao, golpes simples e pe no chao, referencia souls like. Nada de segurar com as duas maos, saltar alto ou girar no clique. O `Giro` esta pronto em Golpes, marcado `reservado`, para virar habilidade.
- Sem a trava de mira, o pesado sai ao soltar um clique rapido, porque segurar o direito gira a camera.
- `src/shared/Golpes.luau`: tempos, dano e impulso de cada golpe (cliente e servidor leem daqui). `src/client/PosesGolpe.luau`: quadros. `src/client/Golpe.luau`: golpe e instante de cada personagem. `src/client/Ataque.client.luau`: cliques, ordem do combo, impulso e acerto (varre o caminho da lamina de verdade). `src/server/Ataques.luau`: confere e da o dano.
- Angulo dos cortes (pedido do Samuel, 30/12/2026: "angulos comuns e meios normais de se cortar com a espada"): o fio aponta para onde a lamina vai (`laminaZ`, erro ate uns 15 graus no corte) e a lamina nunca dobra para tras do antebraco (ate uns 110 graus entre os dois). Medir com `escudos/golpes/` nos arquivos do projeto (roda.sh, sinal.py, fio.py).
- O golpe continua a velocidade em que o corpo ja estava (`emendar` no Golpe, `vel` e `para` no Quadros), tambem no braco do escudo: sem isso cada golpe parava um quadro e arrancava de uma vez, e o combo ficava truncado.
- Golpe nao tem quadro em t = 0: ele parte da pose do quadro anterior, por isso emenda em qualquer coisa. Golpe novo = uma entrada em Golpes e outra em PosesGolpe.
- Golpe e passo nascem do corpo que estava na tela (`Saque.lembrar`, `antesDoPasso`). Camada nova que mude a pose depois do `Saque.aplicar` entra antes do `lembrar`, senao o proximo golpe da um estalo.
- O servidor ve quem ataca atrasado: distancia (`DEFASAGEM`) e abertura (`RECUO_ABERTURA`) do Ataques descontam isso. O dash cancela o golpe tambem no servidor (`Andamentos.cancelar`) e devolve o SP se ele mal tinha comecado.
- O clique fica guardado por 0.4 s, e enquanto o passo ou a pausa do combo o seguram. Depois do `impacto` o dash corta o golpe; depois de `solta`, andar e bloquear tambem.
- Golpe recebido interrompe o ataque (pedido do Samuel, souls like), leve ou pesado, mesmo carregando. Bloqueado nao interrompe. `tranco` em Golpes = segundos em que quem apanhou nao ataca: tem que cobrir o proximo golpe do combo ate ele encostar. O primeiro golpe de uma sequencia segura tambem a defesa, entao o segundo sempre entra; do terceiro em diante da para sair com bloqueio ou dash depois de `DEFESA` (Andamentos). Durante o tranco o corpo nao anda.
  - Servidor: `Andamentos.interromper`, chamado pelo Combate, que publica os Attributes `Tranco` e `TrancoDefesa`. Cliente: `Golpe.trancar` (golpe `Tranco`, poses `TrancoR` e `TrancoL`, com espada e com punhos); no meio de um passo ou rolamento o movimento segue e so o ataque fica preso.
  - Troca de golpes ainda existe quando os dois se acertam antes de um saber do outro (`TROCA` no Ataques). Os bonecos de treino nao entram nisso.
- Reacoes: `Reacao.luau` (tranco em quem apanha, Attributes `Atingido`, `AtingidoDe`, `AtingidoForte`), `Quebrada` em PosesGolpe (defesa quebrada, Attribute `DefesaQuebrada`), `Impactos.luau` (lascas, clarao, tranco da camera, balanco dos bonecos).
- Vila segura (Samuel, 30/12/2026): entre jogadores ninguem da dano se um dos dois esta na vila (com fazenda, moinho e campo de treino). `src/shared/ZonaSegura.luau`: um retangulo por zona em `ZONAS`. Fora dali o PvP e livre; inimigos e bonecos nao mudam. A vila cresceu = aumentar o retangulo.
