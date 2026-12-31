# Aparência do personagem e customização

| Arquivo | O que faz |
|---|---|
| `shared/CatalogoAparencia` | Tudo que dá para escolher (categorias, nomes, cores) |
| `shared/CustomizationAssets/` | As peças, em texto |
| `shared/CharacterAppearanceModule` | Veste visual (`ApplyAppearance`) e equipamento (`ApplyEquipment`) |
| `shared/Boneco` | Corpo para ViewportFrame (menus) |
| `server/PlayerAppearanceHandler`, `server/AparenciaStore` | Veste ao entrar e no respawn; save |

Peça nova: `CustomizationAssets/<Categoria>/<Item>` + uma linha em `CatalogoAparencia`. A tela da taverna está em guia/menu-inicial.md.

## Objetivo (definido pelo Samuel)
Modelo simples, para (1) dar mais opcoes de customizacao, (2) receber mais detalhes depois e (3) focar em animacoes e fluidez no combate. Manter a estetica atual (blocos, tons de couro e tecido). Customizacao e so visual: pecas com cara de equipamento ficam de fora.
O Samuel autorizou mexer em tudo que envolva este projeto sem pedir permissao a cada passo.

## Sistema
- Corpo em blocos com cotovelos e joelhos (pedido do Samuel, 30/12/2026): ver guia/animacao.md. O `StarterCharacter` do place continua R6; quem o divide e o codigo.
- `src/shared/CharacterAppearanceModule.luau` aplica os itens de `src/shared/CustomizationAssets/<Categoria>/<Item>/<Membro>/`.
- `src/shared/CatalogoAparencia.luau`: lista de tudo que o jogador pode escolher (categorias, nomes, cores). Peca nova = criar em CustomizationAssets e acrescentar uma linha aqui; o menu e a validacao do servidor saem dessa lista.
- `src/server/PlayerAppearanceHandler.server.luau` veste o visual salvo ao entrar e no respawn, e publica no Attribute `Visual` do Player (JSON). O menu manda a escolha pelo RemoteEvent `SalvarAparencia`. `AparenciaStore` salva no DataStore `PlayerAppearance_v1` (`_Studio` no Studio).
- Cor de pele e de cabelo: `SkinColor` e `HairColor` no ApplyAppearance. O cabelo tinge so as pecas em SmoothPlastic; presilhas em Metal/Fabric ficam como estao.
- As pecas (menos os seis primeiros rostos, o cinto e a bolsa) sao texto: `<Item>.model.json`, com `RelativeCFrame` em relacao ao membro. O modulo prende tudo com `Weld` e C0. Nao usar WeldConstraint: em copia do personagem no meio da animacao a peca fica torta (era o cabelo torto no menu).
- Pecas que envolvem braco ou perna: cada camada um pouco maior que a de baixo tambem na face de dentro (0.005), senao as cores piscam uma sobre a outra. Armadura cobre a camisa por dentro tambem (perna alem de 0.509, braco alem de 0.523, lado e fundo do tronco), senao a cor dela aparece na corrida.
- `Capa` (atributo do item) e `SomeComCapa` (atributo da mecha): o cabelo comprido some por dentro da capa. Na corrida a cabeca gira ate 28 graus: atras do pescoco, capa e gola nao podem passar de Y 1.12 (no Torso), senao a cabeca atravessa.
- `src/shared/Boneco.luau`: corpo para ViewportFrame (menu e miniaturas da taverna). ViewportFrame nao desenha SurfaceGui, entao `esculpirRosto` refaz o rosto em bloquinhos.

## Peças
Pedido do Samuel (30/12/2026): mais roupas, rostos e cabelos antes dos NPCs, que vao usar as mesmas pecas (gente da vila medieval).
- Shirts: DefaultShirt, BlueTraveler, CrimsonLaced, LinenSuspenders, ForestVest, DuskTunic, PeasantTunic, FieldVest, LumberPlaid, SailorStripes, WoolSweater, SmithApron, TavernBodice, VillageDress, MerchantCoat, NobleDoublet, MonkRobe
- Pants: DefaultPants, BrownTrousers, StripedBlue, RolledCanvas, GreenCargo, CharcoalWraps, PatchedTrousers, FarmShorts, PlaidTrousers, LacedLeather, PuffedBreeches, TwoTone, LongSkirt
- Faces: DefaultFace, Cheerful, Serious, Determined, Freckled, Wink, Gentle, Elegant, Sly, Sleepy, Rosy, Scarred, Elder, Stubble, Mustache, Goatee, FullBeard, LongBeard
- Hair: DefaultHair, ShortMessyBrown, LongStraightSilver, HighPonytailBlack, BraidedBlonde, WildSpikyAuburn, SidePart, SlickedBack, BowlCut, CurlyBrown, RoundAfro, TopKnot, Mohawk, ShortBob, LowBun, LongWavy, BackBraid, PigTails, BaldingGray
- Boots: DefaultBoots (refeita), LeatherBoots, ShadowBoots (sem a adaga), ClothBoots (pano, no lugar da MageSlippers), Sandals, WoodenClogs, RidingBoots, WinterBoots, PointedShoes
- Accessories: DefaultBelt, DefaultPouch, ClothSash, RopeBelt, TravelerCloak, RoyalCape, NomadScarf, FurMantle, HalfCape, KnitShawl, NeckKerchief

- As pecas de 30/12/2026 saem de um gerador em Python nos arquivos do projeto (`customizar/pecas`: cabelos.py, rostos.py, roupas.py). `confere.py` acusa faces que piscam (pecas entre si e todas as combinacoes) e `confere.py vaza` a roupa que aparece por cima das armaduras; `foto.js` mostra vestido, parado, correndo e sentado.
- Rosto em texto: `Faces/<Item>.model.json` com o SurfaceGui; barba em relevo = pasta `Head` ao lado dele. Todo rosto barbudo tem tambem a barba desenhada (quadros `Beard_`), que e a que sobra quando o elmo esconde a em relevo. A barba segue a cor do cabelo, mesmo na ORIGINAL.
- `SomeComArmadura` (atributo da peca): volume (saia, manga fofa, avental) que some quando ha armadura no torso.
- Saia: camadas por perna com `Dobra` (cima, meio, baixo), ver `saia()` no gerador.
- Peca que atravessa o cotovelo ou o joelho so na frente ou atras nao e cortada: desenhar em duas.
- No menu da taverna a lista rola quando passa da altura (`ALTURA_DEITADO` e `ALTURA_EM_PE` no Customizar).

O que tem cara de equipamento nao entra aqui: vira item (ver guia/itens.md).
- As calcas sao as pecas mais simples (camisa e bota cobrem boa parte das pernas); candidatas ao proximo polimento.
