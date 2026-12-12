# src/ — 产品代码（已废弃，保留占位）

> **set-up-toolchain 后产品代码位置**：后端 `backend/src/`（Java），前端 `frontend/src/`（Vue）。本目录不再是代码区，仅作目录占位；以下约定保留给未来可能的共享资源使用。

- 一个 capability 一个模块目录，目录名与 `openspec/specs/<capability>/` 保持一致——从规格能直接跳到代码，反之亦然。
- 公共导出集中显式声明；模块间依赖只向下（入口 → 领域 → 基础设施），禁止回边与环。
- 本目录任何改动必须归属于某个在途 change（`AGENTS.md` 规则 1）。
- 测试不放这里，放 `tests/`（镜像结构见 `context/conventions.md`）。
