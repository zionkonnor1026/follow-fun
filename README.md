# FollowFun

FollowFun 是一个前后端分离项目：

- `backend`：Spring Boot 3 + Maven 后端
- `frontend`：Flutter 前端
- `docker-compose.yml`：本地依赖服务（PostgreSQL、MongoDB、Redis、MinIO）

## 1. 项目启动说明

### 1.1 启动本地依赖服务

在项目根目录执行：

```bash
docker compose up -d
```

会启动以下服务：

- PostgreSQL：`127.0.0.1:5432`
- MongoDB：`127.0.0.1:27017`
- Redis：`127.0.0.1:6379`
- MinIO：`127.0.0.1:9000`
- MinIO Console：`127.0.0.1:9001`

PostgreSQL 默认账号信息已经在 `docker-compose.yml` 中定义：

- 数据库：`followfun_core`
- 用户名：`followfun`
- 密码：`followfun`

### 1.2 后端启动命令

进入后端目录：

```bash
cd backend
```

#### 本地启动

本地启动默认使用 `local` 配置：

```bash
mvn spring-boot:run
```

如果想显式指定本地配置，也可以这样启动：

```bash
mvn spring-boot:run "-Dspring-boot.run.profiles=local"
```

如果希望先加载 `backend/.env.local` 再启动，请在终端中先设置环境变量后再执行 `mvn spring-boot:run`。

#### 服务器配置联调启动

如果你在本地想连远程服务器资源，可以切到生产配置：

```bash
mvn spring-boot:run "-Dspring-boot.run.profiles=prod"
```

启动前请先把 `backend/.env.prod` 中的实际地址、账号、密钥改好，并导入到当前终端环境。

#### 服务器正式启动

服务器上必须使用生产配置：

```bash
mvn clean package
java -jar target/followfun-1.0.0.jar --spring.profiles.active=prod
```

也可以通过环境变量强制指定：

```bash
SPRING_PROFILES_ACTIVE=prod
java -jar target/followfun-1.0.0.jar
```

建议服务器部署时始终显式传入 `prod`，不要依赖默认值。

### 1.3 前端启动命令

进入前端目录：

```bash
cd frontend
flutter pub get
```

#### 本地启动

使用本地环境文件：

```bash
flutter run --dart-define-from-file=env/local.json
```

按平台运行示例：

```bash
flutter run -d windows --dart-define-from-file=env/local.json
flutter run -d edge --dart-define-from-file=env/local.json
```

#### 本地连远程后端

如果前端在本机启动，但接口想连远程服务器：

```bash
flutter run --dart-define-from-file=env/prod.json
```

#### 前端生产构建

```bash
flutter build web --dart-define-from-file=env/prod.json
flutter build windows --dart-define-from-file=env/prod.json
```

## 2. 配置文件说明

### 2.1 后端配置文件

后端已经拆分为以下几类配置：

- `backend/src/main/resources/application.yml`
  - 只保留公共配置和默认激活规则
- `backend/src/main/resources/application-local.yml`
  - 本地开发配置
- `backend/src/main/resources/application-prod.yml`
  - 生产环境配置
- `backend/.env.local`
  - 本地环境变量示例
- `backend/.env.local.example`
  - 可提交到仓库的本地环境变量模板
- `backend/.env.prod`
  - 生产环境变量模板

配置规则如下：

- 本地直接启动时，默认使用 `local`
- 本地也可以手动指定 `prod`，用于联调远程服务器
- 服务器启动时必须显式使用 `prod`

### 2.2 前端配置文件

前端新增了两套环境文件：

- `frontend/env/local.json`
- `frontend/env/prod.json`

Flutter 通过 `--dart-define-from-file` 读取接口地址：

- `local.json`：默认连本地后端 `http://127.0.0.1:8086/api`
- `prod.json`：用于连接远程生产接口

## 3. 推荐启动顺序

### 本地开发

```bash
docker compose up -d
cd backend
mvn spring-boot:run
cd ../frontend
flutter pub get
flutter run --dart-define-from-file=env/local.json
```

### 本地前端联调远程后端

```bash
cd frontend
flutter pub get
flutter run --dart-define-from-file=env/prod.json
```

### 服务器部署

```bash
cd backend
mvn clean package
java -jar target/followfun-1.0.0.jar --spring.profiles.active=prod
```

## 4. 验证命令

后端：

```bash
cd backend
mvn test
```

前端：

```bash
cd frontend
flutter analyze
flutter test
```
