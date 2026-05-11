
# Vision Toolkit

一个基于 OpenCV 的计算机视觉工具库，提供图像滤波、变换等功能。

## 功能特性

- 图像滤波（filters.cpp）
- 图像变换（transforms.cpp）
- 支持 CMake 构建
- 提供 Docker 开发环境

## 系统要求

- Ubuntu 20.04 或更高版本
- CMake 3.10+
- OpenCV 4.2+
- C++17 编译器

## 快速开始

### 1. 克隆仓库

```bash
git clone <your-repo-url>
cd vision-toolkit
```

### 2. 使用 Docker 开发环境（推荐）

确保已安装 Docker，然后：

```bash
# 在 VS Code 中打开项目
code .

# 按 F1，选择 "Dev Containers: Reopen in Container"
```

容器会自动配置好所有依赖。

### 3. 本地构建

```bash
mkdir build && cd build
cmake ..
make -j$(nproc)
```

## 使用示例

```cpp
#include "filters.h"
#include "transforms.h"
#include <opencv2/opencv.hpp>

int main() {
    cv::Mat image = cv::imread("input.jpg");
    cv::Mat result = vision_toolkit::apply_gaussian_blur(image, 5);
    cv::imwrite("output.jpg", result);
    return 0;
}
```

### 运行示例程序

```bash
./build/demo
```

## 项目结构

```
vision-toolkit/
├── .devcontainer/       # VS Code 开发容器配置
│   ├── Dockerfile
│   └── devcontainer.json
├── include/             # 头文件
│   ├── filters.h
│   └── transforms.h
├── src/                 # 源文件
│   ├── filters.cpp
│   └── transforms.cpp
├── examples/            # 示例程序
│   └── demo.cpp
├── tests/               # 单元测试
│   └── test_filters.cpp
├── CMakeLists.txt
└── README.md
```

## 测试

```bash
cd build
ctest --output-on-failure
```

## 常见问题

### Q: 找不到 OpenCV？
A: 安装 OpenCV：`sudo apt-get install libopencv-dev`

### Q: 编译时 CMake 报错？
A: 确保已安装 CMake 3.10+：`sudo apt-get install cmake`

### Q: Docker 权限被拒绝？
A: 将用户添加到 docker 组：`sudo usermod -aG docker $USER`，然后重新登录。

## 贡献指南

欢迎提交 Issue 和 Pull Request。

## 许可证

[MIT](LICENSE) © [Your Name]
```

## 针对性建议（根据你的项目）

### 1. 注意 CMakeLists.txt 的问题
你的 `CMakeLists.txt` 中有 `add_executable(app src/filters.cpp)`，这会导致重复编译。建议在 README 中说明：

```markdown
## 注意事项

当前 CMakeLists.txt 中的 `app` 目标存在重复编译问题，建议使用 `demo` 作为示例。如需独立可执行文件，请创建 `src/main.cpp`。
```

### 2. 强调 Docker 开发流程
由于你已经配置好了 devcontainer，可以在 README 中重点介绍一键开发环境：

```markdown
## 开发环境（推荐）

本项目配置了 VS Code 开发容器，自动包含所有依赖（CMake、OpenCV、GTest等）。

1. 安装 [Docker](https://docs.docker.com/engine/install/) 和 [VS Code](https://code.visualstudio.com/)
2. 安装 VS Code 扩展 "Dev Containers"
3. 克隆项目并在 VS Code 中打开
4. 按 `F1`，选择 "Dev Containers: Reopen in Container"

容器启动后，终端中执行：
```bash
cd /workspace/build && cmake .. && make
```
```
## 部署

本项目提供一套 bash 脚本，一键完成构建、测试、启动。详见 `scripts/`。

### 首次部署

```bash
./scripts/deploy.sh --dry-run    # 不真跑，先看执行计划
./scripts/deploy.sh               # 正式部署
./scripts/status.sh               # 查看状态
```

### 日常操作

| 场景 | 命令 |
|------|------|
| 部署最新代码 | `./scripts/deploy.sh` |
| 指定 tag 部署 | `./scripts/deploy.sh --image-tag v1.2.3` |
| 不构建直接启 | `./scripts/deploy.sh --skip-build` |
| 跳过冒烟测试 | `./scripts/deploy.sh --skip-tests` |
| 回滚到上一版 | `./scripts/rollback.sh` |
| 看服务状态 | `./scripts/status.sh` |
| 状态（JSON） | `./scripts/status.sh --json` |

### 日志与备份

- 当前日志：`logs/deploy/latest.log`（软链指向最新一次）
- 历史日志：`logs/deploy/deploy-YYYYMMDD-HHMMSS.log`（自动保留最近 10 份）
- 备份记录：`.deploy-backup/last-image.txt`（供 rollback 使用）

### 配置

所有可调参数在 `scripts/config/deploy.conf`。常改的：
- `SERVICE_PORT`：对外端口
- `HEALTHCHECK_TIMEOUT`：健康检查总超时（秒）
- `MIN_DISK_GB`：部署前最少可用磁盘


