# Comandos de ADM

Ler ao mexer nos comandos de chat ou em quem pode usar.

| Arquivo | O que faz |
|---|---|
| `server/ComandosAdm` | Lista `ADMS` (UserId), todos os comandos e a permissão |
| `client/ComandosAdm` | Escreve a resposta no chat de quem digitou; mostra os comandos ao ADM ao digitar "/" |

## Comandos
`/nivel`, `/exp`, `/item`, `/curar`, `/imortal`, `/matar`, `/ir`, `/trazer`, `/expulsar`, `/hora` e `/adm` (a lista na tela).
- Jogador = começo do nome de usuário ou de exibição, `eu` ou `todos`. Sem jogador, `/nivel`, `/exp`, `/item`, `/curar` e `/imortal` valem em quem digitou.
- `todos` em `/matar`, `/trazer` e `/expulsar` não inclui quem digitou.
- `/nivel` zera a EXP e devolve os pontos. Nível, EXP e itens ficam no save do jogador.
- `/imortal`: Attribute `Imortal` do Player, lido no `Combate`; o golpe acerta e não tira vida. Some ao sair.

## Receitas
- ADM novo: uma linha em `ADMS`.
- Comando novo: uma chamada de `comando(nome, uso, fazer)`; copiar `/curar` (vale para cada jogador, com `emCada`).

## Regras
- No jogo publicado só quem está em `ADMS`; no Studio qualquer jogador usa, para testar.
- A permissão é conferida no servidor (`ehAdm`), nunca pelo Attribute `Adm`, que só serve para a tela.
