# Corporate Wellbeing Platform

A production-grade, end-to-end employee wellbeing & engagement platform — built to demonstrate senior
Java backend capability: real concurrency handling, full observability, AWS deployment, a RAG/AI
feature, and a React frontend. Modeled on **Personify Health**; this build implements the
**engagement core** (challenges → activity → points → rewards + an AI benefits assistant) deeply,
with the other product pillars left as future work.

The centerpiece is the **points economy under load** — spend points exactly once and never oversell a
limited reward: 1,000 members, 10 gift cards left, grant exactly 10.

## Status
🚧 Week 1 — Design & foundation.

## Tech stack
Java 21 · Spring Boot 3 · Spring Data JPA · Spring Security (JWT) · Maven · PostgreSQL + pgvector ·
Redis · SQS · SES · Spring AI · Docker → ECS/Fargate · Terraform · GitHub Actions · CloudWatch · k6 ·
React + MUI.

## Local development
Postgres and Redis run as **native local installs** (not Docker Compose). See
[docs/design.md](docs/design.md) §6 and the [decision log](docs/decision-log.md).

## Docs
- [Design document](docs/design.md)
- [Roadmap](docs/roadmap.md) — the 8-week plan
- [Decision log](docs/decision-log.md) — every "chose X over Y because Z"

## Roadmap (8 weeks)
| Week | Milestone |
|------|-----------|
| 1 | Design doc, diagram, schema, running skeleton |
| 2 | Secured multi-tenant CRUD APIs + JWT auth |
| 3 | Concurrency-safe redemption flow (centerpiece) |
| 4 | Async wearable ingestion + DLQ + leaderboards |
| 5 | Deployed on AWS via CI/CD, infra in Terraform |
| 6 | Full observability + RAG retrieval |
| 7 | Hardened RAG + load tests + post-mortems |
| 8 | React frontend + rehearsed interview narrative |
