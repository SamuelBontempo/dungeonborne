# Dungeonborne

Jogo de Roblox sincronizado com Rojo (ver default.project.json).

- Scripts em src/server, src/shared, src/client e src/character. Arquivos .rbxm sao binarios.
- O PC do Samuel puxa a branch main automaticamente (atualizar.bat) enquanto o iniciar.bat esta aberto.
- O mapa e montado por codigo quando o servidor abre (ver Mapa e vila): nao aparece no modo de edicao do Studio, so no Play. O resto do Workspace (Baseplate, spawn, EspadaMedieval) esta so no place.

## Estado em 28/12/2026

### Objetivo do personagem (definido pelo Samuel)
Modelo simples, para (1) dar mais opcoes de customizacao, (2) receber mais detalhes depois e (3) focar em animacoes e fluidez no combate. Manter a estetica atual (blocos, tons de couro e tecido). Customizacao e so visual: pecas com cara de equipamento ficam de fora.
O Samuel autorizou mexer em tudo que envolva este projeto sem pedir permissao a cada passo.

### Personagem e sistema de aparencia
- Corpo em blocos com cotovelos e joelhos (pedido do Samuel, 30/12/2026): ver Articulacoes. O `StarterCharacter` do place continua R6; quem o divide e o codigo.
- `src/shared/CharacterAppearanceModule.luau` aplica os itens de `src/shared/CustomizationAssets/<Categoria>/<Item>/<Membro>/`.
- `src/shared/CatalogoAparencia.luau`: lista de tudo que o jogador pode escolher (categorias, nomes, cores). Peca nova = criar em CustomizationAssets e acrescentar uma linha aqui; o menu e a validacao do servidor saem dessa lista.
- `src/server/PlayerAppearanceHandler.server.luau` veste o visual salvo ao entrar e no respawn, e publica no Attribute `Visual` do Player (JSON). O menu manda a escolha pelo RemoteEvent `SalvarAparencia`. `AparenciaStore` salva no DataStore `PlayerAppearance_v1` (`_Studio` no Studio).
- Cor de pele e de cabelo: `SkinColor` e `HairColor` no ApplyAppearance. O cabelo tinge so as pecas em SmoothPlastic; presilhas em Metal/Fabric ficam como estao.
- As pecas (menos os seis primeiros rostos, o cinto e a bolsa) sao texto: `<Item>.model.json`, com `RelativeCFrame` em relacao ao membro. O modulo prende tudo com `Weld` e C0. Nao usar WeldConstraint: em copia do personagem no meio da animacao a peca fica torta (era o cabelo torto no menu).
- Pecas que envolvem braco ou perna: cada camada um pouco maior que a de baixo tambem na face de dentro (0.005), senao as cores piscam uma sobre a outra. Armadura cobre a camisa por dentro tambem (perna alem de 0.509, braco alem de 0.523, lado e fundo do tronco), senao a cor dela aparece na corrida.
- `Capa` (atributo do item) e `SomeComCapa` (atributo da mecha): o cabelo comprido some por dentro da capa. Na corrida a cabeca gira ate 28 graus: atras do pescoco, capa e gola nao podem passar de Y 1.12 (no Torso), senao a cabeca atravessa.

### Articulacoes (cotovelos e joelhos)
- `src/shared/Articulacoes.luau`: `articular(modelo)` divide cada braco e perna em tres. A de cima guarda o nome antigo (`Right Arm`), a de baixo e nova (`Right Forearm`, `Right Shin`) e no meio um cilindro (`Right Elbow`, `Right Knee`) gira metade da dobra e tapa o vao. Chamar antes de vestir (jogador: PlayerAppearanceHandler; inimigo: InimigoTreino; retrato do menu: `Boneco.aVontade`). Inimigo novo de blocos faz o mesmo.
- O Humanoid mede a altura pela peca `Leg`, que ficou mais curta: por isso `articular` soma 1.07 no HipHeight.
- Roupa e armadura continuam desenhadas para o membro INTEIRO, com `RelativeCFrame` do centro dele. `encaixar` decide a peca certa e corta em duas (mais um cilindro na dobra) a que passa pela articulacao. Quando ele erra: Attribute `Dobra` ("cima", "meio" ou "baixo") na peca, ou o comeco do nome em `PELO_NOME`. Conjunto novo: conferir com braco e joelho dobrados.
- Poses: `armX/Y/Z` apontam a linha do ombro ate a MAO, e `legX/Z` a do quadril ate o PE; a dobra nao tira a mao nem o pe da linha, so aproxima. `elbowR/L` = quanto o cotovelo dobra, `cotR/L` = para que lado ele aponta (+ = para fora), `knee` = dobra minima do joelho. O resto da perna sai sozinho: o pe fica no chao e o joelho dobra (`solveLeg` no Esqueleto).
- Golpe novo: o cotovelo recolhe na preparacao e estica no corte. Mao, espada, escudo e soco ficam no antebraco (`Articulacoes.MAO`, `PUNHO`).
- Ver roupas e poses dobradas sem Studio: `articulacoes/` nos arquivos do projeto.

### Pecas disponiveis
Pedido do Samuel (30/12/2026): mais roupas, rostos e cabelos antes dos NPCs, que vao usar as mesmas pecas (gente da vila medieval).
- Shirts: DefaultShirt, BlueTraveler, CrimsonLaced, LinenSuspenders, ForestVest, DuskTunic, PeasantTunic, FieldVest, LumberPlaid, SailorStripes, WoolSweater, SmithApron, TavernBodice, VillageDress, MerchantCoat, NobleDoublet, MonkRobe
- Pants: DefaultPants, BrownTrousers, StripedBlue, RolledCanvas, GreenCargo, CharcoalWraps, PatchedTrousers, FarmShorts, PlaidTrousers, LacedLeather, PuffedBreeches, TwoTone, LongSkirt
- Faces: DefaultFace, Cheerful, Serious, Determined, Freckled, Wink, Gentle, Elegant, Sly, Sleepy, Rosy, Scarred, Elder, Stubble, Mustache, Goatee, FullBeard, LongBeard
- Hair: DefaultHair, ShortMessyBrown, LongStraightSilver, HighPonytailBlack, BraidedBlonde, WildSpikyAuburn, SidePart, SlickedBack, BowlCut, CurlyBrown, RoundAfro, TopKnot, Mohawk, ShortBob, LowBun, LongWavy, BackBraid, PigTails, BaldingGray
- Boots: DefaultBoots (refeita), LeatherBoots, ShadowBoots (sem a adaga), ClothBoots (pano, no lugar da MageSlippers), Sandals, WoodenClogs, RidingBoots, WinterBoots, PointedShoes
- Accessories: DefaultBelt, DefaultPouch, ClothSash, RopeBelt, TravelerCloak, RoyalCape, NomadScarf, FurMantle, HalfCape, KnitShawl, NeckKerchief

- As pecas de 30/12/2026 saem de um gerador em Python nos arquivos do projeto (`customizar/pecas`: cabelos.py, rostos.py, roupas.py). `confere.py` acusa faces que piscam (pecas entre si e todas as combinacoes) e `confere.py vaza` a roupa que aparece por cima das armaduras; `foto.js` mostra vestido, parado, correndo e sentado.
- Rosto em texto: `Faces/<Item>.model.json` com o SurfaceGui; barba em relevo = pasta `Head` ao lado dele. Todo rosto barbudo tem tambem a barba desenhada (quadros `Beard_`), que e a que sobra quando o elmo esconde a em relevo. A barba segue a cor do cabelo, mesmo na ORIGINAL.
- `SomeComArmadura` (atributo da peca): volume (saia, manga fofa, avental) que some quando ha armadura no torso.
- Saia: camadas por perna com `Dobra` (cima, meio, baixo), ver `saia()` no gerador.
- Peca que atravessa o cotovelo ou o joelho so na frente ou atras nao e cortada: desenhar em duas.
- No menu da taverna a lista rola quando passa da altura (`ALTURA_DEITADO` e `ALTURA_EM_PE` no Customizar).

O que tem cara de equipamento nao entra aqui: vira item (ver Inventario).

### Animacoes e corrida
- `src/client/Animacoes.client.luau`: animacoes procedurais (por codigo, sem AnimationId) de andar, correr, parado, pular, cair, aterrissar, sentar e escalar. As poses, o esqueleto e o CONFIG ficam em `src/client/Esqueleto.luau`, que os moradores da vila usam tambem.
- Cada cliente anima todos os jogadores escrevendo em Motor6D.Transform no PreSimulation. AnimationTracks de prioridade Action sem loop (ataques) passam por cima em bracos, cabeca e cintura, nao nas pernas nem no Torso.
- `src/client/Velocidade.luau`: unico lugar que escreve o WalkSpeed (andar 10, correr 21, bloquear 5). Ninguem guarda a velocidade antiga para devolver: `limitar` (teto, ex. bloqueio), `multiplicar` (peso da armadura e lentidao, quando vierem) e `impor` (dash e golpe), sempre com nome e `nil` para tirar. O impulso do dash e dos golpes nao muda com o multiplicador.
- `src/client/Corrida.client.luau`: Shift alterna andar e correr. O Shift Lock foi desligado por usar a mesma tecla. Correr gasta SP; quando zera, o personagem volta a andar.
- Sem junta de tornozelo (removida a pedido do Samuel).
- Velocidade, giro e contato com o chao sao filtrados para reduzir tremidas. A altura do tronco segue uma onda suave por passo e o joelho dobra o que for preciso para o pe ficar no chao.
- Corrida revista em 29/12/2026 (comentario no DevLog): o braco vai mais para a frente que para tras, chega ao extremo junto com a perna, e o pe fica no chao so o tempo que a perna alcanca (`duty` no movePose), senao patina.
- O personagem comeca andando. Com o menu inicial aberto a velocidade e 0 e as teclas nao valem: quem le tecla pergunta a `src/client/MenuInicial.luau`.

### Dash (rolamento no Q)
- `src/client/Dash.client.luau`: tecla, direcao, velocidade e colisao. `src/client/Rolamento.luau`: duracao, curvas e quadros da pose. `Animacoes` aplica a pose e apoia o corpo no chao (`applyRoll`). `src/server/DashHandler.server.luau` avisa os outros jogadores.
- Rola na direcao em que esta andando; parado, rola para a frente. Direcao travada e pulo desligado ate o fim.
- Gasta SP (custos no CustosVigor). Nao da invencibilidade.
- Quem desliga a colisao do Torso e da Head tem que religar: o Humanoid so refaz isso ao mudar de estado (pulo, queda). O rolamento nao devolvia e dava para atravessar parede ate pular (o Samuel viu, 30/12/2026).
- Com o escudo nas costas o corpo sobe so um pouco (`SHIELD_ROLL` e `Rolamento.deCostas`) e o escudo cola nas costas so enquanto elas estao no chao (antes disso a capa apareceria por cima): a chapa nao conta como apoio, senao vira um pulinho (o Samuel reclamou). A ponta dele entra no chao por um instante, de proposito.
- Com a espada na mao o Q e um passo (`src/client/Passo.luau`): com a trava de mira ou bloqueando, frente, tras, lado ou diagonal com o corpo virado para a camera. Sem a trava, sempre para a frente do corpo, na direcao em que anda (pedido do Samuel: nada de virar e desvirar). Sem direcao, passo para tras.
- Com a trava de mira ligada, o dash para tras (e nas diagonais de tras) e um passo mesmo sem espada (`Passo.poseLivre`). Para a frente e para os lados continua rolando, e no lado o corpo volta a olhar para a mira enquanto levanta.
- `humanoid:Move` precisa rodar logo depois dos controles (BindToRenderStep); no PreSimulation e ignorado.

### Espada (R)
- R saca e guarda a arma equipada na mao direita (sem arma, levanta os punhos: ver Combate desarmado). Guardada ela fica na bainha, na cintura esquerda; sacada, a bainha fica vazia; desequipada, somem as duas. Todo jogador ja comeca com a espada equipada.
- O Attribute `Arma` do personagem (id do item) vem do InventarioService; o Saque monta arma e bainha por ele.
- Como a arma guardada aparece depende do tipo, no `porte` do item: `src/client/Porte.luau` (tabela `LUGARES`). `Cintura` = espadas de uma mao. Os outros tipos (duas maos, arco) o Samuel quer de jeitos diferentes: entrada nova em `LUGARES` e o `porte` no item. A bainha e o modelo do campo `bainha` (`BainhaFerro`), na mesma origem da arma.
- A espada e uma so: guardada, o motor dela prende no Torso; em punho, no Right Forearm. A troca desliza pela boca da bainha.
- Quinze espadas de uma mao, cada uma com a sua bainha (`Bainha...` de mesmo nome; a de madeira usa BainhaPano e a de ferro BainhaFerro), espalhadas do nivel 1 ao 96. Comeco: `EspadaMadeira` (a inicial), `EspadaMedieval` (ferro), `EspadaBronze`, `EspadaMercenario`, `EspadaAcolito` (Inteligencia). Meio: `EspadaCacador` e `EspadaGuardaReal` (Destreza), `EspadaRunica` e `EspadaAfogado` (Inteligencia), `EspadaCarrasco` (Forca). Fim: `EspadaObsidiana` e `EspadaUltimoRei` (Destreza), `EspadaBrasa` e `EspadaDragao` (Forca), `EspadaEclipse` (Inteligencia). Pe no chao no comeco, diferenciadas so no fim (Samuel). Os golpes sao os mesmos (dano e notas mudam, ver Status): ponta sempre em 3.5, lamina igual nos dois fios (o golpe de volta corta com o outro) e centro reto com menos de 0.27 de espessura, por onde o vinco acende.
- Espada nova: a lamina cabe inteira dentro da bainha, a guarda nao entra na `Boca`, e duas pecas de cores diferentes nunca terminam no mesmo plano (piscam). Conferidas assim em 29/12/2026.
- Modelo: `src/shared/Equipamentos/EspadaMedieval.model.json` (origem no meio do cabo, +Y = ponta). E a versao em blocos da `EspadaMedieval` que esta no Workspace, que continua la como estava.
- `src/client/Espada.client.luau`: tecla. `src/client/Saque.luau`: tempos, poses, modelo na mao (Motor6D `PunhoEspada` no Right Forearm). `Animacoes` chama `Saque.aplicar` e `Saque.posicionar`. `src/server/EspadaHandler.server.luau` guarda o Attribute `EspadaSacada` no personagem.
- A espada so existe nos clientes: o servidor sabe se esta em punho pelo atributo, nao pela peca.
- A direcao da lamina e definida no espaco do personagem, nao do braco, por isso ela fica firme enquanto o braco balanca. Some ao sentar ou escalar.
- Andando a ponta fica baixa na frente; correndo a espada vai para tras. Bracos e lamina tem ritmo proprio, em molas (`guarda`, `tras`, `arrasto` no Saque): o braco sai primeiro e a lamina vem atras, varrendo baixo por fora da perna. O Samuel nao gostou da virada brusca que havia antes.
- Poses em `src/client/PosesEspada.luau` (guarda, bloqueio e quadros dos passos); `Quadros.luau` le os quadros; `Saque.luau` mistura tudo. Parado com a espada = em guarda.
- Bloqueio: segurar F (`src/client/Bloqueio.client.luau`). Anda a 5 e fica virado para a camera. O servidor guarda o Attribute `Bloqueando`, e no meio de um golpe so liga depois que ele solta o corpo (`src/server/Andamentos.luau`, o golpe de cada jogador visto pelo servidor).
- Todo dano de golpe passa por `src/server/Combate.luau` (`Combate.causarDano(alvo, dano, origem, pesado)`): o bloqueio segura 80% do que vem de ate 75 graus de cada lado da frente. Um golpe pesado quebra a defesa: dano inteiro e `Atordoado` por 0.85 s. Segurar um golpe gasta SP; se nao der, o dano ainda e reduzido, mas a defesa quebra.

### Ataques (cliques)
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
- Inimigo humano (pedido do Samuel, para testar a luta sozinho): `src/server/InimigoTreino.server.luau` monta o Espadachim depois dos bonecos (apagar o arquivo tira ele do jogo) e `src/server/Inimigo.luau` e a cabeca dele; dificuldade no topo.
  - `src/server/Lutador.luau`: quem luta pelas regras do combate e um Player ou um Model com a tag `Lutador`. Andamentos, VigorService e Ataques aceitam os dois. Inimigo novo com espada = Model com a tag, os Attributes `SP`, `MaxSP`, `Arma` e `EspadaSacada`, e chamar `Ataques.comecar`; as animacoes saem sozinhas.
  - `src/server/Ataques.luau`: regras dos golpes (o AtaqueHandler so recebe os pedidos dos jogadores). `src/shared/Impulso.luau`: velocidade do corpo no golpe e no passo, igual para jogador (cliente) e inimigo (servidor).
  - Quem confere se o golpe do inimigo encostou e o cliente de quem apanha (`levar` no Ataque, pedido `Levou`): vale o que ele viu na tela. Um cliente adulterado pode nao avisar; quando houver recompensa, conferir tambem no servidor.
  - O inimigo anda em linha reta, sem desviar de paredes.
- Vila segura (Samuel, 30/12/2026): entre jogadores ninguem da dano se um dos dois esta na vila (com fazenda, moinho e campo de treino). `src/shared/ZonaSegura.luau`: um retangulo por zona em `ZONAS`. Fora dali o PvP e livre; inimigos e bonecos nao mudam. A vila cresceu = aumentar o retangulo.
- `src/server/BonecosTreino.server.luau`: dois bonecos no campo de treino da vila (a oeste da praca), um deles com escudo. Qualquer Model com Humanoid e HumanoidRootPart ja pode apanhar.

### Arco e flecha
- Pedido do Samuel (31/12/2026): arma de duas maos (ocupa MaoDireita e MaoEsquerda). Segurar o botao do pesado = mirar; com ele preso, o esquerdo solta a flecha. Sem mirar, o esquerdo e um combo corpo a corpo inspirado no Arqueiro Verde, MUITO mais fraco de proposito: e so saida para luta apertada, o foco e a longa distancia. Por enquanto so um arco, `ArcoCaca`.
- `src/shared/Arco.luau`: todas as regras do tiro (dano, SP, tempos, velocidade e queda da flecha), iguais no cliente e no servidor. Arco novo = item com `duasMaos = true` e `arco = { flecha, aljava }`, mais os modelos (gerador em `arco/gera.py` nos arquivos do projeto).
- `duasMaos` no item: equipar tira o escudo, equipar escudo tira a arma, e no menu o arco aparece apagado no espaco esquerdo (`Inventario.ocupa`). Espada de duas maos no futuro usa o mesmo campo.
- `src/client/ArcoMao.luau`: arco, flecha, aljava, corda e o corpo de quem mira, de qualquer jogador; as maos chegam ao lugar por conta (`maos`, lido pelo Esqueleto). Vem depois do Conjuro no `Animacoes`. Poses em `PosesArco`. Quem mexer na pose do tronco pergunta a `ArcoMao.peso`.
- `src/client/Arqueiro.client.luau`: comandos, mira e as flechas de todos no ar. A trava de mira liga sozinha enquanto mira e a camera chega um pouco. Sem carga: a flecha so sai com a corda inteira puxada, e o clique antes disso fica guardado.
- `src/server/ArcoService.luau`: pedidos em ordem Mirar, Atirar, Cravou; confere cadencia, SP, curva da flecha e paredes. O dano passa pelo `Combate.causarDano` (bloqueio e vila segura valem). A flecha interrompe o golpe de quem leva, sem prender ate a proxima.
- Golpes `Arco1` a `Arco4` (haste para um lado, para o outro, flecha na mao como punhal, chute que afasta): `arco = true` em Golpes, o servidor so aceita com arco. Somam 19 de dano, contra 42 do combo da espada.
- Inimigo acertado de longe vai atras ate 180 studs (`CACA` no Inimigo).
- Ver sem Studio e lutas simuladas: `arco/sim/` nos arquivos do projeto.

### Combate desarmado
- Pedido do Samuel: R sem arma na mao direita = guarda com os punhos, com tudo o que a espada tem (F bloqueia, Q vira passo com as mesmas regras de direcao), combo de 4 socos no esquerdo (`Soco1` a `Soco4`: jab, direto, gancho, de baixo para cima) e `SocoPesado` no direito, que carrega e quebra a defesa.
- Usa o mesmo Attribute `EspadaSacada`; o que diz se e desarmado e o `Arma` ser nil (`Saque.desarmado`). Equipar ou desequipar em combate baixa a guarda. O servidor so aceita soco sem arma e golpe de espada com arma.
- Poses em `src/client/PosesPunhos.luau` (guarda, bloqueio, passos e `GOLPES`); a mistura e o `comPunhos` do Saque. `puxaR` e `puxaL` deslizam o braco no proprio eixo (positivo = para tras do ombro). Usar pouco e quase sempre negativo: recuado, o ombro sai pelas costas, e o Samuel achou bizarro.
- Alcance (30/12/2026, pedido do Samuel: nao precisar "beijar" o inimigo): o braco e curto, entao quem cobre a distancia e o corpo. Os socos avancam mais que os golpes de espada e, sem espada e com um alvo na frente, o golpe avanca inteiro mesmo parado (`assumir` no Ataque). A caixa de acerto nao cresceu: o punho encosta de verdade. O combo inteiro pega um alvo parado a ate 7 studs. Medir golpe novo com `alcance/` nos arquivos do projeto (alc.sh e cor.sh).
- Em Golpes, `punho` = braco que acerta (o acerto varre uma caixa em volta da mao) e `fecha` = ultimo do combo, depois dele vem a pausa. Correndo ou saindo do passo saem os mesmos socos, no embalo: nao ha versao propria.

### SP (vigor)
- `src/shared/CustosVigor.luau`: custos e recuperacao. O custo de cada golpe e o `vigor` em Golpes; o de segurar um golpe e SP por ponto de dano: 1.7 com o que nao foi feito para bloquear, ou o `escudo.vigor` do item na mao esquerda.
- 29/12/2026: o Samuel achou o gasto demais, "chatinho mesmo com bastantes pontos". Tudo caiu uns 15 a 20% e a volta (`CustosVigor.volta`) cresce com o SP maximo, senao barra grande demorava mais para encher.
- `src/server/VigorService.luau`: gasta e recupera; quem manda e o servidor. A corrida e medida pela velocidade do corpo (acima de 15): quando a armadura tiver peso, esse limite precisa acompanhar. `src/client/Vigor.luau`: desconta na hora para o comando responder sem esperar o servidor.
- Com 1 de SP ou mais a acao sai, mesmo custando mais. Bloqueando, o SP volta a 35%.
- Zerou = ofegante por 4 s (pedido do Samuel): so da para andar. Comeca quando a acao que gastou o resto termina. O servidor poe o Attribute `Ofegante` no personagem; `src/client/Ofegante.luau` faz a pose (respiracao, espada apoiada no chao), `Cansaco.client.luau` as laterais amarelas da tela e trava o pulo, e o Hud pinta a barra de vermelho. Comando novo que nao seja andar pergunta a `Vigor.pode()` ou `Vigor.ofegante()`.
- Intencao do Samuel: administrar o SP e o centro da luta, e subir SP deve ser um must-have. Gasto pesado no comeco do jogo, sem ficar injogavel.

### Status, niveis e requisitos
- Pedido do Samuel (29/12/2026): jogo de grind com PvP e PvE fortes, nem dificil como Deepwoken nem facil de grindar. Proposta com a pesquisa: https://claude.ai/artifact/4p5hQcrfdgNfdMJMDu24Qo
- `src/shared/Status.luau`: todas as contas (curvas, marcos, requisitos, dano da arma). Le os Attributes do Player ou do Model do inimigo; quem nao tem vale 10. `RPGConfig` so tem a lista e os textos.
- Vitalidade (VIT) = vida, Resistencia (END) = SP, Forca (STR) = armas pesadas, Destreza (DEX) = armas leves e dash barato (absorveu a Agilidade), Inteligencia (INT) = mana e armas magicas, Sorte (LCK) = fechada (`FECHADOS`) ate existir loot. O peso de armadura entra na Forca quando houver armadura.
- Nivel maximo 100 por enquanto (Samuel): `RPGConfig.NivelMaximo`. Nele o EXP para de contar.
- 3 pontos por nivel, base 10, maximo 80; o ganho cai em 30 e em 50. Marcos (`MARCOS`): bonus pequenos em 30 e 50, ideia do Samuel. Marco novo = linha em `MARCOS` + `Status.marco(quem, atributo, valor)` onde ele age.
- `StatusService`: os maximos de vida, SP e mana saem dos atributos (nao gravar MaxHP direto). `Distribuir`, `Redistribuir` (de graca por enquanto, so fora de luta) e `aoMudar`. Publica `<ATRIBUTO>Base` (sem equipamento) e `Pontos`. Os pontos livres nao sao salvos: saem do nivel menos o que foi gasto.
- Arma: `dano` (vezes o dano dos golpes), `escala` (nota A a D por atributo) e, em qualquer item, `nivel` e `requer`. Sem cumprir nao equipa; bonus de item nao conta para requisito. Quem deixa de cumprir tem o item guardado na mochila (`conferirEquipados`).
- `src/server/Recompensas.luau`: EXP de quem tirou 20% ou mais da vida do inimigo. O Espadachim da 50. Inimigo novo chama `Recompensas.pagar(modelo, exp)` ao morrer. Matar jogador nao da EXP.
- Tela: `src/client/TelaAtributos.luau` (previa com + e -, segurar repete cada vez mais rapido, Confirmar). Pedidos: `StatusHandler` (`StatusEvent`). So no Studio, o chat `/nivel 20` muda o nivel e devolve os pontos.

### Pouca vida (ferido) e regeneracao
- Pedido do Samuel: com pouca vida a tela fica com as bordas vermelhas e todas as animacoes ganham uma pequena variacao ferida. Limite: 30% (`Ferido.VIDA`). Vale tambem para os inimigos.
- `src/client/Ferido.luau`: so pesa as poses que ja existem (uma mao no ferimento, a direita com a espada guardada porque o cabo atravessa o braco esquerdo, e a esquerda em combate; corpo curvado, manca da perna esquerda, guarda baixa). `Animacoes` e `Saque` chamam cada parte antes do `lembrar`. Animacao nova: se fizer sentido, uma funcao la. No golpe so muda a cabeca e o braco livre, para o alcance continuar igual.
- `src/client/PoucaVida.client.luau`: as bordas da tela. `src/client/BordasTela.luau` desenha qualquer aviso nas beiradas (o amarelo do Cansaco usa tambem).
- `src/server/VidaService.luau`: a vida volta 1% por segundo so fora de combate; em combate, nada (pedido do Samuel: no futuro so com pocoes e magias). Combate = levou ou acertou golpe ha menos de 8 s, ou um inimigo esta atras dele. Golpe ou perigo novo que nao passe pelo Combate chama `VidaService.lutou(jogador)`.
- `src/character/Health.server.luau` e vazio de proposito: desliga a regeneracao padrao do Roblox. Nao apagar.

### Rosto (expressoes)
- Pedido do Samuel: o rosto se mexe, qualquer que seja o escolhido. Pisca sozinho; reage a dano (leve, pesado), bloqueio e defesa quebrada; muda em guarda, golpe, carga, ferido, cansado e morto.
- `src/shared/Rosto.luau` desenha: leva olhos, sobrancelhas e boca do original ate a expressao, por nome das pecas (Eye_1, Eye_2, Brow_L, Brow_R, Mouth_Center...). Rosto novo com esses nomes ja funciona. As medidas saem sempre do CustomizationAssets.
- `src/client/Expressao.luau` escolhe a cara (`CARAS`, `REACOES`, ordem em `escolher`); o `Animacoes` chama por quadro, para jogadores e inimigos com a tag `Lutador`, ate 90 studs da camera.
- No portao, na taverna (`Cena:animarRosto`) e no retrato do menu (`Boneco.piscar`) o heroi so pisca.
- Ver todas as caras sem Studio: `rosto/galeria` nos arquivos do projeto.

### Trava de mira (Ctrl)
- `src/client/Trava.client.luau`: Ctrl liga e desliga. Prende o mouse no centro, leva a camera para o ombro direito e vira o personagem para a mira. Substitui o Shift Lock do Roblox (o Shift e a corrida, e o original depende de uma opcao do jogador).
- `src/client/IconeMira.luau`: o icone, um losango pequeno (14 px em 1080p) com um ponto no meio, desenhado em Frames. O Samuel pediu discreto: nao aumentar.
- `src/client/Giro.luau`: unico lugar que mexe no AutoRotate. Quem quiser virar o personagem usa `Giro.pedir(nome, olhar, prioridade, rapidez)`: trava 1, bloqueio 2, dash 3.

### Magias (teclas 1 a 9)
- Pedido do Samuel (30/12/2026): aba MAGIAS no menu (lista rolando a esquerda, previa no meio, ficha a direita), magias equipadas nas teclas de 1 a 9 e mostradas no canto, depois do quadrado do R, com o desenho e o numero em cima. Todas liberadas para todos por enquanto: `BolaDeFogo` e `PilarDeFogo`. A bola tem que ser bonita: segurar = parado, mirando, com o fogo na mao; soltar = arremessa, com uma explosao em area.
- `src/shared/Magias.luau`: `LISTA` (numeros de cada uma) e regras das casas. Magia nova = entrada la + desenho no `IconeMagia` (20 x 20, livre no canto de cima a direita). O campo `forma` diz como ela funciona: `bola` (voa e explode) ou `pilar` (circulo no chao). Forma nova precisa de poses (um grupo no `PosesMagia`), visual, regra no MagiaService, ramo no `Magia` e na `PreviaMagia`.
- `src/server/MagiaService.luau`: mana, recarga, alcance e o dano da explosao, sempre pelo `Combate.causarDano` (bloqueio e vila segura valem). Pedidos em ordem: Conjurar, Soltar, Lancar, Estourar. O cliente de quem lanca diz onde a bola bateu, dentro do que a trajetoria permite. A mana so sai quando a bola sai da mao. A mana volta 4% por segundo. `MagiaHandler`: DataStore `PlayerSpells_v1` e Attribute `Magias` do Player (JSON).
- `src/client/Conjuro.luau`: corpo de quem lanca, de qualquer jogador, e a bola na mao (poses em `PosesMagia`). Sempre a mao esquerda; o escudo vai para as costas enquanto isso. Comando novo que mexa no corpo pergunta a `Conjuro.ocupado`. O Q desiste da magia sem gastar nada; levar um golpe tambem a desfaz.
- `src/client/Magia.client.luau`: teclas, mira (a trava de mira liga sozinha enquanto segura) e as bolas de todos no ar. `src/client/Fogo.luau`: so o desenho, em cubos Neon, no mundo ou numa vitrine do menu; segue a opcao Particulas. O anel da explosao para exatamente no raio do dano.
- Pedido do Samuel (30/12/2026): explosao "sensacionalista", efeitos BEM fortes, na estetica do jogo mas puxando para o realismo e a "RTX"; e tudo ganha peso com a Inteligencia (dano, um POUCO de raio e o visual). `Magias.poder(quem)` (0 a 1) e esse peso: raio 8.5 mais ate 20% (`raioCresce`), e no `Fogo` muda tamanho, quantidade, cor (fraco = avermelhado), coluna, cupula, luz, tremor e clarao da tela. Magia nova usa o mesmo `poder`. Sem marca no chao: as rachaduras e a mancha queimada ele mandou tirar.
  - Neon em excesso vira mancha chapada: o que da o realismo e o contraste, com o fogo que esfria virando casca escura (`APAGA`), a fumaca de particulas e a luz com sombra (`LuzAvancada`). `workspace:IsDescendantOf(workspace)` e falso: comparar com `==`.
  - `Iluminacao.clarao(forca)`: clarao curto na tela, segue "Brilho e raios de sol". O tremor segue "Tremor da camera".
- `PilarDeFogo` (pedido do Samuel, 30/12/2026): a mao toca o chao, um circulo arcano vermelho aparece onde ele mira, gira e dele sai o pilar. Tem cast-time e e mais forte que a bola; com pouca Inteligencia comeca menor e mais fraco, com muita mostra todo o potencial.
  - Segurar = agachado, mirando, com o circulo apagado que so ele ve; soltar = a mao bate no chao, a mana sai e o circulo se acende para todos; `brota` (1.1 s) depois sai o fogo. Ate la quem lanca fica preso, e levar golpe, Q ou morte apagam o circulo sem devolver a mana. Quebra a defesa (`pesado`). Quem entrar enquanto ele arde (`queima`) tambem leva, uma vez.
  - Avisos do servidor aos outros: `Riscou`, `Brotou`, `Cancelou`. `src/shared/MiraChao.luau` acha o ponto do chao (e as paredes), igual no cliente e no servidor.
  - `src/client/PilarDeFogo.luau`: so o desenho, com as pecas do `Fogo` (`Fogo.pecas`). O anel de fora e o raio do dano. As pecas nascem na hora de cada uma, nao todas no estouro.
- `src/client/Grimorio.luau`: o que esta em cada casa, recarga e recusa, no cliente. `TelaMagias` (aba), `PreviaMagia` (a cena, com as poses e o fogo do jogo), `MagiasHud` (canto da tela). O quadrado do R anda para a esquerda para dar lugar.
- Ver sem Studio: `magia/` nos arquivos do projeto (menu.sh = aba e canto da tela, luta.sh = lancamento inteiro com rede e poses; pilar.luau = as situacoes do pilar; baixo.py = mao, pe ou arma dentro do chao).

### Sons do combate
- Pedido do Samuel (30/12/2026): todos os sons do combate, com variacoes para nao repetir. So combate por enquanto (sem musica, passos nem ambiente). Sem voz nem gemido: por conta fica artificial.
- `sons/` (Python: numpy, scipy, ffmpeg) e a fonte, nada e gravado de fora: `sons.py` (uma funcao por som), `base.py` (ferramentas), `gera.py` (escreve `assets/sons/*.ogg` e `src/shared/SonsLista.luau`, nunca editar esses a mao), `confere.py` (volume, atraso, variacoes parecidas), `previa.py <pasta>` (mp3 para ouvir fora do jogo).
- Um audio por familia, com as variacoes em fila, tocadas por `PlaybackRegion` (o Roblox limita os envios de audio por mes). Mudou um som: `gera.py`, enviar de novo o .ogg dele (Open Cloud, `assetType` Audio), trocar o id em `sons/ids.json` e rodar `gera.py` outra vez. Id e trechos mudam juntos: trocar so um corta o som no lugar errado.
- Um exemplar de cada som fica guardado em `SoundService.SonsCombate` (fim do `Sons.luau`): sem isso o Roblox descarrega o audio parado e o proximo toque sai uns 350 ms atrasado (medido no Play, 30/12/2026). Todo som que precise sair na hora faz o mesmo.
- `src/client/Sons.luau`: volume de cada um (`VOLUME`) e a escolha pelo material. `src/client/SonsCombate.client.luau`: percebe cada momento lendo o estado das animacoes; o vento comeca antes, para o auge cair com a passagem da lamina. Os acertos saem do `Impactos`.
- Fogo da magia: `FogoAcende`, `FogoChama` (trechos emendados enquanto segura), `FogoLanca` e `FogoExplode`, tocados pelo Conjuro e pelo Magia. Do pilar: `CirculoArcano` (dura o tempo do `brota`) e `FogoPilar`.
- Do arco: `ArcoPuxa`, `ArcoSolta`, `FlechaAcerta` e `FlechaCrava`, tocados pelo Arqueiro e pelo Impactos.
- Arma ou escudo novo: aco e o padrao; de madeira leva `som = "madeira"` no item. Estocada nova: acrescentar no `doVento`.

### Inventario e equipamentos
- `src/shared/Itens.luau`: catalogo (espacos, raridades, itens, `KIT_INICIAL`). Item novo = uma entrada la + um modelo em `src/shared/Equipamentos`; menu, validacao, personagem e bonus saem dai. Nao precisa de icone: o menu mostra o modelo em 3D (`src/client/Miniatura.luau`).
- Modelo de vestir: pastas com o nome do membro e pecas com `RelativeCFrame`, como na customizacao. Arma: Model com a peca `Cabo` na origem e a ponta em +Y.
- Espacos: Cabeca, Torso, Botas, Acessorio, MaoDireita, MaoEsquerda. Mochila de 60 posicoes (`Inventario.CAPACIDADE`), com 24 a vista e rolagem no menu; `pilha` no item permite juntar varios em uma.
- Ordenar a mochila (pedido do Samuel, 30/12/2026): raridade, nivel, tipo, peso ou nome; clicar de novo no mesmo inverte. Quem arruma e salva e o servidor (`Inventario.ordenar`), so quando o jogador pede: equipar ou arrastar depois tira da ordem. Criterio novo = uma linha em `ORDENS` e outra em `CHAVES`.
- `src/shared/Inventario.luau`: regras puras (equipar, mover, ordenar, sanear). Item que sai do catalogo vai para `perdidos` e volta se o id voltar: nao renomear ids sem necessidade.
- `src/server/InventarioService.luau`: carrega, salva (DataStore `PlayerInventory_v1`), veste e publica o Attribute `Inventario` do Player (JSON). Para loot ou loja: `InventarioService.dar`, `tirar` e `contar`. Pedidos do menu chegam pelo RemoteEvent `InventarioEvent`.
- `CharacterAppearanceModule.ApplyEquipment` veste por cima do visual; `cobre` no item esconde cabelo ou botas do visual. Na taverna o personagem fica sem equipamento.
- `StatusService.SetBonus` soma o bonus aos atributos publicados, sem entrar no valor salvo.
- Item novo no kit de teste tambem entra no fim de `KIT_NOVOS`, para quem ja tem save receber uma vez.
- Por enquanto so existem as quinze espadas, o arco, os doze conjuntos de armadura e os tres escudos. Elmo de ferro e o conjunto dele, bracelete e tiara continuam no `Itens` com `fora = true`: tirar essa linha traz o item de volta, e quem ja tinha recebe de novo (sem dobrar, se o item estiver tambem no `KIT_NOVOS`).
- O kit inicial da as quinze espadas, o arco, os doze conjuntos de armadura e os tres escudos para testar, com a de madeira equipada; quando houver loot, deixar so ela.

### Qualidade (cada equipamento e unico)
- Pedido do Samuel (30/12/2026): dois elmos iguais tem o mesmo nivel e exigencia, mas cada um tem a sua qualidade, de 0 a 100%. E o que vai puxar o grind. So no que se equipa (`Itens.temQualidade`): material nao tem e empilha.
- `src/shared/Qualidade.luau`: graus (Obra-prima 100, Excelente 90, Otimo 80, Bom 65, Regular 40, Ruim 20, Pessimo 0), a chance de cada um no sorteio e quanto a qualidade muda cada numero (`FORCA`, `CONJUNTO`). Nao confundir com a raridade, que e do item no catalogo.
- Os numeros do catalogo valem para 50%: item novo continua sendo equilibrado por eles, e inimigo sem qualidade usa eles. Peso (velocidade, dash, volta do SP) nao muda com a qualidade. Na armadura o ganho e igual para as tres classes, de proposito.
- Na mochila e nos equipados cada item e `{ id, n, q }`. `Itens.obter(id, q)` devolve o item ja com os numeros daquele exemplar; so com o id, os do catalogo. Em quem luta, `Itens.naMao(personagem, "Arma" ou "Escudo")` (Attributes `ArmaQualidade` e `EscudoQualidade`). Para vestir bastam os ids (`Inventario.ids`); para somar numeros, `Inventario.vestidos`.
- Loot: `InventarioService.dar(jogador, id, n)` sorteia uma qualidade para cada; o quarto parametro escolhe. Save de antes da qualidade ganha uma sorteada na primeira entrada.
- So no Studio, o chat `/item elmo da guarda real 100` da um item (sem o numero, qualidade sorteada).
- 240 lutas simuladas, media contra media, tudo 100%: vence 74% contra tudo 50% e 84% contra tudo 0% (margem de uns 10).

### Escudos (mao esquerda)
- Pedido do Samuel (29/12/2026): grandes, com cara de escudo de verdade; pesam na build e ajudam no bloqueio. Tres: `EscudoMadeira` (nivel 1), `EscudoCavaleiro` (nivel 28, combina com o Cavaleiro Errante) e `EscudoGuardaReal` (nivel 45, fecha o conjunto da espada e da armadura).
- Pedido do Samuel (30/12/2026): fora do R ele vai nas costas; no R a mao esquerda busca ele la atras. Espada + escudo e outro estilo de luta, com animacoes proprias.
- No item: `escudo` = parte do dano que o bloqueio segura, SP por ponto de dano e angulo; `efeitos` = peso e defesa, somados com os da armadura (`Armadura.daPeca`). Pesado continua quebrando a defesa.
- O InventarioService publica o Attribute `Escudo` (id) no personagem: o Combate usa os numeros dele e o cliente monta o modelo. Inimigo com escudo = o mesmo Attribute no Model.
- `src/client/Escudo.luau`: o escudo (Motor6D no Torso) e o braco esquerdo, por ultimo no `Animacoes`, depois do `lembrar`: e uma conta que muda aos poucos sobre a pose, entao nao soma duas vezes. `saque` vai de 0 (costas) a 1 (guarda); a troca contorna o ombro esquerdo (`VOLTA`), senao o escudo corta caminho por dentro do corpo.
- `Porte.nasCostas` e o lugar nas costas; `Porte.fundoCostas` mede capa e armadura para ele encostar por fora. O topo fica abaixo da cabeca, que gira na corrida. No rolamento o corpo passa por cima dele (`SHIELD_ROLL`).
- Armadura grossa no braco (`Porte.grossuraBraco`): na mao o escudo se afasta e vira o canto de cima para a frente (`GROSSO_*` no Escudo), senao ele entra na ombreira (o Samuel viu com o kit da Guarda Real). Nas costas ele fica rente ao tronco, mesmo que a quina encoste na manga: afastar por causa dos bracos abriu um vao que o Samuel achou absurdo. Escudo ou armadura nova: conferir com `escudos/braco/` nos arquivos do projeto (testa.sh, braco.py).
- Poses em `PosesEscudo.luau`: braco e escudo, corpo em guarda e no bloqueio, `INVESTIDA` (corrida: escudo na frente, espada armada na cintura com a ponta no alvo) e os golpes, cada quadro com o corpo e o braco do escudo.
- Golpes do estilo: o golpe da espada tem `comEscudo` com o id do equivalente (`Escudo1` a `Escudo4`, `EscudoPesado`, `EscudoCorrida`, `Trombada`); quem escolhe e o Ataque (e o Inimigo). `proximo` guarda sempre o nome da espada. Estocada, Recuo e Aereo sao os mesmos dos dois estilos, e neles o escudo abre para a lamina passar (`NO_GOLPE`).
- Em Golpes: `escudo` = so com escudo; `bate` = quem acerta e o escudo; `repele` = velocidade com que empurra quem levou; `guarda` = ate quando ainda bloqueia.
- Contra-golpe (pedido do Samuel): golpe pesado enquanto bloqueia, so com escudo, com ou sem espada (`Contragolpe`). Ainda segura o golpe recebido nos primeiros 0.22 s, interrompe o atacante e o joga uns 7 studs; se ele bloqueou, uns 3. Attributes `Empurrao` (forca, no tranco) e `Empurrado` (quando foi bloqueado); quem se move e o cliente de quem levou (`Impulso.empurrao`).
- Combo com escudo: estocada, diagonal, pancada de escudo e diagonal grande que fecha.
- So o escudo, sem espada (pedido do Samuel, 30/12/2026; refeito no mesmo dia porque ele achou o combo fraco e pouco apelativo, referencia Capitao America): o escudo e a arma, e a mao e o pe livres ajudam. Combo de 5: `So1` ponta na garganta, `So2` direto de direita, `So3` ceifada com a ponta, `So4` chute de frente, `So5` machadada que fecha. `SoAereo` (regras do `Aereo`), `SoEstocada` e `SoRecuo` (passo do Q), `SoCorrida` (voadora), `SoPesado` (carrega, quebra a defesa e empurra); correndo + pesado e a `Trombada`, bloqueando + pesado o `Contragolpe`.
  - Os cliques guardam os nomes dos socos (`Soco1`...) e o `comEscudo` deles troca; o quinto (`So5`) so existe aqui. `semArma` em Golpes = so sai sem espada (o servidor confere); `borda` = qual borda risca o ar (-1 = a ponta de baixo, a mais usada); `punho` aceita tambem `Right Shin` (chute); `forte` = camera e lascas de pesado sem quebrar a defesa. Poses com `golpeSo` no PosesEscudo, guarda em `CORPO_SO`, misturada no `comPunhos` do Saque.
  - Escudo como lamina: deitado (`escudoX` 90, `escudoY` = para onde a ponta aponta) ou de perfil (`escudoY` 90, `escudoZ` gira a ponta no arco). `escudoP` = studs que a mao corre para o topo dele: sem isso a borda de cima entra no peito e na cabeca. Pose nova: conferir com `escudos/so/dentro.py` nos arquivos do projeto (acusa escudo dentro do corpo, passar de 0.2 aparece).
  - O dano sai do proprio escudo: `escudo.dano` e `escudo.escala` no item, que nao valem com espada na mao; o soco e o chute usam o mesmo. Contra a espada: madeira 55%, Cavaleiro 52% (espada de nivel 27), Guarda Real 50% (Carrasco, nivel 40) e 56% (Espada da Guarda Real, nivel 27), margem de uns 7. A ajuda e a `SoEstocada`, que quase sempre acerta: subir o dano dela pesa muito.
- Espada recuada nas pancadas: ponta para fora (`laminaY` negativo). O tronco esta virado, e apontada para a frente ela atravessa o corpo e a cabeca.
- Equilibrio (30/12/2026, corpo com cotovelos): madeira 49% (os numeros dela cairam um pouco), Cavaleiro 49%, Guarda Real 51%, pesada com Guarda Real contra leve 56%, pesada sem escudo contra leve 46%. Um ou dois pontos de dano no combo ja mudam uns 10%.
- Modelo: Model com a peca `Punho`; origem onde o antebraco encosta, frente -Z, topo +Y. Gerador e testes nos arquivos do projeto (`escudos/`: gera.py, ver.py, confere.py, cenas.py, toca.py, chao.py, lutas.py, simulador/contra.luau).

### Armaduras (leve, media e pesada)
- Pedido do Samuel (29/12/2026): como no Albion, com as TRES viaveis, inclusive o tank solo. Proposta com os numeros e o world-boss: https://claude.ai/artifact/7jveWnhzxdRvNgurDmYwam
- `src/shared/Armadura.luau`: o que cada classe muda (`CLASSES`, conjunto completo) e quanto vale cada peca (`PARTES`: torso 60%, cabeca 20%, botas 20%). Misturar classes e permitido, sem bonus de conjunto.
- O InventarioService publica o total nos Attributes `Armadura_<efeito>` do Player. Quem usa pergunta `Armadura.efeito(quem, id)` (0 sem armadura) ou `Armadura.vezes(quem, id)` (1 sem armadura). Um inimigo de armadura recebe os mesmos com `Armadura.publicar(modelo, itens)`.
- O golpe nunca fica mais lento com o peso. Porcentagens iguais em todo nivel; o que cresce com o nivel da armadura e a `vida` do item (+5 no conjunto de nivel 1, uns +40 no 100). Forca so sera requisito da pesada: nao alivia o peso.
- Item de armadura = entrada em Itens com `classe` ("Leve", "Media", "Pesada") e `vida`, mais o modelo em Equipamentos. Mudou numero: rodar as lutas simuladas de novo (nenhum confronto passava de 55%).
- Nivel 1, com a cara da Espada de Madeira: manto e capuz de la azul sobre linho (leve), couro cru com la (media), tabuas e corda (pesada). O Samuel achou feia a primeira versao da leve, toda de linho claro: um tecido so do pe a cabeca vira pijama; separar em camadas e cores.
- Doze conjuntos, quatro por classe (cabeca, torso, botas; ids com o nome do conjunto). Exigencia igual nas tres pecas, menos da metade dos pontos do nivel:
  - Nivel 12, Incomum, vida 2/5/2: `Peregrino` (leve, INT 14: chapeu de aba e poncho ferrugem), `Batedor` (media, DEX 14: gibao verde acolchoado, pele de lobo, lenco na boca), `Sentinela` (pesada, STR 16: malha, ferro escuro, sobreveste partida com a torre).
  - Nivel 28, Raro, vida 3/9/3: `Astrologo` (leve, INT 22: ameixa e ouro velho), `Veterano` (media, DEX 22: brigantina vinho com rebites, chapeu de ferro), `Cavaleiro` (pesada, STR 26: placa completa, rosto coberto, pano petroleo).
  - Nivel 45, Epico, vida 4/13/4, cada um combinando com uma espada (ideia do Samuel): `Afogado` (leve, INT 36: verde de mar, rede, coroa com coral), `Cacador` (media, DEX 36: pele de lobo cinza com capuz de orelhas, couro marrom com tachas, bracal de arqueiro e aljava na coxa direita), `GuardaReal` (pesada, STR 38: aco claro, azul e ouro, asas no elmo).
- O primeiro Cacador (galhada, cranio e ossos) saiu do jogo porque parecia um xama: esta guardado em `armaduras/guardados/xama` nos arquivos do projeto, para um futuro conjunto LEVE (pedido do Samuel, 30/12/2026).
- Lado do tronco (o Samuel achou estranho vazio, 30/12/2026): aparece sempre que o braco balanca. Todo peitoral leva `flancos()` e pecas `Lado_...` (`S`, `desce`, `laco`, `rebs` no gerador) que continuam a frente e as costas: barra, listras, cinto, correias. Conferir com os bracos abertos em cruz e correndo.
- Conjunto novo: silhueta e cor proprias, de um jeito que se reconheca de longe. Nada pendurado na cintura esquerda (e o lugar da bainha).
- Os modelos das armaduras saem de um gerador em Python nos arquivos do projeto (armaduras/modelos/gera.py). Tecido fica mais claro no jogo que no menu: usar cor um pouco mais escura. Metal em peca grande vira espelho do ceu e fica azul: chapa de aco e latao em SmoothPlastic, com cinza quente e escuro.
- Pescoco: todo elmo, capuz ou chapeu leva uma luva justa na cabeca (`pescoco()` no gerador, Y -.64 a -.26) que entra na gola e gira junto; sem ela aparece uma tira de pele. O rosto: olhos ate Y 0.03 da cabeca, nariz -0.08, boca -0.28; lenco e mascara param abaixo dos olhos. Pena = segmentos na mesma inclinacao (`pena()`).
- Conferir antes de publicar, na mesma pasta do gerador: `todos.sh` (faces que piscam, pecas soltas, pele no pescoco, com cada camisa e calca) e `vaza.py` (camisa ou calca atravessando a armadura).
- Pecas vestem por cima das camisas (ate 0.62 na frente do Torso e 0.57 nos bracos). A cabeca gira na corrida: nada da cabeca abaixo de -0.38 atras, e gola do Torso ate Y 1.12.

### Menu do jogo (M)
- `src/client/Menu.client.luau`: tecla. `src/client/MenuJogo.luau`: janela, coluna do personagem e abas INVENTÁRIO, STATUS, MAGIAS, GUILDA e CONFIGURAÇÕES (aba nova = uma linha em `ABAS`). `src/client/TelaInventario.luau`: espacos de equipamento, mochila, arrastar e detalhe. `src/client/EstiloMenu.luau`: cores, letra (Garamond) e pecas. Estilo pedido pelo Samuel: Elden Ring com a nossa cara, em tela cheia, fundo escuro translucido, dourado fino que some nas pontas, sem moldura. `src/client/Retrato.luau`: personagem 3D. `src/client/Icones.luau`: icones em quadradinhos.
- Clique escolhe, dois cliques ou botao direito equipam, e da para arrastar.
- Os numeros vem dos Attributes do Player (StatusService) e se atualizam sozinhos com o menu aberto. O nome em portugues de cada status e o `Nome` no RPGConfig.
- EXP: conta dentro do nivel e recomeca do zero ao subir; `RPGConfig.ExpParaSubir(nivel)` da a meta (curva provisoria). Para dar EXP: `StatusService.AddExp(player, quanto)`, que ja sobe o nivel.
- HUD: `src/client/Hud.client.luau`. Desenho em quadradinhos, com cara medieval, para casar com o losango da trava de mira (pedido do Samuel: pixelado, nada liso ou HD). Tudo medido em quadradinhos inteiros e um UIScale inteiro (3 pixels cada em 1080p): nao usar Rotation, degrade nem fonte. Os numeros sao desenhados (`LETRAS`).
  - Losango com o nivel no canto de cima a esquerda; a linha que o contorna e o EXP, acende um quadradinho por vez e, ao fechar, sobe o nivel. Os enfeites (`enfeite`) repetem o losango da mira, com as cores do `IconeMira`; os das pontas acendem conforme o EXP passa.
  - Barras de vida (verde), mana (azul) e vigor (amarelo, vermelho quando ofegante), cada uma menor que a de cima; cores em `EstiloMenu.VITAIS`. O fim e reto, sem enfeite (pedido do Samuel). O que a barra perde fica claro um instante e escorre.
  - Some com o menu aberto e no menu inicial. A barra de vida do Roblox fica desligada.
  - `src/client/PecasHud.luau`: tela com escala, quando aparecer, losangos e letras (`NUMEROS` grandes, `LETRAS` de 5 de altura) para qualquer indicador. Indicador novo usa ele e ganha uma opcao em Preferencias: o Samuel exige que todo extra da tela possa ser desligado.
  - `Equipado.client.luau` (canto de baixo, a direita, pequeno): o estilo de luta do que esta nas maos e a tecla de sacar; a moldura acende com a arma em punho. Quatro pixel arts feitas a mao, uma por estilo e nao por item (pedido do Samuel, 30/12/2026): `IconeEstilo.luau`. Estilo novo = um desenho de 20 x 20 la; deixar livre o canto de cima a direita, onde fica a tecla.
  - `ContadorDano.client.luau` (direita, no meio): soma dos golpes seguidos e o ultimo deles; zera depois de 4 s sem acertar. Le o `Acertou` do AtaqueEvent: dano que nao passe pelo Ataques precisa avisar tambem.
  - `Chat.client.luau`: e o chat do Roblox (letra, cores), com um painel nosso atras que segue o lugar e o tamanho dele. A captura do Studio nao mostra o chat; so a da janela.
- O jogo nao pausa: da para andar com o menu aberto. `MenuJogo.aberto()` solta o mouse da trava de mira.
- `src/shared/Boneco.luau`: corpo para ViewportFrame (menu e miniaturas da taverna). ViewportFrame nao desenha SurfaceGui, entao `esculpirRosto` refaz o rosto em bloquinhos.

### Guildas
- Pedido do Samuel (30/12/2026): aba GUILDA no menu, com criar ou entrar a esquerda e o ranking por pontos a direita. O sistema completo (custo, limites, cargos, convites, como ganhar pontos) ele ainda vai decidir: nao inventar regra.
- Por enquanto: criar com um nome livre, entrar direto pelo nome (ou clicando no ranking), sair. Se o lider sai, fica no lugar o membro mais antigo; sem ninguem, a guilda acaba e o nome fica livre.
- `src/shared/Guildas.luau`: regras do nome e recados. `src/server/GuildaService.luau`: tudo o mais (`GuildaHandler` so abre o RemoteFunction `GuildaPedido`). `src/client/TelaGuilda.luau`: a aba, que pede os dados toda vez que abre (`aoAbrir` em `ABAS`).
- DataStores (`_Studio` no Studio): `Guilds_v1` (a guilda e os membros, pela `Guildas.chave` do nome), `PlayerGuild_v1` (em qual guilda procurar o jogador; vale a lista da guilda) e `GuildPoints_v1` (OrderedDataStore, unico lugar dos pontos: ganhar pontos = `IncrementAsync` nele).
- Nome escrito pelo jogador passa pelo filtro do Roblox, no maximo um por minuto de cada jogador (exigencia deles).

### Configuracoes e key-binds
- `src/shared/Preferencias.luau`: lista de tudo que da para mudar (`OPCOES`) e das teclas (`TECLAS`), com padrao e validacao. O menu, a validacao do servidor e o que e salvo saem dai. Nao renomear ids.
- `src/client/Ajustes.luau`: valores atuais (`valor`, `ligado`, `tecla`, `acompanhar`). `src/client/TelaConfig.luau`: a aba. `src/server/PreferenciasHandler.server.luau`: DataStore `PlayerPreferences_v1` e Attribute `Preferencias` do Player.
- `src/client/Teclas.luau`: unico lugar que le teclado e cliques para comandos. Comando novo = linha em `TECLAS` + `Teclas.aoApertar(id, ...)`, `aoSoltar` ou `apertada`. Nunca usar KeyCode fixo num comando, e na interface mostrar a tecla com `Teclas.nome(id)`.
- Tecla ja usada por outra acao: as duas trocam. Shift, Ctrl e Alt valem dos dois lados.
- Andar e pular sao do Roblox: `Movimento.client.luau` troca os InputBindings do PlayerModule (fica em StarterPlayer, `ControlesRoblox.luau`). `Camera.client.luau`: sensibilidade, eixo invertido e campo de visao (unico que escreve o FieldOfView no jogo).
- `Som.client.luau`: SoundGroups Geral > Musica e Efeitos. Sound novo entra em Efeitos; musica = Attribute `Musica` = true ou guardada no SoundService. Hoje o jogo so tem os sons de movimento do Roblox.
- Secao nova = uma linha em `SECOES`; as linhas se apertam sozinhas ate caber (umas 9).

### Iluminacao e graficos
- Pedido do Samuel (30/12/2026): jogo lindo, com uma pequena "RTX", sem abandonar computador fraco: nivel escolhido sozinho por aparelho, tudo desligavel nas configuracoes.
- `src/shared/Iluminacao.luau`: unico lugar que mexe no Lighting e nos efeitos (Atmosphere, Bloom, SunRays, ColorCorrection, DepthOfField, Clouds). Um clima por cena (`Mapa`, `Portao`, `Taverna`); lugar novo com luz propria = entrada em `CENAS` + `Iluminacao.cena(nome)`.
- Horario: Attribute `Hora` do Workspace (0 a 24); o clima da cena mistura com o `noite` dela. Sem ele, 16h12. So no Studio, o chat `/hora 22` ou `/hora 6:30` muda e `/hora` volta. Ciclo de dia e noite ainda nao foi pedido.
- `LightingStyle` (Realistic) e `PrioritizeLightingQuality` ficam no `default.project.json`: script de jogo NAO pode escrever (da erro e para o script; o `execute_luau` pode, entao testar ali engana). Mudou essa parte do projeto: reabrir o iniciar.bat e dar Connect.
- Com a qualidade do Roblox baixa o motor desenha a luz sem sombra por pixel, mais clara: conferir cena nova dos dois jeitos.
- `Preferencias.NIVEIS`: Muito baixo, Baixo, Medio, Alto, Ultra. Opcao de grafico nova = linha em `OPCOES` com `doNivel = true` + o valor em cada nivel. Mexer num detalhe vira "Personalizado". Quem le usa `Ajustes.valor` normalmente.
- `src/client/Desempenho.client.luau`: em "Automatico" mede o tempo dos quadros e escolhe o nivel UMA vez, quase sempre ainda no menu inicial (parte do Medio; celular, do Baixo). Depois so desce, se pesar de verdade, e nunca volta a subir na mesma partida. Nao salva, porque a conta pode abrir noutro aparelho.
- `src/client/Graficos.client.luau`: sombra das luzes (tag `LuzComSombra`), agua que reflete, poeira. Fagulhas e brilho do fogo: `VilaViva`. No gerador do mapa `o.luz(..., sombra=False)` para luz de rua (os lampioes ja sao assim).
- Nada na luz pode mudar sozinho enquanto se joga (o Samuel viu a luz "duvidando", 30/12/2026): a luz que faz sombra faz sempre (escolher as mais perto da camera trocava umas 20 por volta), a do fogo nao sai do lugar e so respira, e o nivel automatico decide uma vez.
- O proprio Roblox tambem tem um nivel automatico (1 a 21) que muda sombras, ceu e nitidez conforme o peso, e script nenhum pode trava-lo (`SavedQualityLevel` so da para ler). Quem trava e o jogador (Esc, Configuracoes, modo grafico manual) ou, no Studio, Rendering > Quality Level. No teste ele sobe do 9 ao 21 no primeiro minuto.

### Menu inicial e logo
- `src/gui/MainMenuGui/` (texto, nao e mais .rbxm). `Letras.luau`: alfabeto em cubos da logo e do PLAY. `Cenario.luau`: cenario 3D (portao da masmorra, fogo, logo, heroi). `MenuController.client.luau`: camera, botoes e passagem para o jogo.
- O cenario so existe no cliente, em (0, 2000, 0), e e destruido no PLAY. A noite tambem e so no cliente: `Iluminacao.cena("Portao")`, e `"Mapa"` no PLAY.
- O heroi do menu e uma copia do personagem do jogador, entao mostra a aparencia atual dele.
- A espada fincada ao lado do heroi e a `EspadaMedieval` do jogo (`Cenario:colocarHeroi`). A que sublinha a logo e desenho da logo.
- `src/server/MenuInicialHandler.server.luau`: quem esta no menu inicial (Attribute `NoMenu` do Player) fica com o personagem ancorado em (0, 6000, 0), fora da vista, e o Combate nao da dano nele. No PLAY volta para onde nasceu.
- O MenuInicial sabe que o menu esta aberto pela existencia do `MainMenuGui` no PlayerGui. Nao mudar o nome.
- `Cena.luau` e a base dos dois cenarios (blocos, fogo, copia do personagem). `src/shared/Blocos.luau`: botoes e textos em bloco (tambem usado no menu do jogo).

### Customizacao (taverna)
- CUSTOMIZE: `Porta.luau` monta uma porta de tabuas na frente da camera, o cenario e trocado atras dela e ela abre em `Taverna.luau`. A volta faz o contrario.
- A taverna fica logo atras da camera do portao de proposito: longe, o Roblox demora cerca de 1 s para acender as luzes na troca.
- `Customizar.luau` e so a interface (abas, miniaturas, cores; layout proprio para tela em pe). Camera e personagem ficam no MenuController (`FOCOS` = enquadramento de cada categoria).
- PRONTO salva; VOLTAR descarta. Traits e sorteio de raca ficaram de fora por enquanto, a pedido do Samuel.
- Logo em imagem, fundo transparente: `assets/logo-dungeonborne.png`.

### Mapa e vila
- Pedido do Samuel (30/12/2026): vila inicial medieval em blocos numa planicie, sem ligacao com nada (as areas novas vem depois). Nem gigante nem vazia; detalhe em cada construcao.
- `mapa/` (Python) e a fonte: `base.py` (cores e pecas: parede, telhado, janela, porta, moveis), `construcoes.py` (cada construcao), `natureza.py` (terreno, riacho, estradas, arvores), `leve.py` (sombras, regioes e distancias), `gera.py` (o que fica onde). Mudou algo: `cd mapa && python3 gera.py`, que reescreve `src/server/Mapa` e `src/shared/Mapa`. Nunca editar esses arquivos a mao.
- O jogo PRECISA ser leve (Samuel, 30/12/2026: open world bem maior no futuro). O que pesa nao e montar por codigo (136 ms os 15 mil blocos), e sombra e quantidade de instancias. Por isso:
  - O servidor (`MapaHandler`) monta em `Workspace.Mapa` so o que colide (uns 4 mil). Quem coloca coisa no chao espera por ele, como BonecosTreino e InimigoTreino. Ele tambem abaixa o Baseplate (topo em -6), para o leito do riacho caber.
  - O resto existe so no cliente, em `Workspace.MapaDetalhes` (`MapaDetalhes.client.luau`): regioes montadas aos poucos em volta da camera, por tamanho de peca. `Longe` ate 900 studs, `Medio` ate 230, `Perto` ate 90 (luzes e fogo tambem). `MontarMapa.luau` le os numeros nos dois lados.
  - `leve.py` tira o que esta enterrado e deixa sombra so em quem sai mais de 0.45 das outras pecas e pega sol. Nao precisa marcar `sombra=False` a mao. Chao, parede e forro perto de uma luz mantem a sombra, senao a luz de dentro risca a grama do lado de fora.
  - Area nova = obra nova no `gera.py`: regioes, distancias e sombras saem sozinhas. Codigo do servidor nunca conta com uma peca que nao colide.
- Portas (pedido do Samuel): todas as das casas comecam fechadas e abrem com a tecla, `o.porta(...)` no gerador (`dupla`, `para` = para que lado abre). As da frente da taberna e da capela ficam sempre abertas e ninguem fecha (`aberta=True`: a folha vira enfeite). `trancada=True` = Attribute `Trancada`, nunca abre: e a da frente do ferreiro, entra-se pela forja. O portao do celeiro fica aberto (o Fazendeiro passa por ele). `src/shared/Portas.luau` (regras), `PortasHandler` (quem manda, Attribute `Aberta`), `src/client/Portas.client.luau` (gira a folha). Aberta nao colide; nao fecha com alguem na passagem. Os moradores nao abrem porta: rota de morador nao atravessa nenhuma.
- Tecla Interagir (E): `src/client/Interacao.luau`. Coisa nova que se usa de perto = `Interacao.por(item, { lugar, alcance, texto, agir })`; o aviso em baixo da tela sai dali.
- Beira d'agua (o Samuel viu plantas soltas e o barco alagado, 30/12/2026): a margem de verdade e a das celulas de 4 studs, entao perguntar a `molhado(x, z, raio)`, nao ao `na_agua`. O que nasce na agua sai do `LEITO`; so folha e barco boiam em `AGUA`, e o fundo do barco por dentro fica acima dela.
- Nunca mandar milhares de instancias pelo Rojo (`.model.json`): travou o Studio por 10 minutos e chegou pela metade.
- `src/client/VilaViva.client.luau`: pas do moinho, chamas e fumaca, pelas tags `VilaPas`, `VilaFogo` e `VilaFumaca`.
- Conferir antes de publicar: `python3 confere.py piscam` (faces no mesmo plano; `planos.py` ja separa sozinho as que acha), `python3 confere.py encaixa` (pecas soltas no ar e moveis atravessados) e `python3 confere.py anda` (se da para chegar a pe a cada interior). Ver sem Studio: `vila/ver.js` nos arquivos do projeto.
- No jogo a luz puxa para o azul: verde e palha mais quentes, pedra mais clara do que parece no visualizador.

### Moradores da vila (NPCs)
- Pedido do Samuel (30/12/2026): dois obrigatorios, o ferreiro forjando uma espada na ferraria (sem dialogo por enquanto) e o bandido encostado perto da chamine da casa de telhado vermelho da saida (`CasaDaEntrada`, parede norte). O resto e livre: que andem, facam coisas e deixem a vila viva.
- So existem no cliente e em volta da camera (ate 150 studs), sem Humanoid nem fisica: o servidor nao gasta nada. O lugar de cada um sai do relogio do servidor, entao todos os jogadores veem a mesma cena. NPC com quem se fala ou que luta e outra coisa: esse precisa do servidor.
- `src/client/Gente.luau`: quem sao (visual pelos ids do CatalogoAparencia, roupa de item em `veste`, rota e o que fazem). `Gestos.luau`: o que fazem com o corpo e o que carregam. `Roteiro.luau`: a conta da rota. `Moradores.client.luau`: monta e mexe.
- Rota: pontos { x, z } do mapa em `vai`, paradas em `fica`; `volta` divide 240 para todos fecharem juntos, e as paradas esticam ou encolhem ate caber.
- Quem anda para se um jogador esta na frente e recupera o atraso depois. As criancas nao colidem.
- Gesto novo = funcao em `FAZER`: ajusta a pose e diz onde estao as maos e os itens (chao em Y -3, frente -Z, direita +X); o braco se dobra sozinho ate la. Cotovelo alto demais: baixar `cotR/L`.
- Quem senta leva `sentado = true` e o `chao` certo do piso: medindo, o jogo acha o tampo do banco e a pessoa senta no ar (o Samuel viu).
- Mudar uma coisa de lugar de verdade (pedido do Samuel: nada aparece nem some do nada): no roteiro, `pega = "Saco1"` numa parada e `larga = "Saco1", onde = { x, y, z, graus }` em outra; o item fica sempre a vista, no lugar ou no colo, e a volta precisa devolver tudo para onde comecou. Os sacos do Moleiro sao dele, nao do mapa; os dois estrados e que sao do mapa (`moinho` em construcoes.py, numeros iguais em Gente).
- Nenhum morador passa por porta, porque elas comecam fechadas: a Aguadeira para ao lado da porta (quem para no vao nao deixa o jogador entrar) e o Moleiro trabalha na frente do moinho.
- `com` num pedaco da rota = gesto so naquela viagem (o Moleiro vai com o saco e volta sem). Fazendeiro: monte de feno no patio e dentro do celeiro. 
- Mao perto demais do ombro ou passando por cima dele faz o cotovelo estalar: levar a mao por fora ou pela frente. `trava.luau` em `npcs/` acusa qualquer braco que muda de velocidade de repente; so a martelada, a enxadada e o pulo das criancas podem aparecer.
- O martelo e a espada em brasa sao do Ferreiro, nao do mapa; a altura da bigorna, dos bancos onde alguem senta e dos estrados foi feita para eles.
- Mexeu em rota ou no mapa perto delas: `npcs/` nos arquivos do projeto (`rotas.py` acusa quem encosta em parede, movel ou outro morador; `v.sh` mostra a pose sem Studio).

### Regras da revisao (30/12/2026)
- Dado que nao carregou = Attribute `SemSave` do Player (`JogadorStore.SEM_SAVE`): joga com o padrao, nada e salvo por cima e o `AvisoSave` (cliente) avisa na tela. Dado novo por jogador faz o mesmo.
- Laco que passa por todos os personagens a cada quadro (Animacoes, Moradores, inimigos) chama cada um com `pcall`: um com defeito nao para os outros. O erro aparece uma vez no Output.
- Estado do servidor guardado por jogador (golpe, tranco) zera no `CharacterAdded`, nao so ao sair.
- Pedido de cliente que le DataStore tem intervalo minimo (`ENTRE_PEDIDOS` na guilda): a cota e uma so para o servidor inteiro, a mesma dos saves.
- Ainda falta, por fase: trava de sessao nos saves (antes de loot e troca), conferir no servidor a velocidade, o dash e o golpe que o inimigo acerta (antes de PvP valendo algo), desvio de paredes do inimigo, comandos na tela para celular e controle, perto do lancamento (escolha do Samuel: PC primeiro; hoje o combate e so teclado e mouse).

### Observacoes
- As calcas sao as pecas mais simples (camisa e bota cobrem boa parte das pernas); candidatas ao proximo polimento.
- Se um merge troca o unico arquivo de uma pasta (como `src/gui`), o git apaga e recria a pasta e o Rojo aberto pode perder os arquivos novos no Studio. Mudar o `default.project.json` faz ele reler tudo; se nao bastar, reabrir o iniciar.bat e conectar de novo.
- Na ultima mudanca o Rojo parecia desconectado; a alteracao foi feita tambem direto no Studio. Conferir a conexao (iniciar.bat + Connect no plugin) e salvar o jogo.
