# Escudo, espada com escudo e só escudo

| Arquivo | O que faz |
|---|---|
| `client/Escudo` | O escudo e o braço esquerdo, por último no quadro |
| `client/PosesEscudo` | Guarda, bloqueio, investida e golpes dos dois estilos |
| `client/Porte` | Lugar nas costas e distância da armadura |
| `shared/Golpes` | Golpes `Escudo...`, `So...`, `Trombada`, `Contragolpe` |
| `server/Combate` | Usa os números do escudo no bloqueio |

Escudo novo: entrada em `Itens` (campos `escudo` e `efeitos`) + modelo com a peça `Punho`. Conferir com `escudos/` nos arquivos do projeto.

## Regras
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
