#!/bin/bash
#
# CleanMac 编译脚本
# 用法: ./build.sh [命令]
#
# 命令:
#   build    - 编译项目 (默认)
#   clean    - 清理编译缓存
#   run      - 清理 + 编译 + 运行
#   release  - Release 模式编译
#   dmg      - 打包成 DMG 安装包
#   help     - 显示帮助
#

set -e

# 切换到脚本所在目录
cd "$(dirname "$0")"

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# 项目配置
PROJECT="CleanMac.xcodeproj"
SCHEME="CleanMac"
DESTINATION="platform=macOS"
BUILD_DIR="build"
APP_NAME="CleanMac"
DMG_NAME="CleanMac-Installer"
VERSION="1.0.0"

# 打印带颜色的消息
info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

warn() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

error() {
    echo -e "${RED}[ERROR]${NC} $1"
    exit 1
}

step() {
    echo -e "\n${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
    echo -e "${CYAN}  $1${NC}"
    echo -e "${CYAN}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}\n"
}

# 显示帮助
show_help() {
    echo "CleanMac 编译脚本"
    echo ""
    echo "用法: ./build.sh [命令]"
    echo ""
    echo "命令:"
    echo "  build    - 编译项目 (默认)"
    echo "  clean    - 清理编译缓存"
    echo "  run      - 清理 + 编译 + 运行"
    echo "  release  - Release 模式编译"
    echo "  dmg      - 打包成 DMG 安装包"
    echo "  help     - 显示帮助"
    echo ""
    echo "示例:"
    echo "  ./build.sh          # 编译项目"
    echo "  ./build.sh run      # 清理后编译并运行"
    echo "  ./build.sh clean    # 清理缓存"
    echo "  ./build.sh dmg      # 打包 DMG 安装包"
}

# 检查依赖
check_dependencies() {
    if ! command -v xcodebuild &> /dev/null; then
        error "未找到 xcodebuild，请安装 Xcode"
    fi

    if [ ! -d "$PROJECT" ]; then
        error "未找到项目文件: $PROJECT"
    fi
}

# 清理编译缓存
clean_build() {
    info "清理编译缓存..."

    # 清理 DerivedData
    if [ -d "$HOME/Library/Developer/Xcode/DerivedData" ]; then
        rm -rf "$HOME/Library/Developer/Xcode/DerivedData/CleanMac-"*
        success "已清理 DerivedData"
    fi

    # 清理本地 build 目录
    if [ -d "$BUILD_DIR" ]; then
        rm -rf "$BUILD_DIR"
        success "已清理 build 目录"
    fi

    # 清理 Xcode 缓存
    xcodebuild clean -project "$PROJECT" -scheme "$SCHEME" 2>/dev/null || true
    success "清理完成"
}

# 编译项目
build_project() {
    local config=${1:-Debug}

    info "开始编译 (配置: $config)..."
    info "目标平台: macOS (Apple Silicon)"

    # 记录开始时间
    local start_time=$(date +%s)

    # 编译
    xcodebuild \
        -project "$PROJECT" \
        -scheme "$SCHEME" \
        -destination "$DESTINATION" \
        -configuration "$config" \
        -derivedDataPath "$BUILD_DIR" \
        build 2>&1 | while IFS= read -r line; do
            # 过滤并高亮重要信息
            if [[ "$line" == *"error:"* ]]; then
                echo -e "${RED}$line${NC}"
            elif [[ "$line" == *"warning:"* ]]; then
                echo -e "${YELLOW}$line${NC}"
            elif [[ "$line" == *"BUILD SUCCEEDED"* ]]; then
                echo -e "${GREEN}$line${NC}"
            elif [[ "$line" == *"BUILD FAILED"* ]]; then
                echo -e "${RED}$line${NC}"
            elif [[ "$line" == *"Compiling"* ]] || [[ "$line" == *"Linking"* ]]; then
                echo -e "${BLUE}$line${NC}"
            fi
        done

    # 检查编译结果
    local end_time=$(date +%s)
    local duration=$((end_time - start_time))

    if [ $? -eq 0 ]; then
        success "编译成功! 耗时: ${duration}秒"
    else
        error "编译失败"
    fi
}

# 运行应用（先清理，再编译，最后运行）
run_app() {
    # 1. 先清理
    clean_build

    # 2. 再编译
    build_project "Debug"

    # 3. 查找并启动应用
    local app_path=$(find "$BUILD_DIR" -name "${APP_NAME}.app" -type d | head -1)

    if [ -z "$app_path" ]; then
        error "编译失败，无法找到应用"
    fi

    success "找到应用: $app_path"
    info "启动 ${APP_NAME}..."

    open "$app_path"
}

# Release 编译
build_release() {
    info "开始 Release 编译..."
    build_project "Release"

    # 查找编译产物
    local app_path=$(find "$BUILD_DIR" -name "${APP_NAME}.app" -type d | head -1)

    if [ -n "$app_path" ]; then
        success "Release 编译完成!"
        info "应用路径: $app_path"

        # 显示应用大小
        local app_size=$(du -sh "$app_path" | cut -f1)
        info "应用大小: $app_size"
    fi
}

# 打包 DMG 安装包
build_dmg() {
    step "开始打包 DMG 安装包"

    # 1. 清理并编译 Release 版本
    clean_build
    build_project "Release"

    # 2. 查找编译产物
    local app_path=$(find "$BUILD_DIR" -name "${APP_NAME}.app" -type d | head -1)

    if [ -z "$app_path" ]; then
        error "编译失败，无法找到应用"
    fi

    success "找到应用: $app_path"

    # 3. 创建 DMG 打包目录
    local dmg_staging="${BUILD_DIR}/dmg-staging"
    local dmg_output="${BUILD_DIR}/${DMG_NAME}-v${VERSION}.dmg"

    info "创建打包目录..."
    rm -rf "$dmg_staging"
    mkdir -p "$dmg_staging"

    # 4. 复制应用到打包目录
    info "复制应用..."
    cp -R "$app_path" "$dmg_staging/"

    # 5. 创建 Applications 快捷方式（用于拖拽安装）
    info "创建 Applications 快捷方式..."
    ln -sf /Applications "$dmg_staging/Applications"

    # 6. 删除旧的 DMG（如果存在）
    if [ -f "$dmg_output" ]; then
        rm -f "$dmg_output"
    fi

    # 7. 创建 DMG
    info "正在创建 DMG..."
    hdiutil create \
        -volname "${APP_NAME}" \
        -srcfolder "$dmg_staging" \
        -ov \
        -format UDZO \
        -imagekey zlib-level=9 \
        "$dmg_output" 2>&1 | grep -v "^$"

    # 8. 清理临时文件
    rm -rf "$dmg_staging"

    # 9. 显示结果
    if [ -f "$dmg_output" ]; then
        local dmg_size=$(du -sh "$dmg_output" | cut -f1)

        step "DMG 打包完成!"
        echo -e "  📦 安装包路径: ${GREEN}$(pwd)/$dmg_output${NC}"
        echo -e "  📏 安装包大小: ${GREEN}$dmg_size${NC}"
        echo -e "  📋 版本: ${GREEN}v${VERSION}${NC}"
        echo ""
        echo -e "  ${YELLOW}安装说明:${NC}"
        echo -e "  1. 双击打开 DMG 文件"
        echo -e "  2. 将 ${APP_NAME}.app 拖入 Applications 文件夹"
        echo -e "  3. 在启动台中打开 ${APP_NAME}"
        echo ""

        # 询问是否打开 DMG
        read -p "是否打开 DMG 文件? (y/n) " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            open "$dmg_output"
        fi
    else
        error "DMG 创建失败"
    fi
}

# 显示项目信息
show_info() {
    echo ""
    echo "=========================================="
    echo "  CleanMac - Apple Silicon 清理工具"
    echo "=========================================="
    echo ""
    echo "项目配置:"
    echo "  项目: $PROJECT"
    echo "  Scheme: $SCHEME"
    echo "  目标: macOS 14+ (ARM64)"
    echo "  版本: $VERSION"
    echo ""
    echo "源码统计:"
    local swift_count=$(find CleanMac -name "*.swift" | wc -l | tr -d ' ')
    local line_count=$(find CleanMac -name "*.swift" -exec cat {} + | wc -l | tr -d ' ')
    echo "  Swift 文件: $swift_count"
    echo "  代码行数: $line_count"
    echo ""
}

# 主函数
main() {
    local command=${1:-build}

    # 检查依赖
    check_dependencies

    # 显示项目信息
    show_info

    case "$command" in
        build)
            build_project "Debug"
            ;;
        clean)
            clean_build
            ;;
        run)
            run_app
            ;;
        release)
            build_release
            ;;
        dmg)
            build_dmg
            ;;
        help|--help|-h)
            show_help
            ;;
        *)
            error "未知命令: $command\n运行 ./build.sh help 查看帮助"
            ;;
    esac
}

# 执行主函数
main "$@"
