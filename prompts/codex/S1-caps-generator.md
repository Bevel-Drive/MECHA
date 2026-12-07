# S1 — Gerador de `mecha_caps.h`

> **Para quem envia:** 1 semana de Sênior. Não depende de nada (pode começar hoje).
> Desbloqueia S2, S3, S5, S6, S7.
> **Onde colocar:** sessão nova, com `AGENTS.md` do repositório carregado como contexto.

## Por que é ≥1 semana

Não é "gerar um header". É derivar o **contrato de capability** do `.gds` e o **contrato de
ABI** do `.ads`, com negação (`absent[]`), e provar que o resultado compila em dois mundos
radicalmente diferentes (x86-64 e ARM Thumb freestanding) — usando a sonda de ABI existente
como juiz.

## PROMPT (copiar daqui até o fim)

---

Você é um engenheiro sênior do projeto **MECHA** (framework que compila jogos para múltiplas
arquiteturas a partir de descrições declarativas de hardware).

**Leia antes de escrever qualquer linha**, nesta ordem:

1. `AGENTS.md` — regras invioláveis, têm precedência sobre esta tarefa
2. `docs/02-arquitetura.md` §4 e §5
3. `docs/specs/gds-spec.md` e `docs/specs/ads-spec.md`
4. `docs/specs/abi-spec.md` §2 (§2 é a tabela `MECHA_ABI_*`)
5. `docs/specs/portable-api.md` §1 (gating por capability)
6. `src/build/model.zig`, `src/build/plan.zig`, `src/build/resolver.zig`
7. `src/core/include/mecha/mecha_abi.h` e `targets/*/generated/mecha_caps.h` (exemplos manuais)

### Objetivo

Implementar `zig build caps -Dtarget-id=<id> [-Dprofile=...]`, que emite
`build/<family>/generated/mecha_caps.h` **a partir do `.ads` e do `.gds` já validados**,
substituindo os exemplos manuais de `targets/*/generated/`.

### Arquivos que você pode criar

- `src/build/emit/caps.zig`
- `tools/caps.zig`
- `tests/golden/caps/<target>.h` (goldens versionados)

### Arquivos que você pode editar

- `src/build/mecha_build.zig` (adicionar o submodulo `caps`)
- `build.zig` (executável `mecha-caps` + passo `caps`)
- `tests/unit/mecha_abi_contract.c` **somente** se precisar de um include path

### Arquivos proibidos nesta tarefa

- `src/build/model.zig` (se precisar de campo novo, **pare** e escreva `BLOQUEADO`)
- `targets/*/mecha.ads`, `targets/*/mecha.gds` (hardware não se muda por conveniência)
- `docs/specs/**`
- `src/core/include/mecha/mecha_ral.h`

### Contrato a satisfazer

1. **Determinismo.** Mesma entrada ⇒ bytes idênticos. O header leva um comentário com
   `caps_hash` vindo do `ToolchainPlan` (use `resolver.resolve`), nunca um timestamp.
2. **ABI, do `.ads`** (tabela de `docs/specs/abi-spec.md` §2): `MECHA_ABI_CHAR_BIT`,
   `MECHA_ABI_SIZE_T_BITS`, `MECHA_ABI_PTR_BITS`, `MECHA_ABI_MAX_ALIGN`,
   `MECHA_ABI_STACK_ALIGN`, `MECHA_ABI_ENDIAN_LITTLE`, `MECHA_ABI_HAS_FPU_IEEE754`,
   `MECHA_ABI_HAS_INT64`, `MECHA_ABI_HAS_HEAP`, `MECHA_ABI_FUNCTION_POINTER_IS_DATA_POINTER`,
   `MECHA_ABI_SUPPORTS_VARARGS`, `MECHA_TARGET_ID`.
   Derive cada uma do `.ads`; se um dado não existir no modelo, `BLOQUEADO` — **não invente**.
3. **Capabilities de vídeo, do `.gds`**, como macros de predicado em tempo de compilação:
   ```c
   #define MECHA_HAS_VIDEO_TILE_PLANES(n)        (n <= <planes[]>)
   #define MECHA_HAS_VIDEO_SPRITES_PER_LINE(n)   (n <= <sprites.max_per_scanline>)
   #define MECHA_HAS_VIDEO_PALETTE_ENTRIES(n)    (n <= <color.palette.entries|0>)
   #define MECHA_HAS_VIDEO_HSCROLL_PER_LINE      (1|0)
   #define MECHA_HAS_VIDEO_ALPHA_BLEND           (1|0)
   ```
   Efeito presente em `effects[]` ⇒ `1`. Efeito listado em `absent[]` ⇒ `0`.
   **Efeito em ambos é erro do `.ads`** — o validador já recusa, não duplique a checagem.
4. **Pipeline.** `#define MECHA_PIPELINE_MODEL MECHA_PIPELINE_<MODELO>` e as constantes
   `MECHA_PIPELINE_TILE_SPRITE_SCANLINE` etc. com valores estáveis (0..3).
5. **Resolução de vídeo.** `MECHA_VIDEO_WIDTH_PX`, `_HEIGHT_PX`, `_SCANLINES`,
   `_REFRESH_HZ_X100` (inteiro, centésimos: `5973` para 59.7275).
6. **Zero `#ifdef` de plataforma** no header gerado. Ele é dado, não código.
7. **O header gerado não pode ser editado à mão.** Primeira linha:
   `/* MECHA — mecha_caps.h GERADO. NAO EDITE. Gerador: src/build/emit/caps.zig */`

### Critérios de aceitação (execute e cole a saída no PR)

```sh
zig build check
zig build caps -Dtarget-id=mecha.host
zig build caps -Dtarget-id=nintendo.gba
zig build caps -Dtarget-id=sega.genesis

# determinismo
zig build caps -Dtarget-id=nintendo.gba && sha256sum build/gba/generated/mecha_caps.h
zig build caps -Dtarget-id=nintendo.gba && sha256sum build/gba/generated/mecha_caps.h
# (os dois hashes devem ser iguais)

# prova nos dois mundos, usando o header GERADO
cc -std=c99 -pedantic -Wall -Wextra -Werror -Wconversion \
   -Isrc/core/include -Ibuild/host/generated \
   tests/unit/mecha_abi_contract.c -o /tmp/abi_host && /tmp/abi_host

zig cc -target thumb-freestanding-eabi -std=c99 -pedantic -Wall -Wextra -Werror \
   -Isrc/core/include -Ibuild/gba/generated \
   -c tests/unit/mecha_abi_contract.c -o /tmp/abi_gba.o
```

E os goldens: `tests/golden/caps/*.h` versionados, com teste que compara byte a byte.

### Testes que você precisa escrever

1. `caps` do host contém `MECHA_ABI_ENDIAN_LITTLE 1` e `MECHA_TARGET_ID "mecha.host"`.
2. `caps` do Genesis contém `MECHA_ABI_ENDIAN_LITTLE 0` e `MECHA_HAS_VIDEO_SPRITES_PER_LINE(21) == 0`.
3. `MECHA_HAS_VIDEO_ALPHA_BLEND` é `0` no Genesis (está em `absent[]`).
4. Emissão determinística (duas emissões, bytes iguais).
5. Golden byte-a-byte para os 3 alvos.

### Proibições específicas

- **Não invente capability.** Toda macro emitida tem que corresponder a um campo do `.gds`
  ou do `.ads`. Se você precisar de um campo que não existe, responda `BLOQUEADO`.
- Não use `std.fmt.allocPrint` em loop quente sem arena — use a arena do `main`.
- Não escreva o header por `@embedFile` de template com substituição de string: emita
  diretamente pelo writer, como `src/build/emit/schema.zig` faz.
- Não duplique a tabela de capabilities: importe `src/build/capabilities.zig`.

### Se estiver bloqueado

Responda exatamente:

```
BLOQUEADO: <motivo em uma frase>
1. <decisão ou campo que falta>
2. <arquivo de spec a alterar>
```

E pare. Isso é sucesso, não falha.

### Formato do relatório final

```
Spec: docs/specs/abi-spec.md §2, gds-spec.md §3.3-3.8
Arquivos: <lista>
Mudança: <uma frase>
Risco: <o que pode quebrar e como você sabe que não quebrou>
Não fiz: <o que ficou de fora e por quê>
Verificação: <os comandos que passaram>
```

Máximo 8 linhas. Sem resumo do projeto, sem "próximos passos".

---

## Como auditar este PR (checklist do labeler)

- [ ] O header gerado tem `caps_hash` e **nenhum** timestamp/data.
- [ ] `MECHA_HAS_VIDEO_ALPHA_BLEND` é 0 no Genesis e 1 no GBA (confira contra `absent[]`).
- [ ] Nenhuma macro nova que não apareça em `docs/specs/abi-spec.md` §2 nem no `.gds`.
- [ ] O header compila em `thumb-freestanding-eabi` — se o agente só testou no host, é
      aprovação falsa.
- [ ] Os goldens foram **gerados**, não escritos à mão (compare com a saída do comando).
- [ ] Nenhum arquivo em `targets/*/generated/` foi mantido como "fallback".
- [ ] `git diff --stat` só toca os arquivos permitidos.

## Sinais de slop

| Sinal | Por quê |
|---|---|
| Macro `MECHA_HAS_*` para capability que não existe no schema | ADR 0006, pecado capital |
| Header com `#if defined(__arm__)` | o header é dado, não código |
| Teste que compara o header consigo mesmo | tautológico |
| `build.zig` com flag de compilador hardcoded | ToolchainPlan é a única fonte |
| Golden escrito à mão em vez de gerado | fóssil que ninguém sabe atualizar |
