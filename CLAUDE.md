# Dungeonborne

RPG de Roblox em blocos (grind, souls-like, PvP e PvE fortes), sincronizado com Rojo. O código é modular: para mexer numa parte, ler só o guia dela.

## Como trabalhar sem ler o código todo (pedido do Samuel, 31/12/2026: economia de tokens)
1. Achar o assunto na tabela e ler **só** o guia dele (cada um tem os arquivos, as receitas de "como acrescentar" e as regras). Dois guias só se a tarefa cruza os dois.
2. `python3 guia/ver.py Nome` mostra para que serve um script, quem o usa e as funções com a linha. Usar antes de abrir qualquer arquivo; depois ler só o trecho (`offset` e `limit`).
3. Procurar com `grep -n`, e nunca abrir inteiros: `src/*/Mapa/` (gerado), `*.model.json`, `Itens`, `Saque`, `Ataque`, `TelaInventario`.
4. Copiar o vizinho mais parecido em vez de estudar o sistema: a receita do guia diz qual.
5. Ao terminar, atualizar o guia do assunto (arquivo novo, regra nova, pedido do Samuel) e rodar `python3 guia/ver.py confere`. **Detalhe nunca entra neste arquivo**, que é lido em toda thread: aqui só mudam a tabela e as regras gerais. No guia, corrigir a linha antiga em vez de somar outra.

| Assunto | Guia |
|---|---|
| Corpo, cotovelos, animação, corrida, dash (Q), trava de mira, ferido, rosto | guia/animacao.md |
| Golpes, combo, dano, bloqueio, interrupção, vila segura | guia/combate.md |
| Espada na mão e na bainha, saque (R), espada nova, tipo novo de arma | guia/espada.md |
| Socos | guia/punhos.md |
| Escudos, espada com escudo, só escudo | guia/escudo.md |
| Arco e flecha | guia/arco.md |
| Foice | guia/foice.md |
| Magias, fogo, aba Magias | guia/magias.md |
| SP, status, níveis, EXP, requisitos, regeneração | guia/status.md |
| Inventário, item novo, loot, qualidade | guia/itens.md |
| Armaduras leve, média e pesada | guia/armaduras.md |
| Roupas, cabelos, rostos (visual) | guia/aparencia.md |
| Menu do M, HUD, indicadores, chat, guildas | guia/menu-jogo.md |
| Configurações, teclas, câmera, tecla Interagir | guia/configuracoes.md |
| Luz, gráficos, desempenho automático | guia/graficos.md |
| Menu inicial, logo, taverna da customização | guia/menu-inicial.md |
| Mapa, vila, construções, portas | guia/mapa.md |
| Moradores (NPCs) | guia/moradores.md |
| Inimigos e bonecos de treino | guia/inimigos.md |
| Sons | guia/sons.md |
| Comandos de ADM no chat, quem é ADM | guia/adm.md |
| Saves, RemoteEvents, Attributes, pendências por fase, Rojo que não sincroniza | guia/dados-e-rede.md |

## Onde fica cada coisa
- `src/shared` (ReplicatedStorage): regras e números que cliente e servidor leem. `src/server`: quem manda (`...Handler` recebe pedidos, `...Service` tem as regras). `src/client`: teclas, animação, efeitos e telas. `src/gui`: menu inicial. `src/character`: scripts do personagem.
- Geradores em Python: `mapa/` e `sons/`, no repositório. Geradores de armaduras, roupas e escudos, e os simuladores para ver poses e lutas sem Studio, estão nos arquivos do projeto (`/mnt/project-files/`), na pasta que cada guia diz.
- O servidor decide e publica em Attributes; o cliente mostra na hora e segue os Attributes.

## Lugares únicos (não fazer por fora)
- Dano: `Combate.causarDano`. Velocidade: `Velocidade`. Virar o corpo: `Giro`. Teclas: `Teclas`, com linha em `Preferencias` (nunca KeyCode fixo). Luz: `Iluminacao`. Campo de visão: `Camera`.
- SP: `VigorService` no servidor e `Vigor` no cliente. Status e EXP: `StatusService`. Itens: `InventarioService`. Som de combate: `Sons.tocar`.
- Listas que fazem o resto sair sozinho: `Itens`, `Golpes`, `Magias`, `CatalogoAparencia`, `Preferencias`, `Gente`. Não renomear ids: é o que fica salvo.

## Regras gerais
- Tudo por GitHub e Rojo, nunca direto no Studio. O PC do Samuel puxa a `main` sozinho (atualizar.bat) enquanto o iniciar.bat está aberto. O Samuel autorizou mexer em tudo do projeto e fazer merge sem perguntar.
- Fazer só o que foi pedido; ideia extra é sugestão.
- Estética: blocos, tons de couro e tecido, detalhe em cada peça. HUD em quadradinhos, menu no clima de Elden Ring.
- Combate fluido e responsivo é inegociável: em toda mudança de animação ou combate, conferir que as poses se encaixam, sem estalo nem pose estranha.
- Tem que ser leve: o mundo vai crescer muito. Pesar instâncias, sombras e laços por quadro. Laço que passa por todos os personagens chama cada um com `pcall`.
- Todo extra da tela pode ser desligado nas configurações.
- Script de jogo não escreve `LightingStyle` nem `PrioritizeLightingQuality` (ficam no `default.project.json`). Nunca mandar milhares de instâncias pelo Rojo.
- O mapa é montado por código quando o servidor abre: só aparece no Play. No Workspace do place estão só o Baseplate, o spawn e uma EspadaMedieval antiga. Arquivos `.rbxm` são binários.
- Para testar, pelo chat: `/nivel 20`, `/item elmo da guarda real 100`, `/hora 22`, `/curar`. No jogo publicado só os ADMs usam.
