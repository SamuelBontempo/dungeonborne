# Inventário, itens e qualidade

| Arquivo | O que faz |
|---|---|
| `shared/Itens` | Catálogo: tipo `Item` no topo (cada campo explicado), `LISTA`, `KIT_INICIAL`, `KIT_NOVOS`. Arquivo grande: buscar pelo id, não ler inteiro |
| `shared/Equipamentos/` | Modelos em texto (grandes: não abrir sem precisar) |
| `shared/Inventario` | Regras puras: equipar, mover, ordenar, sanear |
| `shared/Qualidade` | Graus, sorteio e quanto cada número muda |
| `server/InventarioService` | Carrega, salva, veste, publica; `dar`, `tirar`, `contar` |
| `server/InventarioHandler` | Pedidos do menu (InventarioEvent) e o chat `/item` |
| `client/TelaInventario`, `client/Miniatura` | Aba e coluna de equipamento; item em 3D |

## Receitas
- Item novo: entrada em `Itens` + modelo em `Equipamentos` + id em `KIT_INICIAL` e no fim de `KIT_NOVOS` enquanto for teste. Menu, validação, save e corpo saem sozinhos.
- Loot ou loja: `InventarioService.dar(jogador, id, n, qualidade?)`. Devolve quantos não couberam.
- Conforme o tipo: guia/espada.md, guia/escudo.md, guia/armaduras.md, guia/arco.md ou guia/foice.md.

## Inventário
- `src/shared/Itens.luau`: catalogo (espacos, raridades, itens, `KIT_INICIAL`). Item novo = uma entrada la + um modelo em `src/shared/Equipamentos`; menu, validacao, personagem e bonus saem dai. Nao precisa de icone: o menu mostra o modelo em 3D (`src/client/Miniatura.luau`).
- Modelo de vestir: pastas com o nome do membro e pecas com `RelativeCFrame`, como na customizacao. Arma: Model com a peca `Cabo` na origem e a ponta em +Y.
- Espacos: Cabeca, Torso, Botas, Acessorio, MaoDireita, MaoEsquerda. Mochila de 60 posicoes (`Inventario.CAPACIDADE`), com 24 a vista e rolagem no menu; `pilha` no item permite juntar varios em uma.
- Ordenar a mochila (pedido do Samuel, 30/12/2026): raridade, nivel, tipo, peso ou nome; clicar de novo no mesmo inverte. Quem arruma e salva e o servidor (`Inventario.ordenar`), so quando o jogador pede: equipar ou arrastar depois tira da ordem. Criterio novo = uma linha em `ORDENS` e outra em `CHAVES`.
- `src/shared/Inventario.luau`: regras puras (equipar, mover, ordenar, sanear). Item que sai do catalogo vai para `perdidos` e volta se o id voltar: nao renomear ids sem necessidade.
- `src/server/InventarioService.luau`: carrega, salva (DataStore `PlayerInventory_v1`), veste e publica o Attribute `Inventario` do Player (JSON). Para loot ou loja: `InventarioService.dar`, `tirar` e `contar`. Pedidos do menu chegam pelo RemoteEvent `InventarioEvent`.
- `CharacterAppearanceModule.ApplyEquipment` veste por cima do visual; `cobre` no item esconde cabelo ou botas do visual. Na taverna o personagem fica sem equipamento.
- `StatusService.SetBonus` soma o bonus aos atributos publicados, sem entrar no valor salvo.
- Item novo no kit de teste tambem entra no fim de `KIT_NOVOS`, para quem ja tem save receber uma vez.
- Por enquanto so existem as quinze espadas, o arco, a foice, os doze conjuntos de armadura e os tres escudos. Elmo de ferro e o conjunto dele, bracelete e tiara continuam no `Itens` com `fora = true`: tirar essa linha traz o item de volta, e quem ja tinha recebe de novo (sem dobrar, se o item estiver tambem no `KIT_NOVOS`).
- O kit inicial da as quinze espadas, o arco, a foice, os doze conjuntos de armadura e os tres escudos para testar, com a de madeira equipada; quando houver loot, deixar so ela.

## Qualidade
- Pedido do Samuel (30/12/2026): dois elmos iguais tem o mesmo nivel e exigencia, mas cada um tem a sua qualidade, de 0 a 100%. E o que vai puxar o grind. So no que se equipa (`Itens.temQualidade`): material nao tem e empilha.
- `src/shared/Qualidade.luau`: graus (Obra-prima 100, Excelente 90, Otimo 80, Bom 65, Regular 40, Ruim 20, Pessimo 0), a chance de cada um no sorteio e quanto a qualidade muda cada numero (`FORCA`, `CONJUNTO`). Nao confundir com a raridade, que e do item no catalogo.
- Os numeros do catalogo valem para 50%: item novo continua sendo equilibrado por eles, e inimigo sem qualidade usa eles. Peso (velocidade, dash, volta do SP) nao muda com a qualidade. Na armadura o ganho e igual para as tres classes, de proposito.
- Na mochila e nos equipados cada item e `{ id, n, q }`. `Itens.obter(id, q)` devolve o item ja com os numeros daquele exemplar; so com o id, os do catalogo. Em quem luta, `Itens.naMao(personagem, "Arma" ou "Escudo")` (Attributes `ArmaQualidade` e `EscudoQualidade`). Para vestir bastam os ids (`Inventario.ids`); para somar numeros, `Inventario.vestidos`.
- Loot: `InventarioService.dar(jogador, id, n)` sorteia uma qualidade para cada; o quarto parametro escolhe. Save de antes da qualidade ganha uma sorteada na primeira entrada.
- So no Studio, o chat `/item elmo da guarda real 100` da um item (sem o numero, qualidade sorteada).
- 240 lutas simuladas, media contra media, tudo 100%: vence 74% contra tudo 50% e 84% contra tudo 0% (margem de uns 10).
