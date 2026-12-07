# Política de segurança

## Escopo

MECHA gera binários que rodam em hardware real e em emuladores. Uma vulnerabilidade aqui
raramente é "RCE no servidor": é **corrupção de save**, **binário inválido** ou **execução
de código fora do esperado no cartucho**.

## Em escopo

- Corrupção de memória em `src/core` ou `src/ral/*`
- Falha de validação de schema que permita um `.ads`/`.gds` malicioso executar comandos no
  build (ex.: `toolchain.flags` com injeção de shell; `artifacts.path` com `../`)
- Escrita fora da região de memória declarada
- Sobrescrita de vector table ou header de cartucho
- Path traversal no pipeline de assets

## Fora de escopo

- Vulnerabilidades em toolchains externas (reporte ao GCC/Clang/cc65)
- Bugs de emulador
- ROMs geradas com código de jogo do usuário

## Reporte

`security@<domínio-do-projeto>` (a definir antes do primeiro release público). Criptografia
PGP preferida; chave publicada em `SECURITY.md` no release 0.1.

- Resposta em até 72 h.
- Correção coordenada; crédito ao reporter no CHANGELOG, salvo pedido de anonimato.
- Divulgação 90 dias após a correção, ou antes se houver exploração ativa.

## Regras de sanidade no build (implementar em `src/build`)

1. `artifacts.path` e `linker_script` são resolvidos e confinados à raiz do repositório.
2. `toolchain.flags` nunca passa por shell; argumentos são vetores, não strings.
3. `.ads`/`.gds` de terceiros são validados antes de qualquer spawn de processo.
4. Download de toolchain exige checksum pinado; nunca `curl | sh`.
