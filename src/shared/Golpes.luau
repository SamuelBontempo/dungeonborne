--!strict
-- Golpes: números de cada ataque, com a espada ou com os punhos, em segundos e studs. O cliente usa para animar e
-- mover, o servidor para conferir e dar o dano. As poses ficam em PosesGolpe e PosesPunhos (cliente).

export type Golpe = {
	duracao: number,
	impacto: { number }, -- começo e fim do trecho em que a lâmina acerta
	encadeia: number, -- daqui em diante o próximo golpe já pode entrar
	solta: number, -- daqui em diante andar ou bloquear interrompe o resto
	dano: number,
	vigor: number, -- SP que o golpe gasta
	avanco: { number }, -- começo, fim e velocidade do impulso, na direção em que o jogador anda
	abertura: number, -- graus para cada lado da frente em que o servidor aceita o acerto
	parada: number, -- quanto a cena congela ao acertar
	-- segundos em que quem levou o golpe fica sem atacar. Nos do combo cobre o próximo golpe até ele encostar
	tranco: number?,
	proximo: string?, -- golpe seguinte do combo
	pesado: boolean?, -- quebra a defesa
	-- segurando o botão: instante em que o golpe espera, segundos até a carga máxima e até sair sozinho
	carga: { number }?,
	cargaDano: number?, -- vezes o dano com a carga máxima
	aviso: number?, -- instante da piscada vermelha, um pouco depois de "carga"
	giro: { number }?, -- começo e fim da volta completa do corpo
	freio: number?, -- segundos em que a velocidade que o corpo já trazia se gasta (padrão 0.2)
	alcance: number?, -- studs que o corte e o rastro passam da ponta da lâmina
	dePasso: boolean?, -- sai de dentro do passo e mantém a direção dele
	punho: string?, -- golpe desarmado: o braço que acerta. Só sai sem arma, e os outros só com arma
	fecha: boolean?, -- último do combo: a pausa entre combos vem depois dele
	reservado: boolean?, -- pronto, mas nenhum comando usa ainda
}

local Golpes: { [string]: Golpe } = {
	-- Combo do clique esquerdo: cortes de uma mão, um passo por golpe, pés sempre no chão
	Leve1 = { -- diagonal, de cima da direita para baixo da esquerda
		duracao = 0.62, impacto = { 0.13, 0.27 }, encadeia = 0.34, solta = 0.42, dano = 8, vigor = 12,
		avanco = { 0.07, 0.28, 13 }, abertura = 110, parada = 0.05, tranco = 0.5, proximo = "Leve2",
	},
	Leve2 = { -- volta na horizontal, da esquerda para a direita
		duracao = 0.62, impacto = { 0.13, 0.27 }, encadeia = 0.34, solta = 0.42, dano = 8, vigor = 12,
		avanco = { 0.07, 0.28, 12 }, abertura = 110, parada = 0.05, tranco = 0.5, proximo = "Leve3",
	},
	Leve3 = { -- na altura da cintura, da direita para a esquerda
		duracao = 0.64, impacto = { 0.14, 0.28 }, encadeia = 0.36, solta = 0.44, dano = 9, vigor = 13,
		avanco = { 0.08, 0.3, 13 }, abertura = 110, parada = 0.05, tranco = 0.5, proximo = "Leve4",
	},
	Leve4 = { -- sobe da esquerda, de baixo para cima
		duracao = 0.64, impacto = { 0.14, 0.28 }, encadeia = 0.37, solta = 0.45, dano = 9, vigor = 13,
		avanco = { 0.08, 0.3, 12 }, abertura = 110, parada = 0.05, tranco = 0.65, proximo = "Leve5",
	},
	Leve5 = { -- fecha de cima para baixo, com o peso do corpo
		duracao = 0.92, impacto = { 0.32, 0.47 }, encadeia = 0.64, solta = 0.7, dano = 14, vigor = 19,
		avanco = { 0.24, 0.46, 17 }, abertura = 90, parada = 0.08, tranco = 0.6, proximo = "Leve1",
	},
	-- Clique esquerdo durante o passo (Q)
	Estocada = { -- passo para a frente: aproveita o embalo e fura
		duracao = 0.74, impacto = { 0.13, 0.3 }, encadeia = 0.42, solta = 0.5, dano = 14, vigor = 16,
		avanco = { 0, 0.32, 27 }, abertura = 70, parada = 0.07, tranco = 0.5, proximo = "Leve2", dePasso = true,
	},
	Recuo = { -- passo para trás: corta enquanto o corpo desliza para longe, num movimento só
		duracao = 0.66, impacto = { 0.07, 0.22 }, encadeia = 0.34, solta = 0.42, dano = 9, vigor = 13,
		avanco = { 0, 0.4, 9 }, freio = 0.05, alcance = 2.3,
		abertura = 110, parada = 0.03, tranco = 0.4, proximo = "Leve2", dePasso = true,
	},
	-- Clique esquerdo correndo: aproveita a espada que já vem atrás do corpo
	Corrida = {
		duracao = 0.76, impacto = { 0.1, 0.29 }, encadeia = 0.38, solta = 0.5, dano = 14, vigor = 18,
		avanco = { 0, 0.44, 27 }, abertura = 120, parada = 0.06, tranco = 0.55, proximo = "Leve2",
	},
	-- Clique direito
	Pesado = { -- torce o corpo inteiro e varre
		duracao = 1.1, impacto = { 0.43, 0.62 }, encadeia = 0.78, solta = 0.84, dano = 26, vigor = 30,
		avanco = { 0.38, 0.6, 24 }, abertura = 120, parada = 0.11, tranco = 0.8, proximo = "Leve1", pesado = true,
		carga = { 0.3, 0.9, 1.7 }, cargaDano = 1.8, aviso = 0.32,
	},
	PesadoCorrida = { -- passada longa, a espada desce por cima do ombro
		duracao = 1, impacto = { 0.39, 0.54 }, encadeia = 0.72, solta = 0.78, dano = 30, vigor = 33,
		avanco = { 0, 0.5, 25 }, abertura = 90, parada = 0.12, tranco = 0.8, proximo = "Leve1", pesado = true,
		carga = { 0.24, 0.9, 1.7 }, cargaDano = 1.8, aviso = 0.26,
	},
	-- Desarmado (PosesPunhos): mais rápido e mais barato que a espada, com menos dano e alcance
	Soco1 = { -- jab de esquerda
		duracao = 0.48, impacto = { 0.07, 0.2 }, encadeia = 0.24, solta = 0.31, dano = 5, vigor = 8,
		avanco = { 0.03, 0.2, 12 }, abertura = 80, parada = 0.035, tranco = 0.42, proximo = "Soco2", punho = "Left Arm",
	},
	Soco2 = { -- direto de direita
		duracao = 0.54, impacto = { 0.1, 0.24 }, encadeia = 0.29, solta = 0.37, dano = 6, vigor = 9,
		avanco = { 0.05, 0.22, 13 }, abertura = 80, parada = 0.045, tranco = 0.42, proximo = "Soco3", punho = "Right Arm",
	},
	Soco3 = { -- gancho de esquerda
		duracao = 0.6, impacto = { 0.13, 0.28 }, encadeia = 0.35, solta = 0.42, dano = 7, vigor = 10,
		avanco = { 0.07, 0.26, 12 }, abertura = 100, parada = 0.05, tranco = 0.55, proximo = "Soco4", punho = "Left Arm",
	},
	Soco4 = { -- de baixo para cima, com o corpo todo
		duracao = 0.84, impacto = { 0.25, 0.41 }, encadeia = 0.58, solta = 0.63, dano = 11, vigor = 15,
		avanco = { 0.18, 0.38, 17 }, abertura = 80, parada = 0.08, tranco = 0.5, proximo = "Soco1", punho = "Right Arm",
		fecha = true,
	},
	SocoPesado = { -- clique direito
		duracao = 1.04, impacto = { 0.42, 0.6 }, encadeia = 0.74, solta = 0.8, dano = 19, vigor = 25,
		avanco = { 0.36, 0.57, 24 }, abertura = 80, parada = 0.11, tranco = 0.75, proximo = "Soco1", punho = "Right Arm",
		pesado = true, carga = { 0.3, 0.9, 1.7 }, cargaDano = 1.8, aviso = 0.32,
	},
	-- Guardado para virar habilidade, a pedido do Samuel: volta completa com a espada aberta
	Giro = {
		duracao = 0.74, impacto = { 0.14, 0.42 }, encadeia = 0.46, solta = 0.52, dano = 11, vigor = 20,
		avanco = { 0.08, 0.38, 13 }, abertura = 180, parada = 0.05,
		giro = { 0.08, 0.42 }, reservado = true,
	},
	-- Não é ataque: quem levou um golpe. Os tempos e a direção mudam a cada vez (Golpe.trancar)
	Tranco = {
		duracao = 0.5, impacto = { 0.5, 0.5 }, encadeia = 0.5, solta = 0.5, dano = 0, vigor = 0,
		avanco = { 0, 0.18, 9 }, abertura = 0, parada = 0,
	},
	-- Não é ataque: quem teve a defesa quebrada cambaleia sem poder agir
	Quebrada = {
		duracao = 1, impacto = { 9, 9 }, encadeia = 9, solta = 9, dano = 0, vigor = 0,
		avanco = { 0, 0.3, -11 }, abertura = 0, parada = 0,
	},
}

return Golpes
