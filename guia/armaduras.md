# Armaduras

Arquivos: `shared/Armadura` (classes, partes e efeitos), `shared/Itens` (os conjuntos), `shared/Equipamentos/` (modelos gerados), `ApplyEquipment` no `shared/CharacterAppearanceModule` (veste) e `server/InventarioService` (publica os efeitos).

Conjunto novo: três itens com `classe` e `vida` + modelos pelo gerador (`armaduras/modelos/gera.py` nos arquivos do projeto) + kit de teste. Efeito novo: linha em `Armadura.EFEITOS` e em `CLASSES`, e `Armadura.vezes` ou `Armadura.efeito` onde ele age.

## Regras
- Pedido do Samuel (29/12/2026): como no Albion, com as TRES viaveis, inclusive o tank solo. Proposta com os numeros e o world-boss: https://claude.ai/artifact/7jveWnhzxdRvNgurDmYwam
- `src/shared/Armadura.luau`: o que cada classe muda (`CLASSES`, conjunto completo) e quanto vale cada peca (`PARTES`: torso 60%, cabeca 20%, botas 20%). Misturar classes e permitido, sem bonus de conjunto.
- O InventarioService publica o total nos Attributes `Armadura_<efeito>` do Player. Quem usa pergunta `Armadura.efeito(quem, id)` (0 sem armadura) ou `Armadura.vezes(quem, id)` (1 sem armadura). Um inimigo de armadura recebe os mesmos com `Armadura.publicar(modelo, itens)`.
- O golpe nunca fica mais lento com o peso. Porcentagens iguais em todo nivel; o que cresce com o nivel da armadura e a `vida` do item (+5 no conjunto de nivel 1, uns +40 no 100). Forca so sera requisito da pesada: nao alivia o peso.
- Item de armadura = entrada em Itens com `classe` ("Leve", "Media", "Pesada") e `vida`, mais o modelo em Equipamentos. Mudou numero: rodar as lutas simuladas de novo (nenhum confronto passava de 55%).
- Nivel 1, com a cara da Espada de Madeira: manto e capuz de la azul sobre linho (leve), couro cru com la (media), tabuas e corda (pesada). O Samuel achou feia a primeira versao da leve, toda de linho claro: um tecido so do pe a cabeca vira pijama; separar em camadas e cores.
- Doze conjuntos, quatro por classe (cabeca, torso, botas; ids com o nome do conjunto). Exigencia igual nas tres pecas, menos da metade dos pontos do nivel:
  - Nivel 12, Incomum, vida 2/5/2: `Peregrino` (leve, INT 14: chapeu de aba e poncho ferrugem), `Batedor` (media, DEX 14: gibao verde acolchoado, pele de lobo, lenco na boca), `Sentinela` (pesada, STR 16: malha, ferro escuro, sobreveste partida com a torre).
  - Nivel 28, Raro, vida 3/9/3: `Astrologo` (leve, INT 22: ameixa e ouro velho), `Veterano` (media, DEX 22: brigantina vinho com rebites, chapeu de ferro), `Cavaleiro` (pesada, STR 26: placa completa, rosto coberto, pano petroleo).
  - Nivel 45, Epico, vida 4/13/4, cada um combinando com uma espada (ideia do Samuel): `Afogado` (leve, INT 36: verde de mar, rede, coroa com coral), `Cacador` (media, DEX 36: pele de lobo cinza com capuz de orelhas, couro marrom com tachas, bracal de arqueiro e aljava na coxa direita), `GuardaReal` (pesada, STR 38: aco claro, azul e ouro, asas no elmo).
- O primeiro Cacador (galhada, cranio e ossos) saiu do jogo porque parecia um xama: esta guardado em `armaduras/guardados/xama` nos arquivos do projeto, para um futuro conjunto LEVE (pedido do Samuel, 30/12/2026).
- Lado do tronco (o Samuel achou estranho vazio, 30/12/2026): aparece sempre que o braco balanca. Todo peitoral leva `flancos()` e pecas `Lado_...` (`S`, `desce`, `laco`, `rebs` no gerador) que continuam a frente e as costas: barra, listras, cinto, correias. Conferir com os bracos abertos em cruz e correndo.
- Conjunto novo: silhueta e cor proprias, de um jeito que se reconheca de longe. Nada pendurado na cintura esquerda (e o lugar da bainha).
- Os modelos das armaduras saem de um gerador em Python nos arquivos do projeto (armaduras/modelos/gera.py). Tecido fica mais claro no jogo que no menu: usar cor um pouco mais escura. Metal em peca grande vira espelho do ceu e fica azul: chapa de aco e latao em SmoothPlastic, com cinza quente e escuro.
- Pescoco: todo elmo, capuz ou chapeu leva uma luva justa na cabeca (`pescoco()` no gerador, Y -.64 a -.26) que entra na gola e gira junto; sem ela aparece uma tira de pele. O rosto: olhos ate Y 0.03 da cabeca, nariz -0.08, boca -0.28; lenco e mascara param abaixo dos olhos. Pena = segmentos na mesma inclinacao (`pena()`).
- Conferir antes de publicar, na mesma pasta do gerador: `todos.sh` (faces que piscam, pecas soltas, pele no pescoco, com cada camisa e calca) e `vaza.py` (camisa ou calca atravessando a armadura).
- Pecas vestem por cima das camisas (ate 0.62 na frente do Torso e 0.57 nos bracos). A cabeca gira na corrida: nada da cabeca abaixo de -0.38 atras, e gola do Torso ate Y 1.12.
