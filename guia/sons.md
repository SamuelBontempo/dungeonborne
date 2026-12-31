# Sons

| Arquivo | O que faz |
|---|---|
| `sons/` (Python) | Fonte dos sons: `sons.py`, `base.py`, `gera.py`, `confere.py`, `previa.py` |
| `shared/SonsLista` | Gerado: ids e trechos. Não editar |
| `client/Sons` | Toca; volume de cada um e escolha pelo material |
| `client/SonsCombate` | Percebe o momento de cada som pelas animações |
| `client/Som` | Volumes das configurações (SoundGroups) |

Som novo: função em `sons/sons.py` + `gera.py` + enviar o .ogg + id em `sons/ids.json` + `gera.py` de novo + volume em `VOLUME` no `client/Sons` + `Sons.tocar("Familia", onde)` em quem percebe o momento.

## Regras
- Pedido do Samuel (30/12/2026): todos os sons do combate, com variacoes para nao repetir. So combate por enquanto (sem musica, passos nem ambiente). Sem voz nem gemido: por conta fica artificial.
- `sons/` (Python: numpy, scipy, ffmpeg) e a fonte, nada e gravado de fora: `sons.py` (uma funcao por som), `base.py` (ferramentas), `gera.py` (escreve `assets/sons/*.ogg` e `src/shared/SonsLista.luau`, nunca editar esses a mao), `confere.py` (volume, atraso, variacoes parecidas), `previa.py <pasta>` (mp3 para ouvir fora do jogo).
- Um audio por familia, com as variacoes em fila, tocadas por `PlaybackRegion` (o Roblox limita os envios de audio por mes). Mudou um som: `gera.py`, enviar de novo o .ogg dele (Open Cloud, `assetType` Audio), trocar o id em `sons/ids.json` e rodar `gera.py` outra vez. Id e trechos mudam juntos: trocar so um corta o som no lugar errado.
- Um exemplar de cada som fica guardado em `SoundService.SonsCombate` (fim do `Sons.luau`): sem isso o Roblox descarrega o audio parado e o proximo toque sai uns 350 ms atrasado (medido no Play, 30/12/2026). Todo som que precise sair na hora faz o mesmo.
- `src/client/Sons.luau`: volume de cada um (`VOLUME`) e a escolha pelo material. `src/client/SonsCombate.client.luau`: percebe cada momento lendo o estado das animacoes; o vento comeca antes, para o auge cair com a passagem da lamina. Os acertos saem do `Impactos`.
- Fogo da magia: `FogoAcende`, `FogoChama` (trechos emendados enquanto segura), `FogoLanca` e `FogoExplode`, tocados pelo Conjuro e pelo Magia. Do pilar: `CirculoArcano` (dura o tempo do `brota`) e `FogoPilar`.
- Da foice: os da espada, mais graves (`Sons.doVento`), e o saque com som de madeira, porque ela não tem bainha.
- Do arco: `ArcoPuxa`, `ArcoSolta`, `FlechaAcerta` e `FlechaCrava`, tocados pelo Arqueiro e pelo Impactos.
- Arma ou escudo novo: aco e o padrao; de madeira leva `som = "madeira"` no item. Estocada nova: acrescentar no `doVento`.
