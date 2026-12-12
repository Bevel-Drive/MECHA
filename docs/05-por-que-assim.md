# 05 — Por que o MECHA é assim

> **Para quem vai trabalhar neste projeto.** Não é a auditoria (essa é a `01`), nem o
> histórico de decisões (essa é a `04`). É o **raciocínio**: quais armadilhas existem em
> projetos como este, e qual decisão do MECHA existe para escapar de cada uma.
>
> Objetivo: depois de ler, você consegue **defender** o projeto numa reunião, e **avaliar**
> se uma ideia nova está alinhada ou vai desfazer algo que custou caro.
>
> Não tem código. O código está nos outros documentos, e vai fazer sentido depois disto.

---

## 1. O problema real

A frase que todo mundo diz: *"um código, vinte consoles"*. Parece um problema de API.

Não é. O problema é que **cada console tem fatos diferentes que o seu código precisa
respeitar**, e esses fatos não aparecem na assinatura de nenhuma função:

| Fato | Exemplo | O que quebra se você ignorar |
|---|---|---|
| Largura de `int` | 16 bits no 68000, 32 no ARM | struct de save corrompido ao portar |
| Endianness | Genesis é big, GBA é little | arquivo de nível ilegível no outro alvo |
| Alinhamento | 68000: palavra em endereço ímpar = exceção | tela preta, sem mensagem |
| Ordem de bits do tile | planar no Genesis, chunky no GBA | imagem embaralhada |
| Limite por scanline | 20 sprites/linha no Genesis | sprite some no meio do combate |
| RAM total | 64 KiB no Genesis, 2 KiB no NES | o alocador não existe, e o código não sabe |
| Taxa de quadro | 59,9227 Hz, não 60 | animação dessincroniza em 1 minuto |
| Sem FPU | ARM7TDMI, 68000 | `float` não compila — ou pior, compila e é lento |

Nenhum desses fatos cabe em "abstrair a API". Eles são **propriedades do alvo**.

A decisão fundadora do MECHA vem daí:

> **Hardware é dado, não código.** (ADR 0002)

Tudo o que é fato de hardware vive em dois arquivos de dados por alvo — `.ads`
(arquitetura) e `.gds` (vídeo) — validados, versionados e auditáveis. O código portátil
nunca vê o alvo; ele vê *capabilities* geradas desses arquivos.

---

## 2. As cinco armadilhas

Projetos como este morrem sempre das mesmas cinco formas. Cada uma tem uma decisão
correspondente neste repositório.

### Armadilha 1 — "vamos escrever nosso compilador"

**Por que é tentador:** parece que o caminho mais direto para "compilar para tudo" é ter
um gerador de código próprio. Liberdade total, zero dependência.

**Por que mata:** um backend de CPU utilizável custa 1 a 5 pessoas-ano *por arquitetura*,
mais manutenção perpétua de otimizador, alocador de registradores e conformidade de ABI.

**A realidade medida:**

| Ferramenta | Cobre | Não cobre |
|---|---|---|
| LLVM | ~60% dos alvos de interesse | **0% de 8 bits** (6502, Z80, 65816) |
| GCC | ~75% | 8 bits, 6502 |
| `zig cc` | ARM, MIPS, PowerPC, AVR, MSP430 | **m68k, SH-4, Z80** |

SH-4 (Dreamcast, Saturn) foi **removido** do LLVM. O backend M68k é recente e não tem ABI
bare-metal validada. Para 6502 existe o `llvm-mos`, que é um *fork* — prova de que não é
trivial.

**Decisão:** MECHA nunca emite código de máquina. Codegen é delegado a `gcc`, `clang`,
`cc65`, `sdcc`, `wla-dx`, `llvm-mos`, `816-tcc`. (ADR 0001)

**Consequência aceita:** dependemos de binários externos, e um alvo sem toolchain C
utilizável (Atari 2600) fica fora até surgir uma.

### Armadilha 2 — "`#ifdef` resolve"

**Por que é tentador:** é o que a indústria faz. Custa 5 minutos.

**Por que mata:** depois de 6 alvos, ninguém sabe mais o que compila onde. O suporte a um
alvo não é auditável, não é testável sem o hardware, e cada port reescreve pedaços da
engine. É dívida que cresce em silêncio.

**Decisão:** nenhum `#ifdef` de plataforma no código portátil. O build gera `mecha_caps.h`
com macros de **capability**, e o alvo sem a capability nem compila aquele header.

```c
#if !MECHA_HAS_TILE_PIPELINE
#error "mecha/tile.h exige pipeline_model tile_sprite_scanline"
#endif
```

**Consequência aceita:** a curva inicial é mais dura — o primeiro build para GBA falha por
motivo real, não por configuração.

### Armadilha 3 — "abstraímos OpenGL, Vulkan, VDP e PPU na mesma API"

**Por que é tentador:** parece a coisa elegante a fazer. Uma API, N backends.

**Por que mata:** não existe abstração que sirva para o Atari 2600 (onde a CPU *é* a GPU,
e o orçamento é em ciclos) e para Vulkan (shaders, descriptors, passes). O resultado é uma
API que é ruim para os dois — e que esconde os limites de cada um, que é o que o jogo mais
precisa saber.

**A correção conceitual:** não se abstrai o *pipeline*; abstrai-se o **modelo de pipeline**.

| `pipeline_model` | Como o hardware desenha | Alvos |
|---|---|---|
| `framebuffer_chunky` | a CPU escreve pixels | Atari 2600, C64 |
| `tile_sprite_scanline` | planos de tile + OAM + paleta | NES, SNES, Genesis, GBA |
| `rasterizer_fixed` | triângulos com estado fixo | PS1, N64, GameCube |
| `rasterizer_programmable` | shaders | host, Xbox, Switch |

**Decisão:** o `.gds` declara o modelo, e o modelo determina **quais funções da API
portátil existem**. (ADR 0002, `gds-spec.md` §2)

E, junto com isso, a parte que quase todo mundo esquece: o `.gds` é obrigado a declarar o
que o hardware **não** faz (`absent[]`). Um arquivo que só lista capacidades mente por
omissão.

### Armadilha 4 — "se o alvo não tem, a gente degrada"

**Por que é tentador:** compila em todos os alvos, o build fica verde, o cliente vê que
"funciona em 6 plataformas".

**Por que mata:** o sprite número 21 do Genesis simplesmente não aparece. O blending vira
dithering. Descobre-se no QA, ou pior, no jogador. E o pior de tudo: **o mesmo código
"funciona" em 6 alvos com 6 comportamentos diferentes.**

**Decisão:** falha de capability é **erro de build**, com mensagem que nomeia o campo do
`.gds`. Degradação só existe se o *jogo* a declarar explicitamente. (ADR 0006)

**Consequência aceita:** jogos ambiciosos precisam de perfil por alvo. Isso é trabalho
legítimo de design, não um bug.

### Armadilha 5 — "o `.ads` diz, então é verdade"

**Por que é tentador:** o arquivo está versionado, revisado, validado por schema. Parece
suficiente.

**Por que mata:** um `.ads` é uma **promessa**. Se ninguém mede, ele apodrece: a toolchain
muda de ABI, o clock era outro, o limite de sprites era 16 e não 20. O bug aparece meses
depois, no hardware de um usuário.

**Decisão:** toda afirmação do `.ads` é verificada por uma **sonda de ABI** que roda no alvo
e um comparador que exige igualdade. (ADR 0006, `abi-probe.md`)

Exemplo real, deste repositório: o header escrito à mão dizia que `mecha_size_t` tinha 32
bits no host. A maior região declarada tem 16 GiB. Pela regra da MSL, 32 bits não indexa
16 GiB. O gerador derivou 64, a sonda mediu 8 bytes, e a expectativa foi corrigida. **O
header estava mentindo e ninguém sabia.**

---

## 3. A fronteira que organiza tudo: dado × código

```
        DADO                                    CÓDIGO
┌──────────────────────────┐        ┌───────────────────────────────┐
│ .ads   arquitetura       │        │ mecha-core    portátil        │
│ .gds   vídeo             │  gera  │ mecha-ral-*   específico      │
│ caps   capabilities      │ ─────► │ mecha-build   orquestração    │
│ cases  conformidade      │        │ mecha-tool    assets          │
└──────────────────────────┘        └───────────────────────────────┘
```

A pergunta que decide onde algo vive, sempre:

> **Isso muda entre alvos?** Se sim, é dado (ou RAL). Se não, é core.
> **Isso é fato de hardware ou decisão de jogo?** Hardware é dado. Jogo é código.

Quatro consequências práticas:

1. **`.ads` não gera ABI — ele seleciona.** A ABI binária é um fato da toolchain; o `.ads`
   declara o nome e a sonda verifica. O MECHA normatiza apenas a **ABI de fonte** (MSL):
   larguras, endianness explícita, alinhamento, proibições de linguagem.
2. **O build é gerado, não escrito.** Existe um `ToolchainPlan` (dados) e um emissor
   (`build.ninja` ou invocação direta). Ninguém reimplementa grafo de dependências e cache.
3. **A RAL é resolvida em link-time.** Uma `const mecha_ral_t` por binário. Em Genesis há
   64 KiB de RAM no total: ponteiro de função por operação de vídeo é luxo.
4. **Assets são convertidos no build.** O alvo não tem inflate, nem paleta de PC, nem tile
   planar. Converter em runtime é pagar RAM que não existe.

---

## 4. Por que "não é uma engine"

Uma engine entrega uma **API** e um **runtime**. O MECHA entrega um **contrato** e uma
**ferramenta que o faz compilar em N lugares**.

| | Engine | MECHA |
|---|---|---|
| O que você recebe | API de alto nível + editor | dados de alvo + API mínima + build |
| O que você traz | seu jogo | sua engine, ou nenhuma |
| O que ele garante | comportamento naquele alvo | **o mesmo comportamento em N alvos** |
| O que ele recusa | nada | qualquer coisa que o alvo não faça |

A garantia de "mesmo comportamento" é o produto. Ela só existe porque há **conformidade
executável** e **falha de build** em vez de degradação.

---

## 5. As três perguntas que todo mundo faz

**"Por que não usar Godot/Unity e exportar?"**
Porque eles não exportam para Genesis, NES ou Saturn, e o motivo não é falta de vontade: o
modelo de render deles não é o do hardware. Exportar um pipeline programável para um VDP de
1988 é emular, não compilar.

**"Por que não compilar tudo com LLVM?"**
Porque LLVM cobre ~60% dos alvos e **0% de 8 bits**. E porque o problema não é gerar
instrução: é ABI, runtime, layout de cartucho, header com checksum, pipeline de assets. O
compilador é a parte que já existe.

**"Por que GPL e não MIT?"**
Porque o requisito declarado é que **melhoria no framework seja pública**, e jogo possa ser
comercial. GPL pura impede a segunda; MIT impede a primeira. A saída é GPLv3 + exceção de
jogo (GCC/Classpath fazem exatamente isso). E o nome não é licenciado junto: ver
`TRADEMARK.md`.

---

## 6. O teste de quatro perguntas

Antes de propor algo, responda. Se qualquer resposta for "sim", pare e escreva um ADR.

1. **Isso exige que o MECHA gere código de máquina?** → armadilha 1.
2. **Isso introduz conhecimento de plataforma no código portátil?** → armadilha 2.
3. **Isso abstrai um pipeline em vez de um modelo de pipeline?** → armadilha 3.
4. **Isso faz o build aceitar algo que o alvo não faz?** → armadilha 4.

E duas perguntas de escopo, que pegam o resto:

5. **Isso funciona se o alvo tiver 2 KiB de RAM e nenhuma FPU?**
6. **Existe um teste que falha se isso quebrar?** Se não, não está pronto.

---

## 7. O que o MECHA não promete

Prometer demais é a forma mais rápida de perder a confiança de quem usa.

| Não promete | Por quê |
|---|---|
| Ser fácil | o primeiro build para GBA falha por motivo real |
| Ter os melhores gráficos | o alvo manda; `absent[]` é lei |
| Rodar em qualquer coisa | só onde existe toolchain C utilizável |
| Timing determinístico | depende de `cycle_model`; em `none` não há promessa |
| Compatibilidade binária entre versões | a MSL versiona; o `.mts` versiona; o resto não |
| Substituir sua engine | ele é o que faz a sua engine chegar em N lugares |

---

## 8. Como este documento é usado

- **Onboarding:** ler antes de abrir o código. 15 minutos.
- **Defesa:** as seções 2 e 5 são as respostas para "por que não fazem do jeito normal?".
- **Revisão:** a seção 6 é o checklist para propostas novas.
- **Ensino:** a seção 3 é o diagrama que explica o projeto inteiro numa página.

Se você discordar de algo aqui, o lugar da discordância é um ADR novo — não um `#ifdef`.
