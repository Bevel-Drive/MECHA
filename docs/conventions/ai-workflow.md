# Workflow de IA (anti-slop)

## 1. O problema que este documento resolve

Um agente de IA produz, por hora, mais código do que um humano consegue auditar. O gargalo
deixa de ser escrever e passa a ser **revisar**. Se o workflow não for desenhado para isso,
o repositório acumula código que compila, passa nos testes que a própria IA escreveu, e não
expressa intenção — *slop*.

Regra fundadora: **nenhuma linha entra sem uma especificação que a autorize.**

## 2. As cinco travas

### Trava 1 — Spec antes de código
Nenhum PR de feature sem: (a) uma seção de spec existente, ou (b) um ADR, ou (c) um item de
`docs/plans/`. O PR cita o arquivo e a seção no título: `feat(ral-genesis): VDP tile upload
[gds-spec §3.3, plan W2.3]`.

### Trava 2 — Escopo de arquivo declarado
A tarefa declara **quais arquivos podem ser tocados**. Tocar arquivo fora da lista = PR
rejeitado automaticamente. Isso impede a IA de "consertar" o repo inteiro de passagem.

### Trava 3 — Teste que pode falhar
Todo teste novo: (a) deve falhar quando a implementação é revertida — verificado por
`tools/mutation-check`, (b) não pode ser tautológico, (c) tem ID estável.

### Trava 4 — Diffs pequenos
PR ≤ 400 linhas líquidas de código de implementação (docs e testes não contam). Acima disso,
dividir. IA é ótima em 200 linhas e perigosa em 2000.

### Trava 5 — Auditoria adversarial obrigatória
Todo PR gerado por IA passa por um **revisor diferente** (humano ou outro agente com prompt
de ataque) que responde: "o que neste código é plausível mas falso?".

## 3. Checklist de auditoria (usar em todo PR de IA)

Marque cada linha. Um item marcado como "sim" sem evidência = bloqueio.

- [ ] **Inventou API?** Todo símbolo externo usado existe e está em header do repo ou em
      dependência declarada. (`tools/lint-symbols`)
- [ ] **Inventou campo do `.ads`/`.gds`?** Todo campo lido existe no schema.
- [ ] **Comentário redundante?** `// incrementa i` ao lado de `i++` é lixo — remover.
- [ ] **Tratamento de erro fictício?** `if (ptr == NULL) return;` sem que a função possa
      receber NULL é mentira. Verificar contrato.
- [ ] **Abstração especulativa?** Interface com uma implementação só, "para o futuro".
- [ ] **`#ifdef` de plataforma no core?** Proibido. Usar `MECHA_HAS_*`.
- [ ] **Alocação dinâmica não declarada?** `malloc` no core sem `heap.policy`.
- [ ] **Hardcode de hardware?** Resolução, clock, endereço: devem vir do `.ads`/`.gds`.
- [ ] **Silêncio em falha?** `default:` em switch de enum sem `MECHA_ASSERT`, `return`
      engolindo erro.
- [ ] **Copy-paste de documentação?** Doc que descreve o código em vez do contrato.
- [ ] **Teste tautológico?** Testa getter que só retorna o campo setado.
- [ ] **Nome fora do padrão?** `docs/conventions/naming.md`.
- [ ] **Dependência nova?** Exige ADR.
- [ ] **Escopo vazou?** Diff contém arquivo fora da lista declarada.

## 4. Formato de tarefa para o agente

```markdown
## Tarefa: <id curto>

**Spec autorizadora:** docs/specs/... §...

**Arquivos permitidos (somente estes):**
- src/ral/host/mecha_ral_host_video.c
- src/core/mecha_tile.h
- tests/conformance/host/tile_planar_bit_order.c

**Contrato a satisfazer (extraído da spec):**
- ...

**Proibido nesta tarefa:**
- tocar em src/build/**
- adicionar flags de compilador
- alterar o schema

**Definição de pronto:**
- [ ] `zig build test`
- [ ] conformidade nível 2 do alvo host
- [ ] nenhum símbolo novo fora de mecha_ral.h
```

Template completo em `prompts/task-template.md`.

## 5. O que fazer quando a IA erra

1. **Não** corrigir no mesmo PR (o histórico fica ilegível).
2. Registrar o erro em `docs/conventions/ai-failure-library.md` com: sintoma, causa raiz,
   regra que faltava.
3. Adicionar um lint ou teste que torne aquele erro impossível.
4. Só então corrigir.

O repositório fica mais inteligente a cada erro; a IA, não necessariamente.

## 6. Sinais de que o projeto está sendo tomado por slop

| Sinal | Limite |
|---|---|
| Arquivos com `util`/`helper`/`common` | 0 |
| Funções > 60 linhas | < 5% do código |
| Cobertura de testes que caiu 3 PRs seguidos | bloqueio |
| ADRs "propostos" sem decisão | 0 |
| `TODO` sem issue e sem dono | 0 |
| Código morto detectado por `-Wunused` | 0 |
| Comentários por linha de código > 0.35 | investigar |

## 7. Prompts

- `prompts/codex-system.md` — system prompt para o agente principal.
- `prompts/auditor-system.md` — prompt do agente revisor adversarial.
- `prompts/task-template.md` — template de tarefa.
