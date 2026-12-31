# Foice de combate (duas mãos)

| Arquivo | O que faz |
|---|---|
| `client/PosesFoice` | Guarda, andar, correr, bloqueio, passos e golpes dela; o cabeçalho explica os campos |
| `client/Saque` | `comFoice` (corpo), `Saque.maos` (mão esquerda no cabo), `desfazer` (volta do golpe) |
| `client/Porte` | `foiceNasCostas`: onde ela fica guardada |
| `shared/Golpes` | Os dez golpes `Foice...`, com `foice = true` |

Pedido do Samuel (31/12/2026): uma foice só, sem variações, como o arco, com um estilo de luta realmente único.

## Estilo
- Lenta, comprida e larga. Cada golpe é uma volta que alimenta a seguinte. Combo pé no chão, de um lado para o outro: desce para a direita, volta para a esquerda, passa deitada para a direita na passada mais funda, e vem por cima do ombro atravessando a frente.
- Pesado: a ceifa, de um lado ao outro. Correndo: rente ao chão (leve) e moinho (pesado). No ar: crava. Q e clique: para a frente a foice fica atrás no passo e sobe cortando; para trás, ceifa recuando. Q é passo, como na espada.
- Parado, cabo atravessado nas duas mãos. Andando, em pé na frente do braço direito, como um cajado. Correndo, arrastada atrás. Guardada, em diagonal nas costas, encostada na roupa.

## Regras
- Os cliques escolhem os nomes da espada e o `comFoice` do `Golpes` troca, como o `comEscudo`. `proximo` usa os nomes da espada. O servidor só aceita golpe `foice` de quem está com ela.
- A foice corta com um fio só: `laminaZ` diz para onde a ponta vai, e o golpe tem que andar para lá. `aproximar` do Golpe usa 360 graus nela e 180 na espada.
- Os braços são curtos: a mão esquerda só alcança o cabo atravessado no peito. `Saque.maos` acha o ponto do cabo, e ela larga e pega aos poucos quando não alcança. Por isso o tronco vai na frente da lâmina.
- `desliza`: no corte a mão direita desce para o pé do cabo. Sem isso o que sobra do cabo atravessa o tronco.
- Pedidos do Samuel (31/12/2026): M1 pé no chão, sem giro do corpo (girar é só do pesado correndo, que ele adorou); nada de cutucar, a cabeça dela é curva; o cabo nunca entra no corpo, nem nas trocas entre parar, andar e correr; nenhum golpe volta atrás depois do impacto (o puxão que havia no fim do combo dava uma travada e saiu).
- Entre andar e correr, e na volta à guarda, ela passa por fora do braço com a mão no pé do cabo (`POR_FORA`).
- Caixa do acerto: `FOICE` e `FOICE_MEIO` no Ataque, em volta da cabeça dela; o cabo perto da mão não corta. Alcance do servidor: `ALCANCE_FOICE` no Ataques. Medida do modelo mudou: acertar também `FOICE_PONTA` (Ataque e BrilhoEspada) e `PONTA_FOICE` (Saque).
- Foice nova: item com `foice = true`, `duasMaos = true`, `porte = "Costas"` e um modelo com as medidas do `FoiceCombate` (gerador `foice/gera.py` nos arquivos do projeto). Nenhum outro código.
- Mexeu em pose ou número: rodar `foice/sim/` (arquivos do projeto). `todas2.sh` filma as cenas e o `mede.py` acusa foice dentro do corpo ou do chão, mão longe do cabo e lâmina virada; `armado.py` faz o mesmo com armadura vestida; `lutas.py` mede o equilíbrio.
