# Diretório de alvos

Um alvo é uma pasta com **dados** e, opcionalmente, uma **RAL**. Nada de lógica de jogo
compartilhada aqui.

```
targets/<alvo>/
├── mecha.ads        obrigatório  arquitetura (schema mecha.ads/1)
├── mecha.gds        obrigatório  vídeo (schema mecha.gds/1)
├── link.ld          obrigatório  linker script
├── ral/                         implementação do mecha_ral_t
│   ├── startup.S                reset, vector table, bss/data init
│   ├── video.c
│   ├── input.c
│   ├── audio.c
│   ├── time.c
│   └── debug.c
├── conform/                     testes de conformidade que rodam no alvo
│   ├── boot.c
│   └── expected.json
└── README.md                    notas de hardware, emulador, toolchain
```

## Checklist para adicionar um alvo

1. [ ] Copiar um alvo de referência do mesmo `pipeline_model`.
2. [ ] Preencher `mecha.ads` com dados de **duas** fontes independentes (datasheet + wiki
       técnica). Divergência entre fontes = `draft`, abrir issue.
3. [ ] Preencher `mecha.gds`, incluindo `absent[]` com tudo que o hardware não faz.
4. [ ] `python3 tools/validate.py targets/<alvo>`
5. [ ] Linker script e startup; provar nível 1 (liga e escreve em debug).
6. [ ] `ral/` com todas as funções de `mecha_ral_t`. O linker falha se faltar alguma.
7. [ ] Conformidade nível 2 de cada capability declarada.
8. [ ] Atualizar `targets/STATUS.md` no mesmo PR.

## Regras

- Um alvo **não** pode incluir outro alvo (`docs/conventions/repo-layout.md` §2).
- `mecha.gds` pode ter mais de um arquivo se o alvo tiver caminhos de vídeo distintos
  (`mecha.mode7.gds`); o `.ads` referencia qual é o padrão.
- `conform/expected.json` é versionado: é o contrato de comportamento observado.
- README do alvo diz **qual emulador** usar na CI e qual versão. Sem emulador, o alvo não
  passa de `bootable`.
