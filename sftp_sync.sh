#!/bin/bash

# Parse command line arguments
TEST_MODE=false
SYNC_DIRECTION="to-remote"  # Default: overwrite remote with local
UPDATE_CONFIG=false

while [[ $# -gt 0 ]]; do
    case $1 in
        -t|--test)
            TEST_MODE=true
            shift
            ;;
        -c|--config)
            UPDATE_CONFIG=true
            shift
            ;;
        -d|--direction)
            SYNC_DIRECTION="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 [OPTIONS]"
            echo ""
            echo "SFTP Sync Script - Configurable SFTP synchronization tool"
            echo ""
            echo "Options:"
            echo "  -t, --test              Run in test mode (dry-run, no files modified)"
            echo "  -c, --config            Update configuration before running"
            echo "  -d, --direction DIR     Sync direction:"
            echo "                            to-remote    (default) Local -> Remote (overwrite remote)"
            echo "                            to-local     Remote -> Local (overwrite local)"
            echo "                            both         Bidirectional sync (newer files win)"
            echo "  -h, --help              Show this help message"
            echo ""
            echo "Configuration:"
            echo "  Copy sftp-sync.conf.example to sftp-sync.conf and configure your SFTP settings"
            echo ""
            echo "Examples:"
            echo "  $0 --test                    # Test connection and show what would sync"
            echo "  $0                           # Sync local files to remote (default)"
            echo "  $0 -c                        # Update configuration before syncing"
            echo "  $0 -d to-local              # Download remote files to local"
            echo "  $0 -d both --test           # Test bidirectional sync"
            exit 0
            ;;
        *)
            echo "Unknown option: $1"
            echo "Use -h or --help for usage information"
            exit 1
            ;;
    esac
done

# Validate sync direction
case $SYNC_DIRECTION in
    to-remote|to-local|both)
        # Valid direction
        ;;
    *)
        echo "Error: Invalid sync direction '$SYNC_DIRECTION'"
        echo "Valid options: to-remote, to-local, both"
        exit 1
        ;;
esac

# Get the real script directory (not the symlink location)
if [ -L "${BASH_SOURCE[0]}" ]; then
    # If this is a symlink, get the real script location
    REAL_SCRIPT="$(readlink "${BASH_SOURCE[0]}")"
    SCRIPT_DIR="$(cd "$(dirname "$REAL_SCRIPT")" && pwd)"
else
    # If not a symlink, use the current script location
    SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi
HOME_CONFIG_DIR="$HOME/.sftp-sync"
CONFIG_FILE="sftp-sync.conf"

# Check for config update request
if [ "$UPDATE_CONFIG" = true ]; then
    # Call the installer with the update flag
    if [ -f "$SCRIPT_DIR/install.sh" ]; then
        echo "Updating configuration..."
        "$SCRIPT_DIR/install.sh" "$(basename "$0")" "y"
    else
        echo "Error: install.sh script not found in $SCRIPT_DIR"
        exit 1
    fi
fi

# Try to find the configuration file
if [ -f "$HOME_CONFIG_DIR/$CONFIG_FILE" ]; then
    source "$HOME_CONFIG_DIR/$CONFIG_FILE"
    echo "Using config from: $HOME_CONFIG_DIR/$CONFIG_FILE"
elif [ -f "$SCRIPT_DIR/.env" ]; then
    # For backward compatibility with old .env files
    source "$SCRIPT_DIR/.env"
    echo "Using config from: $SCRIPT_DIR/.env"
    echo "Note: Consider migrating to sftp-sync.conf format"
else
    echo "Error: No configuration found."
    echo "Please run one of the following to set up:"
    echo "  $0 -c                   # Configure through this script"
    echo "  $SCRIPT_DIR/install.sh  # Run the installer directly"
    exit 1
fi

# Configuration with environment variables (all required in configuration file)
SFTP_HOST="${SFTP_HOST:-}"
SFTP_USER="${SFTP_USER:-}"
SFTP_PASS="${SFTP_PASS:-}"
REMOTE_DIR="${REMOTE_DIR:-/}"
LOCAL_DIR="${LOCAL_DIR:-}"
LOG_DIR="$SCRIPT_DIR/logs"

# Validate required configuration
if [ -z "$SFTP_HOST" ] || [ -z "$SFTP_USER" ] || [ -z "$SFTP_PASS" ] || [ -z "$LOCAL_DIR" ]; then
    echo "Error: Missing required configuration"
    echo "Required variables: SFTP_HOST, SFTP_USER, SFTP_PASS, LOCAL_DIR"
    echo "Please copy sftp-sync.conf.example to sftp-sync.conf and configure your settings"
    exit 1
fi

# Validate local directory exists
if [ ! -d "$LOCAL_DIR" ]; then
    echo "Error: Local directory does not exist: $LOCAL_DIR"
    echo "Please check the LOCAL_DIR setting in your configuration file"
    exit 1
fi

# Monitoring/logging integration (optional)
MONITORING_API_KEY="${MONITORING_API_KEY:-}"
MONITORING_METRIC_NAME="${MONITORING_METRIC_NAME:-sftp_sync.status}"

function log_to_monitoring() {
    if [ -n "$MONITORING_API_KEY" ] && [ "$MONITORING_API_KEY" != "your_monitoring_api_key" ]; then
        echo "Monitoring log: $1" >> "$LOG_FILE"
        # Add your preferred monitoring service integration here
        # Example for Datadog: dogapi metric post "$MONITORING_METRIC_NAME" 1 --type gauge --tags "status:$1"
    else
        echo "Monitoring logging disabled (no API key configured)" >> "$LOG_FILE"
    fi
}

# Create log directory
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/sync_$(date +%Y%m%d_%H%M%S).log"

# Initialize counters
FILES_TRANSFERRED=0
DIRECTORIES_CREATED=0
START_TIME=$(date +%s)

# Display title
echo ""
echo "==============================================="
echo "              SFTP SYNC"
echo "==============================================="

# Log start time and mode
if [ "$TEST_MODE" = true ]; then
    echo "🧪 Mode: TEST (dry-run)"
    echo "Starting SFTP sync in TEST MODE at $(date)" > "$LOG_FILE"
    echo "TEST MODE: No files will be modified during this run" >> "$LOG_FILE"
else
    echo "🚀 Mode: LIVE"
    echo "Starting SFTP sync in LIVE MODE at $(date)" > "$LOG_FILE"
fi
echo "📂 Direction: $SYNC_DIRECTION"
echo "🌐 Host: $SFTP_HOST"
echo "👤 User: $SFTP_USER"
echo ""

echo "Sync Direction: $SYNC_DIRECTION" >> "$LOG_FILE"

# Test SFTP connection using lftp
echo "Testing SFTP connection..." >> "$LOG_FILE"
echo "SFTP Host: $SFTP_HOST" >> "$LOG_FILE"
echo "SFTP User: $SFTP_USER" >> "$LOG_FILE"
echo "Remote Dir: $REMOTE_DIR" >> "$LOG_FILE"
echo "Local Dir: $LOCAL_DIR" >> "$LOG_FILE"

# Test SFTP connection first
lftp_test=$(lftp -c "set sftp:auto-confirm yes; open -u '$SFTP_USER','$SFTP_PASS' sftp://'$SFTP_HOST'; ls '$REMOTE_DIR'" 2>&1)
connection_status=$?

echo "Connection test result: $connection_status" >> "$LOG_FILE"
echo "Connection output:" >> "$LOG_FILE"
echo "$lftp_test" >> "$LOG_FILE"

if [ $connection_status -eq 0 ]; then
    # Use lftp to sync files
    if [ "$TEST_MODE" = true ]; then
        echo "TEST MODE: Showing sync plan (no files will be modified)" >> "$LOG_FILE"
        case $SYNC_DIRECTION in
            to-remote)
                echo "Would sync: Local -> Remote (overwrite remote files)" >> "$LOG_FILE"
                lftp -c "set sftp:auto-confirm yes; open -u '$SFTP_USER','$SFTP_PASS' sftp://'$SFTP_HOST'; mirror --dry-run --reverse --delete '$LOCAL_DIR' '$REMOTE_DIR'" >> "$LOG_FILE" 2>&1
                ;;
            to-local)
                echo "Would sync: Remote -> Local (overwrite local files)" >> "$LOG_FILE"
                lftp -c "set sftp:auto-confirm yes; open -u '$SFTP_USER','$SFTP_PASS' sftp://'$SFTP_HOST'; mirror --dry-run --delete '$REMOTE_DIR' '$LOCAL_DIR'" >> "$LOG_FILE" 2>&1
                ;;
            both)
                echo "Would sync: Bidirectional (newer files win)" >> "$LOG_FILE"
                echo "Remote -> Local changes:" >> "$LOG_FILE"
                lftp -c "set sftp:auto-confirm yes; open -u '$SFTP_USER','$SFTP_PASS' sftp://'$SFTP_HOST'; mirror --dry-run --newer '$REMOTE_DIR' '$LOCAL_DIR'" >> "$LOG_FILE" 2>&1
                echo "Local -> Remote changes:" >> "$LOG_FILE"
                lftp -c "set sftp:auto-confirm yes; open -u '$SFTP_USER','$SFTP_PASS' sftp://'$SFTP_HOST'; mirror --dry-run --reverse --newer '$LOCAL_DIR' '$REMOTE_DIR'" >> "$LOG_FILE" 2>&1
                ;;
        esac
        SYNC_STATUS=$?
    else
        # Normal sync using lftp mirror (only runs when TEST_MODE is false)
        case $SYNC_DIRECTION in
            to-remote)
                echo "Performing sync: Local -> Remote (overwrite remote files)" >> "$LOG_FILE"
                echo "� Syncing Local → Remote..."
                
                lftp -c "
                    set sftp:auto-confirm yes;
                    open -u '$SFTP_USER','$SFTP_PASS' sftp://'$SFTP_HOST';
                    mirror --reverse --delete --verbose '$LOCAL_DIR' '$REMOTE_DIR'
                " >> "$LOG_FILE" 2>&1 &
                
                # Show simple progress
                local pid=$!
                local count=0
                while kill -0 $pid 2>/dev/null; do
                    printf "\r📤 Syncing... %ds" $((++count))
                    sleep 1
                done
                wait $pid
                SYNC_STATUS=$?
                
                if [ $SYNC_STATUS -eq 0 ]; then
                    echo ""
                    echo "📤 Local → Remote sync completed"
                else
                    echo ""
                    echo "❌ Sync failed"
                fi
                ;;
            to-local)
                echo "Performing sync: Remote -> Local (overwrite local files)" >> "$LOG_FILE"
                echo "� Syncing Remote → Local..."
                
                lftp -c "
                    set sftp:auto-confirm yes;
                    open -u '$SFTP_USER','$SFTP_PASS' sftp://'$SFTP_HOST';
                    mirror --delete --verbose '$REMOTE_DIR' '$LOCAL_DIR'
                " >> "$LOG_FILE" 2>&1 &
                
                # Show simple progress
                local pid=$!
                local count=0
                while kill -0 $pid 2>/dev/null; do
                    printf "\r📥 Syncing... %ds" $((++count))
                    sleep 1
                done
                wait $pid
                SYNC_STATUS=$?
                
                if [ $SYNC_STATUS -eq 0 ]; then
                    echo ""
                    echo "📥 Remote → Local sync completed"
                else
                    echo ""
                    echo "❌ Sync failed"
                fi
                ;;
            both)
                echo "Performing bidirectional sync" >> "$LOG_FILE"
                echo "🔄 Syncing Both Directions..."
                
                # First sync: Remote -> Local
                echo "📥 Phase 1: Remote → Local..."
                lftp -c "
                    set sftp:auto-confirm yes;
                    open -u '$SFTP_USER','$SFTP_PASS' sftp://'$SFTP_HOST';
                    mirror --verbose '$REMOTE_DIR' '$LOCAL_DIR'
                " >> "$LOG_FILE" 2>&1 &
                
                # Show simple progress for phase 1
                local pid=$!
                local count=0
                while kill -0 $pid 2>/dev/null; do
                    printf "\r📥 Phase 1... %ds" $((++count))
                    sleep 1
                done
                wait $pid
                echo ""
                echo "📥 Phase 1 complete"
                
                # Second sync: Local -> Remote
                echo "📤 Phase 2: Local → Remote..."
                lftp -c "
                    set sftp:auto-confirm yes;
                    open -u '$SFTP_USER','$SFTP_PASS' sftp://'$SFTP_HOST';
                    mirror --reverse --verbose '$LOCAL_DIR' '$REMOTE_DIR'
                " >> "$LOG_FILE" 2>&1 &
                
                # Show simple progress for phase 2
                local pid=$!
                local count=0
                while kill -0 $pid 2>/dev/null; do
                    printf "\r📤 Phase 2... %ds" $((++count))
                    sleep 1
                done
                wait $pid
                
                echo ""
                echo "� Both phases complete"
                ;;
        esac
        SYNC_STATUS=$?
    fi

    # Get the exit status from the sync operation
    SYNC_STATUS=${PIPESTATUS[0]}
    END_TIME=$(date +%s)
    DURATION=$((END_TIME - START_TIME))
    DURATION_MIN=$((DURATION / 60))
    DURATION_SEC=$((DURATION % 60))
    
    if [ $SYNC_STATUS -eq 0 ]; then
        echo ""
        echo "✅ Sync completed successfully!"
        echo "⏱️  Duration: ${DURATION_MIN}m ${DURATION_SEC}s"
        echo "📋 Direction: $SYNC_DIRECTION"
        echo "🕐 Completed: $(date)"
        echo "Sync completed successfully at $(date) - Duration: ${DURATION_MIN}m ${DURATION_SEC}s" >> "$LOG_FILE"
        log_to_monitoring "success"
    else
        echo ""
        echo "❌ Sync failed with status $SYNC_STATUS"
        echo "⏱️  Duration: ${DURATION_MIN}m ${DURATION_SEC}s"
        echo "🕐 Failed: $(date)"
        echo "Sync failed with status $SYNC_STATUS at $(date) - Duration: ${DURATION_MIN}m ${DURATION_SEC}s" >> "$LOG_FILE"
        log_to_monitoring "failure"
    fi
else
    echo "Failed to connect to SFTP server" >> "$LOG_FILE"
    log_to_monitoring "connection_failure"
    exit 1
fi

# Set file permissions (optional, configurable via config file)
FILE_PERMISSIONS="${FILE_PERMISSIONS:-644}"
DIR_PERMISSIONS="${DIR_PERMISSIONS:-755}"

if [ "$TEST_MODE" != true ] && [ "$SET_PERMISSIONS" = "true" ]; then
    echo "Setting file permissions (files: $FILE_PERMISSIONS, dirs: $DIR_PERMISSIONS)" >> "$LOG_FILE"
    find "$LOCAL_DIR" -type f -exec chmod "$FILE_PERMISSIONS" {} \;
    find "$LOCAL_DIR" -type d -exec chmod "$DIR_PERMISSIONS" {} \;
elif [ "$TEST_MODE" = true ]; then
    echo "TEST MODE: Skipping permission changes" >> "$LOG_FILE"
fi

# Output completion
if [ "$TEST_MODE" = true ]; then
    echo ""
    echo "=== TEST MODE COMPLETE ==="
    echo "No files were modified during this test run."
    echo "📄 Log file: $LOG_FILE"
    echo ""
    echo "To run in live mode (actual sync), run: $0"
    echo "=========================="
else
    echo ""
    echo "📄 Full log available at: $LOG_FILE"
    echo "Sync operation completed."
fi
