# Revisão técnica — 2026-12

> **Escopo:** todo o código do repositório no commit `d1e4548` (18 commits). Revisão com
> duas lentes: arquitetura de engine (game loop, camadas, lifecycle, determinismo) e
> disciplina de evidência (o que foi *provado* versus o que foi apenas *assumido*).
>
> **Método:** leitura do código + reprodução dos defeitos. Todo achado abaixo foi
> executado, não deduzido. Onde não foi possível reproduzir, está dito.

---

## Resumo

| Severidade | Achados | Corrigidos nesta revisão |
|---|---|---|
| S1 — corrupção / saída errada | 3 | 3 |
| S2 — contrato ou norma violada | 2 | 1 (1 parcial) |
| S3 — dívida com risco futuro | 12 | 0 (backlog) |

O achado mais importante não é um bug: é que **os testes provavam determinismo, não
correção**. O jogo renderizava a imagem errada de forma perfeitamente determinística.

---

## S1 — Corrigidos

### S1.1 — `draw_plane` sem wrap do mapa: cisalhamento e leitura fora do array

`targets/host_soft/ral/ral.c`

```c
const int32_t tile_col = world_x / 8;   // sem % MAP_COLS
```

`scroll_x` é normalizado para `[0, 512)` e a tela tem 320 px, então `world_x` chega a 831 e
`tile_col` a 103 — mas o mapa tem 64 colunas. O índice `row*64 + col` lê a **linha seguinte**:
a imagem cisalha em diagonal. Com `scroll_y > 0` e `row` próximo do fim, o índice passa de
2047 e lê fora de `g_map`.

**Reprodução (antes da correção):**

```
scroll=500  x=16 -> 3   esperado 2   (coluna 64 leu a linha 1)
```

**Correção:** `% MECHA_HOST_SOFT_MAP_ROWS` / `% MECHA_HOST_SOFT_MAP_COLS`.
**Regressão:** `targets/host_soft/conform/layers.c`, rodado no CI. Com o código antigo o teste
sai com `1`; com o novo, `0`.

### S1.2 — Plano B nunca carregado apagava o plano A

`targets/host_soft/games/bounce.c` + `ral.c`

Um plano cujo mapa nunca foi enviado fica todo zero, ou seja, **tile 0 em todo lugar**. Em
`bounce.c`, tile 0 era o tijolo (opaco na maioria dos pixels). Resultado: o plano B pintava
por cima do plano A, e a borda do mapa nunca aparecia na tela.

**Reprodução:** com apenas o plano A carregado, o pixel da coluna 0 (borda) saía `1` em vez de
`2`.

**Por que nenhum teste pegou:** o CI verificava determinismo (duas execuções iguais) e que o
jogador saía da posição inicial. A imagem podia estar completamente errada e ainda assim ser
determinística.

**Correção:** tile 0 passou a ser **vazio** (todos os pixels 0 = transparente) e o plano B é
enviado explicitamente com mapa vazio. O hash do frame mudou de `e94d699d` para `4aad2ff0` —
prova de que a imagem realmente mudou.

### S1.3 — `quantize` devolvia índices não inicializados

`src/tool/quantize.zig`

```zig
.indices = try allocator.alloc(u8, pixel_count),   // alloc NAO zera
```

Alcançável com imagem inteira transparente (ou vazia): `colors.len == 0`. A saída era lixo de
heap — golden não determinístico e leitura de memória não inicializada.

**Correção:** `@memset(indices, 0)`.

---

## S2 — Contrato e norma

### S2.1 — PNG forçava o índice 0 como transparente (corrigido)

`src/tool/png.zig` fazia `pixels[..+3] = (index == 0) ? 0 : 255`. PNG tem `tRNS` justamente
para isso; a regra hardcoded **corrompe qualquer paleta em que o índice 0 é uma cor real.**

**Correção:** `tRNS` implementado para `color_type 3`; a heurística removida. A fixture
`tests/assets/indexed_8x8.png` foi regenerada **com** `tRNS`, para que o teste continue
provando o caminho certo.

Pendente: `tRNS` para `color_type 0` e `2` (cor única transparente) — backlog.

### S2.2 — Validações perdidas na migração JSON Schema → tipos Zig (parcial)

Quando o JSON Schema foi removido (ADR 0008), as restrições declarativas que só existiam
nele não foram reescritas em `validateAds`/`validateGds`:

| Restrição do schema antigo | Ainda validada? |
|---|---|
| `toolchain.freestanding` = `const true` | ❌ **não** |
| `meta.references` `minItems: 1` | ❌ **não** |
| `meta.release_year` 1972–2100, `generation` 1–9 | ❌ **não** |
| `limits` `minItems: 1` | ❌ **não** |
| `planes[].entry_layout` `minItems: 1` | ⚠️ indiretamente (só se `entry_bits > 0`) |
| `toolchain.c_standard` = `"c99"` | ✅ sim |

**Prova de que importa:** `targets/host_soft/mecha.ads` declara `freestanding = false`, e
nada reclama — porque a regra sumiu junto com o schema. O alvo passa em `zig build validate`.

**Pendência de decisão:** ou `freestanding` volta a ser obrigatório (e o `host_soft` é
corrigido), ou o campo vira descritivo e a spec é atualizada. As outras quatro são só
adicionar checagem.

---

## S3 — Dívida registrada em `docs/issues-backlog.md`

| # | Achado | Risco |
|---|---|---|
| 1 | `abi_report.zig` duplica o layout de `mecha_abi_probe.h` | drift silencioso derruba a conformidade |
| 2 | `size_t` diverge entre `host` (64) e `host_soft` (32) na mesma máquina | duas ABIs para o mesmo hardware |
| 3 | `MECHA_ABI_HAS_HEAP 1` sem `mecha_alloc` | capability declarada e inexistente |
| 4 | Sem `delta_time` na API | jogos hardcodam por frame; 59,9227 ≠ 60 |
| 5 | `priority` do sprite ignorado pela RAL | sprite coberto em jogo real |
| 6 | `docs/02` promete ECS/cena/render commands no core | expectativa errada em quem lê |
| 7 | `portable-api.md` §5 usa `size_t` na assinatura | viola a MSL R3 |
| 8 | `portable-api.md` não documenta `video_upload_map` | spec atrasada em relação ao contrato |
| 9 | checksum do relatório não cobre `report_version` | mudança de versão não invalida |
| 10 | `asset_format.parse` mistura payload emprestado e paleta alocada | lifetime fácil de errar |
| 11 | `video_upload_tiles`/`set_palette` ignoram o `slot` | slot errado falha em silêncio |
| 12 | `tilepack` sem 1/2 bpp chunky; `png` sem tRNS em 0/2, sem 16-bit, sem Adam7 | cobertura de assets |

---

## Observações arquiteturais

Nem tudo é bug. Estas são decisões que a revisão questiona.

**1. O jogo não tem passo de tempo.** `mecha_core_end_frame()` conta frames e espera vblank,
mas não existe `delta_time`. Um jogo que escreve `x += 2` anda mais rápido em 60 Hz que em
59,9227 Hz. O projeto inteiro é construído sobre "a taxa não é 60" e a API não dá ferramenta
para lidar com isso. **É o gap de design mais importante do núcleo hoje.**

**2. Não existe camada desabilitada.** O RAL desenha todo plano, sempre. Foi o que causou
S1.2. Engines reais têm `layer.visible`. Aqui, "não carregado" tem semântica implícita
(tile 0), e semântica implícita foi exatamente o que produziu o bug.

**3. Render imediato, sem buffer de comandos.** `video_draw_sprite` grava no estado e
`end_frame` compõe. Funciona, mas a ordem de submissão vira ordem de desenho — e o `.gds`
declara `priority`, que é ignorada. Um command buffer permitiria ordenar sem mudar a API.

**4. O núcleo é 103 linhas.** Isso é bom. Mas `docs/02-arquitetura.md` promete ECS, cena,
matemática e áudio abstrato. Ou o doc é aspiracional (e deve dizer isso), ou o core vai crescer
sem contrato.

**5. O contrato da RAL cresceu duas vezes em um dia.** `video_upload_map` e `palette_entries`
viraram `u16` na primeira implementação real. Isso é saudável — o contrato estava errado e o
código provou — mas mostra que a spec foi escrita sem uma RAL concreta em mente. **A segunda
RAL (GBA) vai revelar mais.** Vale tratar o contrato como v0.9 até a segunda implementação.

---

## O que a revisão valida

Nem só de defeito vive uma revisão. O que **resistiu** ao teste:

- **O `.gds` é autoridade.** Os dois `#error` de divergência (largura, altura, paleta) pegam
  mudança de dado sem mudança de RAL. Funcionou.
- **Determinismo do pipeline de assets.** Quantização inteira, ordenação canônica: hash
  estável entre execuções e entre máquinas.
- **Falha de build em capability ausente.** `MECHA_HAS_TILE_PIPELINE` em alvo `rasterizer_*`
  remove o header. É o ADR 0006 funcionando na prática.
- **A RAL é completa por construção.** O compilador não deixa faltar função da struct.
- **O núcleo compila em ARM freestanding sem tocar libc.** Verificado com `nm -u`.

---

## Regra que esta revisão sugere

> Todo teste que só compara duas execuções do mesmo binário prova **determinismo**, não
> **correção**. Para cada caso de conformidade, pergunte: *qual valor observado provaria que
> isto está certo?*

`layers.c` existe por causa disso: ele afirma valores de pixel, não apenas igualdade entre
execuções.
