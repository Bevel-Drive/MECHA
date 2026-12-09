/* SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0 */
/* MECHA — contrato da MSL (mecha.abi/1). Roda no host e compila (nao linka)
 * em qualquer alvo. docs/specs/afi-spec.md R1..R14.
 *
 * Exit code = numero de falhas (0 = passou).
 */
#include <mecha/mecha_abi.h>

/* --- R1: char de 8 bits ------------------------------------------------ */
MECHA_ABI_STATIC_ASSERT(MECHA_ABI_CHAR_BIT == 8, msl_char_is_8_bits);

/* --- R3: larguras exatas existem e tem o tamanho prometido ------------- */
MECHA_ABI_STATIC_ASSERT(sizeof(uint8_t)  == 1, msl_uint8_is_1_byte);
MECHA_ABI_STATIC_ASSERT(sizeof(uint16_t) == 2, msl_uint16_is_2_bytes);
MECHA_ABI_STATIC_ASSERT(sizeof(uint32_t) == 4, msl_uint32_is_4_bytes);
MECHA_ABI_STATIC_ASSERT(sizeof(int16_t)  == 2, msl_int16_is_2_bytes);

/* --- R4: mecha_size_t cabe a maior regiao declarada no .ads ------------- */
MECHA_ABI_STATIC_ASSERT(sizeof(mecha_size_t) * 8U == (unsigned)MECHA_ABI_SIZE_T_BITS,
                        msl_size_t_matches_caps);

/* --- R8: struct por valor ate 8 bytes ---------------------------------- */
MECHA_ABI_STATIC_ASSERT(MECHA_ABI_BY_VALUE_MAX_BYTES == 8, msl_by_value_limit_is_8);

/* --- R10: alinhamento declarado nao excede o maximo do alvo ------------- */
MECHA_ABI_STATIC_ASSERT(MECHA_ABI_MAX_ALIGN >= 1, msl_max_align_is_sane);
MECHA_ABI_STATIC_ASSERT(MECHA_ABI_MAX_ALIGN <= 64, msl_max_align_is_sane_upper);
MECHA_ABI_STATIC_ASSERT((MECHA_ABI_MAX_ALIGN & (MECHA_ABI_MAX_ALIGN - 1)) == 0,
                        msl_max_align_is_power_of_two);

/* --- R11: ponteiro de funcao e ponteiro de dados sao coisas distintas -- */
#if MECHA_ABI_FUNCTION_POINTER_IS_DATA_POINTER
MECHA_ABI_STATIC_ASSERT(MECHA_ABI_PTR_BITS == 32 || MECHA_ABI_PTR_BITS == 64,
                        msl_flat_pointer_requires_wide_bus);
#endif

/* --- R12: se nao ha FPU IEEE-754, mecha_real_t e inteiro --------------- */
#if MECHA_ABI_HAS_FPU_IEEE754
MECHA_ABI_STATIC_ASSERT(sizeof(mecha_real_t) == sizeof(float), msl_real_is_float);
#else
MECHA_ABI_STATIC_ASSERT(sizeof(mecha_real_t) == sizeof(int32_t), msl_real_is_fix16);
#endif

/* --- R5: helpers de endianness (verificacao em runtime) ---------------- */
static int msl_check_endianness(void)
{
  uint8_t buffer[4];
  int failures = 0;

  mecha_store_be32(buffer, 0x11223344UL);
  failures += (buffer[0] != 0x11U);
  failures += (buffer[3] != 0x44U);
  failures += (mecha_load_be32(buffer) != 0x11223344UL);

  mecha_store_le32(buffer, 0x11223344UL);
  failures += (buffer[0] != 0x44U);
  failures += (buffer[3] != 0x11U);
  failures += (mecha_load_le32(buffer) != 0x11223344UL);

  mecha_store_be16(buffer, 0xCAFEU);
  failures += (mecha_load_be16(buffer) != 0xCAFEU);

  mecha_store_le16(buffer, 0xCAFEU);
  failures += (mecha_load_le16(buffer) != 0xCAFEU);

  return failures;
}

int main(void)
{
  return msl_check_endianness();
}
