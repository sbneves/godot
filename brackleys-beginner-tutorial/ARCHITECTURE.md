# Arquitetura do Knight's Quest

Guia rápido de como o código está organizado e de como adicionar coisas novas
sem mexer no que já funciona. Cada pasta junta a cena (`.tscn`) e o script
(`.gd`) do mesmo assunto.

```
autoload/    serviços globais, sempre carregados (ver project.godot)
  debug_log.gd     Debug: log de eventos para testes (desligado por padrão)
  music.gd/.tscn   Music: música de fundo, de fase e de morte
  transition.gd    Transition: fade para preto ao trocar de cena
  game_state.gd    GameState: lista de fases, fase atual, moedas, navegação
  settings.gd      Settings: volumes e layout dos controles de toque (salvos)
components/  peças reutilizáveis por qualquer cena
  hitbox.gd        HitBox: área que causa dano em quem encosta
  flash.gdshader   pinta o sprite de uma cor (o piscar vermelho dos inimigos)
enemies/     inimigos
  enemy.gd         Enemy: classe base (vida, levar dano, morrer)
  slime/           o slime (só o movimento e as reações dele)
game/        a cena que roda durante o jogo
  game.gd/.tscn    knight + câmera + pausa + toque; carrega a fase atual
levels/      as fases
  level.gd         Level: raiz de toda fase (spawn, limites da câmera, música)
  level_01.tscn    a primeira fase
  score_label.gd, tutorial_label.gd   textos que aparecem dentro da fase
objects/     objetos de fase: moeda, plataforma móvel, killzone
player/      o cavaleiro
  player.gd/.tscn  movimento, pulo, dano, morte
  player_stats.gd  PlayerStats: números e aparência do personagem
  knight.tres      os PlayerStats do cavaleiro padrão
  knight_frames.tres  as animações do cavaleiro (SpriteFrames)
  spell_caster.gd, spell.gd/.tscn   a magia
ui/          menus e controles de toque
tests/       testes headless (fora da exportação)
```

## Como as peças conversam

- **Fluxo de cenas**: menus e fases não usam caminhos de cena direto; chamam o
  `GameState` (`start_game()`, `restart_level()`, `next_level()`,
  `go_to_main_menu()`).
- **Jogo e fase**: `game/game.tscn` tem o que é igual em toda fase. No
  `_ready` ele instancia `GameState.current_level_path()` como filho `Level`,
  põe o cavaleiro no `PlayerSpawn` e aplica os limites de câmera da fase.
- **Morte**: o `Player` só emite sinais (`died`, `death_finished`). O
  `game.gd` para a música e pede ao `GameState` para reiniciar a fase.
- **Moedas**: a moeda chama `GameState.add_coins()`. Quem mostra o placar
  escuta o sinal `GameState.score_changed`. Ao reiniciar a fase, o placar volta
  ao valor do começo dela.
- **Dano no cavaleiro**: qualquer `HitBox` chama
  `take_damage(dano, origem, is_fall)` em quem encosta. A killzone é uma
  `HitBox` com `is_fall = true`.
- **Dano em inimigos**: a magia chama `take_hit(dano, origem)` no pai da área
  que acertou. Todo `Enemy` tem esse método, que já dá o
  knockback e pisca o sprite em vermelho.
- **Habilidades**: ficam em nós filhos do Player (como o `SpellCaster`) e
  perguntam `player.can_act()` antes de agir.

## Receitas

### Nova fase
1. Duplique `levels/level_01.tscn` como `levels/level_02.tscn` e troque o nome
   do nó raiz (ex.: `Level02`).
2. Mude os tiles, mova o `PlayerSpawn` e ajuste no nó raiz `camera_limit_*` e
   `music` (vazio = música padrão).
3. Acrescente o caminho em `GameState.LEVELS`.
4. Para terminar a fase, um objeto de saída (ainda não existe) chama
   `GameState.next_level()`.

### Novo inimigo
1. Crie `enemies/<nome>/<nome>.gd` com `extends Enemy`. Escreva só `_move()`
   e, se quiser, `_on_hit()`, `_on_hit_recovered()` e `_on_death()` (que
   precisa liberar o nó no fim; o padrão é `queue_free()`).
2. Na cena: raiz `Node2D` com esse script, um `AnimatedSprite2D` e um filho
   **direto** `HitBox` (Area2D com `components/hitbox.gd`, `collision_mask = 2`
   e um `CollisionShape2D`). O HitBox fere o cavaleiro e é o alvo da magia.
3. `max_health`, `hit_time`, `knockback` (zero = não é empurrado) e o dano do
   HitBox se ajustam no Inspector (ou
   direto no `.tscn`).

### Customizar o cavaleiro
- Valores de movimento e vida: copie `player/knight.tres` (ex.:
  `knight_fast.tres`), mude `speed`, `jump_velocity`, `max_health`... e ponha
  em `stats` do Player.
- Visual: `tint` muda a cor. Para uma skin nova, crie um SpriteFrames com as
  animações `idle`, `run`, `jump`, `damage` e `death` (copie
  `knight_frames.tres` trocando a textura) e ponha em `sprite_frames` do
  PlayerStats.
- Nova magia: copie `player/spell.tscn`, mude `speed`, `damage`, cores... e
  ponha em `spell_scene` do `SpellCaster`.

### Novo perigo (espinhos, lava...)
Uma Area2D com `components/hitbox.gd`, `collision_mask = 2`, um
`CollisionShape2D` e `parent_is_source = false`.

### Evento de debug / teste
`Debug.event("categoria", "mensagem")` e um cenário novo em
`tests/run_tests.gd`. Dentro dos testes, autoloads e `class_name` não estão
disponíveis direto: use `root.get_node("GameState")` e tipos nativos.
