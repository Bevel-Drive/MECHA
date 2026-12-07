# 03 — Glossário

Termos com significado **normativo** dentro do MECHA. Se uma palavra deste documento
aparecer em código ou em issue com outro sentido, o código está errado.

| Termo | Definição | Não confundir com |
|---|---|---|
| **ADS** | *Architectural Data Structure*. Descreve CPU, memória, barramento, toolchain, boot, artefatos de um alvo. | XML de máquina do MAME |
| **GDS** | *Graphical Data Structure*. Descreve modelo de pipeline, planos, sprites, paleta, VRAM, limites. | Shader language |
| **Alvo** (*target*) | Combinação concreta hardware+toolchain identificada por `vendor.family.variant` (ex.: `sega.genesis`). | Arquitetura de CPU |
| **Arquitetura** | Família de CPU/ISA (ex.: `motorola.m68000`). Vários alvos compartilham uma. | Alvo |
| **RAL** | *Runtime Adaptation Layer*. Implementação por alvo da interface `mecha_ral`. | Driver, HAL, BSP |
| **Capability** | Propriedade booleana ou numérica declarada no `.gds`/`.ads` e verificável em build (ex.: `video.sprites_per_line: 20`). | Feature flag |
| **Render profile** | Nível mínimo de pipeline exigido por um jogo: `retro_tile`, `retro_raster`, `modern`. | Qualidade gráfica |
| **pipeline_model** | Como o hardware desenha: `tile_sprite_scanline`, `framebuffer_chunky`, `rasterizer_fixed`, `rasterizer_programmable`. | API gráfica |
| **ToolchainPlan** | Resultado determinístico da resolução de um alvo: compilador, flags, linker script, passos de empacotamento. | Script de build |
| **Conformance suite** | Programa de teste que roda **no alvo** (ou emulador) e prova que a RAL cumpre o `.ads`/`.gds`. | Teste unitário |
| **Fatia vertical** | Um jogo mínimo compilando de ponta a ponta em ≥2 alvos reais. | Demo |
| **Planar tile** | Tile armazenado como bitplanes separados (1 bit por plano, todos os pixels do plano juntos). Padrão em NES/SNES/Genesis. | Chunky tile |
| **Chunky tile** | Tile com pixels contíguos, N bits por pixel. Padrão em GBA, PC. | Planar tile |
| **OAM** | *Object Attribute Memory*. Tabela de sprites do hardware. | Lista de sprites da engine |
| **VRAM** | Memória de vídeo, com layout e orçamento declarados no `.gds`. | Framebuffer da engine |
| **Scanline budget** | Número máximo de sprites/ciclos por linha de varredura; restrição dura em hardware de 8/16 bits. | FPS |
| **Host** | A máquina que roda o MECHA build e o alvo `host` (PC). | Alvo |
| **Core** | `mecha-core`, código portátil sem dependência de plataforma. | Engine inteira |
| **Kill criterion** | Condição documentada que obriga a abortar/reescopar uma fase. | Bug |
| **ADR** | *Architecture Decision Record*. Decisão registrada, imutável, com consequências. | Documento de design |
| **Slop** | Código gerado que compila mas não expressa intenção: abstração especulativa, comentário redundante, tratamento de erro fictício, API inventada. | Código ruim |
