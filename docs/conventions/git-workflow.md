# Workflow de Git e espelhamento

> Norma do repositório. Define onde o código vive, quem pode escrever, e como a cópia é
> mantida. Mudança aqui exige PR (não é config local de ninguém).

## 1. Topologia

| Papel | Host | Repositório | Escrita |
|---|---|---|---|
| **Central** | GitHub | `bevel-drive/mecha` (organização) | PRs; `main` protegida |
| **Espelho** | Codeberg | `Beveldrive/mecha` (usuário) | somente espelho; sem PR |

**Regra:** issues, PRs, releases, CI e discussão acontecem **só no GitHub**. O Codeberg é
uma cópia de leitura — existe para resiliência e para quem prefere a forja aberta, não para
dividir a comunidade em dois lugares.

## 2. Remotos

Um único remoto `origin` com **duas URLs de push**: `git push` publica nos dois hosts.

```sh
git remote add origin git@github.com:bevel-drive/mecha.git
git remote set-url --add --push origin git@github.com:bevel-drive/mecha.git
git remote set-url --add --push origin git@codeberg.org:Beveldrive/mecha.git
git remote -v          # deve mostrar origin com 3 linhas (1 fetch, 2 push)
```

Push para um host só, quando necessário:

```sh
git push git@codeberg.org:Beveldrive/mecha.git main
git push git@github.com:bevel-drive/mecha.git main
```

**Por que não dois remotos?** Porque `git push` sem argumento escolheria um só, e alguém vai
esquecer o segundo. Com duas push URLs, o esquecimento é impossível.

**Custo aceito:** se o Codeberg estiver fora do ar, `git push` sai com erro *depois* de já ter
publicado no GitHub. Estado parcial é resolvido com um `git push` novo. Nunca rebase/force
para "consertar" isso.

## 3. Autoria de commit

O repositório pertence à **organização**; o commit pertence a uma **pessoa**.

- O e-mail do commit precisa estar **verificado** na conta do autor (GitHub e Codeberg),
  senão o commit aparece como não atribuído.
- Para não expor e-mail pessoal, use o endereço noreply do GitHub:
  `<ID>+<usuario>@users.noreply.github.com` (em Settings → Emails).
- Proibido commitar com identidade de placeholders (`bootstrap@local`, `mecha@mecha`).
  Histórico com autoria falsa é reescrito antes do primeiro push público — depois disso,
  reescrever histórico público exige aviso à comunidade.

Verificação antes de publicar:

```sh
git log --format='%an <%ae>' | sort | uniq -c   # todo e-mail tem que ser de gente real
```

## 4. Branch `main`

- `main` é protegida: **sem push direto**, PR obrigatório, `zig build check` verde.
- Squash merge é o padrão; merge commit só quando a tarefa é multi-PR por design.
- Branch de trabalho: `feat/<escopo>-<curto>`, `fix/<escopo>-<curto>`, `docs/<curto>`.
- Deletar branch após merge. Nada de `dev`, `develop` ou `staging` — o projeto é pequeno
  demais para integrar em dois lugares.

## 5. Commits

Conventional Commits, escopo = módulo (`core`, `build`, `ral-gba`, `schema`, `docs`, `ci`).
Um commit = uma intenção. `git commit -s` (DCO) é obrigatório para contribuidor externo.

## 6. Assinatura (recomendado)

Assinatura SSH do GitHub: commits aparecem como *Verified*.

```sh
git config --global gpg.format ssh
git config --global user.signingkey ~/.ssh/id_ed25519.pub
git config --global commit.gpgsign true
```

## 7. Espelhamento contínuo

O push duplo local cobre quem trabalha com o repositório clonado. Não cobre:

- merge feito pelo botão do GitHub;
- release criada na interface;
- push direto feito por outro mantenedor de outra máquina.

Para garantir o espelho nesses casos, existe o workflow `.github/workflows/mirror.yml`
(opcional, requer secret `CODEBERG_SSH_KEY`): roda em `push` para `main` e em `release`,
e faz `git push --mirror` para o Codeberg.

Regras do espelho:

1. Force-push é permitido **no espelho**, nunca no central.
2. Tags são espelhadas; releases no Codeberg são opcionais e manuais.
3. Se o espelho divergir, a verdade é o GitHub: `git push --mirror` a partir do central.
4. Nunca commitar no Codeberg. PR no espelho é fechado com link para o do GitHub.

## 8. Antes do primeiro push público (checklist único)

- [ ] Identidade de commit corrigida em todo o histórico (§3).
- [ ] `LICENSE` (GPLv3) e `LICENSE-EXCEPTION` no estado que se quer publicar — ver
      `docs/adr/0005-licenciamento.md`, que está **proposto** e precisa de decisão do
      mantenedor antes do primeiro release.
- [ ] Nenhum segredo: `grep -rIlE "(ghp_|github_pat_|BEGIN .*PRIVATE KEY)" .`
- [ ] Nenhum `.py`/`.json` de ferramenta (ADR 0008): `zig build no-python`.
- [ ] `zig build check` verde.
- [ ] Descrição e tópicos do repositório definidos nos dois hosts.
- [ ] `main` protegida no GitHub; Codeberg com `main` como default.
