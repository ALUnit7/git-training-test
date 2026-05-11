# scripts/lib/logger.sh
# 分级日志：INFO / WARN / ERROR / OK / STEP
# 同时输出到终端和日志文件
# 依赖：colors.sh 已被 source、LOG_DIR 已定义

# 防止重复加载（多个脚本都 source 时避免 readonly 冲突）
[[ -n "${_LOGGER_LOADED:-}" ]] && return
readonly _LOGGER_LOADED=1

# 初始化日志文件（主脚本调用一次）
logger_init() {
    # 确保 LOG_DIR 存在且可写
    if [[ -z "${LOG_DIR:-}" ]]; then
        echo "ERROR: LOG_DIR is not set" >&2
        return 1
    fi
    mkdir -p "${LOG_DIR}" || {
        echo "ERROR: Failed to create LOG_DIR=${LOG_DIR}" >&2
        return 1
    }
    LOG_FILE="${LOG_DIR}/deploy-$(date +%Y%m%d-%H%M%S).log"
    # 创建软链接（忽略失败）
    ln -sf "$(basename "${LOG_FILE}")" "${LOG_DIR}/latest.log" 2>/dev/null || true
    echo "=== 部署开始 $(date -Iseconds) ===" > "${LOG_FILE}" || {
        echo "ERROR: Failed to write to ${LOG_FILE}" >&2
        return 1
    }
}


# 内部：写带时间戳的纯文本到日志文件（无颜色）
_log_to_file() {
    [[ -n "${LOG_FILE:-}" ]] && echo "[$(date +%H:%M:%S)] $*" >> "${LOG_FILE}"
}
log_debug() {
    if [[ "${DEBUG:-0}" == "1" ]]; then
        echo -e "${C_CYAN}[DEBUG]${C_RESET} $1" | tee -a "$LOG_FILE"
    fi
}
log_info()  { echo -e "${C_BLUE}[INFO]${C_RESET}  $*";        _log_to_file "[INFO]  $*"; }
log_warn()  { echo -e "${C_YELLOW}[WARN]${C_RESET}  $*" >&2;  _log_to_file "[WARN]  $*"; }
log_error() { echo -e "${C_RED}[ERROR]${C_RESET} $*" >&2;     _log_to_file "[ERROR] $*"; }
log_ok()    { echo -e "${C_GREEN}[ OK ]${C_RESET}  $*";       _log_to_file "[ OK ]  $*"; }

# 步骤分隔，长日志里视觉锚点
log_step() {
    echo ""
    echo "==> $*"
    _log_to_file "==> $*"
}