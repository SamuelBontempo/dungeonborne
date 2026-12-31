--!strict
-- Golpes: números de cada ataque, com a espada ou com os punhos, em segundos e studs. O cliente usa para animar e
-- mover, o servidor para conferir e dar o dano. As poses ficam em PosesGolpe, PosesPunhos,
-- PosesEscudo, PosesArco e PosesFoice (cliente).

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
	embala: number?, -- até este instante essa velocidade continua inteira
	aereo: boolean?, -- só sai no ar. A "carga" dele não é o botão: é a espera pela queda
	queda: number?, -- quantos segundos antes de tocar o chão a espada desce
	alcance: number?, -- studs que o corte e o rastro passam da ponta da lâmina
	recua: boolean?, -- o golpe do passo para trás
	forte: boolean?, -- acerta com o peso de um pesado (câmera e lascas), sem quebrar a defesa
	dePasso: boolean?, -- sai de dentro do passo e mantém a direção dele
	punho: string?, -- golpe desarmado: o antebraço ou a canela que acerta. Só sai sem arma, e os outros só com arma
	fecha: boolean?, -- último do combo: a pausa entre combos vem depois dele
	-- Com o arco na mão (PosesArco), que não tem outros golpes: "arco" = quem acerta é ele, na mão esquerda; com "punho"
	-- também, é a flecha na mão direita ou o pé
	arco: boolean?,
	-- Foice (PosesFoice): também um jeito de lutar próprio, com os nomes dos cliques da espada
	comFoice: string?, -- com a foice na mão, este golpe vira aquele
	foice: boolean?, -- só sai com ela
	puxa: number?, -- studs/s com que quem levou é puxado para perto de quem bateu
	reservado: boolean?, -- pronto, mas nenhum comando usa ainda
	-- Espada e escudo (PosesEscudo): outro jeito de lutar, com os seus próprios golpes
	comEscudo: string?, -- com um escudo no braço, este golpe vira aquele
	escudo: boolean?, -- só sai com um escudo
	bate: boolean?, -- quem acerta é o escudo, não a lâmina
	semArma: boolean?, -- só sai com o escudo e mais nada
	borda: number?, -- a borda do escudo que risca o ar: 1 = a de cima, -1 = a de baixo
	repele: number?, -- studs/s com que quem levou é jogado para longe
	guarda: number?, -- até este instante o golpe ainda bloqueia
}

local Golpes: { [string]: Golpe } = {
	-- Combo do clique esquerdo: quatro cortes de uma mão ligados num só desenho, um passo por golpe. Os dois
	-- primeiros são rápidos, o terceiro abre para cima e o último desce com o peso do corpo
	Leve1 = { -- diagonal, de cima da direita para baixo da esquerda
		duracao = 0.62, impacto = { 0.12, 0.26 }, encadeia = 0.33, solta = 0.41, dano = 7, vigor = 5,
		avanco = { 0.06, 0.27, 13 }, abertura = 110, parada = 0.05, tranco = 0.55, proximo = "Leve2",
		comEscudo = "Escudo1", comFoice = "Foice1",
	},
	Leve2 = { -- a diagonal de volta, de cima da esquerda para baixo da direita
		duracao = 0.66, impacto = { 0.16, 0.3 }, encadeia = 0.38, solta = 0.45, dano = 7, vigor = 5,
		avanco = { 0.08, 0.3, 12 }, abertura = 110, parada = 0.05, tranco = 0.52, proximo = "Leve3",
		comEscudo = "Escudo2", comFoice = "Foice2",
	},
	Leve3 = { -- na horizontal, da direita para a esquerda, passada mais longa
		duracao = 0.7, impacto = { 0.15, 0.3 }, encadeia = 0.4, solta = 0.48, dano = 8.5, vigor = 6,
		avanco = { 0.08, 0.32, 15 }, abertura = 110, parada = 0.06, tranco = 0.65, proximo = "Leve4",
		comEscudo = "Escudo3", comFoice = "Foice3",
	},
	Leve4 = { -- fecha: a lâmina sobe da esquerda e desce reta
		duracao = 0.94, impacto = { 0.29, 0.44 }, encadeia = 0.62, solta = 0.69, dano = 13.5, vigor = 8,
		avanco = { 0.2, 0.43, 18 }, abertura = 90, parada = 0.085, tranco = 0.6, proximo = "Leve1", fecha = true,
		comEscudo = "Escudo4", comFoice = "Foice4",
	},
	-- Clique esquerdo no ar: a espada sobe junto com o corpo, espera a queda e desce com ele. O preço é a
	-- recuperação longa no chão, para o pulo não virar o único jeito de atacar
	Aereo = {
		duracao = 1.02, impacto = { 0.18, 0.35 }, encadeia = 0.62, solta = 0.72, dano = 15, vigor = 13,
		avanco = { 0, 0.4, 13 }, embala = 0.24, freio = 0.26, abertura = 100, parada = 0.085, tranco = 0.62,
		proximo = "Leve2", aereo = true, carga = { 0.15, 1, 1.5 }, queda = 0.13,
		comFoice = "FoiceAereo",
	},
	-- Clique esquerdo durante o passo (Q)
	Estocada = { -- passo para a frente: aproveita o embalo e fura
		duracao = 0.74, impacto = { 0.13, 0.3 }, encadeia = 0.42, solta = 0.5, dano = 12, vigor = 7,
		avanco = { 0, 0.32, 27 }, abertura = 70, parada = 0.07, tranco = 0.5, proximo = "Leve2", dePasso = true,
		comFoice = "FoiceEstocada",
	},
	Recuo = { -- passo para trás: corta enquanto o corpo desliza para longe, num movimento só
		duracao = 0.66, impacto = { 0.07, 0.22 }, encadeia = 0.34, solta = 0.42, dano = 7.5, vigor = 6,
		avanco = { 0, 0.4, 9 }, freio = 0.05, alcance = 2.3,
		abertura = 110, parada = 0.03, tranco = 0.4, proximo = "Leve2", dePasso = true, recua = true,
		comFoice = "FoiceRecuo",
	},
	-- Clique esquerdo correndo: aproveita a espada que já vem atrás do corpo
	Corrida = {
		duracao = 0.76, impacto = { 0.1, 0.29 }, encadeia = 0.38, solta = 0.5, dano = 12, vigor = 8,
		avanco = { 0, 0.44, 27 }, abertura = 120, parada = 0.06, tranco = 0.55, proximo = "Leve2",
		comEscudo = "EscudoCorrida", comFoice = "FoiceCorrida",
	},
	-- Clique direito
	Pesado = { -- torce o corpo inteiro e varre
		duracao = 1.1, impacto = { 0.43, 0.62 }, encadeia = 0.78, solta = 0.84, dano = 22, vigor = 14,
		avanco = { 0.38, 0.6, 24 }, abertura = 120, parada = 0.11, tranco = 0.8, proximo = "Leve1", pesado = true,
		carga = { 0.3, 0.9, 1.7 }, cargaDano = 1.8, aviso = 0.32, comEscudo = "EscudoPesado", comFoice = "FoicePesado",
	},
	PesadoCorrida = { -- passada longa, a espada desce por cima do ombro
		duracao = 1, impacto = { 0.39, 0.54 }, encadeia = 0.72, solta = 0.78, dano = 25.5, vigor = 15,
		avanco = { 0, 0.5, 25 }, abertura = 90, parada = 0.12, tranco = 0.8, proximo = "Leve1", pesado = true,
		carga = { 0.24, 0.9, 1.7 }, cargaDano = 1.8, aviso = 0.26, comEscudo = "Trombada", comFoice = "FoiceMoinho",
	},
	-- Espada e escudo: a lâmina trabalha por trás do escudo, em estocadas e cortes curtos, e ele também bate. Menos
	-- dano que a espada sozinha, em troca da defesa. Nos cliques os nomes continuam os da espada: quem troca é o "comEscudo"
	Escudo1 = { -- estocada por cima da borda do escudo
		duracao = 0.6, impacto = { 0.12, 0.25 }, encadeia = 0.33, solta = 0.41, dano = 7, vigor = 5,
		avanco = { 0.05, 0.25, 13 }, abertura = 85, parada = 0.05, tranco = 0.56, proximo = "Leve2", escudo = true,
	},
	Escudo2 = { -- diagonal, de cima do escudo para baixo da direita
		duracao = 0.66, impacto = { 0.15, 0.3 }, encadeia = 0.38, solta = 0.45, dano = 7, vigor = 5,
		avanco = { 0.08, 0.3, 12 }, abertura = 110, parada = 0.05, tranco = 0.52, proximo = "Leve3", escudo = true,
	},
	Escudo3 = { -- pancada com o escudo, que abre espaço para a última
		duracao = 0.64, impacto = { 0.13, 0.27 }, encadeia = 0.37, solta = 0.46, dano = 7, vigor = 5,
		avanco = { 0.05, 0.26, 17 }, abertura = 85, parada = 0.07, tranco = 0.74, proximo = "Leve4", escudo = true, bate = true,
	},
	Escudo4 = { -- fecha: diagonal grande, do ombro direito para baixo
		duracao = 0.94, impacto = { 0.28, 0.43 }, encadeia = 0.62, solta = 0.69, dano = 13.5, vigor = 8,
		avanco = { 0.2, 0.43, 21 }, abertura = 80, parada = 0.085, tranco = 0.6, proximo = "Leve1", fecha = true, escudo = true,
	},
	EscudoPesado = { -- a espada sobe por trás do escudo e desce por cima dele
		duracao = 1.1, impacto = { 0.43, 0.6 }, encadeia = 0.78, solta = 0.84, dano = 22, vigor = 14,
		avanco = { 0.37, 0.58, 23 }, abertura = 95, parada = 0.11, tranco = 0.8, proximo = "Leve1", pesado = true,
		carga = { 0.3, 0.9, 1.7 }, cargaDano = 1.8, aviso = 0.32, escudo = true,
	},
	EscudoCorrida = { -- da investida, a espada que já vem armada na cintura fura reto
		duracao = 0.76, impacto = { 0.1, 0.28 }, encadeia = 0.4, solta = 0.5, dano = 12, vigor = 8,
		avanco = { 0, 0.42, 28 }, abertura = 80, parada = 0.07, tranco = 0.55, proximo = "Leve2", escudo = true,
	},
	Trombada = { -- pesado da investida: joga o corpo inteiro atrás do escudo
		duracao = 0.96, impacto = { 0.13, 0.38 }, encadeia = 0.68, solta = 0.74, dano = 17, vigor = 14,
		avanco = { 0, 0.44, 30 }, abertura = 85, parada = 0.12, tranco = 0.8, proximo = "Leve1", pesado = true,
		escudo = true, bate = true, repele = 18,
	},
	-- Pesado com a defesa erguida: contra-golpe. Continua segurando golpes até o escudo sair, tira pouco dano e joga
	-- o atacante para longe. Vale também com os punhos
	Contragolpe = {
		duracao = 0.8, impacto = { 0.14, 0.31 }, encadeia = 0.54, solta = 0.6, dano = 8.5, vigor = 10,
		avanco = { 0.06, 0.27, 17 }, abertura = 90, parada = 0.1, tranco = 0.75, proximo = "Leve1",
		escudo = true, bate = true, repele = 30, guarda = 0.22,
	},
	-- Desarmado (PosesPunhos): mais rápido e mais barato que a espada, com menos dano. O braço é curto, então quem
	-- cobre a distância é o corpo: o avanço é maior que o da espada
	Soco1 = { -- jab de esquerda
		duracao = 0.48, impacto = { 0.07, 0.2 }, encadeia = 0.24, solta = 0.31, dano = 4.5, vigor = 4,
		avanco = { 0.02, 0.21, 21 }, abertura = 80, parada = 0.035, tranco = 0.42, proximo = "Soco2", punho = "Left Forearm",
		comEscudo = "So1",
	},
	Soco2 = { -- direto de direita
		duracao = 0.54, impacto = { 0.1, 0.24 }, encadeia = 0.29, solta = 0.37, dano = 5, vigor = 4,
		avanco = { 0.04, 0.25, 21 }, abertura = 80, parada = 0.045, tranco = 0.42, proximo = "Soco3", punho = "Right Forearm",
		comEscudo = "So2",
	},
	Soco3 = { -- gancho de esquerda
		duracao = 0.6, impacto = { 0.13, 0.28 }, encadeia = 0.35, solta = 0.42, dano = 6, vigor = 4,
		avanco = { 0.06, 0.29, 21 }, abertura = 100, parada = 0.05, tranco = 0.55, proximo = "Soco4", punho = "Left Forearm",
		comEscudo = "So3",
	},
	Soco4 = { -- de baixo para cima, com o corpo todo
		duracao = 0.84, impacto = { 0.25, 0.41 }, encadeia = 0.58, solta = 0.63, dano = 9.5, vigor = 6,
		avanco = { 0.15, 0.41, 23 }, abertura = 80, parada = 0.08, tranco = 0.5, proximo = "Soco1", punho = "Right Forearm",
		fecha = true, comEscudo = "So4",
	},
	SocoPesado = { -- clique direito
		duracao = 1.04, impacto = { 0.42, 0.6 }, encadeia = 0.74, solta = 0.8, dano = 16, vigor = 12,
		avanco = { 0.34, 0.59, 28 }, abertura = 80, parada = 0.11, tranco = 0.75, proximo = "Soco1", punho = "Right Forearm",
		pesado = true, carga = { 0.3, 0.9, 1.7 }, cargaDano = 1.8, aviso = 0.32, comEscudo = "SoPesado",
	},
	-- Arco nas mãos sem mirar (PosesArco): uma saída para a luta apertada, e só. Metade do dano da espada, para nunca
	-- valer mais que atirar (pedido do Samuel). O último não machuca muito: abre distância para a próxima flecha
	Arco1 = { -- o braço do arco varre da direita para a esquerda
		duracao = 0.58, impacto = { 0.12, 0.26 }, encadeia = 0.32, solta = 0.4, dano = 3.5, vigor = 5,
		avanco = { 0.04, 0.25, 14 }, abertura = 100, parada = 0.04, tranco = 0.42, proximo = "Arco2", arco = true,
	},
	Arco2 = { -- e volta, de cima para baixo
		duracao = 0.62, impacto = { 0.14, 0.28 }, encadeia = 0.36, solta = 0.44, dano = 3.5, vigor = 5,
		avanco = { 0.06, 0.28, 14 }, abertura = 100, parada = 0.045, tranco = 0.42, proximo = "Arco3", arco = true,
	},
	Arco3 = { -- crava a flecha que estava na mão, como um punhal
		duracao = 0.62, impacto = { 0.15, 0.28 }, encadeia = 0.38, solta = 0.45, dano = 4, vigor = 6,
		avanco = { 0.06, 0.28, 19 }, abertura = 75, parada = 0.06, tranco = 0.62, proximo = "Arco4", arco = true,
		punho = "Right Forearm",
	},
	Arco4 = { -- fecha: a sola no peito, e quem levou sai de perto
		duracao = 0.8, impacto = { 0.2, 0.34 }, encadeia = 0.52, solta = 0.56, dano = 5, vigor = 8,
		avanco = { 0.1, 0.32, 17 }, abertura = 70, parada = 0.08, tranco = 0.55, proximo = "Arco1", arco = true, fecha = true,
		punho = "Right Shin", repele = 26,
	},
	-- Foice, de duas mãos (PosesFoice): lenta, comprida e larga. Cada golpe é uma volta que alimenta a seguinte, e o arco
	-- pega quem estiver em volta. O preço é a preparação: quem entra antes de a lâmina sair interrompe tudo
	Foice1 = { -- do ombro esquerdo, desce abrindo para a direita
		duracao = 0.84, impacto = { 0.17, 0.35 }, encadeia = 0.45, solta = 0.56, dano = 8.5, vigor = 7,
		avanco = { 0.08, 0.34, 11 }, abertura = 125, parada = 0.055, tranco = 0.7, proximo = "Leve2", foice = true,
	},
	Foice2 = { -- o cabo gira nas mãos e a lâmina volta subindo, da direita para a esquerda
		duracao = 0.88, impacto = { 0.2, 0.37 }, encadeia = 0.45, solta = 0.58, dano = 8.5, vigor = 7,
		avanco = { 0.1, 0.37, 11 }, abertura = 125, parada = 0.055, tranco = 0.75, proximo = "Leve3", foice = true,
	},
	Foice3 = { -- a colheita: o corpo segue a lâmina numa volta inteira
		duracao = 1, impacto = { 0.2, 0.56 }, encadeia = 0.64, solta = 0.74, dano = 10.5, vigor = 9,
		avanco = { 0.12, 0.54, 12 }, abertura = 180, parada = 0.05, tranco = 0.95, proximo = "Leve4", foice = true,
		giro = { 0.1, 0.56 },
	},
	Foice4 = { -- fecha: crava por trás do alvo e puxa
		duracao = 1.16, impacto = { 0.33, 0.47 }, encadeia = 0.78, solta = 0.86, dano = 16, vigor = 11,
		avanco = { 0.22, 0.45, 13 }, abertura = 80, parada = 0.1, tranco = 0.7, proximo = "Leve1", foice = true, fecha = true,
		puxa = 24, forte = true,
	},
	FoiceAereo = { -- as duas mãos no alto, e a lâmina crava na frente com a queda
		duracao = 1.12, impacto = { 0.18, 0.36 }, encadeia = 0.7, solta = 0.8, dano = 17, vigor = 15,
		avanco = { 0, 0.4, 13 }, embala = 0.24, freio = 0.26, abertura = 95, parada = 0.095, tranco = 0.75,
		proximo = "Leve2", foice = true, aereo = true, carga = { 0.15, 1, 1.5 }, queda = 0.13,
	},
	FoiceEstocada = { -- saindo do passo para a frente: a cabeça da foice vai reta e a lâmina volta rasgando
		duracao = 0.84, impacto = { 0.13, 0.36 }, encadeia = 0.5, solta = 0.58, dano = 12, vigor = 9,
		avanco = { 0, 0.3, 24 }, abertura = 75, parada = 0.07, tranco = 0.65, proximo = "Leve2", foice = true, dePasso = true,
	},
	FoiceRecuo = { -- saindo do passo para trás: ceifa o espaço que o corpo deixa
		duracao = 0.76, impacto = { 0.08, 0.26 }, encadeia = 0.42, solta = 0.5, dano = 8.5, vigor = 8,
		avanco = { 0, 0.4, 9 }, freio = 0.05, alcance = 1.6,
		abertura = 120, parada = 0.03, tranco = 0.45, proximo = "Leve2", foice = true, dePasso = true, recua = true,
	},
	FoiceCorrida = { -- a lâmina que vinha arrastada atrás passa rente ao chão
		duracao = 0.9, impacto = { 0.13, 0.34 }, encadeia = 0.48, solta = 0.6, dano = 13, vigor = 10,
		avanco = { 0, 0.46, 25 }, abertura = 130, parada = 0.065, tranco = 0.7, proximo = "Leve1", foice = true,
	},
	FoicePesado = { -- a ceifa: torce tudo para trás e varre a frente inteira
		duracao = 1.28, impacto = { 0.5, 0.72 }, encadeia = 0.94, solta = 1, dano = 25, vigor = 17,
		avanco = { 0.42, 0.7, 20 }, abertura = 145, parada = 0.12, tranco = 0.9, proximo = "Leve1", foice = true, pesado = true,
		carga = { 0.32, 1, 1.8 }, cargaDano = 1.8, aviso = 0.34,
	},
	FoiceMoinho = { -- pesado da investida: gira com a foice toda aberta enquanto o corpo ainda desliza
		duracao = 1.26, impacto = { 0.42, 0.8 }, encadeia = 0.96, solta = 1.02, dano = 25, vigor = 18,
		avanco = { 0, 0.76, 21 }, abertura = 180, parada = 0.09, tranco = 0.9, proximo = "Leve1", foice = true, pesado = true,
		carga = { 0.26, 1, 1.8 }, cargaDano = 1.8, aviso = 0.28, giro = { 0.34, 0.8 },
	},
	-- Só o escudo (PosesEscudo): ele fura e corta com a ponta, bate com a face, e a mão e o pé livres ajudam
	-- (referência do Samuel: Capitão América). Os nomes dos cliques são os dos socos, e quem
	-- troca é o "comEscudo". O dano sai do escudo (Itens). Correndo e pesado = Trombada; bloqueando e pesado = Contragolpe
	So1 = { -- a ponta na garganta: o escudo deita e fura
		duracao = 0.5, impacto = { 0.08, 0.2 }, encadeia = 0.28, solta = 0.34, dano = 6, vigor = 5,
		avanco = { 0.02, 0.21, 22 }, abertura = 85, parada = 0.045, tranco = 0.52, proximo = "Soco2",
		escudo = true, bate = true, semArma = true, borda = -1,
	},
	So2 = { -- direto de direita, com o escudo colado no rosto
		duracao = 0.54, impacto = { 0.1, 0.23 }, encadeia = 0.3, solta = 0.38, dano = 5, vigor = 4,
		avanco = { 0.04, 0.24, 21 }, abertura = 80, parada = 0.05, tranco = 0.56, proximo = "Soco3",
		escudo = true, semArma = true, punho = "Right Forearm",
	},
	So3 = { -- ceifada da esquerda para a direita, a ponta do escudo cortando como lâmina
		duracao = 0.68, impacto = { 0.16, 0.31 }, encadeia = 0.4, solta = 0.48, dano = 8.5, vigor = 5,
		avanco = { 0.08, 0.31, 19 }, abertura = 110, parada = 0.065, tranco = 0.62, proximo = "Soco4",
		escudo = true, bate = true, semArma = true, borda = -1,
	},
	So4 = { -- chute de frente, por trás do escudo
		duracao = 0.68, impacto = { 0.16, 0.3 }, encadeia = 0.4, solta = 0.5, dano = 7, vigor = 5,
		avanco = { 0.06, 0.28, 22 }, abertura = 80, parada = 0.07, tranco = 0.78, proximo = "So5",
		escudo = true, semArma = true, punho = "Right Shin",
	},
	So5 = { -- fecha: o escudo vira machado e desce com as duas mãos
		duracao = 0.98, impacto = { 0.28, 0.43 }, encadeia = 0.64, solta = 0.7, dano = 14.5, vigor = 8,
		avanco = { 0.18, 0.42, 24 }, abertura = 85, parada = 0.1, tranco = 0.65, proximo = "Soco1", fecha = true,
		escudo = true, bate = true, semArma = true, borda = -1, forte = true,
	},
	-- No ar: o escudo sobe nas duas mãos, espera a queda e a ponta desce com o peso do corpo. As regras são as do Aereo
	SoAereo = {
		duracao = 1.02, impacto = { 0.18, 0.35 }, encadeia = 0.62, solta = 0.72, dano = 15, vigor = 13,
		avanco = { 0, 0.4, 14 }, embala = 0.24, freio = 0.26, abertura = 100, parada = 0.1, tranco = 0.66,
		proximo = "Soco2", aereo = true, carga = { 0.15, 1, 1.5 }, queda = 0.13,
		escudo = true, bate = true, semArma = true, borda = -1, forte = true,
	},
	SoEstocada = { -- saindo do passo para a frente: revés com a ponta, o corpo inteiro abrindo
		duracao = 0.74, impacto = { 0.13, 0.3 }, encadeia = 0.42, solta = 0.5, dano = 9.5, vigor = 7,
		avanco = { 0, 0.32, 27 }, abertura = 100, parada = 0.07, tranco = 0.55, proximo = "Soco3", dePasso = true,
		escudo = true, bate = true, semArma = true, borda = -1,
	},
	SoRecuo = { -- saindo do passo para trás: a ponta varre enquanto o corpo desliza para longe
		duracao = 0.66, impacto = { 0.07, 0.22 }, encadeia = 0.34, solta = 0.42, dano = 7, vigor = 6,
		avanco = { 0, 0.4, 9 }, freio = 0.05, alcance = 2,
		abertura = 110, parada = 0.03, tranco = 0.4, proximo = "Soco2", dePasso = true, recua = true,
		escudo = true, bate = true, semArma = true, borda = -1,
	},
	SoPesado = { -- o corpo inteiro atrás do escudo
		duracao = 1.1, impacto = { 0.43, 0.6 }, encadeia = 0.78, solta = 0.84, dano = 22, vigor = 14,
		avanco = { 0.36, 0.58, 27 }, abertura = 85, parada = 0.12, tranco = 0.8, proximo = "Soco1", pesado = true,
		carga = { 0.3, 0.9, 1.7 }, cargaDano = 1.8, aviso = 0.32, escudo = true, bate = true, semArma = true, repele = 14,
	},
	SoCorrida = { -- da investida, uma voadora: a sola na frente, o corpo atrás do escudo
		duracao = 0.8, impacto = { 0.12, 0.31 }, encadeia = 0.46, solta = 0.55, dano = 11, vigor = 8,
		avanco = { 0, 0.42, 29 }, abertura = 80, parada = 0.085, tranco = 0.66, proximo = "Soco2",
		escudo = true, semArma = true, punho = "Right Shin", forte = true,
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
