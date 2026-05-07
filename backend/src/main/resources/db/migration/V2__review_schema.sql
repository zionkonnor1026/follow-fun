CREATE TABLE IF NOT EXISTS review (
    id BIGSERIAL PRIMARY KEY,
    activity_id BIGINT NOT NULL REFERENCES activity(id),
    reviewer_id BIGINT NOT NULL REFERENCES ff_user(id),
    target_user_id BIGINT REFERENCES ff_user(id),
    rating INTEGER NOT NULL,
    content VARCHAR(1000),
    review_type VARCHAR(32) NOT NULL,
    created_at TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    UNIQUE (activity_id, reviewer_id, target_user_id, review_type)
);

CREATE INDEX IF NOT EXISTS idx_review_activity ON review(activity_id);
CREATE INDEX IF NOT EXISTS idx_review_target_user ON review(target_user_id);
