#!/bin/bash

# TStrategyWeb 服务管理脚本
# 支持 dev（开发模式）和 prod（生产模式）

APP_NAME="tstrategy-web"
PORT=3001
API_PORT=8080
PID_FILE="web.pid"
LOG_FILE="web.log"
MODE="${2:-prod}"  # 默认生产模式

cd "$(dirname "$0")"

# 杀掉占用端口的进程
kill_port() {
    local port=$1
    local pid=$(lsof -t -i:$port 2>/dev/null)
    if [ -n "$pid" ]; then
        echo "杀掉占用端口 $port 的进程 (PID: $pid)..."
        kill -9 $pid 2>/dev/null
        sleep 1
    fi
}

# 查找可用端口
find_port() {
    local port=$1
    while lsof -i:$port >/dev/null 2>&1; do
        port=$((port + 1))
    done
    echo $port
}

start() {
    if [ -f "$PID_FILE" ]; then
        local pid=$(cat "$PID_FILE")
        if kill -0 $pid 2>/dev/null; then
            echo "服务已在运行 (PID: $pid)"
            return 1
        fi
    fi
    
    # 杀掉占用端口的进程
    kill_port $PORT
    
    # 读取 API 端口
    if [ -f "../TStrategy/.api_port" ]; then
        API_PORT=$(cat "../TStrategy/.api_port")
    fi
    
    echo "启动 $APP_NAME 服务 (模式: $MODE)..."
    
    if [ "$MODE" = "dev" ]; then
        # 开发模式
        export VITE_API_PORT=$API_PORT
        nohup npm run dev -- --port $PORT --host > "$LOG_FILE" 2>&1 &
    else
        # 生产模式 - 先构建再预览
        if [ ! -d "dist" ]; then
            echo "构建生产版本..."
            npm run build
        fi
        nohup npm run preview -- --port $PORT --host > "$LOG_FILE" 2>&1 &
    fi
    
    local pid=$!
    echo $pid > "$PID_FILE"
    
    sleep 2
    if kill -0 $pid 2>/dev/null; then
        echo "服务启动成功"
        echo "  PID: $pid"
        echo "  端口: $PORT"
        echo "  地址: http://localhost:$PORT"
        echo "  API:  http://localhost:$API_PORT"
        echo "  日志: $LOG_FILE"
    else
        echo "服务启动失败，查看日志: $LOG_FILE"
        rm -f "$PID_FILE"
        return 1
    fi
}

stop() {
    if [ -f "$PID_FILE" ]; then
        local pid=$(cat "$PID_FILE")
        if kill -0 $pid 2>/dev/null; then
            echo "停止服务 (PID: $pid)..."
            kill $pid
            sleep 2
            if kill -0 $pid 2>/dev/null; then
                kill -9 $pid
            fi
            rm -f "$PID_FILE"
            echo "服务已停止"
        else
            echo "进程不存在，清理 PID 文件"
            rm -f "$PID_FILE"
        fi
    else
        echo "服务未运行"
    fi
}

status() {
    if [ -f "$PID_FILE" ]; then
        local pid=$(cat "$PID_FILE")
        if kill -0 $pid 2>/dev/null; then
            echo "服务运行中 (PID: $pid)"
            return 0
        fi
    fi
    echo "服务未运行"
    return 1
}

logs() {
    if [ -f "$LOG_FILE" ]; then
        tail -f "$LOG_FILE"
    else
        echo "日志文件不存在"
    fi
}

build() {
    echo "构建生产版本..."
    npm run build
}

case "$1" in
    start)
        start
        ;;
    stop)
        stop
        ;;
    restart)
        stop
        sleep 1
        start
        ;;
    status)
        status
        ;;
    logs)
        logs
        ;;
    build)
        build
        ;;
    *)
        echo "用法: $0 {start|stop|restart|status|logs|build} [dev|prod]"
        echo ""
        echo "模式:"
        echo "  dev   - 开发模式（热更新，适合开发调试）"
        echo "  prod  - 生产模式（构建优化，加载更快，默认）"
        echo ""
        echo "示例:"
        echo "  $0 start        # 生产模式启动"
        echo "  $0 start dev    # 开发模式启动"
        echo "  $0 build        # 仅构建不启动"
        exit 1
        ;;
esac
