-- V3: seed data — a realistic, internally-consistent baseline for Week 2 development.
--
-- Why this exists (see docs/decision-log.md): the schema is empty; to develop and
-- test reads/filters/redemptions we need known, stable, FK-valid rows that are the
-- same on every machine and in CI. Flyway makes that versioned + one-time.
--
-- Two techniques worth noting:
--   1. PKs are GENERATED ALWAYS AS IDENTITY -> Postgres forbids explicit id values.
--      So every FK is resolved by a NATURAL-KEY SUBQUERY (look the parent up by
--      name/email), not a hardcoded number. Order-independent, and the identity
--      sequences stay correct (no manual reset needed).
--   2. The ledger honours the invariant  wallet.balance == SUM(ledger.delta)  per user.
--
-- DB-owned columns (created_at, joined_at) are omitted on purpose — DEFAULT now() fills them.
-- Password hashes are throwaway placeholders; real auth arrives in Week 3.

-- Two employers: Acme is the main tenant; Globex exists so multi-tenant filtering
-- (findByEmployer_Id...) provably excludes the other tenant.
INSERT INTO employers (name) VALUES
    ('Acme Corporation'),
    ('Globex Inc');

-- Users. Acme: one admin, one platform admin, three members. Globex: one admin, one member.
INSERT INTO users (employer_id, email, password_hash, role) VALUES
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'anita@acme.com',  '$2a$10$seedhashseedhashseedhashseedhashseedhashseedhashseedha', 'EMPLOYER_ADMIN'),
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'admin@wellnest.com', '$2a$10$seedhashseedhashseedhashseedhashseedhashseedhashseedha', 'ADMIN'),
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'priya@acme.com',  '$2a$10$seedhashseedhashseedhashseedhashseedhashseedhashseedha', 'MEMBER'),
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'raj@acme.com',    '$2a$10$seedhashseedhashseedhashseedhashseedhashseedhashseedha', 'MEMBER'),
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'meera@acme.com',  '$2a$10$seedhashseedhashseedhashseedhashseedhashseedhashseedha', 'MEMBER'),
    ((SELECT id FROM employers WHERE name = 'Globex Inc'),       'gadmin@globex.com','$2a$10$seedhashseedhashseedhashseedhashseedhashseedhashseedha', 'EMPLOYER_ADMIN'),
    ((SELECT id FROM employers WHERE name = 'Globex Inc'),       'sam@globex.com',  '$2a$10$seedhashseedhashseedhashseedhashseedhashseedhashseedha', 'MEMBER');

-- Challenges. Acme has one ACTIVE, one COMPLETED, one DRAFT (three statuses to test filters).
-- Windows are relative to now() so the ACTIVE one always straddles "today".
INSERT INTO challenges (employer_id, name, type, starts_at, ends_at, status) VALUES
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'October Step Challenge', 'STEPS',      now() - interval '10 days', now() + interval '20 days', 'ACTIVE'),
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'Mindful March',          'MEDITATION', now() - interval '60 days', now() - interval '30 days', 'COMPLETED'),
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'Sleep Reset (planned)',  'SLEEP',      now() + interval '15 days', now() + interval '45 days', 'DRAFT'),
    ((SELECT id FROM employers WHERE name = 'Globex Inc'),       'Globex Walks',           'STEPS',      now() - interval '5 days',  now() + interval '25 days', 'ACTIVE');

-- Challenge memberships. joined_at is DB-owned (omitted).
INSERT INTO challenge_members (challenge_id, user_id) VALUES
    ((SELECT id FROM challenges WHERE name = 'October Step Challenge'), (SELECT id FROM users WHERE email = 'priya@acme.com')),
    ((SELECT id FROM challenges WHERE name = 'October Step Challenge'), (SELECT id FROM users WHERE email = 'raj@acme.com')),
    ((SELECT id FROM challenges WHERE name = 'October Step Challenge'), (SELECT id FROM users WHERE email = 'meera@acme.com')),
    ((SELECT id FROM challenges WHERE name = 'Mindful March'),         (SELECT id FROM users WHERE email = 'priya@acme.com')),
    ((SELECT id FROM challenges WHERE name = 'Globex Walks'),          (SELECT id FROM users WHERE email = 'sam@globex.com'));

-- Activities. Mix of challenge-tied and one standalone (challenge_id NULL) to exercise both cases.
INSERT INTO activities (user_id, challenge_id, type, quantity, occurred_at) VALUES
    ((SELECT id FROM users WHERE email = 'priya@acme.com'), (SELECT id FROM challenges WHERE name = 'October Step Challenge'), 'STEPS',      8000, now() - interval '2 days'),
    ((SELECT id FROM users WHERE email = 'priya@acme.com'), NULL,                                                              'WORKOUT',   45,   now() - interval '1 days'),
    ((SELECT id FROM users WHERE email = 'raj@acme.com'),   (SELECT id FROM challenges WHERE name = 'October Step Challenge'), 'STEPS',      12000, now() - interval '2 days'),
    ((SELECT id FROM users WHERE email = 'meera@acme.com'), (SELECT id FROM challenges WHERE name = 'October Step Challenge'), 'STEPS',      5000, now() - interval '3 days'),
    ((SELECT id FROM users WHERE email = 'priya@acme.com'), (SELECT id FROM challenges WHERE name = 'Mindful March'),          'MEDITATION', 20,   now() - interval '40 days'),
    ((SELECT id FROM users WHERE email = 'sam@globex.com'), (SELECT id FROM challenges WHERE name = 'Globex Walks'),           'STEPS',      6000, now() - interval '1 days');

-- Rewards. Acme catalog covers ACTIVE / out-of-stock / INACTIVE. Globex has its own.
INSERT INTO rewards (employer_id, name, points_cost, stock_quantity, status) VALUES
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'Amazon Gift Card $10', 1000, 50,  'ACTIVE'),
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'Extra PTO Day',        5000, 10,  'ACTIVE'),
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'Company Hoodie',       800,  0,   'ACTIVE'),   -- affordable but out of stock
    ((SELECT id FROM employers WHERE name = 'Acme Corporation'), 'Legacy Mug',           200,  100, 'INACTIVE'), -- retired from catalog
    ((SELECT id FROM employers WHERE name = 'Globex Inc'),       'Globex Water Bottle',  500,  20,  'ACTIVE');

-- Wallets (1:1 with a user). balance is set explicitly (DB DEFAULT 0 does not fire on app inserts,
-- and here we want non-zero starting balances). version defaults to 0.
INSERT INTO points_wallet (user_id, balance, version) VALUES
    ((SELECT id FROM users WHERE email = 'priya@acme.com'), 800, 0),
    ((SELECT id FROM users WHERE email = 'raj@acme.com'),   200, 0),
    ((SELECT id FROM users WHERE email = 'meera@acme.com'), 500, 0),
    ((SELECT id FROM users WHERE email = 'sam@globex.com'), 300, 0);

-- One completed redemption: raj spent 1000 on the gift card. idempotency_key would come from
-- the client in real life; here it is a fixed seed value.
INSERT INTO redemptions (user_id, reward_id, idempotency_key, points_spent, status) VALUES
    ((SELECT id FROM users WHERE email = 'raj@acme.com'),
     (SELECT id FROM rewards WHERE name = 'Amazon Gift Card $10'),
     'seed-raj-amazon-0001', 1000, 'FULFILLED');

-- Ledger — append-only history. Each user's deltas SUM to their wallet balance:
--   priya: +500 +300              = 800
--   raj:   +1200 -1000            = 200
--   meera: +500                   = 500
--   sam:   +300                   = 300
-- ref_type/ref_id point at the row that caused the entry (ACTIVITY earns, REDEMPTION spends).
INSERT INTO points_ledger (user_id, delta, reason, ref_type, ref_id) VALUES
    -- priya
    ((SELECT id FROM users WHERE email = 'priya@acme.com'),  500, 'EARN',   'ACTIVITY',
        (SELECT id FROM activities WHERE user_id = (SELECT id FROM users WHERE email = 'priya@acme.com') AND quantity = 8000)),
    ((SELECT id FROM users WHERE email = 'priya@acme.com'),  300, 'EARN',   'ACTIVITY',
        (SELECT id FROM activities WHERE user_id = (SELECT id FROM users WHERE email = 'priya@acme.com') AND type = 'WORKOUT')),
    -- raj: earned then redeemed
    ((SELECT id FROM users WHERE email = 'raj@acme.com'),   1200, 'EARN',   'ACTIVITY',
        (SELECT id FROM activities WHERE user_id = (SELECT id FROM users WHERE email = 'raj@acme.com') AND quantity = 12000)),
    ((SELECT id FROM users WHERE email = 'raj@acme.com'),  -1000, 'REDEEM', 'REDEMPTION',
        (SELECT id FROM redemptions WHERE idempotency_key = 'seed-raj-amazon-0001')),
    -- meera
    ((SELECT id FROM users WHERE email = 'meera@acme.com'),  500, 'EARN',   'ACTIVITY',
        (SELECT id FROM activities WHERE user_id = (SELECT id FROM users WHERE email = 'meera@acme.com') AND quantity = 5000)),
    -- sam (Globex)
    ((SELECT id FROM users WHERE email = 'sam@globex.com'),  300, 'EARN',   'ACTIVITY',
        (SELECT id FROM activities WHERE user_id = (SELECT id FROM users WHERE email = 'sam@globex.com') AND quantity = 6000));
