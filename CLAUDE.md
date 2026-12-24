# Guia para o Claude neste repositório

Repositório de aprendizado de Godot (GDScript). O dono trabalha **pelo iPhone**, em sessões do Claude Code na nuvem: não há desktop, editor do Godot nem Xcode. Tudo é feito editando os arquivos de texto do projeto e usando o Godot em modo headless.

## Projetos

- `brackleys-beginner-tutorial/` — **projeto principal**: o platformer "Knight's Quest" (Godot 4.7, cena inicial `ui/main_menu.tscn`). Organização em pastas por assunto e receitas para nova fase, inimigo ou skin: **`brackleys-beginner-tutorial/ARCHITECTURE.md`** (leia antes de mexer na estrutura).
- `brackeys_platformer_assets/` — assets originais do tutorial.
- `first-script/`, `getting-started/`, `instancing_starter/`, `pong/` — exercícios antigos; não mexer sem pedido.
- `tools/export_web.sh` — exporta o platformer para Web.
- `build/` — saída da exportação (ignorada pelo git).

## Ambiente

O ambiente de nuvem "Godot" roda um script de setup que instala o Godot 4.7.1 em `/opt/godot/godot` (comando `godot` no PATH) e os templates de exportação **Web** (só eles). Se `godot` não existir na sessão, baixe de `https://github.com/godotengine/godot/releases/download/4.7.1-stable/` o `Godot_v4.7.1-stable_linux.x86_64.zip` e extraia `templates/web_*` e `templates/version.txt` do `Godot_v4.7.1-stable_export_templates.tpz` para `~/.local/share/godot/export_templates/4.7.1.stable/`.

## Fluxo de trabalho

1. Editar cenas (`.tscn`), scripts (`.gd`) e `project.godot` direto como texto.
2. Validar: `godot --headless --path brackleys-beginner-tutorial --import` e procurar `ERROR`/`SCRIPT ERROR` na saída. Depois rodar os cenários de teste (ver "Debug e testes automáticos").
3. Exportar: `tools/export_web.sh godot` (gera `build/web/`).
4. Testar no Chromium com Playwright: servir `build/web` com `python3 -m http.server` e abrir com `hasTouch: true`; toques simulados via CDP `Input.dispatchTouchEvent`. Tirar screenshots para conferir layout.
5. Publicar a build num artefato de preview do PR (ver abaixo) para o dono testar no Safari do iPhone.
6. Commit, push na branch de trabalho e PR quando pedido.

### Artefato do jogo

Cada publicação envia, com `publish_files`, os 9 arquivos de `build/web/`: `index.html`, `index.js`, `index.wasm.txt`, `index.pck.txt`, `index.audio.worklet.js`, `index.audio.position.worklet.js`, `index.png`, `index.icon.png`, `index.apple-touch-icon.png`. Os caminhos precisam estar sob `/home/user` (o `publish_files` recusa arquivos em `/tmp`).

- **Principal**: "Knight's Quest" (slug `ff6f10b5-6bc5-4c62-ba04-15727ca8a1fe`) mostra **só a `main`**. Só é atualizado depois de um merge, com uma build exportada da `main` (slug + versão atual de `get_artifact`). Nunca publique a build de uma branch nele.
- **Preview por PR**: todo PR que muda a jogabilidade ganha um artefato próprio, "Knight's Quest - PR N" (crie com `publish_files` sem slug e esse título). Novos pushes no PR atualizam esse mesmo artefato. Anote o link do preview na descrição do PR.

- **Log de crash** (o dono não tem como ler o console do Safari): `CRASH_LOG=1 tools/export_web.sh godot` põe `tools/crash_log.js` na página. Ele liga o log de eventos, guarda as últimas linhas no aparelho e, se o jogo parar ou a página fechar sozinha, mostra-as com um botão "Copiar log" (há também um botão "log" embaixo da tela). Só em previews, nunca no artefato principal.

### Por que a exportação Web é diferente do padrão

- A hospedagem do artefato limita cada arquivo a 32 MiB e só aceita certas extensões (não aceita `.pck` nem `.gz`). O `.wasm` do Godot tem ~39 MB.
- Por isso `tools/export_web.sh` grava o `.wasm` comprimido com gzip e em base64 (`index.wasm.txt`) e o `.pck` em base64 (`index.pck.txt`), e injeta no `index.html` um shim de `fetch` que decodifica os dois no navegador. Não troque para os arquivos `.wasm`/`.pck` crus.
- O preset "Web" em `export_presets.cfg` é **single-threaded** (`variant/thread_support=false`): a hospedagem não envia os cabeçalhos de cross-origin isolation exigidos pela versão com threads.
- O projeto usa o renderer Forward Plus no desktop; na Web o Godot usa Compatibility automaticamente.

### Desempenho na Web

- O primeiro uso de um shader ou de um som trava o jogo por um instante (medido: 100 a 165 ms). O autoload `Warmup` (`autoload/warmup.gd`) usa todos uma vez, escondido atrás do menu: **ao criar um shader, tipo de partícula ou som de efeito novo, acrescente-o lá**.
- `tools/export_web.sh` também altera o `index.js`: o Godot copiava o áudio inteiro a cada play (a música, uns 14 MB, a cada volta), e agora todos usam o mesmo buffer. Se uma versão nova do Godot mudar esse trecho, o script para com erro.
- O tamanho da fase não pesa: o tutorial custa o mesmo que a fase 1, e apagar o que está longe do cavaleiro quase não muda nada. Meça antes de carregar a fase por trechos.

## Controles de toque (`brackleys-beginner-tutorial`)

- `ui/touch_controls.tscn` + `ui/touch_controls.gd`: um `CanvasLayer` com o **analógico fixo** (nó nativo `VirtualJoystick` do Godot 4.7, modo fixo) à esquerda e dois botões de magia à direita, ambos com `ui/magic_button.gd`: **fogo** (nó `Aim`) e, no canto, **vento** (nó `Jump`; não há botão de pulo no toque). A **pausa** fica no canto superior direito. Os nomes dos nós não mudam porque o layout salvo do jogador os usa. Só aparecem com touchscreen e se escondem durante a pausa.
- Os controles acionam as mesmas ações do teclado (`move_left`, `move_right`, `jump`, `pause`), então `player.gd` não sabe se a entrada veio do toque ou do teclado. O cavaleiro tem **uma velocidade só** (pedido do dono): do analógico vale apenas o lado, não a força (`_run_direction()` em `player.gd`), e puxar quase reto para cima ou para baixo não o faz andar (`STICK_MIN_SLOPE`).
- **Magias** (os controles são iguais nas duas; o fogo é um projétil e o vento, um cone): o Player tem um `player/spell_caster.gd` por elemento (nós `FireCaster` e `WindCaster`), cada um com sua cena de projétil, ações (`aim_prefix`, `cast_action`) e cor. Toda magia estende `player/spell.gd` (`Spell`), que por si é o projétil: explode no primeiro inimigo, parede ou chão que tocar, afetando tudo no raio; paredes protegem. Se acaba o alcance, some sem explodir. **A linha de mira tem que bater com o tiro** (pedido do dono): os dois usam a mesma função, `Spell.trace()`, com um círculo de `hit_radius` (3 px) que não muda com a carga; só o desenho do projétil cresce. Não dispara com o cavaleiro em DAMAGE/DEATH (`player.can_act()`), e levar dano perde a carga.
- **Toque rápido** (ou arrasto rápido numa direção): magia pequena (fogo: explosão de 18 px, 1 ou 2 inimigos), que sai ao levantar o dedo, para onde arrastou ou, sem mirar, na direção padrão da magia.
- **Direção sem mirar** (toque rápido ou carregado, toque ou teclado): o fogo vai para onde o cavaleiro olha e o **vento vai para baixo** (pedido do dono), então um toque no botão de vento já o faz subir. É `default_direction` no `spell_caster.gd`, definido em cada caster no `player.tscn` (zero = para onde ele olha).
- **Segurar** (mirando ou não): depois de 0,25 s carrega por mais 0,8 s no fogo e 1,1 s no vento (`CHARGE_DELAY` no `spell_caster.gd`, `charge_time` em cada `Spell`; `Spell.charge` vai de 0 a 1). O raio do fogo cresce até 52 px, o cone do vento até 96 px, e o efeito também. Uma bola de energia cresce entre as mãos dele, atrás do corpo (ver "Personagem"), e um arco enche em volta do ícone do botão. Assim que a carga começa, aparecem também a linha da trajetória e o círculo da área afetada, na direção padrão da magia, iguais aos da mira (`shows_line()`, pedido do dono); num toque rápido não aparece nada.
- **Mirar**: arrastar para fora do botão mostra uma linha pontilhada com a trajetória, cortada na primeira parede ou inimigo, e ali o círculo da área afetada, que cresce com a carga (no vento, o cone inteiro); soltar dispara (nada de disparo contínuo). O botão mostra em volta um disco transparente e uma mini mira sob o dedo (nós `Ring` e `Crosshair`, no estilo do Wild Rift, pedido do dono). Voltar o dedo para dentro do botão desfaz a mira, mas mantém a carga.
- **Fogo** (`player/fire_spell.tscn`): 1 de dano (`damage`), até 3 com carga cheia (`charged_damage`), com o knockback do inimigo. Não fere nem empurra o cavaleiro (pedido do dono): `self_damage` é 0; com 1 ou mais, a explosão volta a tirar vida dele, com o knockback de dano normal. Teclado: F/J (ação `attack`), segurar carrega.
- **Vento** (`player/wind_spell.tscn`, `WindSpell`; pedido do dono): um **cone** que sai do cavaleiro, sem projétil. Comprimento e meio ângulo crescem com a carga (`length` 36 a 96 px, `half_angle` 24 a 32 graus). Não tira vida; empurra os inimigos que o cone toca (`enemy_push`, `charged_enemy_push`) para o lado em que estão. Chão e paredes cortam o cone (`cone()`), e a prévia da mira e o desenho usam o mesmo contorno.
- **Ritmo do vento** (pedido do dono: o efeito em sincronia com o desenho): a frente do vento corre do cavaleiro até a ponta em 0,22 s, rápida no começo e mais lenta no fim, e cada inimigo é jogado quando ela o alcança, uma vez só (`_advance()` em `wind_spell.gd`). O espalhamento começa quando ela chega à superfície e vai até as pontas em 0,34 s. O empurrão no cavaleiro sai no disparo. O ritmo é `front()` em `wind_cone.gd` e `wind_splash.gd`, igual ao dos `.mjs` do desenho: mude nos dois lados e gere os `.png` de novo (há testes).
- **Vento que se espalha** (pedido do dono): onde o meio do cone bate no chão ou na parede, o ar corre pela superfície para os dois lados (`spread()`, `spread_reach` 18 px a `charged_spread_reach` 52 px) e empurra também os inimigos dessa faixa, para longe do ponto atingido. Só paredes a cortam; depois de uma beirada ela segue reta, na mesma altura. Sem isso, o pulo com vento não empurraria ninguém, porque o chão corta o cone a 10 px do cavaleiro. O desenho (`player/wind_splash.gd`) ocupa exatamente a faixa. O contorno dela na prévia é só para debug (pedido do dono): fica oculto, e a caixa "Show ground spread" da aba Combat o liga (`show_spread`). No menu, uma linha com a unidade `ON_OFF` vira uma caixa de marcar.
- **Empurrão do vento no cavaleiro**: só **chão ou parede bem próximos** o empurram (pedido do dono). Se o meio do cone encontra um deles (`find_surface()`) a no máximo 12 px do corpo dele na hora do disparo (`push_distance`; encostado = 0), ele vai para o lado oposto ao do disparo, sempre com a mesma velocidade (`player_push`, `charged_player_push`, por `Player.push()`). Inimigo, ar vazio ou superfície mais longe não o empurram (longe, o vento ainda se espalha e empurra inimigos), e um tiro que só raspa o chão (menos de 25 graus, `GRAZING_ANGLE`) também não. Na prévia, pontos amarelos mostram o **voo inteiro** (pedido do dono) e um anel, onde ele pousa. Quem calcula é `Player.predict_flight()`, que repete os passos do `_physics_process()` com um corpo invisível (`FlightGhost`) e supõe que ele continue andando ou parado como está na hora da mira. As contas de velocidade (`_fall()`, `_run()`, `_pushed_velocity()`, `_corner_shift()`) são as mesmas do movimento real: ao mudar o movimento, mude-as lá, e o teste "the flight he will have" compara quadro a quadro. Um inimigo jogado pelo vento não fere o cavaleiro até pousar (`Enemy.can_hurt()`, consultado pelo `HitBox`): antes, o dano de contato o jogava para trás. `air_recoil` (0 = desligado) dá o empurrão também no ar, para testar no menu Developer. No toque não há botão de pulo (pedido do dono): quem sobe é o vento atirado no chão, rápido = altura de um pulo, carregado = o dobro. Valores escolhidos pelo dono (300 e 450 px/s, uns 48 e 103 px de altura): o rápido passa a fase 1 inteira (há um teste que a joga só com ele), mas não sobe com folga um degrau de 3 tiles, que pede carga. O aviso vermelho da aba Combat olha só a carga cheia (pedido do dono). Teclado: G/K e **Espaço** (ação `attack_wind`; o Espaço é igual ao clique esquerdo, pedido do dono). O pulo do teclado ficou só no W, com uma rajada sob os pés (`player/wind_gust.gd`).
- **Sons das magias**: `cast_sound` e `burst_sound` na cena do projétil (`Spell`) e `charge_sound` no `spell_caster.gd` (loop, com tom e volume que sobem com a carga). Todos opcionais, no bus `SFX`; com carga, disparo e explosão ficam mais graves e fortes. Os arquivos são `assets/sounds/fire_*.wav` e `wind_*.wav`, gerados por `tools/make_spell_sounds.py`: mude os números lá, rode e faça commit dos `.wav`. O vento é ouvido a cada pulo, então é suave de propósito (pedido do dono): ataque lento, sem batida nem assobio, e volume abaixo do fogo. O fogo e a moeda também foram abaixados (pedido do dono: estavam mais altos que o resto do jogo): o fogo no pico de cada `save()` do script, a moeda em `volume_db` do `coin.tscn` (e do `SfxPreview` das opções, que toca o mesmo som). Ao criar um som, compare o volume com o dos outros (`ebur128` do ffmpeg, somando o `volume_db`): os do jogo ficam entre uns -20 e -30 LUFS.
- **Desenho das explosões** (pedido do dono: feito com o [pixelfx](https://github.com/patch-gg/pixelfx), MIT): `assets/sprites/fire_burst.png`, `wind_cone.png` e `wind_splash.png` (o ar que se espalha na superfície que empurra o cavaleiro) são quadros gerados por `tools/spell_fx/render.mjs` (Node + um clone do pixelfx; as instruções estão no arquivo), a partir dos `.mjs` de mesmo nome. Mude o desenho lá, rode e faça commit dos `.png`; não edite os `.png` à mão. Há uma linha de quadros por tamanho, para o pixel não crescer com a carga; `player/spell_blast.gd` (raio), `player/wind_cone.gd` (cone) e `player/wind_splash.gd` (faixa) escolhem a mais próxima e a ajustam ao tamanho exato. Nada é desenhado fora da área afetada (há testes). Os tamanhos, `MARGIN` e `FPS` existem nos dois lados.
- A parede invisível `LeftWall` da fase 1 é o portão fechado do cemitério, e impede que ele fique embaixo do analógico, na borda da tela. Fica na camada de física 3 (só o cavaleiro a sente), para as magias não explodirem nela.
- **Desktop** (sem touchscreen os controles de toque somem): A/D ou setas movem, W pula, Esc/P pausa; Espaço = vento, igual ao clique esquerdo (segurar carrega, soltar dispara; com os dois apertados, dispara quando o último for solto). **Botão esquerdo do mouse = vento, direito = fogo** (pedido do dono), cada um igual ao botão de toque do elemento: apertar carrega, arrastar o mouse a mais de 40 px de onde apertou mira (voltar perto do ponto tira a mira), soltar dispara; um clique sem arrastar vai na direção padrão, menos no fogo: o clique rápido (sem arrastar e sem carga) vai do cavaleiro em direção ao cursor (pedido do dono, `quick_click_at_cursor`). É `mouse_button` em cada caster do `player.tscn`, tratado em `_unhandled_input` do `spell_caster.gd` (cliques em menus não disparam). Cliques emulados de toque (`InputEvent.DEVICE_ID_EMULATION`) são ignorados, e soltar durante a pausa não dispara. F/G continuam disparando sem mira.
- `move_up`/`move_down` existem sem teclas só para o eixo vertical do analógico (com ação vazia o Godot loga erro a cada frame).
- `VirtualJoystick` é nome de classe nativa: não use como `class_name` em scripts.
- O jogador pode mover e redimensionar cada controle em Pausa > Options > Adjust Buttons (`start_editing()`): todo filho direto do `TouchControls` que seja `VirtualJoystick` ou `TouchScreenButton` entra automaticamente. Ao criar um controle novo, calcule a posição padrão em `_layout()` usando `control_size()` (já escalado); o deslocamento e a escala do jogador são aplicados depois.
- `autoload/settings.gd` é o autoload `Settings`: volume de música/efeitos (buses `Music` e `SFX`, multiplicando o volume do `default_bus_layout.tres`) e layout dos controles, salvos em `user://settings.cfg` (IndexedDB na Web). Os testes usam `Settings.persist = false`.
- Layout: o padrão é o que o dono montou no iPhone e aprovou: analógico de movimento, mira e pulo com os **centros na mesma horizontal**, posicionados pelo centro a partir das bordas (constantes `*_FROM_*` em `touch_controls.gd`). O analógico tem tamanho 192 numa área de 240 e o pulo é 50% maior que o botão de pausa (SVG importado com `svg/scale=1.5`). O layout salvo é um deslocamento em relação ao padrão: ao mudar o padrão, troque `TOUCH_LAYOUT_KEY` em `settings.gd`, senão o ajuste antigo é somado ao novo.

## Debug e testes automáticos

- `autoload/debug_log.gd` é o autoload `Debug`: um log de eventos **desligado por padrão** (o jogo normal não imprime nada). Liga com `-- --debug` na linha de comando ou `?debug=1` na URL da Web (as linhas vão para o console do navegador, que o Playwright lê com `page.on('console')`).
- Cada evento é uma linha `[DBG f=<frame> t=<s>] <categoria>: <mensagem>`, só quando algo muda (nunca por frame). Categorias: `player` (estado NORMAL/DAMAGE/DEATH, animação, pulo, chão, dano com a origem), `input` (eixo do movimento, pulo e mira, de teclado ou toque), `coin`, `score`, `slime`, `spell`, `spawner`, `goal`, `checkpoint`, `gate`, `killzone`, `pause`, `menu`, `scene`, `touch`.
- Para registrar algo novo: `Debug.event("categoria", "mensagem")`. Não use `print()` solto.
- O estado do jogador fica em `player_state` (enum `PlayerState`); mude-o só por `set_state()`, que gera o evento.
- Cenários de teste: `godot --headless --fixed-fps 60 --path brackleys-beginner-tutorial -s res://tests/run_tests.gd` (acrescente `-- --verbose-events` para ver os eventos e `-- --only=<texto>` para rodar só os cenários com esse texto no título). Imprime PASS/FAIL e sai com código 1 se algo falhar. Rode depois de mexer na jogabilidade. `tests/` fica fora da exportação Web. Um erro de script no meio de um cenário conta como falha (`ScriptErrors`). Cenários que trocam de fase terminam com `_back_to_test_level()`. No script de teste, autoloads e `class_name` não compilam direto (use `root.get_node("GameState")` e tipos nativos como `CharacterBody2D`).

## Coleta de dados dos testes

- Pedido do dono: saber como ele e outros jogadores jogam (onde morrem ou desistem, tempo, magias, FPS, erros). O autoload `Telemetry` (`autoload/telemetry.gd`) junta os eventos e os envia a um banco Supabase; o jogo será publicado no itch.io, porque o artefato bloqueia envios para fora.
- **Só funciona com três coisas**: build feita com `TELEMETRY=1 tools/export_web.sh godot` (só a do itch.io, nunca os artefatos), `URL` e `KEY` preenchidos em `telemetry.gd`, e o "Enviar" do jogador no aviso do menu (`ui/telemetry_notice.tscn`; muda em Pausa > Options > Play Data). `URL` e `KEY` vazios = coleta desligada.
- `KEY` é a chave **publicável** do Supabase. Nunca ponha uma chave secreta no jogo nem no repositório.
- O banco é `tools/telemetry/schema.sql`: a chave pública só consegue chamar `ingest_events()`, que grava e não lê. As respostas estão nas visões `telemetry.runs`, `telemetry.deaths` e `telemetry.problems`.
- Para registrar algo novo: `Telemetry.track("nome", {...})` (evento) ou `Telemetry.count("nome")` (número que acompanha a fase). Nada que identifique a pessoa; se for um tipo novo de dado, atualize o texto do aviso.
- O evento `crash` aparece na sessão seguinte, quando a anterior acabou sem se despedir, com a fase e a posição.

## Movimento do cavaleiro

- Tudo em `player/player.gd` (`_handle_jump`, `_handle_run`, `_apply_gravity`, `_correct_corner`), com os números em `player/knight.tres`.
- **Pulo**: coyote time (`coyote_time`), buffer (`jump_buffer_time`), altura variável (soltar o botão corta a subida, `jump_cut`; segurar dá o pulo inteiro), gravidade menor no ápice enquanto o botão está seguro (`apex_speed`, `apex_gravity`), queda um pouco mais pesada com velocidade máxima, e desvio de quinas do teto (`corner_correction`).
- **Corrida**: aceleração, freio e virada separados, no chão e no ar.
- **Alcance**: as fases são desenhadas para o pulo inteiro, com cerca de 49 px de altura (3 tiles) e 100 px de distância. Ao ajustar valores, não reduza esse alcance; o teste "holding jump reaches the full height" mede e imprime os números.
- O sprite estica ao pular (`squash`); a colisão não muda. Achatar ao pousar vale só para skins com `sprite_frames`: o encapuzado agacha.
- **Menu Developer** (Pausa > Developer, `ui/developer_menu.gd`): um slider por valor de movimento, aplicado na hora. As mudanças ficam em `Settings.tuning`, salvas no aparelho por cima do `knight.tres`, que não muda; o `Player` usa uma cópia (`stats`) e guarda o original em `base_stats`. Quando o dono aprovar valores, passe-os para o `knight.tres`. Um valor novo no `PlayerStats` só aparece no menu com uma linha em `ROWS`.
- **Aba Combat do menu Developer** (pedido do dono): raio e dano do fogo, comprimento, ângulo, espalhamento e empurrões do vento, e tempo de carga de cada magia, mínimo (toque rápido) e máximo (carga cheia), em `COMBAT_ROWS`. As chaves em `Settings.tuning` são `fire/radius`, `wind/enemy_push` etc. (`tuning_name` da cena + propriedade); `Spell.apply_tuning()` as aplica por cima de `fire_spell.tscn`/`wind_spell.tscn`, tanto na magia quanto na prévia da mira. Num `Vector2` (`enemy_push`) o slider é a parte horizontal, e a vertical acompanha na proporção. O botão "Reset Tab" só zera a aba aberta. Valores aprovados vão para o `.tscn` da magia.
- **Contador de FPS** (pedido do dono): botão "FPS: Off/On" no topo do menu Developer, nas duas abas. Mostra o número no alto da tela, no centro (`ui/fps_counter.gd`, nó `Fps` do HUD). Desligado por padrão e salvo no aparelho (`Settings.show_fps`); o "Reset Tab" não mexe nele.

## Personagem

- O cavaleiro medieval foi trocado por um **encapuzado** neutro em elementos (pedido do dono), porque o jogo gira em torno de magias e virão outros elementos. `player/hero.gd` (`Hero`, filho do `AnimatedSprite2D`) só desenha: o `AnimatedSprite2D` do cavaleiro continua lá, invisível (`self_modulate`), e é ele que o `player.gd` anima, vira, pisca e estica.
- **Mãos**: cada uma tem a cor e o efeito de um elemento (fogo na de longe, vento na de perto). Ao carregar ou lançar, **as duas** ficam no elemento da magia, e depois se separam de novo; com duas magias, vale a última apertada. No dano elas se apagam.
- **Carga** (pedido do dono): as mãos se juntam atrás do corpo, na mesma pose para qualquer direção, e a bola fica **por cima** delas. **Lançamento**: com as duas mãos, em 5 direções (`front`, `up`, `up_front`, `down`, `down_front`), espelhadas. O golpe aparece no primeiro quadro, sem preparação, para não atrasar o pulo.
- **Para onde ele olha** (pedido do dono): correndo, sempre para onde vai, mesmo mirando para trás; nada de correr de costas. O vento para trás sai por trás do corpo, sem virar, em qualquer ângulo (`back`, `up_back`, `down_back`; o teste "looks where he runs" varre todos). O fogo para trás o faz virar só durante o golpe.
- **Pernas separadas dos braços**: cada pose de braço existe para cada estado das pernas (parado, 8 da corrida, 4 no ar), então ele carrega e lança andando ou no ar. A corrida avança pelo chão percorrido (`STRIDE`), não pelo tempo.
- **Imagens**: `tools/hero/bake.py` (Python com Pillow, Node e um clone do pixelfx; instruções no arquivo) gera `assets/sprites/hero_*.png` e `player/hero_frames.gd`. Mude as poses em `tools/hero/poses.py` e `bake.py` ou os efeitos em `hero_fx.mjs`, rode e faça commit do resultado. `tests/hero_shots.gd` tira fotos dele no jogo de verdade (precisa de `xvfb-run`).
- **Pouso** (pedido do dono): ele agacha ao cair, parado ou correndo, por 0,35 s, sem perder velocidade; é só desenho, então pular ou lançar de novo o interrompe. Numa queda curta (menos de 200 px/s, como um degrau de 1 tile) ele dobra pouco os joelhos (`SOFT_LANDING`). Carregando uma magia, vale a pose de carga.
- **Morte** (pedido do dono): cai de pé, ajoelha, as mãos falham como uma chama no fim e se apagam (`SPUTTER`, `HANDS_OUT`), e tomba de bruços. Cabe no `DEATH_TIME` do `player.gd`.

## Dano, morte e música

- Valores do cavaleiro (velocidade, pulo, vida, knockback, stun, invulnerabilidade, aparência) ficam em `player/knight.tres` (`PlayerStats`), não em constantes.
- Dano não mortal (`player/player.gd`): knockback para longe da fonte, estado `DAMAGE` por `STUN_TIME`, depois pisca e fica invulnerável até `INVULNERABLE_TIME` (contado do golpe). Quem fere é sempre um `HitBox` (`components/hitbox.gd`); a killzone é um HitBox com `is_fall = true`, que chama `take_damage(..., is_fall = true)` e mata mesmo invulnerável. Há hit stop, tremor da câmera e som `hurt.wav`. Hit stop e tremor passam sempre pelo autoload `Impact` (`autoload/impact.gd`), do cavaleiro e dos inimigos; não mexa em `Engine.time_scale` direto.
- Morte: hit stop maior, pulinho (não na queda), o Player emite `died` (o `game/game.gd` chama `Music.play_death()`) e depois `death_finished` (o `game.gd` chama `GameState.restart_level()`, que volta ao último checkpoint e usa `Transition.reload_scene()`, fade para preto do autoload `autoload/transition.gd`).
- `Music` (autoload `autoload/music.tscn` + `autoload/music.gd`, `AudioStreamPlayer` não posicional): `play_level(level.music)` é chamado pelo `game.gd` ao carregar a fase (fase sem música própria usa a padrão). **O jogo está sem música** (pedido do dono): a trilha antiga foi apagada e a nova só vem depois que a identidade visual estiver consolidada. `level_music` e `death_music` estão vazios em `music.tscn`; para pôr uma faixa, importe o arquivo e preencha ali. Sem faixa, o volume "Music" some de Pausa > Options (`Music.has_music()`).

## Vida na tela

- **Cavaleiro**: `ui/hud.tscn` (`ui/hud.gd` + `ui/hearts.gd`), no canto superior esquerdo: um coração por ponto de `max_health`, que esvazia de cima para baixo ao perder vida. O `game.gd` o liga ao sinal `health_changed` do Player. A arte é `assets/ui/heart.png` (dois quadros: cheio e vazio).
- **Inimigos**: a classe base `Enemy` cria uma `HealthBar` (`components/health_bar.gd`) para cada um, escondida até o primeiro dano. A altura é `health_bar_height`; ajuste-a em inimigos mais altos que o slime. Na morte a barra pisca em branco e quebra em pedaços, que ficam onde ela estava.
- **Morte do slime** (pedido do dono: mais "juice" e knockback também no golpe fatal): o golpe fatal joga o slime mais forte (`death_knockback`), com clarão branco, hit stop e tremor leves; ele gira no ar e, ao cair, achata e estoura em gotas (`enemies/slime/slime_splat.gd`).
- **Empurrão dos inimigos** (pedido do dono): vento e fogo jogam o inimigo para fora da plataforma. Paredes seguram, beiradas não; ele cai no que houver embaixo, sem dano de queda, ou morre ao cair do cenário (`_fall_out()` em `enemies/enemy.gd`, ao tocar a killzone). Enquanto voa, quem o move é o corpo `ThrownBody`, criado pela classe base; se cai numa plataforma móvel, anda junto com ela.
- O cavaleiro tem 5 de vida (pedido do dono).

## Fase 1 e chegada

- `levels/level_01.tscn` ("Luar") foi refeita do zero (pedido do dono: descartar a antiga, fase inicial fácil, sem salto difícil nem muitos inimigos). 190 tiles: cemitério, capela em ruínas, ponte quebrada, torre de vigia, baixada e castelo. Só 5 slimes, degraus de no máximo 2 tiles e vãos de no máximo 3; o vento rápido passa a fase inteira (há um teste).
- **Cenário**: todas as imagens e os tiles de colisão vêm de `tools/scenery/moonlight.py` (Python com numpy e Pillow), a partir do mapa `TERRAIN` no alto do arquivo. Para mudar o terreno ou a arte, mude lá, rode e faça commit de `assets/scenery/moonlight/*.png` e do `.tscn`; não edite os `.png` nem a camada `Ground` à mão. O script só reescreve os tiles do `.tscn`: inimigos, moedas, bandeiras e blocos são editados direto na cena. `tools/scenery/pix.py` é o motor de desenho, para os próximos cenários.
- A camada `Ground` é invisível (só colisão); o que se vê é o `GroundPicture`. As ruínas atrás do caminho não são sólidas. A borda de cima da pedra é sempre a mais clara, para se ver onde pisar (há um teste).
- **Fundo**: `levels/backdrop.gd` (`Backdrop`), uma faixa por distância. Não use `Parallax2D`: ele ignora o zoom da câmera e o fundo sai do lugar.
- **Luz do cenário nos personagens** (pedido do dono): o recurso `LevelLight` (`levels/level_light.gd`) em `light` do `Level` define a cor do ambiente, a luz da lua e o alcance da luz das mãos. Os shaders `player/hero.gdshader` e `components/flash.gdshader` a aplicam com `components/level_light.gdshaderinc`. Só o corpo dele muda de cor: as mãos e os efeitos brilham por si. Fase sem `light` fica como antes.
- `platform_skin` do `Level` troca o desenho das plataformas móveis e dos blocos (`objects/platform_sprite.gd`).
- O dono quer uma fase para cada um dos cinco cenários aprovados: luar (esta), catedral em ruínas, vila abandonada, cripta iluminada só pelo fogo e lua de sangue.
- **As fases atuais são templates** (pedido do dono): servem para testar o visual; as versões finais serão bem mais longas e com várias mudanças.
- **Fase 2**, `levels/level_02.tscn`, a catedral em ruínas: 156 tiles (nave, buraco onde o sino caiu, cruzeiro sobre um pilar, coro com o órgão, altar sob a rosácea), 7 slimes, 4 checkpoints. Mesmo esquema da fase 1, com `tools/scenery/cathedral.py`. O que os cenários têm em comum (mapa, pedra do chão, blocos) está em `tools/scenery/stage.py`: para uma fase nova, copie `cathedral.py` e a cena.
- Faixa de fundo mais alta que a tela (paredes e pilares): desenhe linhas a mais em cima e ponha a quantidade em `above` do `Backdrop`.
- Não ponha um checkpoint na mesma plataforma de um inimigo (há um teste).
- A fase 1 antiga virou `tests/test_level.tscn`, fora do jogo e da exportação: a maioria dos testes usa o chão, os slimes e as moedas dela. Assim as fases do jogo podem mudar sem quebrar os testes.
- A bandeira (`objects/goal.tscn`) completa a fase; o fluxo está no `ARCHITECTURE.md`.
- Slimes viram em paredes e também em beiradas, então podem ficar em qualquer plataforma.
- **Checkpoints** (pedido do dono): bandeiras verdes (`objects/checkpoint.tscn`), 5 na fase 1 e 3 no tutorial (antes de cada trecho com inimigos). A morte só desfaz o que veio depois da última bandeira: moedas, inimigos mortos e portões de antes ficam como estavam, e a vida volta cheia. O som vem de `tools/make_checkpoint_sound.py`.
- Ao despausar, o Godot loga `p_elem->_root` uma vez por plataforma móvel. É do motor, já acontecia antes e não afeta o jogo.

## Tutorial

- `levels/tutorial.tscn` é a primeira fase de `LEVELS` (pedido do dono), com os textos **em português** e um trecho por mecânica: andar; vento rápido (degraus de 2 tiles); vento carregado (parede de 5 tiles); fogo rápido (um inimigo do outro lado de uma vala, que não alcança o cavaleiro); fogo carregado (grupo de 4); mira (chão plano, com um inimigo parado numa plataforma alta de cada lado, a 3 e 4 tiles de altura); vento carregado na diagonal para baixo (vãos de 8 tiles).
- Portões (`objects/gate.tscn`) só abrem quando os inimigos do trecho morrem. Não há morte por queda: toda vala tem saída.
- Nos trechos com portão, texto, inimigos e portão cabem na mesma tela vista da plataforma do texto (pedido do dono): portão a uns 8 tiles da beirada (ou do meio, no trecho da mira). O teste "fit in one screen" confere.
- Os 8 tiles dos vãos finais e o teto 5 tiles acima deles são calculados: o vento carregado reto para baixo, o rápido e o pulo do teclado não atravessam. Ao mudar os valores do vento, rode os testes "tutorial: ...".
- O fundo do abismo final fica 10 tiles abaixo das plataformas, para o chão e os textos "Tente de novo!" só aparecerem quando o cavaleiro cai (pedido do dono). A volta é uma coluna vertical de blocos, colada à parede da esquerda, que se atravessam por baixo (`objects/one_way_platform.tscn`, pedido do dono), a cada 2 tiles.
- No desktop o mouse mira, então o tutorial é o mesmo nos dois: todos os portões começam fechados e não há plataformas extras nos vãos. Os textos de desktop (`text`) ensinam os botões do mouse; os de toque ficam em `touch_text`.
- Os textos usam fonte 32 com escala 0,25, para ficarem nítidos com o zoom 4 da câmera, e no máximo 3 linhas, para não passarem por baixo dos corações.

## Seleção de fases e sandboxes

- O menu inicial mostra direto a seleção de fases (não há botão Start): os botões vêm de `LEVELS` e `SANDBOXES` em `autoload/game_state.gd`.
- Sandboxes são fases de teste, fora da sequência do jogo (nunca aparecem como "Next Level"):
  - `levels/sandbox_combat.tscn`: caixa fechada com plataformas que se atravessam por baixo; `enemies/enemy_spawner.gd` cria um slime no piso a cada 3 s, longe do cavaleiro, até 30 vivos.
  - `levels/sandbox_movement.tscn`: plataformas em distâncias e alturas variadas (numeradas em tiles), sem inimigos e sem morte: há chão em toda a fase. Os vãos de 6 e 7 tiles ficam no limite ou além do pulo atual de propósito, para testar valores do menu Developer.
- Nas sandboxes, os tiles de ponte com alternativa 1 são plataformas de mão única.

## Observações

- O dono escreve em português: responda em português.
