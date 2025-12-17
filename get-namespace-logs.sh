#!/bin/bash

# Script to retrieve logs from all components in a Kubernetes namespace
# Usage: ./get-namespace-logs.sh [namespace] [options]

set -e

# Default values
NAMESPACE=""
OUTPUT_DIR="./logs"
TAIL_LINES=100
SINCE=""
PREVIOUS=false
FOLLOW=false
TIMESTAMPS=true
HELP=false

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print usage
usage() {
    cat << EOF
Usage: $0 <namespace> [options]

Retrieve logs from all pods and containers in a Kubernetes namespace.

ARGUMENTS:
    namespace           Target Kubernetes namespace (required)

OPTIONS:
    -o, --output-dir    Directory to save logs (default: ./logs)
    -t, --tail          Number of lines to show from end of logs (default: 100, use 'all' for complete logs)
    -s, --since         Show logs newer than a relative duration (e.g., 5s, 2m, 3h)
    -p, --previous      Get logs from previous instance of containers
    -f, --follow        Follow log output (live tail)
    --no-timestamps     Don't include timestamps in logs
    -h, --help          Show this help message

EXAMPLES:
    $0 suse-observability                           # Get last 100 lines from all pods
    $0 suse-observability -t all                    # Get complete logs
    $0 suse-observability -t 50 -s 1h              # Get last 50 lines from past hour
    $0 suse-observability -o /tmp/logs -s 30m      # Save logs from last 30 minutes
    $0 suse-observability -f                       # Follow logs in real-time
    $0 suse-observability -p                       # Get logs from previous container instances

EOF
}

# Function to print colored output
log_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

log_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

# Parse command line arguments
while [[ $# -gt 0 ]]; do
    case $1 in
        -h|--help)
            HELP=true
            shift
            ;;
        -o|--output-dir)
            OUTPUT_DIR="$2"
            shift 2
            ;;
        -t|--tail)
            TAIL_LINES="$2"
            shift 2
            ;;
        -s|--since)
            SINCE="$2"
            shift 2
            ;;
        -p|--previous)
            PREVIOUS=true
            shift
            ;;
        -f|--follow)
            FOLLOW=true
            shift
            ;;
        --no-timestamps)
            TIMESTAMPS=false
            shift
            ;;
        -*)
            log_error "Unknown option: $1"
            usage
            exit 1
            ;;
        *)
            if [[ -z "$NAMESPACE" ]]; then
                NAMESPACE="$1"
            else
                log_error "Too many arguments. Namespace already set to: $NAMESPACE"
                usage
                exit 1
            fi
            shift
            ;;
    esac
done

# Show help if requested
if [[ "$HELP" == true ]]; then
    usage
    exit 0
fi

# Validate required parameters
if [[ -z "$NAMESPACE" ]]; then
    log_error "Namespace is required"
    usage
    exit 1
fi

# Check if kubectl is available
if ! command -v kubectl &> /dev/null; then
    log_error "kubectl is not installed or not in PATH"
    exit 1
fi

# Check if namespace exists
if ! kubectl get namespace "$NAMESPACE" &> /dev/null; then
    log_error "Namespace '$NAMESPACE' does not exist or is not accessible"
    exit 1
fi

# Build kubectl logs command options
KUBECTL_OPTIONS=""
if [[ "$TAIL_LINES" != "all" ]]; then
    KUBECTL_OPTIONS="$KUBECTL_OPTIONS --tail=$TAIL_LINES"
fi
if [[ -n "$SINCE" ]]; then
    KUBECTL_OPTIONS="$KUBECTL_OPTIONS --since=$SINCE"
fi
if [[ "$PREVIOUS" == true ]]; then
    KUBECTL_OPTIONS="$KUBECTL_OPTIONS --previous"
fi
if [[ "$FOLLOW" == true ]]; then
    KUBECTL_OPTIONS="$KUBECTL_OPTIONS --follow"
fi
if [[ "$TIMESTAMPS" == true ]]; then
    KUBECTL_OPTIONS="$KUBECTL_OPTIONS --timestamps"
fi

# Create output directory if saving logs
if [[ "$FOLLOW" == false ]]; then
    mkdir -p "$OUTPUT_DIR"
    TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
    SESSION_DIR="$OUTPUT_DIR/${NAMESPACE}_${TIMESTAMP}"
    mkdir -p "$SESSION_DIR"
    log_info "Logs will be saved to: $SESSION_DIR"
fi

# Get all pods in the namespace
log_info "Retrieving pods from namespace: $NAMESPACE"
PODS=$(kubectl get pods -n "$NAMESPACE" -o jsonpath='{.items[*].metadata.name}')

if [[ -z "$PODS" ]]; then
    log_warn "No pods found in namespace: $NAMESPACE"
    exit 0
fi

POD_COUNT=$(echo "$PODS" | wc -w)
log_info "Found $POD_COUNT pods in namespace: $NAMESPACE"

# Function to get logs for a single container
get_container_logs() {
    local pod_name=$1
    local container_name=$2
    local namespace=$3
    
    if [[ "$FOLLOW" == true ]]; then
        log_info "Following logs for $pod_name/$container_name..."
        kubectl logs "$pod_name" -n "$namespace" -c "$container_name" $KUBECTL_OPTIONS
    else
        local output_file="$SESSION_DIR/${pod_name}_${container_name}.log"
        log_info "Getting logs for $pod_name/$container_name -> $output_file"
        
        # Add header to log file
        echo "================================================================================" > "$output_file"
        echo "Pod: $pod_name" >> "$output_file"
        echo "Container: $container_name" >> "$output_file"
        echo "Namespace: $namespace" >> "$output_file"
        echo "Generated: $(date)" >> "$output_file"
        echo "Command: kubectl logs $pod_name -n $namespace -c $container_name $KUBECTL_OPTIONS" >> "$output_file"
        echo "================================================================================" >> "$output_file"
        echo "" >> "$output_file"
        
        # Get the logs
        if kubectl logs "$pod_name" -n "$namespace" -c "$container_name" $KUBECTL_OPTIONS >> "$output_file" 2>&1; then
            log_success "✓ $pod_name/$container_name"
        else
            log_warn "⚠ $pod_name/$container_name (may not have logs or container not ready)"
        fi
    fi
}

# Function to process all containers in a pod
process_pod() {
    local pod_name=$1
    
    # Get all containers in the pod (including init containers)
    local init_containers=$(kubectl get pod "$pod_name" -n "$NAMESPACE" -o jsonpath='{.spec.initContainers[*].name}' 2>/dev/null || true)
    local containers=$(kubectl get pod "$pod_name" -n "$NAMESPACE" -o jsonpath='{.spec.containers[*].name}' 2>/dev/null || true)
    
    # Process init containers
    if [[ -n "$init_containers" ]]; then
        for container in $init_containers; do
            get_container_logs "$pod_name" "$container" "$NAMESPACE"
        done
    fi
    
    # Process regular containers
    if [[ -n "$containers" ]]; then
        for container in $containers; do
            get_container_logs "$pod_name" "$container" "$NAMESPACE"
        done
    fi
    
    # If no specific containers found, try to get logs without specifying container
    if [[ -z "$init_containers" && -z "$containers" ]]; then
        if [[ "$FOLLOW" == true ]]; then
            log_info "Following logs for $pod_name (auto-detect container)..."
            kubectl logs "$pod_name" -n "$NAMESPACE" $KUBECTL_OPTIONS
        else
            local output_file="$SESSION_DIR/${pod_name}_auto.log"
            log_info "Getting logs for $pod_name -> $output_file"
            kubectl logs "$pod_name" -n "$NAMESPACE" $KUBECTL_OPTIONS > "$output_file" 2>&1 || true
        fi
    fi
}

# If following logs, we can only follow one pod at a time
if [[ "$FOLLOW" == true ]]; then
    log_warn "Follow mode enabled. You can only follow logs from one pod at a time."
    echo "Available pods:"
    kubectl get pods -n "$NAMESPACE" --no-headers | awk '{print NR ". " $1 " (" $3 ")"}'
    echo ""
    read -p "Enter pod number to follow (1-$POD_COUNT): " POD_NUM
    
    if [[ "$POD_NUM" =~ ^[0-9]+$ ]] && [ "$POD_NUM" -ge 1 ] && [ "$POD_NUM" -le "$POD_COUNT" ]; then
        SELECTED_POD=$(echo "$PODS" | awk "{print \$$POD_NUM}")
        log_info "Selected pod: $SELECTED_POD"
        process_pod "$SELECTED_POD"
    else
        log_error "Invalid selection"
        exit 1
    fi
else
    # Process all pods
    echo ""
    log_info "Processing $POD_COUNT pods..."
    echo ""
    
    for pod in $PODS; do
        process_pod "$pod"
    done
    
    echo ""
    log_success "Log collection completed!"
    log_info "Summary saved to: $SESSION_DIR"
    
    # Create a summary file
    SUMMARY_FILE="$SESSION_DIR/00_SUMMARY.txt"
    cat > "$SUMMARY_FILE" << EOF
Log Collection Summary
======================
Namespace: $NAMESPACE
Timestamp: $(date)
Command: $0 $*
Output Directory: $SESSION_DIR

Configuration:
- Tail Lines: $TAIL_LINES
- Since: ${SINCE:-"(not specified)"}
- Previous Logs: $PREVIOUS
- Timestamps: $TIMESTAMPS

Pods Processed: $POD_COUNT

Log Files Generated:
EOF
    
    ls -la "$SESSION_DIR"/*.log | awk '{print $9 " (" $5 " bytes)"}' >> "$SUMMARY_FILE" 2>/dev/null || echo "No log files generated" >> "$SUMMARY_FILE"
    
    echo ""
    log_info "Summary written to: $SUMMARY_FILE"
    
    # Show disk usage
    TOTAL_SIZE=$(du -sh "$SESSION_DIR" | cut -f1)
    log_info "Total size: $TOTAL_SIZE"
fi
