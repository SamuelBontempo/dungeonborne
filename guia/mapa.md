# Mapa, vila e portas

| Arquivo | O que faz |
|---|---|
| `mapa/gera.py` | O que fica onde (`tudo()`), e escreve os arquivos do jogo |
| `mapa/base.py` | `Obra` e as peças prontas: `telhado`, `janela`, `porta`, `mesa`, `luz`, árvores... |
| `mapa/construcoes.py` | Uma função por construção |
| `mapa/natureza.py` | Terreno, riacho, estradas, plantas |
| `mapa/leve.py`, `mapa/planos.py`, `mapa/confere.py` | Desempenho; faces que piscam; conferência |
| `server/Mapa/`, `shared/Mapa/` | Gerados e enormes: nunca ler nem editar |
| `shared/MontarMapa`, `server/MapaHandler`, `client/MapaDetalhes` | Montam: o que colide no servidor, o resto em volta da câmera |
| `client/VilaViva` | Moinho, chamas e fumaça |
| `shared/Portas`, `server/PortasHandler`, `client/Portas` | Portas que abrem |

## Receitas
- Casa comum: uma linha `K.casa(...)` no `gera.py`. Construção especial: função em `construcoes.py` (a `casa` é o modelo) e a linha em `tudo()`.
- Depois: `cd mapa && python3 gera.py` e os três testes do `confere.py`.
- Lugar sem dano entre jogadores: linha em `ZONAS` no `shared/ZonaSegura`.

## Regras
- Pedido do Samuel (30/12/2026): vila inicial medieval em blocos numa planicie, sem ligacao com nada (as areas novas vem depois). Nem gigante nem vazia; detalhe em cada construcao.
- `mapa/` (Python) e a fonte: `base.py` (cores e pecas: parede, telhado, janela, porta, moveis), `construcoes.py` (cada construcao), `natureza.py` (terreno, riacho, estradas, arvores), `leve.py` (sombras, regioes e distancias), `gera.py` (o que fica onde). Mudou algo: `cd mapa && python3 gera.py`, que reescreve `src/server/Mapa` e `src/shared/Mapa`. Nunca editar esses arquivos a mao.
- O jogo PRECISA ser leve (Samuel, 30/12/2026: open world bem maior no futuro). O que pesa nao e montar por codigo (136 ms os 15 mil blocos), e sombra e quantidade de instancias. Por isso:
  - O servidor (`MapaHandler`) monta em `Workspace.Mapa` so o que colide (uns 4 mil). Quem coloca coisa no chao espera por ele, como BonecosTreino e InimigoTreino. Ele tambem abaixa o Baseplate (topo em -6), para o leito do riacho caber.
  - O resto existe so no cliente, em `Workspace.MapaDetalhes` (`MapaDetalhes.client.luau`): regioes montadas aos poucos em volta da camera, por tamanho de peca. `Longe` ate 900 studs, `Medio` ate 230, `Perto` ate 90 (luzes e fogo tambem). `MontarMapa.luau` le os numeros nos dois lados.
  - `leve.py` tira o que esta enterrado e deixa sombra so em quem sai mais de 0.45 das outras pecas e pega sol. Nao precisa marcar `sombra=False` a mao. Chao, parede e forro perto de uma luz mantem a sombra, senao a luz de dentro risca a grama do lado de fora.
  - Area nova = obra nova no `gera.py`: regioes, distancias e sombras saem sozinhas. Codigo do servidor nunca conta com uma peca que nao colide.
- Portas (pedido do Samuel): todas as das casas comecam fechadas e abrem com a tecla, `o.porta(...)` no gerador (`dupla`, `para` = para que lado abre). As da frente da taberna e da capela ficam sempre abertas e ninguem fecha (`aberta=True`: a folha vira enfeite). `trancada=True` = Attribute `Trancada`, nunca abre: e a da frente do ferreiro, entra-se pela forja. O portao do celeiro fica aberto (o Fazendeiro passa por ele). `src/shared/Portas.luau` (regras), `PortasHandler` (quem manda, Attribute `Aberta`), `src/client/Portas.client.luau` (gira a folha). Aberta nao colide; nao fecha com alguem na passagem. Os moradores nao abrem porta: rota de morador nao atravessa nenhuma.
- Tecla Interagir (E): `src/client/Interacao.luau`. Coisa nova que se usa de perto = `Interacao.por(item, { lugar, alcance, texto, agir })`; o aviso em baixo da tela sai dali.
- Beira d'agua (o Samuel viu plantas soltas e o barco alagado, 30/12/2026): a margem de verdade e a das celulas de 4 studs, entao perguntar a `molhado(x, z, raio)`, nao ao `na_agua`. O que nasce na agua sai do `LEITO`; so folha e barco boiam em `AGUA`, e o fundo do barco por dentro fica acima dela.
- Nunca mandar milhares de instancias pelo Rojo (`.model.json`): travou o Studio por 10 minutos e chegou pela metade.
- `src/client/VilaViva.client.luau`: pas do moinho, chamas e fumaca, pelas tags `VilaPas`, `VilaFogo` e `VilaFumaca`.
- Conferir antes de publicar: `python3 confere.py piscam` (faces no mesmo plano; `planos.py` ja separa sozinho as que acha), `python3 confere.py encaixa` (pecas soltas no ar e moveis atravessados) e `python3 confere.py anda` (se da para chegar a pe a cada interior). Ver sem Studio: `vila/ver.js` nos arquivos do projeto.
- No jogo a luz puxa para o azul: verde e palha mais quentes, pedra mais clara do que parece no visualizador.
