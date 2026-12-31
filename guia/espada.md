# Espada e como a arma aparece no corpo

| Arquivo | O que faz |
|---|---|
| `client/Espada` | Tecla R |
| `client/Saque` | Corpo em combate, de qualquer estilo: sacar, guarda (`comEspada`, `comPunhos`, `comArco`, `comFoice`), bloqueio, passo e golpe (`emPunho`), e o modelo na mão |
| `client/PosesEspada` | Guarda, bloqueio e passos com a espada |
| `client/Porte` | Onde a arma guardada, a bainha e o escudo ficam no corpo |
| `server/EspadaHandler` | Attributes `EspadaSacada` e `Bloqueando` |

## Receitas
- Espada nova: entrada em `Itens` (copiar uma vizinha de nível) + `Equipamentos/<Nome>.model.json` + `Bainha<Nome>.model.json` + kit de teste (ver guia/itens.md). Nenhum outro código.
- Tipo novo de arma (duas mãos, lança): a foice (corpo a corpo) e o arco são os exemplos. Mexeu em: Itens, Golpes, poses próprias, Golpe, Passo, Saque (`modo`), Porte (`LUGARES`), Ataque, Ataques, Cadencia, Ferido, Sons e IconeEstilo. Ver o diff com `git show c8fb274 -- <arquivo>`, um de cada vez.

## Regras
- R saca e guarda a arma equipada na mao direita (sem arma, levanta os punhos: ver guia/punhos.md). Guardada ela fica na bainha, na cintura esquerda; sacada, a bainha fica vazia; desequipada, somem as duas. Todo jogador ja comeca com a espada equipada.
- O Attribute `Arma` do personagem (id do item) vem do InventarioService; o Saque monta arma e bainha por ele.
- Como a arma guardada aparece depende do tipo, no `porte` do item: `src/client/Porte.luau` (tabela `LUGARES`). `Cintura` = espadas de uma mao. `Costas` = foice. Outros tipos o Samuel quer de jeitos diferentes: entrada nova em `LUGARES` e o `porte` no item. A bainha e o modelo do campo `bainha` (`BainhaFerro`), na mesma origem da arma.
- A espada e uma so: guardada, o motor dela prende no Torso; em punho, no Right Forearm. A troca desliza pela boca da bainha.
- Quinze espadas de uma mao, cada uma com a sua bainha (`Bainha...` de mesmo nome; a de madeira usa BainhaPano e a de ferro BainhaFerro), espalhadas do nivel 1 ao 96. Comeco: `EspadaMadeira` (a inicial), `EspadaMedieval` (ferro), `EspadaBronze`, `EspadaMercenario`, `EspadaAcolito` (Inteligencia). Meio: `EspadaCacador` e `EspadaGuardaReal` (Destreza), `EspadaRunica` e `EspadaAfogado` (Inteligencia), `EspadaCarrasco` (Forca). Fim: `EspadaObsidiana` e `EspadaUltimoRei` (Destreza), `EspadaBrasa` e `EspadaDragao` (Forca), `EspadaEclipse` (Inteligencia). Pe no chao no comeco, diferenciadas so no fim (Samuel). Os golpes sao os mesmos (dano e notas mudam, ver guia/status.md): ponta sempre em 3.5, lamina igual nos dois fios (o golpe de volta corta com o outro) e centro reto com menos de 0.27 de espessura, por onde o vinco acende.
- Espada nova: a lamina cabe inteira dentro da bainha, a guarda nao entra na `Boca`, e duas pecas de cores diferentes nunca terminam no mesmo plano (piscam). Conferidas assim em 29/12/2026.
- Modelo: `src/shared/Equipamentos/EspadaMedieval.model.json` (origem no meio do cabo, +Y = ponta). E a versao em blocos da `EspadaMedieval` que esta no Workspace, que continua la como estava.
- `src/client/Espada.client.luau`: tecla. `src/client/Saque.luau`: tempos, poses, modelo na mao (Motor6D `PunhoEspada` no Right Forearm). `Animacoes` chama `Saque.aplicar` e `Saque.posicionar`. `src/server/EspadaHandler.server.luau` guarda o Attribute `EspadaSacada` no personagem.
- A espada so existe nos clientes: o servidor sabe se esta em punho pelo atributo, nao pela peca.
- A direcao da lamina e definida no espaco do personagem, nao do braco, por isso ela fica firme enquanto o braco balanca. Some ao sentar ou escalar.
- Andando a ponta fica baixa na frente; correndo a espada vai para tras. Bracos e lamina tem ritmo proprio, em molas (`guarda`, `tras`, `arrasto` no Saque): o braco sai primeiro e a lamina vem atras, varrendo baixo por fora da perna. O Samuel nao gostou da virada brusca que havia antes.
- Poses em `src/client/PosesEspada.luau` (guarda, bloqueio e quadros dos passos); `Quadros.luau` le os quadros; `Saque.luau` mistura tudo. Parado com a espada = em guarda.
- Bloqueio: segurar F (`src/client/Bloqueio.client.luau`). Anda a 5 e fica virado para a camera. O servidor guarda o Attribute `Bloqueando`, e no meio de um golpe so liga depois que ele solta o corpo (`src/server/Andamentos.luau`, o golpe de cada jogador visto pelo servidor).
- Todo dano de golpe passa por `src/server/Combate.luau` (`Combate.causarDano(alvo, dano, origem, pesado)`): o bloqueio segura 80% do que vem de ate 75 graus de cada lado da frente. Um golpe pesado quebra a defesa: dano inteiro e `Atordoado` por 0.85 s. Segurar um golpe gasta SP; se nao der, o dano ainda e reduzido, mas a defesa quebra.
