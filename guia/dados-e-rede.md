# Saves, eventos, Attributes e Rojo

Ler ao criar algo que salva, um RemoteEvent ou um Attribute, ou quando o código não chega no Studio.

## Saves (DataStore; no Studio o nome ganha `_Studio`)
| Nome | Quem | Conteúdo |
|---|---|---|
| `PlayerStatus_v1` | `server/RPG/DataService` | Nível, EXP, atributos |
| `PlayerAppearance_v1` | `server/AparenciaStore` | Visual |
| `PlayerInventory_v1` | `server/InventarioService` | Mochila e equipados |
| `PlayerSpells_v1` | `server/MagiaHandler` | Magias nas casas |
| `PlayerPreferences_v1` | `server/PreferenciasHandler` | Opções e teclas |
| `PlayerGuild_v1`, `Guilds_v1`, `GuildPoints_v1` | `server/GuildaService` | Guildas |

Save novo por jogador: `JogadorStore.nova("Nome_v1", "Campo")` (`server/JogadorStore`); o menor exemplo completo é o `PreferenciasHandler`.

## Eventos (em ReplicatedStorage, criados pelo servidor)
| Evento | Servidor | Cliente manda |
|---|---|---|
| `AtaqueEvent` | Ataques, AtaqueHandler | Golpe, Carregar, Soltar, Acertou, Levou, Fim |
| `EspadaEvent` | EspadaHandler | Sacar, Bloquear |
| `DashEvent` | DashHandler | frente, lado (vazio = rolamento) |
| `ArcoEvent` | ArcoHandler, ArcoService | Mirar, Atirar, Cravou |
| `MagiaEvent` | MagiaHandler, MagiaService | Conjurar, Soltar, Lancar, Estourar, Cancelar, Equipar |
| `InventarioEvent` | InventarioHandler | Equipar, Desequipar, Mover, Ordenar |
| `StatusEvent` | StatusHandler | Distribuir, Redistribuir |
| `GuildaPedido` (Function) | GuildaHandler | ação, texto |
| `SalvarAparencia`, `SalvarPreferencias` | PlayerAppearanceHandler, PreferenciasHandler | o visual; as opções |
| `AdmEvent` | ComandosAdm | nada: só leva a resposta do comando ao ADM |
| `UsarPorta`, `MenuInicialEvent` | PortasHandler, MenuInicialHandler | porta e se abre; PLAY |

## Attributes principais
- No Player: HP, MaxHP, SP, MaxSP, MP, LVL, EXP, `Pontos`, `<ATRIBUTO>Base`, `Armadura_<efeito>`, `NoMenu`, `SemSave`, `Adm`, `Imortal` e, em JSON, `Visual`, `Inventario`, `Magias`, `Preferencias`.
- No personagem (ou Model do inimigo): `Arma`, `Escudo`, `ArmaQualidade`, `EscudoQualidade`, `EspadaSacada`, `Bloqueando`, `Mirando`, `Ofegante`, `Atordoado`.
- Reações, postas pelo Combate: os contadores `Atingido`, `ImpactoBloqueio`, `DefesaQuebrada`, `Empurrado` (cada mudança é um acontecimento) e os detalhes `AtingidoDe`, `AtingidoForte`, `Tranco`, `TrancoDefesa`, `Empurrao`.
- Quem escreve e quem lê um deles: `grep -rn '"Nome"' src --include=*.luau` (alguns passam por constante, como `Saque.Atributo`).

## Regras da revisão (30/12/2026)
- Dado que nao carregou = Attribute `SemSave` do Player (`JogadorStore.SEM_SAVE`): joga com o padrao, nada e salvo por cima e o `AvisoSave` (cliente) avisa na tela. Dado novo por jogador faz o mesmo.
- Laco que passa por todos os personagens a cada quadro (Animacoes, Moradores, inimigos) chama cada um com `pcall`: um com defeito nao para os outros. O erro aparece uma vez no Output.
- Estado do servidor guardado por jogador (golpe, tranco) zera no `CharacterAdded`, nao so ao sair.
- Pedido de cliente que le DataStore tem intervalo minimo (`ENTRE_PEDIDOS` na guilda): a cota e uma so para o servidor inteiro, a mesma dos saves.
- Ainda falta, por fase: trava de sessao nos saves (antes de loot e troca), conferir no servidor a velocidade, o dash e o golpe que o inimigo acerta (antes de PvP valendo algo), desvio de paredes do inimigo, comandos na tela para celular e controle, perto do lancamento (escolha do Samuel: PC primeiro; hoje o combate e so teclado e mouse).

## Rojo
- Se um merge troca o unico arquivo de uma pasta (como `src/gui`), o git apaga e recria a pasta e o Rojo aberto pode perder os arquivos novos no Studio. Mudar o `default.project.json` faz ele reler tudo; se nao bastar, reabrir o iniciar.bat e conectar de novo.
- Codigo que nao chegou no Studio: conferir a conexao (iniciar.bat aberto + Connect no plugin).
