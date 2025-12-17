#!/bin/bash

# Quick wrapper for common log collection scenarios
# Usage: ./quick-logs.sh [command] [namespace]

NAMESPACE=${2:-"suse-observability"}
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LOGS_SCRIPT="$SCRIPT_DIR/get-namespace-logs.sh"

case "${1:-help}" in
    "quick"|"q")
        echo "🔍 Quick diagnostic logs (last 50 lines, past 30 minutes)"
        "$LOGS_SCRIPT" "$NAMESPACE" -t 50 -s 30m
        ;;
    "full"|"f")
        echo "📋 Full log collection (all logs, past 2 hours)"
        "$LOGS_SCRIPT" "$NAMESPACE" -t all -s 2h
        ;;
    "recent"|"r")
        echo "⏱️ Recent activity (last 100 lines, past hour)"
        "$LOGS_SCRIPT" "$NAMESPACE" -t 100 -s 1h
        ;;
    "errors"|"e")
        echo "❌ Error investigation (previous + current logs)"
        "$LOGS_SCRIPT" "$NAMESPACE" -p -t 200 -s 2h
        ;;
    "follow"|"tail")
        echo "👀 Live log following (interactive)"
        "$LOGS_SCRIPT" "$NAMESPACE" -f
        ;;
    "help"|"h"|*)
        cat << EOF
Quick Log Collection Commands

Usage: $0 [command] [namespace]

COMMANDS:
    quick, q        Quick diagnostic (50 lines, 30min) - fastest
    recent, r       Recent activity (100 lines, 1h) - balanced  
    full, f         Complete collection (all logs, 2h) - thorough
    errors, e       Error investigation (previous + current)
    follow, tail    Live follow mode (interactive)
    help, h         Show this help

EXAMPLES:
    $0 quick                           # Quick logs from suse-observability
    $0 full suse-observability         # Full collection from specific namespace
    $0 errors                          # Investigate errors/crashes
    $0 follow                          # Live tail logs

NAMESPACE:
    Default: suse-observability
    Override: $0 quick my-namespace

OUTPUT:
    All logs saved to ./logs/ directory with timestamps
    Each run creates a new subdirectory

For advanced options, use: ./get-namespace-logs.sh --help
EOF
        ;;
esac
