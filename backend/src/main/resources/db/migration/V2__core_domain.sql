-- challenge_members: M:N junction between users and challenges
CREATE TABLE challenge_members (
    id           BIGINT      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    challenge_id BIGINT      NOT NULL,
    user_id      BIGINT      NOT NULL,
    joined_at    TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT challenge_members_challenge_id_fk  FOREIGN KEY (challenge_id) REFERENCES challenges (id),
    CONSTRAINT challenge_members_user_id_fk       FOREIGN KEY (user_id)      REFERENCES users (id),
    CONSTRAINT challenge_members_challenge_user_uq UNIQUE (challenge_id, user_id)
);
CREATE INDEX idx_challenge_members_user_id ON challenge_members (user_id);

-- activities: the points faucet; challenge_id nullable (standalone or in-challenge)
CREATE TABLE activities (
    id           BIGINT      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id      BIGINT      NOT NULL,
    challenge_id BIGINT,
    type         VARCHAR(32) NOT NULL,
    quantity     INT         NOT NULL,
    occurred_at  TIMESTAMPTZ NOT NULL,
    created_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT activities_user_id_fk      FOREIGN KEY (user_id)      REFERENCES users (id),
    CONSTRAINT activities_challenge_id_fk FOREIGN KEY (challenge_id) REFERENCES challenges (id),
    CONSTRAINT activities_type_check      CHECK (type IN ('STEPS', 'WORKOUT', 'MEDITATION', 'SLEEP'))
);
CREATE INDEX idx_activities_user_id ON activities (user_id);

-- points_wallet: 1:1 with users (UNIQUE user_id), version = optimistic-lock seed
CREATE TABLE points_wallet (
    id         BIGINT      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id    BIGINT      NOT NULL,
    balance    BIGINT      NOT NULL DEFAULT 0,
    version    BIGINT      NOT NULL DEFAULT 0,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT points_wallet_user_id_fk FOREIGN KEY (user_id) REFERENCES users (id),
    CONSTRAINT points_wallet_user_id_uq UNIQUE (user_id)
);

-- points_ledger: append-only truth; ref_id is polymorphic (no FK)
CREATE TABLE points_ledger (
    id         BIGINT      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id    BIGINT      NOT NULL,
    delta      BIGINT      NOT NULL,
    reason     VARCHAR(32) NOT NULL,
    ref_type   VARCHAR(32) NOT NULL,
    ref_id     BIGINT      NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT points_ledger_user_id_fk    FOREIGN KEY (user_id) REFERENCES users (id),
    CONSTRAINT points_ledger_delta_check    CHECK (delta <> 0),
    CONSTRAINT points_ledger_reason_check   CHECK (reason IN ('EARN', 'REDEEM', 'VOID', 'REFUND')),
    CONSTRAINT points_ledger_ref_type_check CHECK (ref_type IN ('ACTIVITY', 'REDEMPTION'))
);
CREATE INDEX idx_points_ledger_user_id_created_at ON points_ledger (user_id, created_at);

-- rewards: per-employer catalog; scarce stock_quantity + version (oversell guard)
CREATE TABLE rewards (
    id             BIGINT       GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    employer_id    BIGINT       NOT NULL,
    name           VARCHAR(255) NOT NULL,
    points_cost    BIGINT       NOT NULL,
    stock_quantity INT          NOT NULL,
    status         VARCHAR(32)  NOT NULL,
    version        BIGINT       NOT NULL DEFAULT 0,
    created_at     TIMESTAMPTZ  NOT NULL DEFAULT now(),
    CONSTRAINT rewards_employer_id_fk       FOREIGN KEY (employer_id) REFERENCES employers (id),
    CONSTRAINT rewards_points_cost_check    CHECK (points_cost > 0),
    CONSTRAINT rewards_stock_quantity_check CHECK (stock_quantity >= 0),
    CONSTRAINT rewards_status_check         CHECK (status IN ('ACTIVE', 'INACTIVE'))
);
CREATE INDEX idx_rewards_employer_id ON rewards (employer_id);

-- redemptions: idempotency_key (UNIQUE) = exactly-once guard; points_spent = cost snapshot
CREATE TABLE redemptions (
    id              BIGINT      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    user_id         BIGINT      NOT NULL,
    reward_id       BIGINT      NOT NULL,
    idempotency_key VARCHAR(64) NOT NULL,
    points_spent    BIGINT      NOT NULL,
    status          VARCHAR(32) NOT NULL,
    created_at      TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT redemptions_user_id_fk         FOREIGN KEY (user_id)   REFERENCES users (id),
    CONSTRAINT redemptions_reward_id_fk       FOREIGN KEY (reward_id) REFERENCES rewards (id),
    CONSTRAINT redemptions_idempotency_key_uq UNIQUE (idempotency_key),
    CONSTRAINT redemptions_status_check       CHECK (status IN ('PENDING', 'FULFILLED', 'VOIDED', 'REFUNDED'))
);
CREATE INDEX idx_redemptions_user_id ON redemptions (user_id);
