# Shark Dentist — Roblox (Luau)

Recriação em Roblox do jogo **Shark Dentist** (Alice Games, Steam): horror roguelike onde você é o dentista de um tubarão gigante sedado, acorrentado no teto de uma clínica subterrânea. Trate os dentes sem deixar o paciente acordar.

Tudo em Luau puro, sem assets externos: o mundo (clínica + tubarão + dentes), o HUD e as regras são gerados pelo código.

## Novidades da v3
- **Tubarao voxel (pixel 3D)**: o tubarao e um grande modelo 3D formado por milhares de voxels (blocos de 0,8 studs) com silhueta de tubarao branco de verdade: focinho, barbatana dorsal, peitorais, pelvicas, cauda em dois lobos, guelras, barriga clara, boca aberta com gengiva, lingua e dentes. Cada voxel tem variacao de tom (parece pixel art 3D).
- **Boca viva**: mandibula inferior animada abre e fecha respirando, abre mais com estresse, treme nas crises e morde fechando quando voce morre; dentes vibram durante o tratamento, dao um estalo ("pop") ao concluir e as particulas acompanham.
- **Ferramentas com luva cirurgica**: mao de luva azul e manga de avental segurando cada instrumento em primeira pessoa, com luz propria.
- **Icones 3D na hotbar**: cada slot mostra o proprio instrumento em 3D girando devagar (ViewportFrame) em vez de icone chapado.
- **HUD realista**: painel clinico escuro com gradientes, fontes SourceSans/Code, barras finas arredondadas, anel de mira e botoes com contorno.
- **Cenario ajustado**: plataforma, luminaria cirurgica sobre a boca, lampadas, monitor CRT, correntes e tubulacoes em volta do novo tubarao.

## Arquivos

| Arquivo | Onde vai | O que é |
|---|---|---|
| `Installer.lua` | Command Bar do Roblox Studio | instala tudo de uma vez (server + client) |
| `SharkServer.lua` | `ServerScriptService/SharkServer` | mundo, tubarão, dentes, vitais, ferramentas, eventos, upgrades |
| `SharkClient.lua` | `StarterPlayer/StarterPlayerScripts/SharkClient` | HUD, mira, raycast dos dentes, telas de morte/melhoria, input PC e mobile |

## Jeito mais rápido — abrir o place pronto (.rbxlx)
1. Baixe `SharkDentist.rbxlx` (release v3.0).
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
