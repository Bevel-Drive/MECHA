# Estilo de código — C99

## 1. Dialeto

- **C99 freestanding**, sem exceções. Nada de C11 (`_Generic`, `_Static_assert`, `threads.h`)
  no `mecha-core`. Alvos `certified` devem compilar com `-std=c99 -pedantic`.
- Headers incluídos: `<stdint.h>`, `<stddef.h>`, `<stdbool.h>`, `<limits.h>`.
  **Proibidos** no core: `<stdio.h>`, `<stdlib.h>`, `<string.h>`, `<time.h>`, `<math.h>`.
  (`memcpy`/`memset` vêm de `mecha/memory.h`, implementados por alvo.)
- `float` só com `MECHA_HAS_FPU`. `double` nunca.
- Sem VLA. Sem `alloca`. Sem recursão no core (pilhas de 512 bytes em Genesis).

## 2. Formatação

- 2 espaços, sem tabs. Largura 100.
- Chaves na mesma linha (K&R), **sempre** presentes, inclusive em um comando.
- `snake_case` para funções/variáveis, `MECHA_UPPER` para macros e enum values.
- Declarações no topo do bloco mais próximo do uso (C99 permite; use).
- `const` em todo parâmetro que não é mutado. `const` em todo ponteiro que não é nulo.

```c
static bool mecha_tile_size_is_valid(mecha_tile_size_t size)
{
  if (size.tiles_wide == 0U || size.tiles_high == 0U) {
    return false;
  }
  return size.tiles_wide <= MECHA_TILE_MAX_WIDE
      && size.tiles_high <= MECHA_TILE_MAX_HIGH;
}
```

## 3. Tipos e conversões

- Larguras explícitas sempre: `uint8_t`, `int16_t`, `uint32_t`. Nunca `int` em struct
  persistida ou em aritmética de endereço.
- Toda conversão que reduz largura é explícita, com `static_cast` equivalente em C:
  `(uint8_t)value`. Compilar com `-Wconversion -Wsign-conversion` no CI.
- `size_t` só para tamanho de objeto no host. Em alvo, `mecha_size_t` (= `uint32_t` ou
  `uint16_t` conforme o `.ads`) para economizar registro.
- Endereços de hardware: `volatile uint16_t *const vdp_data = (volatile uint16_t *)0xC00000;`
  só dentro de `src/ral/<alvo>/`, **nunca** no core.

## 4. Constantes de build

Toda decisão de plataforma vem de `build/<target>/generated/mecha_caps.h`, gerado.

```c
#include "mecha_caps.h"

#if MECHA_HAS_VIDEO_TILE_PLANES(2)
  /* ... */
#else
#  error "este arquivo exige 2 planos de tile; veja targets/<t>/mecha.gds video.planes"
#endif
```

Proibido: `#ifdef __GBA__`, `#ifdef _WIN32`, `#if defined(TARGET_GENESIS)`.

## 5. Erros e asserções

- `MECHA_ASSERT(cond)` compila para nada em release; em debug, chama
  `mecha_ral_fatal(cond, __FILE__, __LINE__)` — nunca `abort()`.
- `MECHA_STATIC_ASSERT(cond, msg)` para invariantes de struct (`offsetof`, tamanho).
- Retorno `mecha_status` só onde a falha é recuperável **e** o alvo tem caminho de
  recuperação. Em console, falha de asset é `mecha_ral_fatal` com ID do asset.
- Nunca `(void)result` para silenciar retorno.

## 6. Comentários

Comentário explica **por que**, nunca **o que**. Se o código precisa de "o que", o nome está
errado.

```c
/* ❌ */ x += 1; /* incrementa x */
/* ✅ */ frame_count += 1U; /* avança mesmo em vblank perdido: o jogo conta frames lógicos */

/* ❌ */ /* esta função faz o upload dos tiles */
/* ✅ */ /* VDP exige paridade de 2 bytes; o +1 cobre tile de tamanho ímpar */
```

- `TODO` só no formato `TODO(#123): motivo`. Sem issue, CI falha.
- Nenhum bloco de comentário "autor / data / versão" — o git tem isso.
- Nenhum comentário que descreve a spec inteira; link para o arquivo.

## 7. Estruturas e ABI

- Structs do core com layout estável declarado: `MECHA_STATIC_ASSERT(sizeof(x) == N, ...)`.
- Ordem de campos: maiores primeiro (reduz padding em 16/32 bits).
- Nenhum `#pragma pack` no core; usar `mecha_packed` só em parsing de arquivo.
- Campos de bit (`uint8_t x : 3`) proibidos: ordem é dependente de compilador.

## 8. Proibições verificadas por CI

`strcpy`, `sprintf`, `malloc`, `free`, `printf` (fora de `mecha_ral_debug_*`),
`atoi`, `exit`, `goto` (exceto `goto cleanup` único no fim de função com recurso),
variável global mutável (exceto `mecha_ral` e o estado de arena, declarados explicitamente),
`static` mutável em header.
