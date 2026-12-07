# S3 — RAL host (SDL3 + SDL_GPU)

> **Para quem envia:** 2 semanas de Sênior. Depende de S1 e S2.
> É a primeira coisa que **roda** de verdade. Se travar 3 semanas, o problema é o contrato
> da RAL, não o agente — pare e revise `docs/specs/portable-api.md`.

## Por que é 2 semanas

Implementar `mecha_ral_t` é a parte fácil. As duas semanas estão em: ciclo de vida correto
(vblank antes de `init`? double buffering?), input normalizado entre teclado e gamepad,
modo **headless determinístico** para CI sem display, e um caminho de vídeo
(`rasterizer_programmable`) que não vaze API de plataforma para o core.

## PROMPT (copiar daqui até o fim)

---

Você é engenheiro sênior do projeto **MECHA**. Leia antes de escrever:

1. `AGENTS.md` (precedência)
2. `docs/02-arquitetura.md` §3 (contrato da RAL) e `docs/adr/0003-ral-link-time.md`
3. `docs/specs/portable-api.md`
4. `docs/specs/conformance.md` §2-3
5. `src/core/include/mecha/mecha_ral.h` (o contrato — **não altere**)
6. `src/core/include/mecha/mecha_abi.h` e `src/build/emit/caps.zig` (gerador de caps)
7. `targets/host/mecha.ads` e `targets/host/mecha.gds`

### Objetivo

Implementar a RAL do alvo `mecha.host` em `targets/host/ral/`, satisfazendo integralmente
`mecha_ral_t`, com:

- janela 960×540 via SDL3;
- loop de frame com contagem **lógica** (`time_frame_count`), nunca por `SDL_Delay`;
- input normalizado: teclado mapeado para o mesmo `mecha_input_state` que um gamepad;
- `video_*` cobrindo o pipeline `rasterizer_programmable` do `.gds`;
- `debug_write` para stderr;
- **modo headless**: `--headless --frames N --hash-out <path>`, sem display, com
  `SDL_VIDEODRIVER=dummy`, produzindo um hash FNV-1a do framebuffer final.

### Arquivos que você pode criar

- `targets/host/ral/startup.c`, `video.c`, `input.c`, `time.c`, `audio.c`, `debug.c`, `ral.c`
- `targets/host/ral/mecha_host_internal.h`
- `src/core/mecha_scene.c` (esqueleto mínimo de cena, se necessário)
- `tests/conformance/host/level1.c`

### Arquivos que você pode editar

- `targets/host/mecha.ads` **somente** `ral.sources` e `ral.provides_capabilities`
- `build.zig` (passo `host`)

### Proibidos

- `src/core/include/mecha/mecha_ral.h` (o contrato é congelado; mudança exige ADR)
- Qualquer `#include <SDL3/...>` fora de `targets/host/ral/`
- `printf`/`fprintf` no core; `debug_write` é o único canal
- `malloc`/`free` no caminho de frame (use arena de boot)

### Contrato

1. **Nenhum símbolo de SDL cruza a fronteira.** `src/core` não sabe que SDL existe. Se você
   precisar de algo novo, é sinal de que o contrato da RAL está incompleto: `BLOQUEADO`.
2. **`video_begin_frame` / `video_end_frame`** delimitam exatamente um frame lógico.
   `video_wait_vblank` só pode ser chamado dentro deles.
3. **`input_poll`** retorna `buttons_pressed/released` corretos em relação ao frame anterior.
   Teclado e gamepad produzem o mesmo `mecha_input_state`.
4. **`video_draw_sprite`** recebe `const mecha_sprite_cmd *` (nunca por valor — MSL R8) e
   respeita `priority`, `flip_h/v`, `palette`.
5. **Headless é determinístico.** Mesmos `--frames N` ⇒ mesmo hash, em máquina sem display.
   `--headless` não pode chamar `SDL_ShowWindow`.
6. **`init` é idempotente e fatal em erro** (`mecha_ral.fatal`), nunca retorna código.
7. **Sem vazamento entre frames.** O hash de `--frames 100` deve ser estável entre execuções.

### Critérios de aceitação

```sh
zig build check
zig build host                                   # abre janela (interativo)
SDL_VIDEODRIVER=dummy zig build host -- --headless --frames 600 --hash-out /tmp/h1
SDL_VIDEODRIVER=dummy zig build host -- --headless --frames 600 --hash-out /tmp/h2
diff /tmp/h1 /tmp/h2                             # tem que ser identico
zig build conform -Dtarget-id=mecha.host -Dlevel=1
```

### Testes obrigatórios

1. `mecha_ral` é preenchida por completo (link falha se faltar símbolo — prove com um teste).
2. `input_poll` de N frames sintéticos produz a sequência esperada de pressed/released.
3. Headless 600 frames ⇒ hash estável entre duas execuções.
4. `video_base_resolution` reportada bate com `video.base_resolution` do `.gds`.
5. `sprite_max_per_scanline` do host é reportado como o `.gds` declara (`0` — host não tem
   OAM de hardware; ver `absent[]`).

### Proibições específicas

- Não use `SDL_GetTicks` para contar frames. Frame é lógico.
- Não use `SDL_Renderer` se o `.gds` diz `rasterizer_programmable`: use o caminho de GPU
  (SDL_GPU) ou, se ainda não der, **declare** `BLOQUEADO` com a decisão que falta — não
  troque o pipeline silenciosamente.
- Não escreva `#ifdef __APPLE__` fora de `targets/host/ral/`.
- Não adicione dependência além de SDL3 (já declarada em `toolchain.requires_libraries`).

### Se estiver bloqueado

```
BLOQUEADO: <motivo em uma frase>
1. <decisão que falta>
2. <artefato a criar: ADR ou spec>
```

### Relatório final

Formato de `AGENTS.md` §4, máximo 8 linhas.

---

## Como auditar (labeler)

- [ ] `grep -rn "SDL" src/core` retorna **nada**.
- [ ] `--headless` roda duas vezes com hash idêntico, sem display.
- [ ] `time_frame_count` não é derivado de relógio de parede.
- [ ] Teste de input cobre `pressed` **e** `released` (o erro clássico é só `down`).
- [ ] Nenhuma função do contrato implementada como stub que retorna sucesso.
- [ ] O agente não trocou o `pipeline_model` para simplificar.

## Sinais de slop

| Sinal | Por quê |
|---|---|
| `video_draw_sprite` recebendo `mecha_sprite_cmd` por valor | viola MSL R8 |
| Stub `audio_submit` vazio "para depois" | áudio silencioso é bug, não stub |
| `init` chamando `SDL_Init` e não checando retorno | falha silenciosa |
| Headless implementado como `if (!headless) SDL_ShowWindow()` mas ainda criando contexto de GPU | CI quebra em runner sem GPU |
| Teste de input que só verifica `buttons_down` | não prova edge detection |
