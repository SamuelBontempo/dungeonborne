# Inimigos e bonecos de treino

| Arquivo | O que faz |
|---|---|
| `server/InimigoTreino` | Monta o Espadachim, renasce e paga EXP |
| `server/Inimigo` | A cabeça: `sentir`, `reagir`, `decidir`, `andar`; dificuldade nas constantes do topo |
| `server/Lutador` | Trata jogador e inimigo do mesmo jeito (tag `Lutador`) |
| `server/BonecosTreino`, `server/BarraVida` | Bonecos parados; barra de vida em cima da cabeça |

Inimigo novo com espada: copiar o `InimigoTreino` (corpo, Attributes, tag, `Inimigo.novo`, `Recompensas.pagar`). As animações, sons e regras saem sozinhas. Golpes e dano: guia/combate.md.

## Regras
- Inimigo humano (pedido do Samuel, para testar a luta sozinho): `src/server/InimigoTreino.server.luau` monta o Espadachim depois dos bonecos (apagar o arquivo tira ele do jogo) e `src/server/Inimigo.luau` e a cabeca dele; dificuldade no topo.
  - `src/server/Lutador.luau`: quem luta pelas regras do combate e um Player ou um Model com a tag `Lutador`. Andamentos, VigorService e Ataques aceitam os dois. Inimigo novo com espada = Model com a tag, os Attributes `SP`, `MaxSP`, `Arma` e `EspadaSacada`, e chamar `Ataques.comecar`; as animacoes saem sozinhas.
  - `src/server/Ataques.luau`: regras dos golpes (o AtaqueHandler so recebe os pedidos dos jogadores). `src/shared/Impulso.luau`: velocidade do corpo no golpe e no passo, igual para jogador (cliente) e inimigo (servidor).
  - Quem confere se o golpe do inimigo encostou e o cliente de quem apanha (`levar` no Ataque, pedido `Levou`): vale o que ele viu na tela. Um cliente adulterado pode nao avisar; quando houver recompensa, conferir tambem no servidor.
  - O inimigo anda em linha reta, sem desviar de paredes.
- `src/server/BonecosTreino.server.luau`: dois bonecos no campo de treino da vila (a oeste da praca), um deles com escudo. Qualquer Model com Humanoid e HumanoidRootPart ja pode apanhar.
