# Spec: `.mts` — MECHA Tile Set (artefato de build)

Implementação: `src/tool/asset_format.zig` · Produtor: `tools/assets.zig` · Consumidor: RAL do alvo

---

## 1. O que é

`.mts` é o **intermediário de build** entre o pipeline de assets e a RAL de cada alvo:
paleta quantizada + tiles já empacotados no formato que o `.gds` declara.

**Não é lido em runtime pelo jogo.** O jogo consome o `.mts` durante o build; o binário do
alvo leva os bytes finais. Isso mantém o alvo sem parser de arquivo e sem dependência de
`stdio`.

## 2. Layout

Little-endian, header de 24 bytes.

| Offset | Tam | Campo | Notas |
|---|---|---|---|
| 0 | 4 | `magic` | `"MTS1"` |
| 4 | 1 | `version` | 1 |
| 5 | 1 | `tile_format` | 0 = planar, 1 = chunky |
| 6 | 1 | `bits_per_pixel` | 4 ou 8 |
| 7 | 1 | `plane_count` | igual a `bits_per_pixel` |
| 8 | 1 | `tile_width` | 8 |
| 9 | 1 | `tile_height` | 8 |
| 10 | 2 | `palette_entries` | ≤ 256 |
| 12 | 4 | `tile_count` | |
| 16 | 4 | `payload_bytes` | |
| 20 | 4 | `checksum` | soma de paleta + payload, mod 2³² |
| 24 | n·3 | `palette` | RGB8 por entrada |
| … | … | `payload` | tiles empacotados |

## 3. Regras

1. **Checksum obrigatório.** `parse` recusa `BadChecksum`; adulteração de um byte de payload
   é detectada.
2. **`tile_format` é semântica, não dica.** Planar (bitplanes separados, MSB à esquerda) e
   chunky (pixels contíguos, nibble alto = pixel da esquerda) produzem bytes diferentes para
   a mesma imagem. A CI compara Genesis (planar) com GBA (chunky) e **falha se forem iguais**
   — igualdade significaria que o format foi ignorado.
3. **Dimensões múltiplas de 8.** O produtor recusa imagem que não seja múltipla de 8×8 em vez
   de cortar em silêncio.
4. **Índice 0 é transparência** quando `color.palette.index_zero_is_transparent` é verdadeiro
   no `.gds`; a cor 0 da paleta é reservada e não recebe cor quantizada.
5. **Determinismo.** Quantização em aritmética inteira (MSL R12) e ordenação canônica por
   RGB empacotado: o mesmo PNG gera os mesmos bytes em x86-64 e ARM64.
6. **Versão.** Mudança de layout ⇒ `version` nova + migração. O consumidor recusa versão
   desconhecida (`BadVersion`).

## 4. Por que não usar PNG direto no alvo

- PNG exige inflate: ~1 KB de código e RAM que o alvo não tem (Genesis tem 64 KiB total).
- A paleta do PNG não é a paleta do hardware; a conversão precisa acontecer no build.
- O tile planar do Genesis não existe em nenhum formato de imagem de PC.

## 5. Fora de escopo nesta versão

- `tiles.format: packed`
- bit depth 16 no PNG de origem
- atlas / folha de sprites (o `.mts` representa um tileset, não um pacote de sprites)
