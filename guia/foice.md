# Foice de combate (duas mãos)

| Arquivo | O que faz |
|---|---|
| `client/PosesFoice` | Guarda, andar, correr, bloqueio, passos e golpes dela; o cabeçalho explica os campos |
| `client/Saque` | `comFoice` (corpo), `Saque.maos` (mão esquerda no cabo), `desfazer` (volta do golpe) |
| `client/Porte` | `foiceNasCostas`: onde ela fica guardada |
| `shared/Golpes` | Os dez golpes `Foice...`, com `foice = true` |

Pedido do Samuel (31/12/2026): uma foice só, sem variações, como o arco, com um estilo de luta realmente único.

## Estilo
- Lenta, comprida e larga. Cada golpe é uma volta que alimenta a seguinte. Combo: desce abrindo para a direita, volta por cima, uma volta inteira do corpo, e crava por trás do alvo e puxa.
- Pesado: a ceifa, de um lado ao outro. Correndo: rente ao chão (leve) e moinho (pesado). No ar: crava. Q e clique: estocada que volta rasgando, ou ceifa recuando. Q é passo, como na espada.
- Parado, cabo atravessado nas duas mãos. Andando, em pé no ombro. Correndo, arrastada atrás. Guardada, em diagonal nas costas, encostada na roupa.

## Regras
- Os cliques escolhem os nomes da espada e o `comFoice` do `Golpes` troca, como o `comEscudo`. `proximo` usa os nomes da espada. O servidor só aceita golpe `foice` de quem está com ela.
- A foice corta com um fio só: `laminaZ` diz para onde a ponta vai, e o golpe tem que andar para lá. `aproximar` do Golpe usa 360 graus nela e 180 na espada.
- Os braços são curtos: a mão esquerda só alcança o cabo atravessado no peito. `Saque.maos` acha o ponto do cabo, e ela larga e pega aos poucos quando não alcança. Por isso o tronco vai na frente da lâmina.
- `desliza`: no corte a mão direita desce para o pé do cabo. Sem isso o que sobra do cabo atravessa o tronco.
- `puxa` no golpe: quem levou anda para perto de quem bateu (`repele` negativo no `Combate.causarDano`), e para antes de encostar.
- Caixa do acerto: `FOICE` e `FOICE_MEIO` no Ataque, em volta da cabeça dela; o cabo perto da mão não corta. Alcance do servidor: `ALCANCE_FOICE` no Ataques. Medida do modelo mudou: acertar também `FOICE_PONTA` (Ataque e BrilhoEspada) e `PONTA_FOICE` (Saque).
- Foice nova: item com `foice = true`, `duasMaos = true`, `porte = "Costas"` e um modelo com as medidas do `FoiceCombate` (gerador `foice/gera.py` nos arquivos do projeto). Nenhum outro código.
- Mexeu em pose ou número: rodar `foice/sim/` (arquivos do projeto). `todas2.sh` filma as cenas e o `mede.py` acusa foice dentro do corpo ou do chão, mão longe do cabo e lâmina virada; `lutas.py` mede o equilíbrio.
