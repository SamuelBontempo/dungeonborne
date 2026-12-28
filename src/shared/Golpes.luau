--!strict
-- Golpes: números de cada ataque com a espada, em segundos e studs. O cliente usa para animar e
-- mover, o servidor para conferir e dar o dano. As poses ficam em PosesGolpe (cliente).

export type Golpe = {
	duracao: number,
	impacto: { number }, -- começo e fim do trecho em que a lâmina acerta
	encadeia: number, -- daqui em diante o próximo golpe já pode entrar
	solta: number, -- daqui em diante andar ou bloquear interrompe o resto
	dano: number,
	avanco: { number }, -- começo, fim e velocidade do impulso para a frente
	abertura: number, -- graus para cada lado da frente em que o servidor aceita o acerto
	parada: number, -- quanto a cena congela ao acertar
	proximo: string?, -- golpe seguinte do combo
	pesado: boolean?, -- quebra a defesa
	giro: { number }?, -- começo e fim da volta completa do corpo
}

local Golpes: { [string]: Golpe } = {
	-- Combo do clique esquerdo
	Leve1 = { -- corte diagonal, de cima da direita para baixo da esquerda
		duracao = 0.56, impacto = { 0.1, 0.23 }, encadeia = 0.29, solta = 0.36, dano = 8,
		avanco = { 0.05, 0.24, 15 }, abertura = 110, parada = 0.045, proximo = "Leve2",
	},
	Leve2 = { -- volta com as costas da lâmina, da esquerda para a direita
		duracao = 0.56, impacto = { 0.1, 0.23 }, encadeia = 0.29, solta = 0.36, dano = 8,
		avanco = { 0.05, 0.24, 14 }, abertura = 110, parada = 0.045, proximo = "Leve3",
	},
	Leve3 = { -- estocada
		duracao = 0.6, impacto = { 0.14, 0.27 }, encadeia = 0.33, solta = 0.4, dano = 10,
		avanco = { 0.1, 0.28, 24 }, abertura = 70, parada = 0.05, proximo = "Leve4",
	},
	Leve4 = { -- giro completo
		duracao = 0.74, impacto = { 0.14, 0.42 }, encadeia = 0.46, solta = 0.52, dano = 11,
		avanco = { 0.08, 0.38, 13 }, abertura = 180, parada = 0.05, proximo = "Leve5",
		giro = { 0.08, 0.42 },
	},
	Leve5 = { -- salto curto com as duas mãos, de cima para baixo
		duracao = 1, impacto = { 0.36, 0.52 }, encadeia = 0.68, solta = 0.74, dano = 18,
		avanco = { 0.16, 0.46, 15 }, abertura = 90, parada = 0.09, proximo = "Leve1",
	},
	-- Clique esquerdo correndo: aproveita a espada que já vem atrás do corpo
	Corrida = {
		duracao = 0.76, impacto = { 0.1, 0.29 }, encadeia = 0.38, solta = 0.5, dano = 14,
		avanco = { 0, 0.44, 27 }, abertura = 120, parada = 0.06, proximo = "Leve2",
	},
	-- Clique direito
	Pesado = { -- torce o corpo inteiro e varre com as duas mãos
		duracao = 1.1, impacto = { 0.43, 0.62 }, encadeia = 0.78, solta = 0.84, dano = 26,
		avanco = { 0.38, 0.6, 24 }, abertura = 120, parada = 0.11, proximo = "Leve1", pesado = true,
	},
	PesadoCorrida = { -- salto longo, desce com o peso todo
		duracao = 1.1, impacto = { 0.44, 0.6 }, encadeia = 0.8, solta = 0.86, dano = 30,
		avanco = { 0, 0.54, 25 }, abertura = 90, parada = 0.12, proximo = "Leve1", pesado = true,
	},
	-- Não é ataque: quem teve a defesa quebrada cambaleia sem poder agir
	Quebrada = {
		duracao = 1, impacto = { 9, 9 }, encadeia = 9, solta = 9, dano = 0,
		avanco = { 0, 0.3, -11 }, abertura = 0, parada = 0,
	},
}

return Golpes
