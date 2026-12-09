/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — MECHA Source-Level ABI (mecha.abi/1).
 *
 * Norma: docs/specs/abi-spec.md
 * Fatos do alvo: mecha_caps.h (gerado pelo mecha-build, NUNCA editar a mao)
 *
 * Este header NAO contem codigo especifico de plataforma. Ele apenas torna
 * verificaveis, em compile-time, as regras R1..R14 da MSL.
 */
#ifndef MECHA_ABI_H
#define MECHA_ABI_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

/* Gerado por `mecha build --target <alvo>`. Define MECHA_ABI_* e MECHA_HAS_*. */
#include <mecha_caps.h>

#ifdef __cplusplus
extern "C" {
#endif

#define MECHA_ABI_VERSION 1

/* ---------------------------------------------------------------------------
 * Assercao estatica em C99 (sem _Static_assert).
 * Uso: MECHA_ABI_STATIC_ASSERT(expr, identificador_unico);
 * ------------------------------------------------------------------------ */
#define MECHA_ABI_STATIC_ASSERT(condition, identifier) \
  typedef char mecha_abi_static_assert_##identifier[(condition) ? 1 : -1]

/* ---------------------------------------------------------------------------
 * R1 — char tem 8 bits. Pre-requisito de alvo, nao opcao.
 * ------------------------------------------------------------------------ */
MECHA_ABI_STATIC_ASSERT(MECHA_ABI_CHAR_BIT == 8, char_is_8_bits);

/* ---------------------------------------------------------------------------
 * R4 — mecha_size_t cobre a maior regiao de memoria do .ads.
 * ------------------------------------------------------------------------ */
#if MECHA_ABI_SIZE_T_BITS == 16
typedef uint16_t mecha_size_t;
#elif MECHA_ABI_SIZE_T_BITS == 32
typedef uint32_t mecha_size_t;
#elif MECHA_ABI_SIZE_T_BITS == 64
typedef uint64_t mecha_size_t;
#else
#  error "MECHA_ABI_SIZE_T_BITS invalido em mecha_caps.h (esperado 16, 32 ou 64)"
#endif

typedef int32_t mecha_fix16_t; /* Q16.16: usado onde nao ha FPU IEEE-754 (R12) */

/* ---------------------------------------------------------------------------
 * R12 — float so existe com FPU IEEE-754.
 * ------------------------------------------------------------------------ */
#if MECHA_ABI_HAS_FPU_IEEE754
typedef float mecha_real_t;
#else
/* Alvos sem FPU: mecha_real_t e ponto fixo. Nao ha float no codigo portatil. */
typedef mecha_fix16_t mecha_real_t;
#endif

/* ---------------------------------------------------------------------------
 * R10 — alinhamento declarado, sempre a partir de MECHA_ABI_MAX_ALIGN.
 * ------------------------------------------------------------------------ */
#if defined(__GNUC__) || defined(__clang__)
#  define MECHA_ABI_ALIGNAS(byte_count) __attribute__((aligned(byte_count)))
#  define MECHA_ABI_PACKED __attribute__((packed))
#  define MECHA_ABI_ALIGNAS_SUPPORTED 1
#elif defined(__SDCC)
   /* SDCC alinha por secao; ver abi-spec R10 antes de usar buffer de hardware. */
#  define MECHA_ABI_ALIGNAS(byte_count)
#  define MECHA_ABI_PACKED
#  define MECHA_ABI_ALIGNAS_SUPPORTED 0
#else
#  define MECHA_ABI_ALIGNAS(byte_count)
#  define MECHA_ABI_PACKED
#  define MECHA_ABI_ALIGNAS_SUPPORTED 0
#endif

/* ---------------------------------------------------------------------------
 * R5 — endianness explicita. Nenhum cast de ponteiro, nenhuma union.
 * ------------------------------------------------------------------------ */

static inline uint16_t mecha_load_be16(const uint8_t *bytes)
{
  return (uint16_t)(((uint16_t)bytes[0] << 8) | (uint16_t)bytes[1]);
}

static inline uint32_t mecha_load_be32(const uint8_t *bytes)
{
  return ((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16)
       | ((uint32_t)bytes[2] << 8)  |  (uint32_t)bytes[3];
}

static inline void mecha_store_be16(uint8_t *bytes, uint16_t value)
{
  bytes[0] = (uint8_t)((value >> 8) & 0xFFU);
  bytes[1] = (uint8_t)(value & 0xFFU);
}

static inline void mecha_store_be32(uint8_t *bytes, uint32_t value)
{
  bytes[0] = (uint8_t)((value >> 24) & 0xFFU);
  bytes[1] = (uint8_t)((value >> 16) & 0xFFU);
  bytes[2] = (uint8_t)((value >> 8) & 0xFFU);
  bytes[3] = (uint8_t)(value & 0xFFU);
}

static inline uint16_t mecha_load_le16(const uint8_t *bytes)
{
  return (uint16_t)((uint16_t)bytes[0] | ((uint16_t)bytes[1] << 8));
}

static inline uint32_t mecha_load_le32(const uint8_t *bytes)
{
  return (uint32_t)bytes[0] | ((uint32_t)bytes[1] << 8)
       | ((uint32_t)bytes[2] << 16) | ((uint32_t)bytes[3] << 24);
}

static inline void mecha_store_le16(uint8_t *bytes, uint16_t value)
{
  bytes[0] = (uint8_t)(value & 0xFFU);
  bytes[1] = (uint8_t)((value >> 8) & 0xFFU);
}

static inline void mecha_store_le32(uint8_t *bytes, uint32_t value)
{
  bytes[0] = (uint8_t)(value & 0xFFU);
  bytes[1] = (uint8_t)((value >> 8) & 0xFFU);
  bytes[2] = (uint8_t)((value >> 16) & 0xFFU);
  bytes[3] = (uint8_t)((value >> 24) & 0xFFU);
}

/* ---------------------------------------------------------------------------
 * R8 — struct por valor somente ate 8 bytes.
 * ------------------------------------------------------------------------ */
#define MECHA_ABI_BY_VALUE_MAX_BYTES 8

/* ---------------------------------------------------------------------------
 * Capabilities derivadas da ABI (para uso em MECHA_HAS_* e no codigo portatil).
 * ------------------------------------------------------------------------ */
#define MECHA_HAS_HEAP (MECHA_ABI_HAS_HEAP)
#define MECHA_HAS_INT64 (MECHA_ABI_HAS_INT64)
#define MECHA_HAS_FLOAT (MECHA_ABI_HAS_FPU_IEEE754)

#ifdef __cplusplus
}
#endif

#endif /* MECHA_ABI_H */
