-- V1: core foundation tables — employers, users, challenges.
-- Multi-tenant root is `employers`; users and challenges hang off it via employer_id.
-- Conventions (see docs/decision-log.md):
--   * PKs: BIGINT GENERATED ALWAYS AS IDENTITY (DB owns the value).
--   * Timestamps: TIMESTAMPTZ, created_at defaults to now().
--   * Fixed-set columns: VARCHAR + named CHECK (Java enum is source of truth).
--   * FKs and CHECKs are explicitly named so later ALTER/DROP migrations are predictable.
--   * employer_id is indexed (Postgres does NOT auto-index foreign keys).
-- Order matters: employers first, because users/challenges reference it.

-- employers: the multi-tenant root. Holds no foreign keys.
CREATE TABLE employers (
    id         BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name       VARCHAR(255) NOT NULL,
    created_at TIMESTAMPTZ  NOT NULL DEFAULT now()
);

-- users: anyone who logs in (member / employer admin / platform admin), distinguished by role.
CREATE TABLE users (
    id            BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employer_id   BIGINT       NOT NULL,
    email         VARCHAR(320) NOT NULL,
    password_hash VARCHAR(255) NOT NULL,
    role          VARCHAR(32)  NOT NULL,
    created_at    TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT users_employer_id_fk FOREIGN KEY (employer_id) REFERENCES employers (id),
    CONSTRAINT users_email_uq       UNIQUE (email),
    CONSTRAINT users_role_check      CHECK (role IN ('MEMBER', 'EMPLOYER_ADMIN', 'ADMIN'))
);

CREATE INDEX idx_users_employer_id ON users (employer_id);

-- challenges: a wellness challenge owned by an employer, running for a date window.
CREATE TABLE challenges (
    id          BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employer_id BIGINT       NOT NULL,
    name        VARCHAR(255) NOT NULL,
    type        VARCHAR(32)  NOT NULL,
    starts_at   TIMESTAMPTZ  NOT NULL,
    ends_at     TIMESTAMPTZ  NOT NULL,
    status      VARCHAR(32)  NOT NULL,
    created_at  TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT challenges_employer_id_fk FOREIGN KEY (employer_id) REFERENCES employers (id),
    CONSTRAINT challenges_status_check    CHECK (status IN ('DRAFT', 'ACTIVE', 'COMPLETED', 'ARCHIVED'))
);

CREATE INDEX idx_challenges_employer_id ON challenges (employer_id);
