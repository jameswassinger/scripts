#!/bin/bash
#
# Microsoft Edge Complete Uninstall Script
# Based on Homebrew cask: microsoft-edge
# Removes Edge and all associated files from the locations specified in the cask
#
# Features: Detailed logging, comprehensive error handling
#

# Don't exit on error - we handle errors explicitly
set +e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Log file with timestamp
LOG_FILE="${HOME}/Library/Logs/uninstall-microsoft-edge-$(date +%Y%m%d-%H%M%S).log"
ERROR_COUNT=0
WARNING_COUNT=0

# -----------------------------------------------------------------------------
# Logging functions
# -----------------------------------------------------------------------------
log() {
    local level="$1"
    local message="$2"
    local timestamp
    timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    local log_line="[${timestamp}] [${level}] ${message}"
    
    # Write to log file
    echo "$log_line" >> "$LOG_FILE"
    
    # Write to console with color based on level
    case "$level" in
        INFO)    echo -e "${GREEN}[INFO]${NC} ${message}" ;;
        WARN)    echo -e "${YELLOW}[WARN]${NC} ${message}"; ((WARNING_COUNT++)) ;;
        ERROR)   echo -e "${RED}[ERROR]${NC} ${message}"; ((ERROR_COUNT++)) ;;
        STEP)    echo -e "${CYAN}[STEP]${NC} ${message}" ;;
        *)       echo "[${level}] ${message}" ;;
    esac
}

log_success() {
    local message="$1"
    log "INFO" "SUCCESS: ${message}"
}

log_skip() {
    local message="$1"
    log "INFO" "SKIPPED: ${message}"
}

log_error() {
    local message="$1"
    local detail="${2:-}"
    log "ERROR" "$message"
    if [[ -n "$detail" ]]; then
        log "ERROR" "  Detail: $detail"
        echo "$detail" >> "$LOG_FILE"
    fi
}

log_warn() {
    local message="$1"
    log "WARN" "$message"
}

# -----------------------------------------------------------------------------
# Main script
# -----------------------------------------------------------------------------
{
    echo "=============================================="
    echo "Microsoft Edge Uninstall - Log Session Started"
    echo "User: $(whoami)"
    echo "Date: $(date)"
    echo "Log file: $LOG_FILE"
    echo "=============================================="
} >> "$LOG_FILE"

echo -e "${YELLOW}Microsoft Edge Complete Uninstall Script${NC}"
echo "=========================================="
log "INFO" "Logging to: $LOG_FILE"
echo ""

# -----------------------------------------------------------------------------
# 1. Quit Microsoft Edge if running
# -----------------------------------------------------------------------------
log "STEP" "Quitting Microsoft Edge..."
if pgrep -x "Microsoft Edge" > /dev/null 2>&1; then
    if pkill -x "Microsoft Edge" 2>/dev/null; then
        log_success "Sent quit signal to Edge"
        sleep 2
    else
        log_error "Failed to send quit signal (pkill failed)" "$(pkill -x 'Microsoft Edge' 2>&1)"
    fi
    
    if pgrep -x "Microsoft Edge" > /dev/null 2>&1; then
        log_error "Edge is still running after quit attempt. Please quit manually (Cmd+Q) and re-run this script."
        log "ERROR" "Fatal: Cannot proceed with Edge running. Exiting."
        exit 1
    else
        log_success "Edge quit successfully"
    fi
else
    log_skip "Edge was not running"
fi

# -----------------------------------------------------------------------------
# 2. Remove application bundle
# -----------------------------------------------------------------------------
log "STEP" "Removing application bundle..."
if [[ -d "/Applications/Microsoft Edge.app" ]]; then
    err=$(sudo rm -rf "/Applications/Microsoft Edge.app" 2>&1)
    if [[ $? -eq 0 ]]; then
        log_success "Removed /Applications/Microsoft Edge.app"
    else
        log_error "Failed to remove /Applications/Microsoft Edge.app" "$err"
        echo "$err" >> "$LOG_FILE"
    fi
else
    log_skip "Microsoft Edge.app not found in /Applications"
fi

# -----------------------------------------------------------------------------
# 3. Remove package receipt via pkgutil
# -----------------------------------------------------------------------------
log "STEP" "Removing package receipt..."
if pkgutil --pkgs 2>/dev/null | grep -q "com.microsoft.edgemac"; then
    err=$(sudo pkgutil --forget com.microsoft.edgemac 2>&1)
    if [[ $? -eq 0 ]]; then
        log_success "Package receipt com.microsoft.edgemac removed"
    else
        log_error "Failed to forget package com.microsoft.edgemac" "$err"
        echo "$err" >> "$LOG_FILE"
    fi
else
    log_skip "Package com.microsoft.edgemac not found (already uninstalled)"
fi

# -----------------------------------------------------------------------------
# 4. Remove zap trash locations (user-level files)
# -----------------------------------------------------------------------------
log "STEP" "Removing user data and caches..."
TRASH_PATHS=(
    "$HOME/Library/Application Scripts/com.microsoft.edgemac.wdgExtension"
    "$HOME/Library/Application Support/Microsoft Edge"
    "$HOME/Library/Application Support/Microsoft/EdgeUpdater"
    "$HOME/Library/Caches/com.microsoft.edgemac"
    "$HOME/Library/Caches/com.microsoft.EdgeUpdater"
    "$HOME/Library/Caches/Microsoft Edge"
    "$HOME/Library/Containers/com.microsoft.edgemac.wdgExtension"
    "$HOME/Library/HTTPStorages/com.microsoft.edgemac"
    "$HOME/Library/HTTPStorages/com.microsoft.edgemac.binarycookies"
    "$HOME/Library/HTTPStorages/com.microsoft.EdgeUpdater"
    "$HOME/Library/Microsoft/EdgeUpdater"
    "$HOME/Library/Preferences/com.microsoft.edgemac.plist"
    "$HOME/Library/WebKit/com.microsoft.edgemac"
)

for path in "${TRASH_PATHS[@]}"; do
    if [[ -e "$path" ]]; then
        err=$(rm -rf "$path" 2>&1)
        if [[ $? -eq 0 ]]; then
            log_success "Removed: $path"
        else
            log_error "Failed to remove: $path" "$err"
        fi
    else
        log "INFO" "Not present (skipped): $path"
    fi
done

# -----------------------------------------------------------------------------
# 5. Remove LaunchAgents (including wildcard patterns)
# -----------------------------------------------------------------------------
log "STEP" "Removing LaunchAgents..."
LAUNCH_AGENTS=(
    "$HOME/Library/LaunchAgents/com.microsoft.EdgeUpdater.update.plist"
)

for path in "${LAUNCH_AGENTS[@]}"; do
    if [[ -e "$path" ]]; then
        if rm -f "$path" 2>>"$LOG_FILE"; then
            log_success "Removed: $path"
        else
            log_error "Failed to remove: $path"
        fi
    fi
done

# Wildcard patterns - use nullglob to avoid literal * when no matches
shopt -s nullglob 2>/dev/null || true
for plist in "$HOME/Library/LaunchAgents"/com.microsoft.EdgeUpdater.update-internal.*.plist \
             "$HOME/Library/LaunchAgents"/com.microsoft.EdgeUpdater.wake.*.plist; do
    if [[ -e "$plist" ]]; then
        if rm -f "$plist" 2>>"$LOG_FILE"; then
            log_success "Removed: $plist"
        else
            log_error "Failed to remove: $plist"
        fi
    fi
done
shopt -u nullglob 2>/dev/null || true

# -----------------------------------------------------------------------------
# 6. Remove Saved Application State
# -----------------------------------------------------------------------------
log "STEP" "Removing Saved Application State..."
SAVED_STATE_BASE="$HOME/Library/Saved Application State"
if [[ -d "$SAVED_STATE_BASE/com.microsoft.edgemac.savedState" ]]; then
    if rm -rf "$SAVED_STATE_BASE/com.microsoft.edgemac.savedState" 2>>"$LOG_FILE"; then
        log_success "Removed: com.microsoft.edgemac.savedState"
    else
        log_error "Failed to remove: com.microsoft.edgemac.savedState"
    fi
fi

shopt -s nullglob 2>/dev/null || true
for savedstate in "$SAVED_STATE_BASE"/com.microsoft.edgemac.app.*.savedState; do
    if [[ -d "$savedstate" ]]; then
        if rm -rf "$savedstate" 2>>"$LOG_FILE"; then
            log_success "Removed: $(basename "$savedstate")"
        else
            log_error "Failed to remove: $savedstate"
        fi
    fi
done
shopt -u nullglob 2>/dev/null || true

# -----------------------------------------------------------------------------
# 7. Remove system-level directory (rmdir - only if empty)
# -----------------------------------------------------------------------------
log "STEP" "Removing system-level Microsoft directory (if empty)..."
SYS_MICROSOFT="/Library/Application Support/Microsoft"
if [[ -d "$SYS_MICROSOFT" ]]; then
    err=$(sudo rmdir "$SYS_MICROSOFT" 2>&1)
    if [[ $? -eq 0 ]]; then
        log_success "Removed $SYS_MICROSOFT"
    else
        log_warn "Directory not empty or could not remove: $SYS_MICROSOFT (may contain other Microsoft apps - leaving in place)"
        [[ -n "$err" ]] && echo "$err" >> "$LOG_FILE"
    fi
else
    log_skip "Directory $SYS_MICROSOFT not found"
fi

# -----------------------------------------------------------------------------
# 8. Unload any loaded LaunchAgents
# -----------------------------------------------------------------------------
log "STEP" "Unloading LaunchAgents..."
shopt -s nullglob 2>/dev/null || true
for plist in "$HOME/Library/LaunchAgents"/com.microsoft.EdgeUpdater.*.plist; do
    if [[ -e "$plist" ]]; then
        if launchctl unload "$plist" 2>>"$LOG_FILE"; then
            log_success "Unloaded: $(basename "$plist")"
        else
            log_warn "Could not unload (may not be loaded): $plist"
        fi
    fi
done
shopt -u nullglob 2>/dev/null || true

# -----------------------------------------------------------------------------
# Summary
# -----------------------------------------------------------------------------
{
    echo ""
    echo "=============================================="
    echo "Session ended: $(date)"
    echo "Errors: $ERROR_COUNT"
    echo "Warnings: $WARNING_COUNT"
    echo "=============================================="
} >> "$LOG_FILE"

echo ""
echo -e "${CYAN}=========================================="
echo "Summary"
echo -e "==========================================${NC}"
echo "Log file: $LOG_FILE"
if [[ $ERROR_COUNT -gt 0 ]]; then
    echo -e "Errors:   ${RED}${ERROR_COUNT}${NC}"
fi
if [[ $WARNING_COUNT -gt 0 ]]; then
    echo -e "Warnings: ${YELLOW}${WARNING_COUNT}${NC}"
fi
if [[ $ERROR_COUNT -eq 0 ]]; then
    echo -e "${GREEN}Microsoft Edge has been fully uninstalled.${NC}"
    exit 0
else
    echo -e "${RED}Uninstall completed with errors. Check log file for details.${NC}"
    exit 1
fi
