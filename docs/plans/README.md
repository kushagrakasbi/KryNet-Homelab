# 📋 KryNet Fleet Strategic & Architecture Plans

This directory contains comprehensive architectural plans, security assessments, and infrastructure migration blueprints for the KryNet homelab (2 nodes since 2026-11) cluster (**🔥 Agni**, **🌟 Prime**, **⚡ Legion**).

---

## 🗺️ Active & Proposed Plans

| Date | Category | Plan Document | Status | Summary |
| :--- | :--- | :--- | :--- | :--- |
| **2026-11-28** | **Agni return (after the SSD replacement)** | [**2026-11-AGNI-RETURN-PLAN.md**](2026-11-AGNI-RETURN-PLAN.md) | 🟡 **PROPOSED (owner picks a role)** | Security clean-up, role options (R1 sentinel recommended), SSD choice, bring-up runbook for the retired node |
| **2026-08-26** | **Master Strategy & Governance** | **2026-08-FLEET-MASTER-ROADMAP.md** | 🟢 **ACTIVE MASTER ROADMAP** | Single Source of Truth for fleet architecture, completed audit resolutions (Pillars 1–4), and forward-looking strategic roadmap (Pillars 5–7: Security Posture, Resource Quotas, CI/CD) |
| **2026-08-26** | **Cluster Evolution & Observability** | **2026-08-CLUSTER-OBSERVABILITY-NETWORKING-AND-AI-PLAN.md** | 🟡 **PROPOSED BLUEPRINT** | Architecture blueprint for Caddy dual-domain ingress & Zscaler ZIA bypass, AI local model response remediation, unified Dozzle logging, and ZFS zero-copy hardlink dataset consolidation |
| **2026-08-26** | **Smart Home & Automation** | **2026-08-HOME-ASSISTANT-SMART-HOME-PLAN.md** | 🟡 **PROPOSED BLUEPRINT** | Architecture blueprint for Tapo C200 WebRTC/PTZ, Tapo P110 energy monitoring, WiZ adaptive lighting, Tuya Local migration, Matter Echo bridge & Archer BE400 tracking |
| **2026-08-26** | **Media Pipeline & Storage** | **2026-08-MEDIA-PIPELINE-AND-AUTOMATION-PLAN.md** | 🟢 **EXECUTED & OPERATIONAL** | Media pipeline blueprint covering Recyclarr TRaSH Guides declarative sync, Subgen Whisper AI GPU subtitles, Usenet/Torrent dual-tier tuning, Seerr v3.4.1 upgrade & webhooks |
| **2026-08-23** | **Networking & Security** | [**2026-08-NETWORKING-ARCHITECTURE-PLAN.md**](2026-08-NETWORKING-ARCHITECTURE-PLAN.md) | 🟢 **EXECUTED & VERIFIED** | Comprehensive network audit, Legion Tailscale remediation, Cloudflare/Tailscale CLI & API access integration, and Zero-Trust Private Mesh migration (decommissioned public Cloudflared) |

---

## 🛡️ Planning & Execution Methodology

Every plan in this directory follows KryNet's production engineering standard:
1. **Live State Validation:** Direct audit of all active network sockets, DNS resolvers, and daemon configs across the physical nodes.
2. **Impact & Risk Assessment:** Detailed service-by-service analysis (mobile apps, webhooks, media streaming, auth).
3. **Phased Execution:** Pre-flight backups ➔ Staged rollout ➔ Multi-node verification ➔ Instant rollback strategy.
4. **Agentic Automation:** Providing scriptable CLI and API interfaces for coding agents on Mac and server nodes.
