# Frente 5A: Smart View no devkit — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Smart View opcional no ambiente Docker, ligado ao Protheus local.

**Architecture:** Serviço `smartview` no compose com perfil; opção nos scripts de subida; configuração inicial pelo assistente do agente (SQLite + descoberta do REST); Protheus configurado pelo `APCFG770`.

**Tech Stack:** Docker Compose (profiles), bash/PowerShell, imagem `juliansantosinfo/totvs_smartview:3.9.0.4558336`.

**Spec:** `docs/superpowers/specs/2026-12-06-smart-view-design.md`

## Global Constraints

- Sem a opção, nada muda no ambiente.
- Portas 7017 (Host) e 7019 (agente); volume `smartview-data`; `platform: linux/amd64`.
- Nenhuma senha em arquivo versionado.

## Review Focus

1. `docker compose stop`/`start` sem `--profile` não pode apagar nem recriar o Smart View.
2. `start.ps1 -ComSmartView` e `start.sh --com-smartview` com release diferente (ex.: `2210 --com-smartview`).
3. Porta 7017 ou 7019 ocupada no host: erro claro do compose.

---

### Task 1: compose e scripts
- [x] `docker compose config` sem perfil não lista `smartview`; com `--profile smartview`, lista.
- [x] `start.sh --com-smartview` sobe o agente `healthy` (http://localhost:7019 → 200); `start.ps1 -ComSmartView` no pwsh 7 também.

### Task 2: assistente e Host
- [x] Assistente em http://localhost:7019: instalar o Host, banco PostgreSQL (`smartview`; o SQLite não roda na imagem), ERP pela descoberta `http://appserver:8081/rest/.well-known/treports/security`.
- [x] Host em http://smartview.localhost:7017 abre; login com o usuário do Protheus.

### Task 3: Protheus
- [x] URL pública gravada no Protheus por `ferramentas/liga-smartview` (mesmo endpoint do `APCFG770`), junto com o conector nativo.

### Task 4: aceite e entrega
- [x] Objetos de negócio do Protheus aparecem; uma visão de dados roda (sem linhas: base vazia); `stop`/`start` preserva a configuração.
- [x] README, `AGENTS.md`; teste `verifica-ia.sh smartview` (bash e pwsh); commit, push, PR.
