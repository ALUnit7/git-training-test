#!/usr/bin/env bash
# scripts/deploy.sh — vision-toolkit 一键部署主脚本
#
# 用法：./scripts/deploy.sh [选项]
#
# 选项：
#   -n, --dry-run          预演模式，只打印将执行的命令
#   -t, --image-tag TAG    要部署的镜像 tag（默认读 config）
#       --skip-tests       跳过部署后的冒烟测试（不建议）
#       --skip-build       不重新构建镜像，直接用已有的
#   -h, --help             显示帮助

set -euo pipefail

# ---------- 定位自己 ----------
# readlink -f 解引用软链，支持把脚本 ln 到 /usr/local/bin/
SCRIPT_DIR="$(cd "$(dirname "$(readlink -f "${BASH_SOURCE[0]}")")" && pwd)"

# ---------- 加载依赖 ----------
source "${SCRIPT_DIR}/config/deploy.conf"
source "${SCRIPT_DIR}/lib/colors.sh"
source "${SCRIPT_DIR}/lib/logger.sh"
source "${SCRIPT_DIR}/lib/utils.sh"
source "${SCRIPT_DIR}/lib/preflight.sh"

# ========== 临时覆盖日志函数（绕过 logger.sh 问题）==========
log_info()  { echo "[INFO]  $*"; }
log_warn()  { echo "[WARN]  $*" >&2; }
log_error() { echo "[ERROR] $*" >&2; }
log_ok()    { echo "[OK]   $*"; }
log_step()  { echo ""; echo "==> $*"; }
log_debug() { :; }
logger_init() {
    LOG_FILE="/tmp/deploy-$(date +%Y%m%d-%H%M%S).log"
    mkdir -p "$(dirname "$LOG_FILE")"
}
cleanup_old_logs() { :; }
# 确保必要变量存在
PROJECT_ROOT="${PROJECT_ROOT:-$(cd "$SCRIPT_DIR/../.." && pwd)}"
LOG_DIR="${LOG_DIR:-${PROJECT_ROOT}/logs/deploy}"
BACKUP_DIR="${BACKUP_DIR:-${PROJECT_ROOT}/.deploy-backup}"
# ====================================================

# ---------- 默认参数 ----------
DRY_RUN=0
SKIP_TESTS=0
SKIP_BUILD=0
# IMAGE_TAG 已在 deploy.conf 里用 ${IMAGE_TAG:-latest} 给了默认

usage() {
    # 从脚本自身注释提取帮助（单一真实来源）
    sed -n '3,12p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'
    exit 0
}

# ---------- 参数解析 ----------
while [[ $# -gt 0 ]]; do
    case "$1" in
        -n|--dry-run)     DRY_RUN=1; shift ;;
        -t|--image-tag)   IMAGE_TAG="$2"; shift 2 ;;
        --skip-tests)     SKIP_TESTS=1; shift ;;
        --skip-build)     SKIP_BUILD=1; shift ;;
        -h|--help)        usage ;;
        *)
            echo "未知参数：$1" >&2
            echo "用 --help 查看帮助" >&2
            exit 2 ;;
    esac
done

# ---------- 错误陷阱 ----------
on_error() {
    local exit_code=$?
    local line_no=$1
    log_error "脚本在第 ${line_no} 行失败（退出码 ${exit_code}）"
    log_error "查看日志：${LOG_FILE:-未初始化}"
    exit "${exit_code}"
}
trap 'on_error ${LINENO}' ERR
# ---------- run：dry-run 感知的命令执行器 ----------
# 用法：run docker compose up -d
# 注意：不支持管道/重定向——那些场景用 run bash -c '...' 包一层
run() {
    if (( DRY_RUN )); then
        log_info "[DRY-RUN] $*"
        return 0
    fi
    log_debug "$ $*"
    "$@"
}

# ---------- 业务步骤 ----------

step_init() {
    set -x   # 临时开启跟踪
    log_step "初始化部署环境"
    logger_init
    log_info "项目根目录：${PROJECT_ROOT}"
    log_info "目标镜像：${IMAGE_NAME}:${IMAGE_TAG}"
    log_info "dry-run：$([[ ${DRY_RUN} -eq 1 ]] && echo 开 || echo 关)"
    run mkdir -p "${BACKUP_DIR}"
    set +x
}

step_preflight() {
    if (( DRY_RUN )); then
        log_info "[DRY-RUN] 跳过预检（预演模式不真连 docker）"
        return 0
    fi
    run_preflight
}

step_backup() {
    log_step "备份当前运行中的镜像"
    local current
    current=$(docker ps \
        --filter "label=com.docker.compose.project=${COMPOSE_PROJECT_NAME}" \
        --format '{{.Image}}' | head -1 || true)
    if [[ -z "${current}" ]]; then
        log_info "当前没有运行中的容器，跳过备份"
        return 0
    fi
    echo "${current}" > "${BACKUP_DIR}/last-image.txt"
    log_ok "已记录上次镜像：${current}"
}

step_pull_source() {
    log_step "拉取最新代码"
    if ! git -C "${PROJECT_ROOT}" rev-parse --git-dir >/dev/null 2>&1; then
        log_warn "当前目录不是 Git 仓库，跳过拉取"
        return 0
    fi
    run git -C "${PROJECT_ROOT}" fetch --tags
    run git -C "${PROJECT_ROOT}" pull --ff-only
    
}

step_build() {
    if (( SKIP_BUILD )); then
        log_warn "跳过构建（--skip-build）"
        return 0
    fi
    log_step "构建镜像 ${IMAGE_NAME}:${IMAGE_TAG}"
    run docker build \
        -t "${IMAGE_NAME}:${IMAGE_TAG}" \
        -t "${IMAGE_NAME}:latest" \
        -f "${PROJECT_ROOT}/Dockerfile" \
        "${PROJECT_ROOT}"
    log_ok "镜像构建完成"
}

step_deploy() {
    log_step "滚动启动容器"
    # export 给 docker compose 用
    export IMAGE_TAG
    run docker compose \
        -p "${COMPOSE_PROJECT_NAME}" \
        -f "${COMPOSE_FILE:-${PROJECT_ROOT}/docker-compose.yml}" \
        up -d --remove-orphans
    log_ok "compose up 完成"
}

step_wait_healthy() {
    log_step "等待服务健康"
    if (( DRY_RUN )); then
        log_info "[DRY-RUN] 跳过健康检查"
        return 0
    fi
    wait_for_port localhost "${SERVICE_PORT}" 30
    wait_for_http "${HEALTHCHECK_URL}" "${HEALTHCHECK_TIMEOUT}"
    log_ok "健康检查通过"
}

step_smoke_test() {
    if (( SKIP_TESTS )); then
        log_warn "跳过冒烟测试（--skip-tests）"
        return 0
    fi
    log_step "冒烟测试"
    run docker compose \
        -p "${COMPOSE_PROJECT_NAME}" \
        exec -T app pytest -m smoke -x --tb=short
    log_ok "冒烟测试通过"
}

# ---------- main ----------
main() {
    step_init
    step_preflight
    step_backup
    step_pull_source
    step_build
    step_deploy
    step_wait_healthy
    step_smoke_test

    cleanup_old_logs 10
    log_ok "部署完成：${IMAGE_NAME}:${IMAGE_TAG}"
    log_info "查看容器日志：docker compose -p ${COMPOSE_PROJECT_NAME} logs -f app"
    log_info "如需回滚：./scripts/rollback.sh"
}

main "$@"