# S4 — Pipeline de assets v1

> **Para quem envia:** 2 semanas de Sênior. Sem dependências — pode começar hoje, em paralelo
> com S1/S2. Não toca em `src/core`, então não colide com ninguém.

## Por que é 2 semanas

Ler PNG sem dependência externa significa **escrever um inflate** (RFC 1951) em Zig. Isso é
uma semana por si. A outra semana é quantização de paleta determinística entre arquiteturas
(median cut com inteiros, não `float`), empacotamento planar **e** chunky, e goldens estáveis.

## PROMPT (copiar daqui até o fim)

---

Você é engenheiro sênior do projeto **MECHA**. Leia antes de escrever:

1. `AGENTS.md` (precedência)
2. `docs/adr/0008-formatos-e-stack-fechada.md` — **a stack é fechada: Zig, C, Lua, asm**
3. `docs/specs/gds-spec.md` §3.3 (formato de tile: planar, chunky, packed) e §3.2 (paleta)
4. `src/build/model.zig` (`Tiles`, `Palette`)
5. `src/build/emit/caps.zig` (se já existir) e `src/build/plan.zig`

### Objetivo

`zig build assets -Dtarget-id=<id> -Dassets=assets/` que converte PNGs indexados em
**tilesets** prontos para o alvo, no formato que o `.gds` declara:

- decodificar PNG (8-bit, color type 0/2/3/4/6) — **implementando inflate e os filtros**;
- quantizar para a paleta do alvo (`color.palette.entries`, `bits_per_channel`,
  `channel_order`), produzindo a paleta final + índices;
- empacotar tiles em `planar` (bitplanes separados) ou `chunky` (pixels contíguos), na
  ordem e granularidade que `tiles.format` / `tiles.bit_depth` exigirem;
- emitir um arquivo de saída **documentado** (`build/<family>/assets/<nome>.mts`) com
  header verificável e checksum.

### Arquivos que você pode criar

- `src/tool/png.zig` — decoder PNG + inflate
- `src/tool/png_test_data.zig` ou `tests/assets/*.png` (fixtures pequenas, versionadas)
- `src/tool/quantize.zig` — median cut inteiro
- `src/tool/tilepack.zig` — planar/chunky/packed
- `src/tool/asset_format.zig` — header `.mts` + checksum
- `tools/assets.zig` — CLI
- `src/tool/mecha_tool.zig` — raiz do módulo

### Arquivos que você pode editar

- `build.zig` (executável `mecha-assets` + passo `assets`)

### Proibidos

- `src/build/model.zig`, `docs/**`, `src/core/**`, `targets/*/mecha.ads|gds`
- Qualquer dependência externa (zlib, stb, lodepng, `@cImport` de zlib). `build.zig.zon`
  deve continuar com `.dependencies = .{}`
- Qualquer arquivo `.py`, `.js`, `.rs`

### Contrato

1. **Inflate correto**: suporte os 3 tipos de bloco (stored, fixed Huffman, dynamic Huffman),
   códigos de comprimento >= 258 e distância até 32768. Teste com vetores conhecidos da
   RFC 1951, não só com o PNG que você gerou.
2. **Filtros PNG**: os 5 (None, Sub, Up, Average, Paeth), com `bpp` correto por color type.
3. **Sem ambiguidade de cor**: `color.palette.index_zero_is_transparent` do `.gds` decide se
   o índice 0 é transparente. Não assuma.
4. **Quantização determinística entre arquiteturas**: nada de `float`. Use aritmética
   inteira (média em espaço linear de 16 bits é aceitável, desde que a fórmula esteja
   documentada em comentário **de por quê**). O mesmo PNG tem que gerar os mesmos bytes em
   x86-64 e ARM64.
5. **Empacotamento planar**: os bitplanes são `plane_order` do `.gds`, um bit por plano, na
   ordem declarada. Um teste com padrão de bits conhecido (`0b1010`) prova a ordem.
6. **Checksum** do `.mts`: soma dos bytes do payload, header fixo e versionado.
7. **Nenhum asset é lido em runtime**: o pipeline roda no build.

### Critérios de aceitação

```sh
zig build check
zig build assets -Dtarget-id=nintendo.gba
zig build assets -Dtarget-id=sega.genesis

# determinismo entre execucoes
zig build assets -Dtarget-id=sega.genesis && sha256sum build/genesis/assets/*.mts
zig build assets -Dtarget-id=sega.genesis && sha256sum build/genesis/assets/*.mts
# hashes identicos
```

### Testes obrigatórios

1. Inflate: bloco stored, bloco fixed-Huffman e bloco dynamic-Huffman decodificam vetores
   conhecidos.
2. Filtros PNG: cada um dos 5 filtros, com `bpp=1` e `bpp=3`.
3. PNG de 2×2 com 4 cores conhecidas → índices esperados.
4. Tile planar 4bpp com padrão conhecido → bytes esperados (prova a ordem dos planos).
5. Tile chunky 4bpp idem.
6. Mesmo PNG quantizado duas vezes ⇒ bytes idênticos.
7. `.mts` com checksum adulterado é rejeitado pelo leitor.
8. Fixture PNG corrompida ⇒ erro nomeado, sem panic.

### Proibições específicas

- **Não** use `@embedFile` para esconder fixture: fixtures ficam em `tests/assets/`.
- **Não** trate só o PNG que você mesmo gerou. O teste tem que incluir um PNG de fonte
  externa (commitado) com palette (`color_type=3`) e um com `color_type=6` (RGBA).
- **Não** silencie `error.EndOfStream` em inflate: é corrupção.
- `zig build no-python` precisa continuar verde.

### Se estiver bloqueado

```
BLOQUEADO: <motivo em uma frase>
1. <decisão que falta>
2. <formato/arquivo a definir>
```

### Relatório final

Formato de `AGENTS.md` §4, máximo 8 linhas.

---

## Como auditar (labeler)

- [ ] `build.zig.zon` continua com `.dependencies = .{}` (nenhum pacote baixado).
- [ ] Inflate tem teste de bloco **dynamic Huffman** — é onde 90% das implementações falham.
- [ ] Filtro Paeth presente e correto (o erro clássico é `c` vs `b`).
- [ ] Nenhum `f32`/`f64` no cálculo de quantização.
- [ ] Teste de ordem de bitplane compara bytes literais, não "não lançou erro".
- [ ] Fixtures PNG de fonte externa existem (não só geradas pelo próprio código).
- [ ] Erro em PNG corrompido é erro nomeado, não `unreachable`.

## Sinais de slop

| Sinal | Por quê |
|---|---|
| Inflate que só suporta bloco `stored` | funciona no PNG mínimo, falha no mundo real |
| `catch unreachable` no decoder | corrupção de asset vira crash de build |
| Quantização com `f32` | hash diferente entre x86 e ARM derruba goldens |
| Tile "planar" implementado como chunky com permutação | passa no teste do autor, quebra no VDP |
| Fixtures geradas em runtime pelo próprio teste | teste que valida a si mesmo |
| `std.testing.allocator` não usado (vazamento escondido) | vaza em build de 500 assets |
