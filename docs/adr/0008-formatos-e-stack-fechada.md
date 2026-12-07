# ADR 0008 — Formatos e stack tecnológica fechada

**Status:** aceito · **Decisores:** dono do projeto · **Specs afetadas:** `ads-spec.md` §2,
`gds-spec.md`, `abi-probe.md`, `repo-layout.md`

## Contexto

Duas questões apareceram juntas e têm a mesma causa raiz: escolhas de conveniência feitas
sem consulta explícita.

1. **Python entrou no projeto.** Os validadores de `.ads`/`.gds` e o comparador de
   conformidade foram escritos em Python (`tools/validate.py`, `tools/conform_compare.py`),
   com `pyyaml` e `jsonschema` como dependências. Python nunca foi declarado como parte da
   stack do projeto. Isso viola a premissa de tecnologia fechada e adiciona duas dependências
   de runtime no CI para resolver um problema que o projeto já sabia resolver.
2. **O schema vivia em dois lugares.** As regras de `.ads`/`.gds` existiam como JSON Schema
   (`schemas/*.json`) *e* como tipos. Duas fontes de verdade com o mesmo nome = deriva
   garantida.

Stack declarada pelo dono do projeto: **C, C++, Zig, Lua e Assembly** (o C++ apenas em
ferramentas de host, fora do runtime). Nada mais.

## Decisão

### 1. Stack fechada
Somente C, Zig, Lua e Assembly (e C++ em ferramentas de host, se necessário). Nenhuma outra
linguagem entra em `src/`, `tools/`, `tests/`, `build.zig` ou CI. Ferramentas de host usam
**Zig**, conforme ADR 0004. Isso é verificado por `zig build no-python`, que falha se
qualquer `.py` aparecer no repositório (e será estendido a outras linguagens fora da stack).

### 2. ZON como único formato de dados de alvo
`.ads` e `.gds` passam a ser **ZON** (`std.zon`, biblioteca padrão do Zig).

| Formato | Comentários | Hex | Parser na stdlib | Veredito |
|---|---|---|---|---|
| YAML | sim | sim | **não** | ❌ exigiria parser externo (foi o que trouxe o Python) |
| JSON | não | não | sim | ❌ perde comentário e endereço hex fica ilegível |
| TOML | sim | sim | não | ❌ mesma objeção do YAML |
| **ZON** | sim | sim | **sim** | ✅ |

Consequência prática: o mesmo `build.zig` que orquestra o build lê o hardware. Zero
dependência, zero linguagem extra, zero conversão.

### 3. O schema é o tipo
`src/build/model.zig` **é** o schema: os tipos Zig dão validação estrutural (campo
obrigatório, enum fechado, tipo) e as funções `validateAds`/`validateGds` dão validação
semântica (sobreposição de região, `entry_layout` somando `entry_bits`, `effects ∩ absent`,
capability fora do vocabulário). Os `schemas/*.json` foram removidos.

## Consequências

### Positivas
- Uma única linguagem de ferramenta no projeto: Zig. Um único toolchain no CI além do `cc`.
- O validador e o futuro resolvedor compartilham o mesmo modelo tipado — impossível divergir.
- Diagnósticos com linha e coluna do próprio parser ZON.
- Endereços hexadecimais e comentários preservados nos arquivos de hardware.
- `zig build check` = validate + test + schema + no-python, em um comando, sem rede.

### Negativas (aceitas)
- **Perde-se o autocomplete de editor que JSON Schema nativo dava.** **Mitigacao
  implementada:** `zig build schema` emite JSON Schema *a partir* dos tipos Zig
  (`src/build/emit/schema.zig`) em `build/schema/`, ignorado pelo git. A fonte de verdade
  continua sendo o Zig; o arquivo emitido e artefato e a CI falha se a emissao nao for
  deterministica.
- ZON exige `.{ }` e `.campo =`, o que é mais verboso que YAML. Aceito: um `.ads` é escrito
  uma vez por alvo e raramente revisitado.
- Zig muda entre versões; `minimum_zig_version` no `build.zig.zon` é obrigatório.

### Neutras
- Contribuidores precisam de Zig instalado para validar um alvo. É um download único.

## Alternativas consideradas

| Alternativa | Motivo da rejeição |
|---|---|
| Manter Python nas ferramentas | fora da stack declarada; duas dependências no CI |
| Escrever um parser YAML em Zig | ~600 linhas de risco para ganhar ergonomia cosmética |
| Manter JSON + schema JSON | perde comentário, hex ilegível, duas fontes de verdade |
| Manter JSON Schema e validar em Zig por reimplementação | reimplementar JSON Schema (allOf/if/$ref) é pior que o problema |

## Critério de revisão

Se um contribuidor demonstrar que `mecha schema emit` (JSON Schema derivado) não resolve a
ergonomia de edição, reconsiderar ZON — mas nunca voltando a ter duas fontes de verdade.
Se Zig 0.17 → 0.18 exigir reescrita do parser, reavaliar o custo de um formato próprio de
linha (`chave = valor`) com parser de ~200 linhas em Zig.
