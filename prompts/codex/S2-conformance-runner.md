# S2 — Runner de conformidade

> **Para quem envia:** 1.5 semanas de Sênior. Depende de S1 (caps gerados).
> Pode rodar em paralelo com S4.

## Por que é ≥1 semana

O runner tem que funcionar em dois regimes que não se parecem: **host** (roda o binário,
lê stdout/arquivo) e **console** (roda em emulador, lê SRAM ou gdb stub). E o relatório tem
que ser *assinado* — sem checksum, um transporte corrompido passa como sucesso.

## PROMPT (copiar daqui até o fim)

---

Você é engenheiro sênior do projeto **MECHA**. Leia antes de escrever:

1. `AGENTS.md` (precedência sobre esta tarefa)
2. `docs/specs/conformance.md` (a spec que você vai implementar)
3. `docs/specs/abi-probe.md` (o caso de teste que já existe)
4. `src/build/model.zig`, `src/build/resolver.zig`, `src/build/plan.zig`
5. `tools/validate.zig`, `tools/conform_compare.zig` (padrão de CLI e de escrita)
6. `tests/conformance/common/mecha_abi_probe.{h,c}` e `targets/*/conform/expected.zon`

### Objetivo

Implementar:

```sh
zig build conform -Dtarget-id=mecha.host [-Dlevel=1|2]
```

que (a) monta o binário de conformidade do alvo usando o `ToolchainPlan`, (b) executa no
regime adequado, (c) escreve `build/<family>/conform/report.zon`, (d) compara com
`targets/<family>/conform/expected.zon` e (e) **falha** em divergência.

### Arquivos que você pode criar

- `src/build/conformance.zig` (modelo do relatório + comparação)
- `tools/conform.zig` (CLI)
- `tests/golden/conform/<target>.zon` (relatórios de referência)

### Arquivos que você pode editar

- `src/build/mecha_build.zig`, `build.zig`
- `targets/host/conform/expected.zon` (estender, mantendo compatibilidade)
- `targets/genesis/conform/expected.zon` (idem)

### Proibidos

- `src/build/model.zig`, `targets/*/mecha.ads`, `targets/*/mecha.gds`, `docs/**`,
  `src/core/include/mecha/mecha_ral.h`
- Qualquer emulador embutido. O runner **invoca** emulador externo por nome.

### Contrato

1. **Formato do relatório** (ZON, em `build/<family>/conform/report.zon`):
   ```zig
   .{
       .target = "mecha.host",
       .level = 1,
       .plan_caps_hash = "<do ToolchainPlan>",
       .checksum = <u32 soma dos bytes anteriores, igual à sonda de ABI>,
       .cases = .{
           .{ .id = "abi_probe_report", .status = .pass, .observed = .{ ... } },
           .{ .id = "boot_entry_reached", .status = .pass, .observed = .{} },
       },
   }
   ```
   `status` ∈ `.pass`, `.fail`, `.skip`, `.pending`. `skip` **exige** `.reason`.

2. **Regimes de execução.** Um campo explícito no código, não heurística:
   - `native`: executa o binário e lê o arquivo que ele escreveu (host).
   - `emulator`: invoca `--emulator <bin> --dump-sram <path>`; alvo sem emulador ⇒ todos os
     casos ficam `.pending`, e o alvo **não** pode ser `certified` (spec §4).

3. **A comparação tem que poder falhar.** Se o `expected.zon` declarar `status = .pass` e o
   observado for `.fail`, exit 1. Se o `expected` não declarar o caso, `.pending` com aviso —
   nunca inventar sucesso.

4. **Checksum obrigatório.** Relatório sem checksum válido é `.fail` do caso `report_integrity`.

5. **O caso `abi_probe_report` reaproveita** `tests/conformance/common/mecha_abi_probe.c` —
   não reimplemente a sonda.

6. **Determinismo.** Dois `zig build conform` seguidos, mesmo `caps_hash`, mesmos bytes de
   relatório (fora o checksum, que é função do conteúdo).

### Critérios de aceitação

```sh
zig build check
zig build conform -Dtarget-id=mecha.host -Dlevel=1
cat build/host/conform/report.zon

# precisa FALHAR quando o expected e adulterado
sed 's/\.level = 1/.level = 9/' targets/host/conform/expected.zon > /tmp/bad.zon
# (ajuste conforme seu formato) — o runner tem que sair com exit != 0
```

### Testes obrigatórios

1. Relatório gerado tem checksum válido.
2. Checksum adulterado ⇒ `report_integrity` falha.
3. `expected` com status diferente do observado ⇒ exit 1.
4. Caso ausente no `expected` ⇒ `.pending`, nunca `.pass`.
5. Alvo sem emulador e nível 2 ⇒ todos `.pending` e exit 0 **sem** alegar sucesso.
6. Determinismo do relatório.

### Proibições específicas

- Não use `std.debug.print` para o relatório: escreva o arquivo.
- Não invente casos de teste. Cada `id` vem de `docs/specs/conformance.md` §3 ou de
  `src/build/capabilities.zig` (`conformance_test`).
- Não altere `expected.zon` para o teste passar. Isso é o erro F-006 da biblioteca de falhas.

### Se estiver bloqueado

```
BLOQUEADO: <motivo em uma frase>
1. <decisão que falta>
2. <arquivo de spec a alterar>
```

### Relatório final

Formato de `AGENTS.md` §4, máximo 8 linhas.

---

## Como auditar (labeler)

- [ ] Existe um teste que prova que a comparação **falha** quando deve. Sem isso, é decorativo.
- [ ] `skip` sem `reason` é impossível no tipo (campo obrigatório no Zig).
- [ ] Nenhum emulador hardcoded no binário; nome vem de argumento/`.zon`.
- [ ] Relatório em `build/`, nunca versionado.
- [ ] `caps_hash` do relatório bate com `zig build plan` do mesmo alvo.

## Sinais de slop

| Sinal | Por quê |
|---|---|
| `status: "pass"` default quando o caso não roda | mentira estrutural |
| Comparação com `std.mem.eql` no relatório inteiro | qualquer mudança de campo vira "falha" |
| Runner que engole exit code do emulador | falha de boot passa como `.pending` |
| Casos inventados que não estão na spec | cobertura teatral |
