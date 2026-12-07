# 04 — Como esta estrutura foi definida

> Este documento é a **memória do projeto**. Ele registra a linhagem: de qual pergunta
> nasceu cada artefato, qual evidência sustentou a decisão, e o que foi abandonado no
> caminho.
>
> Sem ele, em três meses alguém (humano ou IA) vai "melhorar" o projeto desfazendo uma
> decisão que custou uma semana de análise — porque a razão dela estava só numa conversa.

---

## 1. As premissas iniciais e o que virou cada uma

O projeto partiu de oito premissas. Sete sobreviveram, uma foi rejeitada, e duas foram
refinadas. Esta tabela é o resumo de tudo:

| # | Premissa inicial | Destino | Artefato |
|---|---|---|---|
| 1 | Descrever hardware em `.ads`/`.gds` para separar as plataformas | ✅ **adotada** — é o diferencial real do projeto | `specs/ads-spec.md`, `specs/gds-spec.md`, `adr/0002` |
| 2 | Inspirar-se no MAME | ⚠️ **refinada** — MAME *executa* binários, MECHA *produz*. A analogia quebra no codegen | `01-auditoria §2` |
| 3 | C/C++ + Assembly por arquitetura | ✅ **adotada** (C99 freestanding; C++ fora do runtime) | `conventions/coding-style-c.md` |
| 4 | Zig para build, testes e depuração | ✅ **adotada**, com escopo reduzido a **host-only** | `adr/0004`, `conventions/coding-style-zig.md` |
| 5 | Lua para scripting | ✅ **adotada**, mas capability-gated (não existe em 8/16 bits) | `specs/portable-api.md` §1 |
| 6 | LLVM como compilador universal | ❌ **rejeitada** — cobre ~60% dos alvos e 0% de 8 bits | `adr/0001`, `01-auditoria §3` |
| 7 | SDL + OpenGL + Vulkan | ⚠️ **refinada** — válido só no RAL host; retro não tem shader | `specs/gds-spec.md` §2 |
| 8 | GPL-3.0 puro | ⚠️ **em aberto** — precisa de exceção para jogos | `adr/0005` (proposto) |

## 2. As reversões: onde mudamos de opinião

Três coisas foram afirmadas no início e corrigidas com evidência. Registrá-las é mais
importante que registrar os acertos.

### Reversão 1 — "`.gds` é a shader language de cada console"

**Corrigido por:** os consoles citados (VDP da SEGA, PPU da Nintendo) não têm shader algum.
São pipelines fixos com registradores e memória de vídeo dedicada. Modelá-los como shader
produz uma abstração que não serve nem para o VDP (que é declarativo) nem para o Vulkan
(que é programável).

**Virou:** `gds-spec.md` §2 — `pipeline_model` com 4 valores, onde o modelo determina quais
funções da API portátil **existem**. `absent[]` obrigatório para declarar o que o hardware
não faz.

### Reversão 2 — "escrever um build system próprio para o cross-compiling"

**Corrigido por:** grafo de dependências, incrementalidade, paralelismo e cache são
trabalho de anos e **independentes** do problema do MECHA. Reimplementar isso é o mesmo erro
do ADR 0001 com outro nome.

**Virou:** `adr/0007` — três camadas: **resolver → emitir → executar**. O MECHA implementa
só o `ToolchainPlan`; a execução é do Ninja (ou do próprio Zig, abaixo de ~60 arquivos).

### Reversão 3 — "traduzir `.ads`/`.gds` para uma ABI unificada"

**Corrigido por:** existem duas coisas chamadas ABI. A **binária** (registradores, stack
frame, retorno de struct) é ditada pela CPU e pela toolchain — defini-la seria escrever um
backend. A **de fonte** (larguras, layout, endianness, alinhamento) **é** unificável.

**Virou:** `specs/abi-spec.md` — a MSL `mecha.abi/1`: `.ads` **seleciona** a ABI binária e
**declara** o perfil MSL. A binária é **verificada** pela sonda (`abi-probe.md`), não
decretada.

---

## 3. Evidências coletadas (medidas, não opinião)

### 3.1 Cobertura de codegen por arquitetura

Levantamento de 20 alvos realistas de videogame. LLVM cobre ~60%, GCC ~75%, com sobreposição
parcial. **0%** de 8 bits em produção. SH-4 removido do LLVM. Backend M68k recente e sem ABI
bare-metal validada.

→ Sustenta `adr/0001`. Tabela completa em `01-auditoria §3`.

### 3.2 `zig cc` como compilador cruzado — medido nesta máquina (Zig 0.17.1)

| Alvo | Resultado | Impacto |
|---|---|---|
| `thumb-freestanding-eabi` | ✅ compila | GBA, 3DS, Switch dispensam devkitARM como *compilador* |
| `mips-freestanding-eabi` | ✅ compila | PS1, N64, PSP dispensam psn00bsdk/pspsdk como *compilador* |
| `powerpc-freestanding-eabi` | ✅ compila | GameCube, Wii dispensam devkitPPC como *compilador* |
| `m68k-freestanding-none` | ❌ falha | Genesis, Neo Geo exigem `m68k-elf-gcc` |
| `sh-freestanding-none` | ❌ falha | Saturn, Dreamcast exigem `sh-elf-gcc` |
| `ez80-freestanding-none` | ❌ falha | Z80 exige SDCC |

→ Reduz de "instalar 6 toolchains" para "2 ou 3". **Mas** não dispensa linker script,
startup e empacotador — e a ABI precisa casar (ex.: N64 usa o32).

### 3.3 A MSL compila em dois mundos sem `#ifdef`

```
cc  ...       -Itargets/host/generated  tests/unit/mecha_abi_contract.c  → PASS
zig cc -target thumb-freestanding-eabi ... -Itargets/gba/generated       → PASS
```

Mesmo arquivo, x86-64 e ARM Thumb, zero `#ifdef`. A única diferença é o `mecha_caps.h`
gerado. → Prova de que `adr/0002` (hardware como dado) funciona na prática.

### 3.4 O pipeline de conformidade funciona nos dois sentidos

```
targets/host/conform/expected.json  →  PASS  (17/17 campos)
expected.json adulterado (int_bytes) →  FAIL  (1 divergência, exit 1)
```

→ Prova de que a sonda **pode falhar**. Um teste que nunca falha não prova nada
(`ai-workflow.md` trava 3).

---

## 4. Linhagem das decisões

Cada linha é: **pergunta → evidência → decisão → artefato**.

| Pergunta | Evidência | Decisão | Artefato |
|---|---|---|---|
| Como suportar N arquiteturas sem reescrever a engine? | `#ifdef` não escala (§3.3) | hardware é dado validado | ADR 0002 |
| Quem gera o código de máquina? | cobertura LLVM/GCC (§3.1) | nunca nós; delegar | ADR 0001 |
| Como o core fala com o alvo? | 2 KiB de RAM no NES | struct const de ponteiros, link-time | ADR 0003 |
| O que pode rodar no host? | Zig não cross-compila para m68k/6502 | Zig é host-only | ADR 0004 |
| Como a ABI atravessa tudo isso? | existem duas ABIs | separar MSL de binária | `abi-spec.md` |
| Quem prova que o `.ads` é verdade? | uma spec sozinha não falha | sonda de ABI executável | `abi-probe.md` |
| Como o build é executado? | DAG é trabalho de anos | gerar, não implementar | ADR 0007 |
| E se o alvo não tiver a capability? | fallback silencioso = bug de QA tardio | erro de build | ADR 0006 |
| Como vários devs + IA não degradam o repo? | gargalo é auditoria, não escrita | 5 travas + lista fechada de arquivos | `ai-workflow.md` |
| Qual licença? | jogo herdaria GPL; SDK fechado incompatível | em aberto | ADR 0005 |

---

## 5. O que ainda **não** foi decidido

Listado abertamente para não virar dívida silenciosa. Cada item tem dono e estágio.

| # | Questão | Dono | Bloqueia |
|---|---|---|---|
| 1 | Licença: GPL-3.0 + exceção de jogo, ou LGPL no runtime? | mantenedor-chefe | primeiro contribuidor externo, primeiro release |
| 2 | Segundo alvo real: Genesis ou host-Vulkan? | mantenedor-chefe | Fase 2 (`ROADMAP.md`) |
| 3 | `mecha.abi` versiona por regra ou por alvo? | a definir na implementação | schema `ads/2` |
| 4 | `stack_align` é mensurável de forma confiável? | pesquisa | `abi-probe.md` §6 |
| 5 | Genesis usa `int` de 32 bits ou `-mshort`? | sonda de ABI | `abi-m68k-bare.md` §1 (🧪) |
| 6 | Backend de execução: Zig direct ou Ninja desde o início? | medição na semana 2 | ADR 0007 (critério de revisão) |
| 7 | Lua: VM própria ou PUC-Lua com allocator de arena? | decisão pós-Fase 2 | `src/lua/` |

**Regra:** item aberto não bloqueia trabalho, mas bloqueia *promessa pública*. Não anuncie
"MECHA suporta Genesis" enquanto o item 5 estiver 🧪.

---

## 6. Como este documento é mantido

1. **Toda decisão nova** entra em §4 com a pergunta e a evidência que a sustenta.
2. **Toda reversão** entra em §2 — inclusive as que doeram.
3. **Toda questão aberta** entra em §5 e sai de lá apenas com o artefato criado.
4. Este arquivo **não** substitui ADR nem spec: ele é o índice narrativo que aponta para
   eles. Se divergir de um ADR, o ADR vence e este documento é corrigido.

Atualização exigida no mesmo PR que muda uma decisão. Um PR que altera um ADR sem tocar
aqui é considerado incompleto.
