#!/bin/bash

# SFTP Sync Installer
# This script installs and configures the SFTP sync utility

# Default values
INSTALL_DIR="/usr/local/bin"
CONFIG_DIR="$HOME/.sftp-sync"
LINK_NAME="ve-sync"
ENV_FILE="$CONFIG_DIR/sftp-sync.conf"
UPDATE_CONFIG=""  # Start with empty to detect first run vs explicit parameter

# Parse command line arguments
if [ -n "$1" ]; then
    LINK_NAME="$1"
fi

if [ -n "$2" ]; then
    UPDATE_CONFIG="$2"
fi

# Display header
echo ""
echo "=============================================="
echo "       SFTP Sync Installer"
echo "=============================================="
echo ""

# Get script directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Create config directory if it doesn't exist
mkdir -p "$CONFIG_DIR"

# Check for existing config files (local directory first, then home config)
LOCAL_CONFIG="$SCRIPT_DIR/sftp-sync.conf"
if [ -f "$LOCAL_CONFIG" ]; then
    echo "Found existing configuration file: $LOCAL_CONFIG"
    
    # Copy local config to home directory if it doesn't exist there
    if [ ! -f "$ENV_FILE" ]; then
        cp "$LOCAL_CONFIG" "$ENV_FILE"
        echo "Copied configuration to: $ENV_FILE"
    fi
    
    # Use the home config file going forward
    source "$ENV_FILE"
    
    # Only prompt for update if not specified via command line
    if [ "$UPDATE_CONFIG" != "y" ] && [ "$UPDATE_CONFIG" != "n" ]; then
        read -p "Do you want to update existing configuration? (y/n, default: n): " UPDATE_CONFIG
        UPDATE_CONFIG="${UPDATE_CONFIG:-n}"
    fi
    
    if [ "$UPDATE_CONFIG" = "y" ]; then
        echo "Updating configuration..."
    else
        echo "Using existing configuration."
    fi
elif [ -f "$ENV_FILE" ]; then
    echo "Configuration file already exists: $ENV_FILE"
    
    # Only prompt for update if not specified via command line
    if [ "$UPDATE_CONFIG" != "y" ] && [ "$UPDATE_CONFIG" != "n" ]; then
        read -p "Do you want to update existing configuration? (y/n, default: n): " UPDATE_CONFIG
        UPDATE_CONFIG="${UPDATE_CONFIG:-n}"
    fi
    
    if [ "$UPDATE_CONFIG" = "y" ]; then
        echo "Updating configuration..."
        # Load existing configuration
        source "$ENV_FILE"
    else
        echo "Using existing configuration."
    fi
else
    # For first-time installations, handle parameters
    if [ "$UPDATE_CONFIG" = "n" ]; then
        echo "Configuration needed for first installation."
        echo "For the initial setup, you must configure the SFTP connection."
        echo "Please run either of the following:"
        echo "  ./install.sh $LINK_NAME       # Without the 'n' parameter"
        echo "  ./install.sh $LINK_NAME y     # With explicit 'y' parameter"
        exit 0  # Exit cleanly, was exit 1 before
    else
        echo "Creating new configuration file: $ENV_FILE"
        # If no parameter was given or "y" was explicitly given
        UPDATE_CONFIG="y"
    fi
fi

# Update configuration if needed
if [ "$UPDATE_CONFIG" = "y" ]; then
    # Prompt for SFTP configuration
    echo ""
    echo "SFTP Configuration"
    echo "-----------------"
    
    echo "Enter SFTP details (press Enter to accept default/existing values, type 'exit' to cancel):"
    
    # Use existing values as defaults if they exist
    read -p "SFTP Host [${SFTP_HOST:-example.com}]: " NEW_SFTP_HOST
    if [[ "$NEW_SFTP_HOST" == "exit" ]]; then
        echo "Configuration canceled. Exiting..."
        exit 0
    fi
    SFTP_HOST="${NEW_SFTP_HOST:-${SFTP_HOST:-example.com}}"
    
    read -p "SFTP Username [${SFTP_USER:-username}]: " NEW_SFTP_USER
    if [[ "$NEW_SFTP_USER" == "exit" ]]; then
        echo "Configuration canceled. Exiting..."
        exit 0
    fi
    SFTP_USER="${NEW_SFTP_USER:-${SFTP_USER:-username}}"
    
    # Handle password specially to allow for sensitive input
    if [ -n "$SFTP_PASS" ] && [ "$SFTP_PASS" != "your_password" ]; then
        read -p "SFTP Password [press Enter to keep existing password]: " NEW_SFTP_PASS
        if [ -n "$NEW_SFTP_PASS" ]; then
            SFTP_PASS="$NEW_SFTP_PASS"
        fi
    else
        read -p "SFTP Password: " SFTP_PASS
        # If still empty after prompt, set a placeholder
        if [ -z "$SFTP_PASS" ]; then
            SFTP_PASS="your_password"
            echo "Warning: No password set. You'll need to edit $ENV_FILE manually."
        fi
    fi
    
    read -p "Remote Directory [${REMOTE_DIR:-/}]: " NEW_REMOTE_DIR
    REMOTE_DIR="${NEW_REMOTE_DIR:-${REMOTE_DIR:-/}}"
    
    # Use current directory as default for local directory if not set
    DEFAULT_LOCAL_DIR="${LOCAL_DIR:-$(pwd)}"
    read -p "Local Directory [${DEFAULT_LOCAL_DIR}]: " NEW_LOCAL_DIR
    LOCAL_DIR="${NEW_LOCAL_DIR:-${DEFAULT_LOCAL_DIR}}"
    
    # Check if local directory exists, create if needed
    if [ ! -d "$LOCAL_DIR" ]; then
        echo "Local directory does not exist: $LOCAL_DIR"
        read -p "Create this directory? (y/n): " CREATE_DIR
        if [ "$CREATE_DIR" = "y" ]; then
            mkdir -p "$LOCAL_DIR"
            echo "Directory created: $LOCAL_DIR"
        else
            echo "Warning: Local directory doesn't exist. You'll need to create it before syncing."
        fi
    else
        echo "Local directory exists: $LOCAL_DIR"
    fi
    
    echo ""
    echo "Optional Settings"
    echo "----------------"
    
    # Simplify the permissions option
    DEFAULT_SET_PERMISSIONS="${SET_PERMISSIONS:-false}"
    read -p "Set file permissions after sync? (y/n) [${DEFAULT_SET_PERMISSIONS}]: " TEMP_PERMISSIONS
    if [ "$TEMP_PERMISSIONS" = "y" ]; then
        SET_PERMISSIONS="true"
    elif [ "$TEMP_PERMISSIONS" = "n" ]; then
        SET_PERMISSIONS="false"
    else
        # Keep existing setting if nothing entered
        SET_PERMISSIONS="$DEFAULT_SET_PERMISSIONS"
    fi
    
    # Always set these values even if permissions are not managed
    FILE_PERMISSIONS="${FILE_PERMISSIONS:-644}"
    DIR_PERMISSIONS="${DIR_PERMISSIONS:-755}"
    
    if [ "$SET_PERMISSIONS" = "true" ]; then
        read -p "File permissions (octal) [${FILE_PERMISSIONS}]: " NEW_FILE_PERMISSIONS
        FILE_PERMISSIONS="${NEW_FILE_PERMISSIONS:-${FILE_PERMISSIONS}}"
        
        read -p "Directory permissions (octal) [${DIR_PERMISSIONS}]: " NEW_DIR_PERMISSIONS
        DIR_PERMISSIONS="${NEW_DIR_PERMISSIONS:-${DIR_PERMISSIONS}}"
    fi
    
    # Show/hide advanced settings
    echo ""
    echo "Advanced Settings"
    echo "----------------"
    read -p "Configure advanced settings? (y/n, default: n): " ADVANCED_CONFIG
    
    if [ "$ADVANCED_CONFIG" = "y" ]; then
        read -p "Monitoring API Key [${MONITORING_API_KEY:-leave empty to disable}]: " NEW_MONITORING_API_KEY
        MONITORING_API_KEY="${NEW_MONITORING_API_KEY:-${MONITORING_API_KEY:-}}"
        
        read -p "Monitoring Metric Name [${MONITORING_METRIC_NAME:-sftp_sync.status}]: " NEW_MONITORING_METRIC_NAME
        MONITORING_METRIC_NAME="${NEW_MONITORING_METRIC_NAME:-${MONITORING_METRIC_NAME:-sftp_sync.status}}"
    else
        # Keep existing values or use defaults
        MONITORING_API_KEY="${MONITORING_API_KEY:-}"
        MONITORING_METRIC_NAME="${MONITORING_METRIC_NAME:-sftp_sync.status}"
    fi
    
    # Display summary of configuration
    echo ""
    echo "Configuration Summary"
    echo "--------------------"
    echo "SFTP Host:       $SFTP_HOST"
    echo "SFTP Username:   $SFTP_USER"
    echo "SFTP Password:   $(if [ -n "$SFTP_PASS" ]; then echo "*****(set)"; else echo "(not set)"; fi)"
    echo "Remote Directory: $REMOTE_DIR"
    echo "Local Directory:  $LOCAL_DIR"
    echo "Set Permissions:  $SET_PERMISSIONS"
    if [ "$SET_PERMISSIONS" = "true" ]; then
        echo "  - File Permissions:      $FILE_PERMISSIONS"
        echo "  - Directory Permissions: $DIR_PERMISSIONS"
    fi
    if [ -n "$MONITORING_API_KEY" ] && [ "$MONITORING_API_KEY" != "your_monitoring_api_key" ]; then
        echo "Monitoring: Enabled"
    else
        echo "Monitoring: Disabled"
    fi
    
    # Confirm before saving
    echo ""
    read -p "Save this configuration? (y/n, default: y): " SAVE_CONFIG
    if [ "$SAVE_CONFIG" = "n" ]; then
        echo "Configuration not saved. Exiting..."
        exit 0
    fi
    
    # Write configuration to file
    cat > "$ENV_FILE" << EOL
# SFTP Sync Configuration
# Updated on $(date)

# SFTP Server Configuration (Required)
SFTP_HOST="$SFTP_HOST"
SFTP_USER="$SFTP_USER"
SFTP_PASS="$SFTP_PASS"

# Directory Configuration (Required)
REMOTE_DIR="$REMOTE_DIR"
LOCAL_DIR="$LOCAL_DIR"

# Optional Settings
SET_PERMISSIONS=$SET_PERMISSIONS
FILE_PERMISSIONS=$FILE_PERMISSIONS
DIR_PERMISSIONS=$DIR_PERMISSIONS

# Optional Monitoring Integration
MONITORING_API_KEY="$MONITORING_API_KEY"
MONITORING_METRIC_NAME="$MONITORING_METRIC_NAME"
EOL
    
    echo "Configuration saved to $ENV_FILE"
    
    # Set restrictive permissions on the config file (contains credentials)
    chmod 600 "$ENV_FILE"
fi

# Create log directory
mkdir -p "$SCRIPT_DIR/logs"
chmod 755 "$SCRIPT_DIR/logs"

# Set script permissions
chmod +x "$SCRIPT_DIR/sftp_sync.sh"

# Check if we need to create symlink
if [ -f "$INSTALL_DIR/$LINK_NAME" ]; then
    echo "Command '$LINK_NAME' already exists in $INSTALL_DIR"
    read -p "Do you want to overwrite it? (y/n): " OVERWRITE
    if [ "$OVERWRITE" != "y" ]; then
        echo "Skipping symlink creation."
        echo "You can still use the script directly: $SCRIPT_DIR/sftp_sync.sh"
        exit 0
    fi
fi

# Create symlink
if [ -w "$INSTALL_DIR" ]; then
    ln -sf "$SCRIPT_DIR/sftp_sync.sh" "$INSTALL_DIR/$LINK_NAME"
    echo "Symlink created: $INSTALL_DIR/$LINK_NAME -> $SCRIPT_DIR/sftp_sync.sh"
else
    echo "Creating symlink requires elevated privileges..."
    sudo ln -sf "$SCRIPT_DIR/sftp_sync.sh" "$INSTALL_DIR/$LINK_NAME"
    if [ $? -eq 0 ]; then
        echo "Symlink created: $INSTALL_DIR/$LINK_NAME -> $SCRIPT_DIR/sftp_sync.sh"
    else
        echo "Failed to create symlink. You can still use the script directly:"
        echo "$SCRIPT_DIR/sftp_sync.sh"
    fi
fi

# Installation complete
echo ""
echo "=============================================="
echo "       Installation Complete"
echo "=============================================="
echo ""
echo "SFTP Sync has been installed successfully!"
echo ""
echo "Usage:"
echo "  $LINK_NAME                        # Sync local to remote"
echo "  $LINK_NAME -t                     # Test mode (dry run)"
echo "  $LINK_NAME -d to-local            # Download from remote"
echo "  $LINK_NAME -d both                # Bidirectional sync"
echo "  $LINK_NAME -h                     # Show help"
echo ""
echo "To update configuration in the future:"
echo "  $SCRIPT_DIR/install.sh $LINK_NAME y"
echo ""
echo "Configuration file: $ENV_FILE"
echo ""
