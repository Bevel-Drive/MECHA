# Template de tarefa

Copie, preencha, cole. Uma tarefa = um PR = ≤ 400 linhas de implementação.

---

```markdown
## Tarefa: <id curto, ex.: ral-gba-vdp-tile-upload>

**Spec autorizadora:** docs/specs/<arquivo>.md §<seção>

**Contexto mínimo (2 linhas):**
<por que esta tarefa existe e o que ela desbloqueia>

**Arquivos permitidos (SOMENTE estes):**
- <caminho/arquivo.c>
- <caminho/arquivo.h>
- <caminho/teste.c>

**Contrato a satisfazer:**
- <comportamento observável 1>
- <comportamento observável 2>
- Limites: <bytes, ciclos, sprites/linha — citados do .ads/.gds>

**Fora de escopo (não toque):**
- src/build/**
- schemas/**
- qualquer outro alvo

**Definição de pronto:**
- [ ] `python3 tools/validate.py` sem erro
- [ ] `zig build test`
- [ ] conformidade nível <1|2> do alvo <x> passa
- [ ] nenhum símbolo novo fora de <header>
- [ ] nenhum `#ifdef` de plataforma

**O que fazer se estiver bloqueado:**
Responda `BLOQUEADO: <motivo>` e liste as decisões que faltam. Não invente.
```

---

## Exemplo preenchido

```markdown
## Tarefa: ral-gba-vdp-tile-upload

**Spec autorizadora:** docs/specs/gds-spec.md §3.3 e §3.6

**Contexto mínimo:**
A RAL do GBA precisa subir tiles chunky 4bpp para a VRAM sem alocar. É o pré-requisito
do modo 0.

**Arquivos permitidos (SOMENTE estes):**
- targets/gba/ral/video.c
- targets/gba/ral/video.h
- tests/conformance/gba/tile_upload.c

**Contrato a satisfazer:**
- `mecha_gba_video_upload_tiles(slot, data, bytes)` copia via DMA3 quando o tamanho é
  múltiplo de 4, caso contrário via CPU.
- Slot vem de `vram.layout` do `.gds` (`tile_area_4bpp`, offset 0x00000, 0x10000 bytes).
- Falha de slot inválido = `mecha_ral_fatal` com id do slot (não há retorno).
- Tempo: ≤ 1 frame para 32 KiB, medido em conformidade.

**Fora de escopo:**
- modo bitmap, OAM, paleta
- src/build/**

**Definição de pronto:**
- [x] validate
- [x] zig build test
- [ ] conformidade nível 2: `gds_vram_layout_slots_do_not_overlap` passa
- [ ] sem símbolo novo fora de mecha_ral.h
```
