# Spec: Suíte de conformidade

## 1. Por que existe

Um `.ads`/`.gds` é uma **promessa**. Sem prova executável, ele mente em silêncio — e o
sintoma aparece 3 meses depois como "o áudio estala no Genesis". A conformidade é o
equivalente MECHA do `mame -verifyroms`: prova que a declaração corresponde ao hardware.

## 2. Níveis

| Nível | Nome | Prova | Onde roda |
|---|---|---|---|
| 1 | `boot` | o alvo liga, executa `_start`, escreve "MECHA OK" em canal de debug | emulador/CI |
| 2 | `contract` | cada capability declarada é exercitada e medida | emulador/CI |
| 3 | `certified` | contract + mapa de memória + orçamentos de ciclo + determinismo | emulador + hardware quando possível |

## 3. Testes do nível 2 (obrigatórios por capability)

### 3.1 Memória (do `.ads`)

```c
MECHA_TEST(ads_memory_regions_are_writable_as_declared);
MECHA_TEST(ads_stack_region_is_writable);
MECHA_TEST(ads_heap_and_stack_do_not_overlap);      /* canário nos dois extremos */
MECHA_TEST(ads_io_map_addresses_decode_as_declared);
MECHA_TEST(ads_bus_word_alignment_is_enforced);     /* acesso ímpar deve faultar no 68000 */
```

### 3.2 Vídeo (do `.gds`)

```c
MECHA_TEST(gds_base_resolution_matches_output);
MECHA_TEST(gds_refresh_hz_within_1_percent);
MECHA_TEST(gds_palette_entries_are_addressable);
MECHA_TEST(gds_sprite_max_per_scanline_is_exact);   /* desenha N+1 sprites na mesma linha */
MECHA_TEST(gds_tile_planar_bit_order_matches);      /* padrão de bits conhecido */
MECHA_TEST(gds_vram_layout_slots_do_not_overlap);
MECHA_TEST(gds_absent_effects_are_truly_absent);    /* tenta usar e espera recusa de build */
```

### 3.3 `sprites.max_per_scanline` — o teste âncora

O teste desenha exatamente `max_per_scanline` sprites na mesma linha e **mede o resultado**
(pixels esperados via framebuffer capture do emulador), depois `max + 1` e verifica o
comportamento declarado em `per_line_overflow` (`drop`/`flicker`). Se o `.gds` diz 20 e o
hardware só mostra 16, o alvo cai para `draft`.

## 4. Como um nível é verificado na CI

```
mecha build --target genesis --suite conformance
  → build/conformance/genesis/conformance.bin
  → mecha conformance run --emulator blastem --expect report.json
  → compara report.json com targets/genesis/expected.json
```

Sem emulador disponível: nível 1 roda; níveis 2–3 ficam `pending` e o alvo **não** pode ser
marcado `certified`. Nunca "aprovar por inspeção".

## 5. Formato do relatório

```json
{
  "target": "sega.genesis",
  "ads_schema": "mecha.ads/1",
  "gds_schema": "mecha.gds/1",
  "emulator": "blastem-0.6.2",
  "level": 2,
  "tests": [
    {"id": "gds_sprite_max_per_scanline_is_exact", "status": "pass",
     "observed": {"sprites_drawn": 20, "sprites_visible": 20}},
    {"id": "ads_bus_word_alignment_is_enforced", "status": "fail",
     "observed": {"fault_address": null},
     "hint": "ads.bus.word_size_bytes diz 2; o hardware aceitou acesso ímpar"}
  ]
}
```

`status`: `pass`, `fail`, `skip` (com `reason` obrigatória), `pending`.

## 6. Regras

1. Todo teste de conformidade tem **ID estável** (snake_case, sem número de ordem).
2. Falha de conformidade é **falha de build** para alvos `playable`+ em release.
3. Um teste que não pode falhar (tautologia) é removido — proibido "teste decorativo".
4. Nenhum teste depende de tempo real; usa frame count.
5. Testes novos vêm junto com a capability nova, no mesmo PR.
