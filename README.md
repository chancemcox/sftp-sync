# SFTP Sync Tool

A robust SFTP synchronization tool with real-time progress indicators and multiple sync modes.

## Features

- **Real-time Progress Indicators**: Shows live progress during file transfers
- **Multiple Sync Directions**: 
  - Local → Remote (default)
  - Remote → Local
  - Bidirectional sync
- **Test Mode**: Dry-run mode to preview changes without modifying files
- **Detailed Logging**: Comprehensive logs with timestamps and transfer details
- **Configuration Management**: Easy setup and updates via installer
- **Background Process Support**: Non-blocking sync operations with progress display

## Quick Start

1. **Install the tool:**
   ```bash
   ./install.sh ve-sync
   ```

2. **Configure your SFTP settings** when prompted, or copy the example:
   ```bash
   cp sftp-sync.conf.example sftp-sync.conf
   # Edit sftp-sync.conf with your credentials
   ```

3. **Run sync operations:**
   ```bash
   ve-sync                    # Sync local to remote
   ve-sync -t                 # Test mode (dry run)
   ve-sync -d to-local        # Download from remote
   ve-sync -d both            # Bidirectional sync
   ```

## Installation

The installer will:
- Set up the configuration file
- Create necessary directories
- Install the command globally (with sudo if needed)
- Handle existing configurations gracefully

```bash
# First time installation with configuration
./install.sh ve-sync

# Update existing configuration
./install.sh ve-sync y

# Skip configuration (use existing)
./install.sh ve-sync n
```

## Configuration

Copy `sftp-sync.conf.example` to `sftp-sync.conf` and configure:

```bash
# Required settings
SFTP_HOST="your.server.com"
SFTP_USER="your_username"
SFTP_PASS="your_password"
REMOTE_DIR="/path/to/remote/directory"
LOCAL_DIR="/path/to/local/directory"

# Optional settings
SET_PERMISSIONS=false
FILE_PERMISSIONS=644
DIR_PERMISSIONS=755
MONITORING_API_KEY=""
```

## Usage

### Basic Commands

```bash
ve-sync                    # Default: Local → Remote sync
ve-sync -t                 # Test mode (shows what would be synced)
ve-sync -d to-local        # Remote → Local sync
ve-sync -d both            # Bidirectional sync (newer files win)
ve-sync -c                 # Update configuration before syncing
ve-sync -h                 # Show help
```

### Sync Directions

- **to-remote** (default): Overwrites remote files with local versions
- **to-local**: Overwrites local files with remote versions  
- **both**: Bidirectional sync where newer files take precedence

### Test Mode

Always test your sync operations first:
```bash
ve-sync -t                 # Preview local → remote changes
ve-sync -d to-local -t     # Preview remote → local changes
ve-sync -d both -t         # Preview bidirectional changes
```

## Logs

Detailed logs are stored in `logs/` directory with timestamps:
- Connection status and errors
- File transfer details
- Sync duration and results
- Progress tracking information

## Uninstallation

```bash
./uninstall.sh ve-sync
```

This will remove the global command and optionally clean up configuration files.

## Security Notes

- Configuration files containing credentials are automatically git-ignored
- Config files have restricted permissions (600) for security
- Never commit actual configuration files to version control
- Use the provided `.conf.example` template for documentation

## Troubleshooting

### Common Issues

1. **Permission denied**: Run installer with sudo for global installation
2. **Config not found**: Run `./install.sh ve-sync` to set up configuration
3. **Connection failed**: Check SFTP credentials and network connectivity
4. **Sync takes long**: Use test mode first to see transfer scope

### Getting Help

```bash
ve-sync -h              # Show built-in help
cat logs/sync_*.log     # Check recent sync logs
```

## Development

The tool consists of:
- `sftp_sync.sh`: Main sync script with progress indicators
- `install.sh`: Configuration and installation management
- `uninstall.sh`: Clean removal of tool and configs
- `sftp-sync.conf.example`: Configuration template

## Dependencies

- `lftp`: For SFTP operations with mirror support
- `bash`: Shell scripting environment
- Standard Unix utilities (`find`, `chmod`, etc.)