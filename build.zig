// SPDX-License-Identifier: GPL-3.0-or-later WITH AdditionRef-mecha-game-exception-1.0
//! MECHA — build de host.
//!
//! Norma: docs/adr/0004-zig-host-only.md e docs/adr/0007-gerar-build-nao-implementar.md
//!
//! Zig so roda no host: validacao, ferramentas e testes. Nada aqui vira binario de alvo.

const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{ .preferred_optimize_mode = .Debug });

    const tool_module = b.createModule(.{
        .root_source_file = b.path("src/tool/mecha_tool.zig"),
        .target = target,
        .optimize = optimize,
    });

    const build_module = b.createModule(.{
        .root_source_file = b.path("src/build/mecha_build.zig"),
        .target = target,
        .optimize = optimize,
    });

    // --- mecha validate -----------------------------------------------------
    const validate = b.addExecutable(.{
        .name = "mecha-validate",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/validate.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    validate.root_module.addImport("mecha_build", build_module);
    b.installArtifact(validate);

    const run_validate = b.addRunArtifact(validate);
    run_validate.setCwd(b.path("."));
    if (b.option([]const u8, "root", "Diretorio de alvos (default: targets)")) |root| {
        run_validate.addArg(root);
    }
    b.step("validate", "Valida todos os .ads e .gds do repositorio")
        .dependOn(&run_validate.step);

    // --- mecha conform-compare ---------------------------------------------
    const conform = b.addExecutable(.{
        .name = "mecha-conform-compare",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/conform_compare.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    conform.root_module.addImport("mecha_build", build_module);
    b.installArtifact(conform);

    // --- mecha schema emit ---------------------------------------------------
    const schema = b.addExecutable(.{
        .name = "mecha-schema",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/schema.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    schema.root_module.addImport("mecha_build", build_module);
    b.installArtifact(schema);

    const run_schema = b.addRunArtifact(schema);
    run_schema.setCwd(b.path("."));
    if (b.option([]const u8, "out", "Diretorio de saida do schema")) |directory| {
        run_schema.addArg(directory);
    }
    b.step("schema", "Gera JSON Schema a partir do modelo (artefato para editores)")
        .dependOn(&run_schema.step);

    // --- mecha assets -------------------------------------------------------
    const assets_exe = b.addExecutable(.{
        .name = "mecha-assets",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/assets.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    assets_exe.root_module.addImport("mecha_tool", tool_module);
    assets_exe.root_module.addImport("mecha_build", build_module);
    b.installArtifact(assets_exe);

    const run_assets = b.addRunArtifact(assets_exe);
    run_assets.setCwd(b.path("."));
    if (b.option([]const u8, "assets-target", "Alvo (default: todos)")) |target_id| {
        run_assets.addArg(target_id);
    }
    if (b.option([]const u8, "assets-dir", "Diretorio de PNGs")) |directory| {
        run_assets.addArgs(&.{ "--dir", directory });
    }
    b.step("assets", "Empacota PNGs em .mts no formato do alvo")
        .dependOn(&run_assets.step);

    // --- mecha conform -------------------------------------------------------
    const conform_exe = b.addExecutable(.{
        .name = "mecha-conform",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/conform.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    conform_exe.root_module.addImport("mecha_build", build_module);
    b.installArtifact(conform_exe);

    const run_conform = b.addRunArtifact(conform_exe);
    run_conform.setCwd(b.path("."));
    if (b.option([]const u8, "conform-target", "Alvo (default: todos)")) |target_id| {
        run_conform.addArg(target_id);
    }
    b.step("conform", "Roda a conformidade e compara com cases.zon")
        .dependOn(&run_conform.step);

    // --- mecha caps ----------------------------------------------------------
    const caps_exe = b.addExecutable(.{
        .name = "mecha-caps",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/caps.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    caps_exe.root_module.addImport("mecha_build", build_module);
    b.installArtifact(caps_exe);

    const run_caps = b.addRunArtifact(caps_exe);
    run_caps.setCwd(b.path("."));
    if (b.option([]const u8, "caps-target", "Alvo, ex.: nintendo.gba (default: todos)")) |target_id| {
        run_caps.addArg(target_id);
    }
    b.step("caps", "Gera build/<family>/generated/mecha_caps.h")
        .dependOn(&run_caps.step);

    // --- mecha plan ----------------------------------------------------------
    const plan_exe = b.addExecutable(.{
        .name = "mecha-plan",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tools/plan.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    plan_exe.root_module.addImport("mecha_build", build_module);
    b.installArtifact(plan_exe);

    const run_plan = b.addRunArtifact(plan_exe);
    run_plan.setCwd(b.path("."));
    if (b.option([]const u8, "target-id", "Alvo, ex.: sega.genesis")) |target_id| {
        run_plan.addArg(target_id);
    }
    if (b.option([]const u8, "profile", "debug|release|conformance")) |profile| {
        run_plan.addArgs(&.{ "--profile", profile });
    }
    b.step("plan", "Resolve um alvo em ToolchainPlan (ZON)").dependOn(&run_plan.step);

    // --- testes do modelo ---------------------------------------------------
    const model_tests = b.addTest(.{ .root_module = build_module });
    const run_model_tests = b.addRunArtifact(model_tests);

    // Testes de tool + fixtures PNG reais (tests/assets/*.png).
    const fixture_tests = b.addTest(.{ .root_module = b.createModule(.{
        .root_source_file = b.path("tests/assets/fixtures_test.zig"),
        .target = target,
        .optimize = optimize,
    }) });
    fixture_tests.root_module.addImport("mecha_tool", tool_module);
    const run_fixture_tests = b.addRunArtifact(fixture_tests);
    const test_step = b.step("test", "Roda os testes do modelo de dados e do pipeline de assets");
    test_step.dependOn(&run_model_tests.step);
    test_step.dependOn(&run_fixture_tests.step);

    // --- guarda de stack: nenhum Python neste repositorio -------------------
    const no_python = b.addSystemCommand(&.{
        "sh", "-c",
        \\set -e
        \\found=$(find . -path ./.git -prune -o -path ./build -prune -o -path ./.zig-cache -prune -o -path ./zig-out -prune -o -name '*.py' -print)
        \\if [ -n "$found" ]; then
        \\  echo "ERRO: Python encontrado neste repositorio (stack fechada: C, Zig, Lua, asm)." >&2
        \\  echo "$found" >&2
        \\  echo "Ver docs/adr/0008-formatos-e-stack-fechada.md" >&2
        \\  exit 1
        \\fi
        \\echo "ok: nenhum .py no repositorio"
        ,
    });
    b.step("no-python", "Falha se houver qualquer arquivo .py").dependOn(&no_python.step);

    const check = b.step("check", "validate + test + schema + no-python");
    check.dependOn(&run_validate.step);
    check.dependOn(&run_schema.step);
    check.dependOn(&run_caps.step);
    check.dependOn(&run_model_tests.step);
    check.dependOn(&no_python.step);
}
