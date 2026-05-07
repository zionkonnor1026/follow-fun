-- 在 psql 中执行本脚本，创建 followfun 独立数据库。
-- 推荐连接 postgres 默认库后执行：
-- psql -U postgres -d postgres -f scripts/create_followfun_db.sql

DROP DATABASE IF EXISTS followfun;
CREATE DATABASE followfun
    WITH
    OWNER = postgres
    ENCODING = 'UTF8'
    TEMPLATE template0;
