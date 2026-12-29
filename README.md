# Shark Dentist — Roblox (Luau)

Recriação em Roblox do jogo **Shark Dentist** (Alice Games, Steam): horror roguelike onde você é o dentista de um tubarão gigante sedado, acorrentado no teto de uma clínica subterrânea. Trate os dentes sem deixar o paciente acordar.

Tudo em Luau puro, sem assets externos: o mundo (clínica + tubarão + dentes), o HUD e as regras são gerados pelo código.

## Novidades da v3.1
- **Tubarao voxel mais fino**: voxels de 0,6 studs (~5,3 mil pecas), agora cobrindo as nadadeiras peitorais inteiras (grade larga |x| ate 14,4). Mais tons, faixas de sombra, narinas, orbitas escuras ao redor dos olhos, guelras, carne interna da boca visivel na abertura e lingua.
- **Cada objeto com detalhe de verdade** (varios solidos por item):
  - **Luminaria cirurgica articulada** com chapa e parafusos no teto, 2 bracos com juntas, carcaca em camadas, refletor, 8 poderes de luz com bulbo, lente, alca esteril, botao lateral e cabo.
  - **Monitor cardiaco CRT** com gabinete traseiro e grade de ventilacao, moldura em 4 barras + cantos, tela com vidro, painel de 5 knobs + 3 botoes + LED, pedestal com colar, estrela de 5 pes e rodinhas, cabos soltos.
  - **Carrinho de instrumentos** inox com 3 bandejas, bordas, 2 gavetas com puxadores, 4 rodizios (chapa, garfo, roda, cubo), barra de empurrar, cuba rim, bisturi, tesoura com argolas, seringa, frascos com rotulo/tampa e caixas.
  - **Suporte de soro** com base estrela, rodinhas, haste telescopica com clamp, ganchos, bolsa translucida com liquido/rotulo/cruz, camara de gotejamento, roller clamp e equipo em curva.
  - **Correntes** com chapa de teto, 4 parafusos, olhal, elos alternados e gancho em duas pecas; coleiras com anel e parafusos.
  - **Plataforma** com base, coluna, aro, tampo DiamondPlate, 24 parafusos, faixa de alerta e guarda-corpo com postes e travessas.
  - **Sala**: vigas I no teto, eletrocalha com 3 feixes de cabos e suportes, dutos com abracadeiras, juntas de parede, rodapes, paineis enferrujados, porta de aco com roda valvula e faixas, armario, relogio, extintor, 2 cilindros de O2 com valvula/manometro/cinta, caixas, tambor, bau infectante e papeis.
- **Ferramentas 3D mais ricas** na mao e nos icones da hotbar: seringa com graduacao/embolo/agulha; espelho com cabo recartilhado e aro/vidro/brilho; broca com corpo segmentado, mangueira, gatilho, LEDs e ponta; alicate com empunhaduras, molas e pontas serrilhadas; serra com motor, caixa de engrenagem, guarda com rebites, bico de irrigacao e disco com 16 dentes.
- **Ja da v3**: boca viva (mandibula respira, abre com estresse, treme nas crises, morde ao morrer), luva cirurgica segurando a ferramenta, HUD clinico com fontes SourceSans/Code, estalo nos dentes e icones 3D girando.

## Arquivos

| Arquivo | Onde vai | O que é |
|---|---|---|
| `Installer.lua` | Command Bar do Roblox Studio | instala tudo de uma vez (server + client) |
| `SharkServer.lua` | `ServerScriptService/SharkServer` | mundo, tubarão, dentes, vitais, ferramentas, eventos, upgrades |
| `SharkClient.lua` | `StarterPlayer/StarterPlayerScripts/SharkClient` | HUD, mira, raycast dos dentes, telas de morte/melhoria, input PC e mobile |

## Jeito mais rápido — abrir o place pronto (.rbxlx)
1. Baixe `SharkDentist.rbxlx` (release v3.1).
2. Abra o **Roblox Studio** → **File → Open from File...** → escolha `SharkDentist.rbxlx`.
3. Aperte **F5 (Play)**. O mundo inteiro (clínica, tubarão, HUD) é montado na hora pelo `SharkServer`/`SharkClient` que já vêm dentro do place.
4. Para jogar no celular: **File → Publish to Roblox** (cria o jogo na sua conta) e abra pelo app do Roblox.

O `.rbxlx` contém os mesmos scripts (`SharkServer` em ServerScriptService e `SharkClient` em StarterPlayerScripts); o resto do cenário é construído em tempo de execução.

## Instalação manual (1 minuto)

### Opção A — instalador (recomendado)
1. Abra o **Roblox Studio** e crie um place novo (Baseplate ou Empty Baseplate).
2. Menu **View → Command Bar**.
3. Abra `Installer.lua`, copie **tudo** e cole no Command Bar. Aperte **Enter**.
4. Deve aparecer no console: `[Shark Dentist] instalado com sucesso...`
5. Aperte **F5 (Play)**.

### Opção B — manual
1. Crie um `Script` em `ServerScriptService` chamado `SharkServer` e cole `SharkServer.lua`.
2. Crie um `LocalScript` em `StarterPlayer → StarterPlayerScripts` chamado `SharkClient` e cole `SharkClient.lua`.
3. Play.

> Funciona no PC e em celular (controles na tela). No PC o mouse mira em primeira pessoa.

## Como jogar

Você fica na plataforma em frente à boca do tubarão, em primeira pessoa.

- **Mire** com o mouse (ou arraste na tela) e passe o crosshair nos dentes.
- **1–5** trocam a ferramenta (ou toque nos botões da hotbar):
  1. **Seringa** — clique sem dente abscessado para aplicar dose de anestesia (+24%); segure num **abscesso** para drenar. Custo: 1 seringa por dose.
  2. **Espelho** — segure num dente marcado `???` para revelar o problema oculto.
  3. **Broca** — trata **Cárie** (gasta carga).
  4. **Alicate** — trata **Dente fraturado**.
  5. **Serra** — trata **Tártaro** (gasta carga, mais barulho/dor).
- **Segure o clique** (PC) ou o botão **TRATAR** (mobile) sobre o dente certo até a barra encher. A barra aparece abaixo do crosshair.
- **Ferramenta errada** dá pico de estresse na hora.
- **E** (ou segure o botão **O2**) bombeia oxigênio.

### Vitais (canto superior esquerdo)
- **Estresse** — sobe ao tratar sem anestesia suficiente, com dor, ferramenta errada, escuridão, oxigênio baixo e decisões ruins. Chegou a 100% → o tubarão acorda e te devora.
- **Anestesia** — cai sozinha com o tempo. Acima de 60% a dor do tratamento cai bastante; abaixo de 35% a dor triplica. Acima de 82% começa a derrubar o oxigênio (overdose acima de 90%).
- **Oxigênio** — cai sozinho, mais rápido com anestesia alta/estresse alto; abaixo de 70% o estresse passa a subir sozinho.
- **Pulso** — reage ao estresse; o monitor pisca mais rápido conforme acelera.

### Eventos aleatórios
- **Pico de dor** — o tubarão se debate, estresse sobe e o tratamento em andamento é interrompido.
- **Ferramenta travada** — broca ou serra inutilizável por 4,5 s.
- **Queda de energia** — luzes apagam por 3,5 s; tratar no escuro aumenta o estresse.
- **Parada respiratória** — oxigênio despenca 15%; bombeie O2.
- **Espasmo** — anestesia cai mais rápido e o corpo treme.

### Roguelike
- Ao tratar todos os dentes do paciente: tela de **melhoria** com 3 cartas (mais seringas, bateria, mãos firmes, máscara de O2, ferramentas afiadas, olho clínico, café forte).
- Próximo paciente vem com mais dentes (4 → até 10), mais problemas ocultos, anestesia caindo mais rápido e eventos mais frequentes.
- Morreu: tela de morte com **TENTAR DE NOVO** (zera upgrades, volta ao paciente 1).
- Dentes por paciente: 4 no primeiro (um de cada tipo, sem ocultos), depois 5..10.

## Dicas
- O dente certo fica **verde** no crosshair; errado fica laranja.
- Sempre mantenha a anestesia entre ~45% e 75%: dose antes de tratar e não deixe passar de 82%.
- Use o espelho antes de gastar ferramenta em `???` — tentar a ferramenta errada num oculto revela, mas leva penalidade.
- Deixe o O2 acima de 80% antes de mergulhar num tratamento longo.
- O estresse cai sozinho quando você para de tratar e está com anestesia ≥ 22 e O2 ≥ 78. Às vezes é melhor soltar, bombear O2 e voltar.

## Ajustes rápidos (tudo no `SharkServer.lua`)
- Dificuldade inicial: `s.anesthesia = clamp(42 + ...)`, `s.eventGap = math.max(8.5, 17 - patient)`, `s.nextEventAt`.
- Dano das ferramentas: `TOOL_PAIN`, velocidades: `TOOL_SPEED`, consumo: `TOOL_DRAIN`.
- Quantidade de dentes: `local count = math.min(3 + patient, 10)` em `generateTeeth`.
- Chance de ocultos: `hiddenChance = math.min(0.10 + 0.05 * (patient - 1), 0.45)`.
- Upgrades: tabela `UPGRADES` e os multiplicadores em `tickGame`/`startPatient`.
- Tamanho/posição da câmera: `placePlayer` (`CFrame.lookAt(Vector3.new(0, 5.5, -11.4), Vector3.new(0, 8.4, -3.5))`).

## Notas
- Single-player por servidor (o estado do paciente é compartilhado no servidor; um jogador por servidor é o modo pensado).
- Sem DataStore: progresso é por sessão.
- Sem imagens externas: tudo e gerado por codigo. Sons embutidos do Roblox (ping do monitor, estalo do dente e baque da mordida).
- É uma homenagem de fã feita a partir das descrições públicas do jogo original; o Shark Dentist original é da Alice Games.
