#!/bin/bash

# Test mode - set to true for safe testing
TEST_MODE=true

# Load environment variables from current script directory first, then project root
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "$SCRIPT_DIR/.env" ]; then
    source "$SCRIPT_DIR/.env"
fi

PROJECT_ROOT="/Users/chance.cox/Documents/GitHub/cj-cs-vendengine-web"
if [ -f "$PROJECT_ROOT/.env" ]; then
    source "$PROJECT_ROOT/.env"
fi

# Configuration with environment variables
FTP_HOST="${VE_FTP_HOST:-ftp.vendengine.com}"
FTP_USER="${VE_FTP_USER:-default_user}"
FTP_PASS="${VE_FTP_PASS:-default_pass}"
REMOTE_DIR="${VE_REMOTE_DIR:-/}"
LOCAL_DIR="$PROJECT_ROOT"
LOG_DIR="$SCRIPT_DIR/logs"

# Datadog logging integration (commented out)
# DD_API_KEY="${DD_API_KEY:-}"
# function log_to_datadog() {
#     if command -v dogapi &> /dev/null && [ -n "$DD_API_KEY" ] && [ "$DD_API_KEY" != "your_datadog_api_key" ]; then
#         dogapi metric post "vendengine.ftp_sync.status" 1 --type gauge --tags "status:$1"
#     else
#         echo "Datadog logging skipped (dogapi not installed or API key not configured)" >> "$LOG_FILE"
#     fi
# }

# Placeholder function for Datadog logging
function log_to_datadog() {
    echo "Datadog logging disabled" >> "$LOG_FILE"
}

# Create log directory
mkdir -p "$LOG_DIR"
LOG_FILE="$LOG_DIR/sync_$(date +%Y%m%d_%H%M%S).log"

# Log start time
echo "Starting FTP sync at $(date)" > "$LOG_FILE"

# Test FTP connection using lftp
echo "Testing FTP connection..." >> "$LOG_FILE"
echo "FTP Host: $FTP_HOST" >> "$LOG_FILE"
echo "FTP User: $FTP_USER" >> "$LOG_FILE"
echo "Remote Dir: $REMOTE_DIR" >> "$LOG_FILE"

# Test FTP connection first
lftp_test=$(lftp -c "open -u $FTP_USER,$FTP_PASS $FTP_HOST; ls $REMOTE_DIR" 2>&1)
connection_status=$?

echo "Connection test result: $connection_status" >> "$LOG_FILE"
echo "Connection output:" >> "$LOG_FILE"
echo "$lftp_test" >> "$LOG_FILE"

if [ $connection_status -eq 0 ]; then
    # Use lftp to sync files
    if [ "$TEST_MODE" = true ]; then
        echo "TEST MODE: Listing remote files (no files will be modified)" >> "$LOG_FILE"
        echo "Remote directory contents:" >> "$LOG_FILE"
        lftp -c "open -u $FTP_USER,$FTP_PASS $FTP_HOST; find $REMOTE_DIR" >> "$LOG_FILE" 2>&1
        SYNC_STATUS=$?
    else
        # Normal sync using lftp mirror (only runs when TEST_MODE is false)
        echo "Performing actual sync with lftp..." >> "$LOG_FILE"
        lftp -c "open -u $FTP_USER,$FTP_PASS $FTP_HOST; mirror $REMOTE_DIR $LOCAL_DIR" >> "$LOG_FILE" 2>&1
        SYNC_STATUS=$?
    fi

    if [ $SYNC_STATUS -eq 0 ]; then
        echo "Sync completed successfully at $(date)" >> "$LOG_FILE"
        log_to_datadog "success"
    else
        echo "Sync failed with status $SYNC_STATUS at $(date)" >> "$LOG_FILE"
        log_to_datadog "failure"
    fi
else
    echo "Failed to connect to FTP server" >> "$LOG_FILE"
    log_to_datadog "connection_failure"
    exit 1
fi

# Set permissions according to VendEngine standards (skip in test mode)
if [ "$TEST_MODE" != true ]; then
    find "$LOCAL_DIR" -type f -exec chmod 644 {} \;
    find "$LOCAL_DIR" -type d -exec chmod 755 {} \;
else
    echo "TEST MODE: Skipping permission changes" >> "$LOG_FILE"
fi

# Output completion
if [ "$TEST_MODE" = true ]; then
    echo "TEST MODE COMPLETE: No files were modified. Check $LOG_FILE for details"
else
    echo "Sync complete. Check $LOG_FILE for details"
fi
