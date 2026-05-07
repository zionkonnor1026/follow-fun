CREATE EXTENSION IF NOT EXISTS postgis;

CREATE TABLE IF NOT EXISTS ff_user (
    id BIGSERIAL PRIMARY KEY,
    username VARCHAR(64) NOT NULL UNIQUE,
    email VARCHAR(128),
    phone VARCHAR(32) UNIQUE,
    password_hash VARCHAR(255),
    display_name VARCHAR(64),
    avatar_url VARCHAR(512),
    gender VARCHAR(32),
    bio VARCHAR(500),
    city VARCHAR(64),
    address VARCHAR(255),
    real_name_verified BOOLEAN NOT NULL DEFAULT FALSE,
    status VARCHAR(32) NOT NULL DEFAULT 'ACTIVE',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS user_auth_identity (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL REFERENCES ff_user(id),
    identity_type VARCHAR(32) NOT NULL,
    identifier VARCHAR(128) NOT NULL,
    union_id VARCHAR(128),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (identity_type, identifier)
);

CREATE TABLE IF NOT EXISTS points_account (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL UNIQUE REFERENCES ff_user(id),
    available_points INTEGER NOT NULL DEFAULT 0,
    frozen_points INTEGER NOT NULL DEFAULT 0,
    total_earned_points INTEGER NOT NULL DEFAULT 0,
    total_penalty_points INTEGER NOT NULL DEFAULT 0,
    version BIGINT NOT NULL DEFAULT 0,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT ck_points_account_non_negative CHECK (available_points >= 0 AND frozen_points >= 0)
);

CREATE TABLE IF NOT EXISTS points_ledger (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL REFERENCES ff_user(id),
    change_type VARCHAR(32) NOT NULL,
    amount INTEGER NOT NULL,
    available_before INTEGER NOT NULL,
    available_after INTEGER NOT NULL,
    frozen_before INTEGER NOT NULL,
    frozen_after INTEGER NOT NULL,
    biz_type VARCHAR(64) NOT NULL,
    biz_id VARCHAR(128) NOT NULL,
    idempotency_key VARCHAR(128) NOT NULL UNIQUE,
    remark VARCHAR(255),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS points_freeze (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL REFERENCES ff_user(id),
    activity_id BIGINT NOT NULL,
    amount INTEGER NOT NULL,
    status VARCHAR(32) NOT NULL,
    idempotency_key VARCHAR(128) NOT NULL UNIQUE,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (user_id, activity_id)
);

CREATE TABLE IF NOT EXISTS activity (
    id BIGSERIAL PRIMARY KEY,
    creator_id BIGINT NOT NULL REFERENCES ff_user(id),
    name VARCHAR(120) NOT NULL,
    description TEXT,
    activity_date TIMESTAMP NOT NULL,
    contract_points INTEGER NOT NULL DEFAULT 0,
    image_url VARCHAR(512),
    location_name VARCHAR(255),
    address VARCHAR(255),
    latitude NUMERIC(10, 7),
    longitude NUMERIC(10, 7),
    checkin_distance_meters INTEGER NOT NULL DEFAULT 200,
    refund_before_minutes INTEGER NOT NULL DEFAULT 10,
    refund_before_minutes_rate NUMERIC(5, 4) NOT NULL DEFAULT 0.5,
    refund_before_hours INTEGER NOT NULL DEFAULT 3,
    refund_before_hours_rate NUMERIC(5, 4) NOT NULL DEFAULT 0.8,
    refund_before_early_rate NUMERIC(5, 4) NOT NULL DEFAULT 1.0,
    late_arrival_window_hours INTEGER NOT NULL DEFAULT 2,
    late_arrival_penalty_rate NUMERIC(5, 4) NOT NULL DEFAULT 0.2,
    allow_member_direct_message BOOLEAN NOT NULL DEFAULT TRUE,
    status VARCHAR(32) NOT NULL DEFAULT 'RECRUITING',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_activity_creator ON activity(creator_id);
CREATE INDEX IF NOT EXISTS idx_activity_date ON activity(activity_date);
CREATE INDEX IF NOT EXISTS idx_activity_location ON activity(latitude, longitude);

CREATE TABLE IF NOT EXISTS activity_participant (
    id BIGSERIAL PRIMARY KEY,
    activity_id BIGINT NOT NULL REFERENCES activity(id),
    user_id BIGINT NOT NULL REFERENCES ff_user(id),
    status VARCHAR(32) NOT NULL,
    quit_requested BOOLEAN NOT NULL DEFAULT FALSE,
    attended BOOLEAN NOT NULL DEFAULT FALSE,
    checkin_time TIMESTAMP,
    checkin_distance_meters NUMERIC(12, 2),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (activity_id, user_id)
);

CREATE INDEX IF NOT EXISTS idx_participant_activity ON activity_participant(activity_id);
CREATE INDEX IF NOT EXISTS idx_participant_user ON activity_participant(user_id);

CREATE TABLE IF NOT EXISTS checkin_record (
    id BIGSERIAL PRIMARY KEY,
    activity_id BIGINT NOT NULL REFERENCES activity(id),
    user_id BIGINT NOT NULL REFERENCES ff_user(id),
    latitude NUMERIC(10, 7) NOT NULL,
    longitude NUMERIC(10, 7) NOT NULL,
    accuracy_meters NUMERIC(10, 2),
    distance_meters NUMERIC(12, 2),
    result VARCHAR(32) NOT NULL,
    failure_reason VARCHAR(255),
    client_located_at TIMESTAMP,
    server_received_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    device_info VARCHAR(255),
    ip_address VARCHAR(64),
    rule_version VARCHAR(32) NOT NULL DEFAULT 'v1'
);

CREATE INDEX IF NOT EXISTS idx_checkin_activity_user ON checkin_record(activity_id, user_id);

CREATE TABLE IF NOT EXISTS file_object (
    id BIGSERIAL PRIMARY KEY,
    bucket VARCHAR(128) NOT NULL,
    object_key VARCHAR(512) NOT NULL,
    original_name VARCHAR(255),
    content_type VARCHAR(128),
    file_size BIGINT,
    biz_type VARCHAR(64),
    biz_id VARCHAR(128),
    uploader_id BIGINT,
    access_policy VARCHAR(32) NOT NULL,
    status VARCHAR(32) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (bucket, object_key)
);

CREATE TABLE IF NOT EXISTS notification (
    id BIGSERIAL PRIMARY KEY,
    user_id BIGINT NOT NULL REFERENCES ff_user(id),
    title VARCHAR(120) NOT NULL,
    content VARCHAR(500) NOT NULL,
    read_status VARCHAR(32) NOT NULL DEFAULT 'UNREAD',
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE IF NOT EXISTS outbox_event (
    id BIGSERIAL PRIMARY KEY,
    event_type VARCHAR(64) NOT NULL,
    biz_type VARCHAR(64) NOT NULL,
    biz_id VARCHAR(128) NOT NULL,
    payload TEXT NOT NULL,
    status VARCHAR(32) NOT NULL,
    retry_count INTEGER NOT NULL DEFAULT 0,
    next_retry_time TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    last_error VARCHAR(1000),
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX IF NOT EXISTS idx_outbox_status_next_time ON outbox_event(status, next_retry_time);
