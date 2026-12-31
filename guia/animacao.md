# Corpo, animação, corrida e dash

| Arquivo | O que faz |
|---|---|
| `client/Animacoes` | Laço que anima todos os personagens a cada quadro; mistura as poses na ordem abaixo |
| `client/Esqueleto` | Reconhece as partes do corpo, poses de andar, correr, parado, ar, sentar e escalar, e a conta de braços e pernas. CONFIG da corrida no topo |
| `client/Quadros` | Lê uma animação de poses-chave (t de 0 a 1) |
| `client/Velocidade` | Único que escreve o WalkSpeed |
| `client/Corrida` | Tecla de correr (Shift) |
| `client/Dash`, `client/Rolamento`, `client/Passo` | Tecla Q e movimento; pose do rolamento; pose do passo de combate |
| `client/Giro` | Único que vira o personagem (AutoRotate) |
| `client/Trava`, `client/IconeMira` | Trava de mira (Ctrl) e o losango no centro |
| `client/Ferido`, `client/Ofegante`, `client/Reacao` | Camadas do corpo: pouca vida, sem SP, tranco de quem apanha |
| `client/Expressao`, `shared/Rosto` | Escolhe a cara; desenha a cara |
| `shared/Articulacoes` | Divide braços e pernas em cotovelo e joelho e corta a roupa na dobra |
| `server/DashHandler` | Avisa os outros jogadores do dash e gasta o SP |

## Ordem do quadro (`step` no Animacoes, PreSimulation)
1. Base: parado, andar/correr, `Ferido.natural`, ar, escalar, sentar, rolamento, passo livre.
2. `Saque.aplicar` troca o corpo em combate (guarda, bloqueio, passo e golpe); depois `Ofegante`, `Conjuro`, `ArcoMao`.
3. Inclinação do corpo e `Saque.lembrar`: daqui nasce o próximo golpe.
4. Por cima, sem ser lembrado: amassar ao pousar, `Reacao`, ferramenta na mão, `Escudo.aplicar`.
5. `applyPose` escreve as juntas; `posicionar` de Saque, Escudo, Conjuro e ArcoMao encaixam o que está nas mãos.

Os comandos rodam antes, em BindToRenderStep, a partir de `Input`: Cansaco e Dash +1, Bloqueio +2, Ataque +3, Magia +4, Arqueiro +5. Câmera: Trava +1, Giro +2, Impactos +3 depois de `Camera`.

## Receitas
- Camada nova de pose (efeito no corpo): módulo próprio com `aplicar(personagem, pose, ...)`, chamado no `step` antes do `Saque.lembrar`. Modelo curto para copiar: `Ofegante`.
- Mudar velocidade por um efeito: `Velocidade.multiplicar("Nome", vezes)` e `nil` no fim. Não mexer no Animacoes.
- Cara nova: uma entrada em `CARAS` e uma linha em `escolher` no `Expressao`.

## Articulações
- `src/shared/Articulacoes.luau`: `articular(modelo)` divide cada braco e perna em tres. A de cima guarda o nome antigo (`Right Arm`), a de baixo e nova (`Right Forearm`, `Right Shin`) e no meio um cilindro (`Right Elbow`, `Right Knee`) gira metade da dobra e tapa o vao. Chamar antes de vestir (jogador: PlayerAppearanceHandler; inimigo: InimigoTreino; retrato do menu: `Boneco.aVontade`). Inimigo novo de blocos faz o mesmo.
- O Humanoid mede a altura pela peca `Leg`, que ficou mais curta: por isso `articular` soma 1.07 no HipHeight.
- Roupa e armadura continuam desenhadas para o membro INTEIRO, com `RelativeCFrame` do centro dele. `encaixar` decide a peca certa e corta em duas (mais um cilindro na dobra) a que passa pela articulacao. Quando ele erra: Attribute `Dobra` ("cima", "meio" ou "baixo") na peca, ou o comeco do nome em `PELO_NOME`. Conjunto novo: conferir com braco e joelho dobrados.
- Poses: `armX/Y/Z` apontam a linha do ombro ate a MAO, e `legX/Z` a do quadril ate o PE; a dobra nao tira a mao nem o pe da linha, so aproxima. `elbowR/L` = quanto o cotovelo dobra, `cotR/L` = para que lado ele aponta (+ = para fora), `knee` = dobra minima do joelho. O resto da perna sai sozinho: o pe fica no chao e o joelho dobra (`solveLeg` no Esqueleto).
- Golpe novo: o cotovelo recolhe na preparacao e estica no corte. Mao, espada, escudo e soco ficam no antebraco (`Articulacoes.MAO`, `PUNHO`).
- Ver roupas e poses dobradas sem Studio: `articulacoes/` nos arquivos do projeto.

## Animações e corrida
- `src/client/Animacoes.client.luau`: animacoes procedurais (por codigo, sem AnimationId) de andar, correr, parado, pular, cair, aterrissar, sentar e escalar. As poses, o esqueleto e o CONFIG ficam em `src/client/Esqueleto.luau`, que os moradores da vila usam tambem.
- Cada cliente anima todos os jogadores escrevendo em Motor6D.Transform no PreSimulation. AnimationTracks de prioridade Action sem loop (ataques) passam por cima em bracos, cabeca e cintura, nao nas pernas nem no Torso.
- `src/client/Velocidade.luau`: unico lugar que escreve o WalkSpeed (andar 10, correr 21, bloquear 5). Ninguem guarda a velocidade antiga para devolver: `limitar` (teto, ex. bloqueio), `multiplicar` (peso da armadura e lentidao, quando vierem) e `impor` (dash e golpe), sempre com nome e `nil` para tirar. O impulso do dash e dos golpes nao muda com o multiplicador.
- `src/client/Corrida.client.luau`: Shift alterna andar e correr. O Shift Lock foi desligado por usar a mesma tecla. Correr gasta SP; quando zera, o personagem volta a andar.
- Sem junta de tornozelo (removida a pedido do Samuel).
- Velocidade, giro e contato com o chao sao filtrados para reduzir tremidas. A altura do tronco segue uma onda suave por passo e o joelho dobra o que for preciso para o pe ficar no chao.
- Corrida revista em 29/12/2026 (comentario no DevLog): o braco vai mais para a frente que para tras, chega ao extremo junto com a perna, e o pe fica no chao so o tempo que a perna alcanca (`duty` no movePose), senao patina.
- O personagem comeca andando. Com o menu inicial aberto a velocidade e 0 e as teclas nao valem: quem le tecla pergunta a `src/client/MenuInicial.luau`.

## Dash
- `src/client/Dash.client.luau`: tecla, direcao, velocidade e colisao. `src/client/Rolamento.luau`: duracao, curvas e quadros da pose. `Animacoes` aplica a pose e apoia o corpo no chao (`applyRoll`). `src/server/DashHandler.server.luau` avisa os outros jogadores.
- Rola na direcao em que esta andando; parado, rola para a frente. Direcao travada e pulo desligado ate o fim.
- Gasta SP (custos no CustosVigor). Nao da invencibilidade.
- Quem desliga a colisao do Torso e da Head tem que religar: o Humanoid so refaz isso ao mudar de estado (pulo, queda). O rolamento nao devolvia e dava para atravessar parede ate pular (o Samuel viu, 30/12/2026).
- Com o escudo nas costas o corpo sobe so um pouco (`SHIELD_ROLL` e `Rolamento.deCostas`) e o escudo cola nas costas so enquanto elas estao no chao (antes disso a capa apareceria por cima): a chapa nao conta como apoio, senao vira um pulinho (o Samuel reclamou). A ponta dele entra no chao por um instante, de proposito.
- Com a espada na mao o Q e um passo (`src/client/Passo.luau`): com a trava de mira ou bloqueando, frente, tras, lado ou diagonal com o corpo virado para a camera. Sem a trava, sempre para a frente do corpo, na direcao em que anda (pedido do Samuel: nada de virar e desvirar). Sem direcao, passo para tras.
- Com a trava de mira ligada, o dash para tras (e nas diagonais de tras) e um passo mesmo sem espada (`Passo.poseLivre`). Para a frente e para os lados continua rolando, e no lado o corpo volta a olhar para a mira enquanto levanta.
- `humanoid:Move` precisa rodar logo depois dos controles (BindToRenderStep); no PreSimulation e ignorado.

## Trava de mira
- `src/client/Trava.client.luau`: Ctrl liga e desliga. Prende o mouse no centro, leva a camera para o ombro direito e vira o personagem para a mira. Substitui o Shift Lock do Roblox (o Shift e a corrida, e o original depende de uma opcao do jogador).
- `src/client/IconeMira.luau`: o icone, um losango pequeno (14 px em 1080p) com um ponto no meio, desenhado em Frames. O Samuel pediu discreto: nao aumentar.
- `src/client/Giro.luau`: unico lugar que mexe no AutoRotate. Quem quiser virar o personagem usa `Giro.pedir(nome, olhar, prioridade, rapidez)`: trava 1, bloqueio 2, dash 3.

## Ferido (corpo e tela)
- Pedido do Samuel: com pouca vida a tela fica com as bordas vermelhas e todas as animacoes ganham uma pequena variacao ferida. Limite: 30% (`Ferido.VIDA`). Vale tambem para os inimigos.
- `src/client/Ferido.luau`: so pesa as poses que ja existem (uma mao no ferimento, a direita com a espada guardada porque o cabo atravessa o braco esquerdo, e a esquerda em combate; corpo curvado, manca da perna esquerda, guarda baixa). `Animacoes` e `Saque` chamam cada parte antes do `lembrar`. Animacao nova: se fizer sentido, uma funcao la. No golpe so muda a cabeca e o braco livre, para o alcance continuar igual.
- `src/client/PoucaVida.client.luau`: as bordas da tela. `src/client/BordasTela.luau` desenha qualquer aviso nas beiradas (o amarelo do Cansaco usa tambem).

## Rosto
- Pedido do Samuel: o rosto se mexe, qualquer que seja o escolhido. Pisca sozinho; reage a dano (leve, pesado), bloqueio e defesa quebrada; muda em guarda, golpe, carga, ferido, cansado e morto.
- `src/shared/Rosto.luau` desenha: leva olhos, sobrancelhas e boca do original ate a expressao, por nome das pecas (Eye_1, Eye_2, Brow_L, Brow_R, Mouth_Center...). Rosto novo com esses nomes ja funciona. As medidas saem sempre do CustomizationAssets.
- `src/client/Expressao.luau` escolhe a cara (`CARAS`, `REACOES`, ordem em `escolher`); o `Animacoes` chama por quadro, para jogadores e inimigos com a tag `Lutador`, ate 90 studs da camera.
- No portao, na taverna (`Cena:animarRosto`) e no retrato do menu (`Boneco.piscar`) o heroi so pisca.
- Ver todas as caras sem Studio: `rosto/galeria` nos arquivos do projeto.
