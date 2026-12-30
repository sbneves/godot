# Arquitetura do Knight's Quest

Guia rápido de como o código está organizado e de como adicionar coisas novas
sem mexer no que já funciona. Cada pasta junta a cena (`.tscn`) e o script
(`.gd`) do mesmo assunto.

```
autoload/    serviços globais, sempre carregados (ver project.godot)
  debug_log.gd     Debug: log de eventos para testes (desligado por padrão)
  music.gd/.tscn   Music: música de fundo, de fase e de morte (hoje sem nenhuma faixa)
  transition.gd    Transition: fade para preto ao trocar de cena
  game_state.gd    GameState: lista de fases e sandboxes, fase atual, moedas, navegação
  impact.gd        Impact: congelamento curto (hit stop), câmera lenta e tremor da câmera
  warmup.gd        Warmup: na Web, prepara shaders e sons atrás do menu, para o jogo não travar no primeiro uso
  run.gd           Run: a partida do protótipo roguelite (sala, prêmios, upgrades, moedas, salvamento)
  settings.gd      Settings: volumes, layout dos controles de toque e ajustes do Developer (salvos)
components/  peças reutilizáveis por qualquer cena
  hitbox.gd        HitBox: área que causa dano em quem encosta
  health_bar.gd    HealthBar: barra de vida que aparece no primeiro dano e quebra na morte
  flash.gdshader   pinta o sprite de uma cor (o piscar vermelho dos inimigos) e o ilumina como a fase
  level_light.gdshaderinc   a luz da fase, usada pelos shaders dos personagens
enemies/     inimigos
  enemy.gd         Enemy: classe base (vida, levar dano, morrer)
  enemy_spawner.gd EnemySpawner: cria um inimigo a cada `interval` segundos, de um tipo ou de todos
  goo_enemy.gd     GooEnemy: inimigo de gosma, com a morte que estoura; goo.gd (Goo) tem as imagens de cada um
  hunter.gd        Hunter: base dos que atacam (vê o cavaleiro, avisa, ataca, descansa)
  foe_effect.gd    FoeEffect: toca um efeito pequeno uma vez (mordida, osso quebrando, fumaça)
  slime/           o slime; aqui estão também slime_splat.gd e slime_drops.gd, a gosma de todos
  maw/, bones/, tar/, wraith/   bocarra (morde), ossos (atira), piche (salta) e espectro (voa)
game/        a cena que roda durante o jogo
  game.gd/.tscn    knight + câmera + pausa + toque; carrega a fase atual
  game_camera.gd   GameCamera: a câmera, que se adianta para onde ele olha e olha para cima e para baixo
levels/      as fases
  level.gd         Level: raiz de toda fase (spawn, limites da câmera, música, luz)
  level_light.gd   LevelLight: a luz do cenário nos personagens
  backdrop.gd      Backdrop: uma faixa do fundo, que rola mais devagar que a fase
  tutorial.tscn    o tutorial, a primeira fase do jogo
  level_01.tscn    a fase 1; chão e imagens gerados por tools/scenery/moonlight.py
  level_02.tscn    a fase 2; o mesmo, por tools/scenery/cathedral.py
  level_03.tscn    a fase 3; o mesmo, por tools/scenery/village.py
  level_04.tscn    a fase 4, escura; o mesmo, por tools/scenery/crypt.py
  level_05.tscn    a fase 5; o mesmo, por tools/scenery/blood.py
  tutorial.tscn, sandbox_*.tscn   o chão e o desenho deles vêm de tools/scenery/training.py
  darkness.gd      Darkness: as luzes de uma fase escura (darkness.gdshader pinta o cenário)
  sandbox_combat.tscn, sandbox_movement.tscn   fases de teste (fora do jogo)
  world_tiles.tres o TileSet usado por todas as fases
  score_label.gd, tutorial_label.gd   textos que aparecem dentro da fase
objects/     objetos de fase: éter e baús, plataforma móvel, killzone, bandeira de chegada
  checkpoint.gd/.tscn  bandeira verde: ao morrer, o cavaleiro volta para ela
  goal.gd/.tscn    a chegada: encostar nela completa a fase
  one_way_platform.tscn  bloco parado que se atravessa por baixo
  gate.gd/.tscn    portão que abre quando os inimigos ligados a ele morrem
  thorns.tscn      espinhos: ferem quem encosta (um HitBox por canteiro)
player/      o cavaleiro (hoje desenhado como um personagem encapuzado)
  player.gd/.tscn  movimento, pulo, dano, morte
  player_stats.gd  PlayerStats: números e aparência do personagem
  knight.tres      os PlayerStats do cavaleiro padrão
  hero.gd          Hero: desenha o encapuzado, com um elemento em cada mão
  hero_frames.gd   HeroFrames: onde está cada pose dele; gerado por tools/hero/bake.py, não edite
  knight_frames.tres  as animações do cavaleiro antigo (invisíveis; o Hero segue o nó que as toca)
  spell_caster.gd  mira e dispara uma magia (um nó por elemento no Player)
  spell.gd         Spell: base das magias; por si, um projétil
  fire_spell.gd/.tscn, wind_spell.gd/.tscn   as magias de fogo e de vento
  parry.gd         Parry: o inimigo aparado pelo vento, a câmera lenta e o ataque que segue (teste)
  wind_gust.gd/.tscn   a rajada sob os pés ao pular
  wall_dust.gd         a poeira que ele raspa da parede ao deslizar
  spell_blast.gd   a explosão do fogo (só o visual): toca os quadros de assets/sprites/fire_burst.png
  wind_cone.gd, wind_splash.gd   o cone do vento e o ar que se espalha no chão ou na parede (só o visual)
ui/          HUD (barra de vida e contador de FPS), menus, tela "Level Complete" e controles de toque (o Developer ajusta o movimento e as magias ao vivo)
run/         protótipo roguelite: salas feitas de blocos sorteados
  biomes.gd        Biomes: a lista de biomas e o sorteio dos blocos das salas
  blocks_*.gd      os blocos de cada bioma (gerados por tools/scenery/*_blocks.py)
  moonlight.tscn   o fundo e a luz do Luar, sem chão: a sala o põe
  upgrades.gd      Upgrades: a lista de upgrades e todos os números deles
  room.gd          Room: emenda os blocos, cria inimigos, prêmio e portas, tranca o último bloco
  room_shop.gd, room_door.gd    a loja e a porta (desenhos provisórios); os prêmios saem de objects/chest.tscn
  room_gate.gd     as grades que trancam o último bloco
  run_hud.gd, run_panel.gd      moedas e número da sala; telas de upgrade, loja e fim
  embers.gd        Embers: as chamas no chão do upgrade "Brasa viva"
tests/       testes headless (fora da exportação)
```

## Como as peças conversam

- **Fluxo de cenas**: menus e fases não usam caminhos de cena direto; chamam o
  `GameState` (`start_level(caminho)`, `restart_level()`, `next_level()`,
  `go_to_main_menu()`).
- **Seleção de fases**: o menu inicial (`ui/main_menu.gd`) cria um botão por
  fase de `GameState.LEVELS` e um por sandbox de `GameState.SANDBOXES`.
- **Jogo e fase**: `game/game.tscn` tem o que é igual em toda fase. No
  `_ready` ele instancia `GameState.current_level_path()` como filho `Level`,
  põe o cavaleiro no `PlayerSpawn` e aplica os limites de câmera da fase.
- **Morte**: o `Player` só emite sinais (`died`, `death_finished`). O
  `game.gd` para a música e pede ao `GameState` para reiniciar a fase.
- **Checkpoint**: ao encostar, `objects/checkpoint.tscn` chama
  `GameState.reach_checkpoint()`, que guarda a posição, o placar e o que já foi
  feito na fase (`mark_done()`: moeda pega, inimigo morto, portão aberto). A
  morte recarrega a cena, o `game.gd` põe o cavaleiro no checkpoint e cada
  objeto pergunta no `_ready()` se já estava feito (`was_done()`). "Restart" da
  pausa, "Play Again" e escolher a fase no menu recomeçam do início.
- **Chegada**: a bandeira (`objects/goal.tscn`) chama
  `GameState.complete_level()`, que emite `level_completed`. O `game.gd` põe o
  cavaleiro no estado `WIN` (sem controle e sem levar dano) e abre a
  `ui/level_complete.tscn` com as moedas da fase. O botão "Next Level" só
  aparece quando existe outra fase em `GameState.LEVELS`.
- **Éter** (as antigas moedas): cada um chama `GameState.add_coins()`. Quem mostra o placar
  escuta o sinal `GameState.score_changed`. Ao reiniciar a fase, o placar volta
  ao valor do último checkpoint, ou do começo dela.
- **Dano no cavaleiro**: qualquer `HitBox` chama
  `take_damage(dano, origem, is_fall)` em quem encosta. A killzone é uma
  `HitBox` com `is_fall = true`.
- **Vida na tela**: o `game.gd` liga `Player.health_changed` à `ui/hud.tscn`,
  que desenha uma barra (`ui/player_health_bar.gd`), com `max_health` 100. Todo `Enemy` cria sozinho a
  sua `HealthBar`, escondida até o primeiro dano.
- **Dano em inimigos**: a explosão do fogo chama `take_light_hit()` (quase não empurra) e o vento,
  `take_hit(dano, origem, empurrão)` em cada inimigo dentro do raio. Todo `Enemy` tem esse método, que já dá o
  knockback e pisca o sprite em vermelho. O golpe fatal também empurra (mais
  forte, `death_knockback`), pisca em branco e usa o `Impact`.
- **Queda dos inimigos**: o empurrão passa das beiradas. O inimigo cai no chão
  de baixo ou, se tocar a killzone, morre (`died` também é emitido).
- **Habilidades**: ficam em nós filhos do Player (como o `FireCaster`) e
  perguntam `player.can_act()` antes de agir.

- **Partida (roguelite)**: `Run` escolhe a sala e chama `GameState.start_room()`,
  que carrega a cena do bioma. Antes de ela entrar na árvore, o `game.gd`
  chama `Room.build()`, que monta a sala com os blocos de `Run.state.plan`. Upgrades são
  perguntas `Run.has(&"id")` no lugar onde agem. Fora de uma partida
  `Run.has()` é falso, então as fases não mudam, a não ser que o upgrade esteja
  ligado na aba Upgrades do menu Developer.

## Receitas

### Novo bloco do roguelite
Uma entrada em `BLOCKS` de `tools/scenery/moonlight_blocks.py` e a função que
desenha as ruínas dele; rode o script. O bloco começa na altura 0 e tem pelo
menos 3 tiles planos em cada ponta. Ponha o roteiro do robô em `MAIN_WAYS` (e
`OPTIONAL_WAYS`) e rode os testes "roguelite: ...".

### Novo upgrade
Uma linha em `Upgrades.ALL` e os números logo abaixo dela; o efeito fica onde a
coisa acontece, com `if Run.has(&"id")`. Acrescente-o ao teste "every upgrade
has its effect".

### Nova fase
1. Duplique `levels/level_01.tscn` como `levels/level_06.tscn` e troque o nome
   do nó raiz (ex.: `Level06`). Faça o mesmo com `tools/scenery/moonlight.py`,
   que gera o chão e o cenário a partir de um mapa, e ajuste a `light`.
2. Mude os tiles, mova o `PlayerSpawn` e ajuste no nó raiz `camera_limit_*` e
   `music` (vazio = música padrão, que hoje não existe: o jogo está sem música).
3. Acrescente o caminho e o título em `GameState.LEVELS` (o botão no menu aparece
   sozinho). Fase só de teste vai em `GameState.SANDBOXES`, com o título do
   botão, e não precisa de chegada.
4. Ponha uma `objects/goal.tscn` no fim (origem no chão). A tela de fase
   completa e a passagem para a próxima fase já funcionam sozinhas.
5. Medidas do pulo do cavaleiro: sobe até 2 tiles com folga e atravessa vãos de
   até 3 tiles (4 se cair pelo menos 2). O teste "level 1 can be played from
   start to goal" joga a fase 1 inteira com um robô e avisa onde ele travou.

### Checkpoint
Uma `objects/checkpoint.tscn` dentro do nó `Checkpoints` da fase, com a origem
no chão, no caminho obrigatório e fora do alcance dos inimigos (há um teste que
confere). Um objeto novo que deva continuar "feito" depois da morte usa
`GameState.mark_done(get_path())` e, no `_ready()`, `GameState.was_done(get_path())`.

### Portão que depende de inimigos
Uma `objects/gate.tscn` com a origem no chão e, em `enemies`, os caminhos dos
inimigos. Precisa de algo sólido em cima (3 tiles ou mais) e de vir antes do
`TileMapLayer` do chão na cena, porque sobe e some atrás dele.

### Novo inimigo
1. Crie `enemies/<nome>/<nome>.gd` com `extends Enemy`. Escreva só `_move()`
   e, se quiser, `_on_hit()`, `_on_hit_recovered()`, `_on_landed()` e `_on_death()` (que
   precisa liberar o nó no fim; o padrão é `queue_free()`). `_on_death()` roda
   no golpe, com o inimigo ainda voando; para esperar o chão, veja o slime.
2. Na cena: raiz `Node2D` com esse script, um `AnimatedSprite2D` e um filho
   **direto** `HitBox` (Area2D com `components/hitbox.gd`, `collision_mask = 2`
   e um `CollisionShape2D`). O HitBox fere o cavaleiro e é o alvo da magia.
3. Dê a ele valores próprios de `wind_push`, `slam_damage`, `charged_slam_damage`, `bump_damage`,
   `fire_nudge` e `fire_stagger`, e ponha-o em `ENEMIES` no `ui/developer_menu.gd`.
   `max_health`, `hit_time`, `knockback` (zero = não é empurrado) e o dano do
   HitBox se ajustam no Inspector (ou
   direto no `.tscn`).
4. Se ele ataca, estenda `Hunter` em vez de `Enemy`: copie a cena de `enemies/maw/`, escreva
   `_roam()` (que chama `set_phase(Phase.WINDUP)` quando quer atacar), `_begin_attack()` e
   `_attack()`, e desenhe o corpo em `tools/spell_fx/foe_bodies.mjs`.
5. Acrescente as imagens e os sons ao `Warmup` e a cena a `enemy_scenes` na sandbox de combate.

### Customizar o cavaleiro
- Valores de movimento e vida: copie `player/knight.tres` (ex.:
  `knight_fast.tres`), mude `speed`, `jump_velocity`, `coyote_time`,
  `apex_gravity`, `max_health`... e ponha
  em `stats` do Player.
- Visual: `tint` muda a cor. O encapuzado é desenhado por `player/hero.gd` com as
  imagens de `tools/hero/bake.py` (poses em `tools/hero/poses.py`). Para uma skin simples no lugar dele, crie um SpriteFrames com as
  animações `idle`, `run`, `jump`, `damage` e `death` (copie
  `knight_frames.tres` trocando a textura) e ponha em `sprite_frames` do
  PlayerStats.
- Nova magia: copie `player/fire_spell.tscn` e `fire_spell.gd` (que estende
  `Spell`), mude `speed`, `radius`, `charged_radius`, o desenho
  (`_draw_bolt()`) e o efeito (`_affect_enemy()`, `_affect_player()`, que usam
  `charge` de 0 a 1), ponha os quadros da explosão em `blast_sheet` (gere-os com
  `tools/spell_fx/render.mjs`), e crie no Player outro nó com `spell_caster.gd`, com a
  cena em `spell_scene` e ações próprias em `aim_prefix` e `cast_action`
  (declaradas no `project.godot`). Sons são opcionais: `cast_sound` e
  `burst_sound` na cena da magia, `charge_sound` no nó do Player.

### Novo perigo (espinhos, lava...)
Uma Area2D com `components/hitbox.gd`, `collision_mask = 2`, um
`CollisionShape2D` e `parent_is_source = false`.

### Evento de debug / teste
`Debug.event("categoria", "mensagem")` e um cenário novo em
`tests/run_tests.gd`. Dentro dos testes, autoloads e `class_name` não estão
disponíveis direto: use `root.get_node("GameState")` e tipos nativos.
