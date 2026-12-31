# Configurações, teclas e câmera

| Arquivo | O que faz |
|---|---|
| `shared/Preferencias` | `OPCOES`, `TECLAS`, `NIVEIS`: a lista de tudo |
| `client/Ajustes` | Valor atual de cada uma |
| `client/Teclas` | Único que lê teclado e mouse para comandos |
| `client/Interacao` | Tecla Interagir (E) |
| `client/TelaConfig` | A aba |
| `client/Movimento`, `client/ControlesRoblox`, `client/Camera` | Andar e pular do Roblox; sensibilidade e campo de visão |
| `server/PreferenciasHandler` | Save |

Opção nova: linha em `OPCOES` + quem leia `Ajustes.valor(id)`. Tecla nova: linha em `TECLAS` + `Teclas.aoApertar(id, ...)`. Menu, validação e save saem sozinhos.

## Regras
- `src/shared/Preferencias.luau`: lista de tudo que da para mudar (`OPCOES`) e das teclas (`TECLAS`), com padrao e validacao. O menu, a validacao do servidor e o que e salvo saem dai. Nao renomear ids.
- `src/client/Ajustes.luau`: valores atuais (`valor`, `ligado`, `tecla`, `acompanhar`). `src/client/TelaConfig.luau`: a aba. `src/server/PreferenciasHandler.server.luau`: DataStore `PlayerPreferences_v1` e Attribute `Preferencias` do Player.
- `src/client/Teclas.luau`: unico lugar que le teclado e cliques para comandos. Comando novo = linha em `TECLAS` + `Teclas.aoApertar(id, ...)`, `aoSoltar` ou `apertada`. Nunca usar KeyCode fixo num comando, e na interface mostrar a tecla com `Teclas.nome(id)`.
- Digitando (chat ou campo de texto) nenhum comando vale: perguntar a `MenuInicial.digitando()`, nunca ao `GetFocusedTextBox` direto, que nao enxerga a caixa do chat do Roblox.
- Tecla ja usada por outra acao: as duas trocam. Shift, Ctrl e Alt valem dos dois lados.
- Andar e pular sao do Roblox: `Movimento.client.luau` troca os InputBindings do PlayerModule (fica em StarterPlayer, `ControlesRoblox.luau`). `Camera.client.luau`: sensibilidade, eixo invertido e campo de visao (unico que escreve o FieldOfView no jogo).
- `Som.client.luau`: SoundGroups Geral > Musica e Efeitos. Sound novo entra em Efeitos; musica = Attribute `Musica` = true ou guardada no SoundService. Hoje o jogo so tem os sons de movimento do Roblox.
- Secao nova = uma linha em `SECOES`; as linhas se apertam sozinhas ate caber (umas 9).
