# Iluminação e gráficos

| Arquivo | O que faz |
|---|---|
| `shared/Iluminacao` | Único que mexe no Lighting; `CENAS` e clarão |
| `client/Graficos` | Sombras das luzes, reflexos, poeira |
| `client/Desempenho` | Nível automático |
| `server/HoraTeste` | Chat `/hora` |

As opções ficam em `Preferencias` (guia/configuracoes.md).

## Regras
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
