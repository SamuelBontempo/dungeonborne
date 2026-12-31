# Moradores da vila (NPCs)

| Arquivo | O que faz |
|---|---|
| `client/Gente` | Quem são: visual, rota e o que fazem |
| `client/Gestos` | O que fazem com o corpo (`FAZER`), o que carregam (`ITENS`) e caras |
| `client/Roteiro` | Conta de onde cada um está em cada instante |
| `client/Moradores` | Monta e mexe os corpos |

Morador novo com gestos que existem: só uma entrada em `Gente`. Gesto novo: função em `FAZER` no `Gestos`.

## Regras
- Pedido do Samuel (30/12/2026): dois obrigatorios, o ferreiro forjando uma espada na ferraria (sem dialogo por enquanto) e o bandido encostado perto da chamine da casa de telhado vermelho da saida (`CasaDaEntrada`, parede norte). O resto e livre: que andem, facam coisas e deixem a vila viva.
- So existem no cliente e em volta da camera (ate 150 studs), sem Humanoid nem fisica: o servidor nao gasta nada. O lugar de cada um sai do relogio do servidor, entao todos os jogadores veem a mesma cena. NPC com quem se fala ou que luta e outra coisa: esse precisa do servidor.
- `src/client/Gente.luau`: quem sao (visual pelos ids do CatalogoAparencia, roupa de item em `veste`, rota e o que fazem). `Gestos.luau`: o que fazem com o corpo e o que carregam. `Roteiro.luau`: a conta da rota. `Moradores.client.luau`: monta e mexe.
- Rota: pontos { x, z } do mapa em `vai`, paradas em `fica`; `volta` divide 240 para todos fecharem juntos, e as paradas esticam ou encolhem ate caber.
- Quem anda para se um jogador esta na frente e recupera o atraso depois. As criancas nao colidem.
- Gesto novo = funcao em `FAZER`: ajusta a pose e diz onde estao as maos e os itens (chao em Y -3, frente -Z, direita +X); o braco se dobra sozinho ate la. Cotovelo alto demais: baixar `cotR/L`.
- Quem senta leva `sentado = true` e o `chao` certo do piso: medindo, o jogo acha o tampo do banco e a pessoa senta no ar (o Samuel viu).
- Mudar uma coisa de lugar de verdade (pedido do Samuel: nada aparece nem some do nada): no roteiro, `pega = "Saco1"` numa parada e `larga = "Saco1", onde = { x, y, z, graus }` em outra; o item fica sempre a vista, no lugar ou no colo, e a volta precisa devolver tudo para onde comecou. Os sacos do Moleiro sao dele, nao do mapa; os dois estrados e que sao do mapa (`moinho` em construcoes.py, numeros iguais em Gente).
- Nenhum morador passa por porta, porque elas comecam fechadas: a Aguadeira para ao lado da porta (quem para no vao nao deixa o jogador entrar) e o Moleiro trabalha na frente do moinho.
- `com` num pedaco da rota = gesto so naquela viagem (o Moleiro vai com o saco e volta sem). Fazendeiro: monte de feno no patio e dentro do celeiro. 
- Mao perto demais do ombro ou passando por cima dele faz o cotovelo estalar: levar a mao por fora ou pela frente. `trava.luau` em `npcs/` acusa qualquer braco que muda de velocidade de repente; so a martelada, a enxadada e o pulo das criancas podem aparecer.
- O martelo e a espada em brasa sao do Ferreiro, nao do mapa; a altura da bigorna, dos bancos onde alguem senta e dos estrados foi feita para eles.
- Mexeu em rota ou no mapa perto delas: `npcs/` nos arquivos do projeto (`rotas.py` acusa quem encosta em parede, movel ou outro morador; `v.sh` mostra a pose sem Studio).
