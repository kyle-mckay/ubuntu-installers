#!/bin/bash

# ==============================================================================
# CONFIGURATION
# ==============================================================================

# Default to silent
VERBOSE=false
DEBUG=false
HEADLESS=false

# Addons
COCKPIT_FILE_SHARING=false

# Colors
GREEN='\033[0;32m'
BLUE='\033[0;34m'
MAGENTA='\033[0;35m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m' # No Color

# ==============================================================================
# LOGGING & OUTPUT CONTROL
# ==============================================================================

log() {
    local type=$1
    local message=$2
    
    case $type in
        "INFO")
            if [ "$VERBOSE" = true ] || [ "$DEBUG" = true ]; then
                echo -e "${BLUE}[INFO] $message${NC}"
            fi
            ;;
        "DEBUG")
            if [ "$DEBUG" = true ]; then
                echo -e "${MAGENTA}[DEBUG] $message${NC}"
            fi
            ;;
        "WARNING")
            echo -e "${YELLOW}[WARNING] $message${NC}" >&2
            ;;
        "ERROR")
            echo -e "${RED}[ERROR] $message${NC}" >&2
            ;;
    esac
}

dump_state() {
    if [ "$DEBUG" != true ]; then
        return
    fi

    log "DEBUG" "--- Current Configuration ---"
    log "DEBUG" "VERBOSE:              $VERBOSE"
    log "DEBUG" "DEBUG MODE:           $DEBUG"
    log "DEBUG" "HEADLESS:             $HEADLESS"
    
    log "DEBUG" "--- ADDONS                ---"
    log "DEBUG" "COCKPIT_FILE_SHARING: $COCKPIT_FILE_SHARING"

    log "DEBUG" "-----------------------------"
}

# ==============================================================================
# ROOT CHECK
# ==============================================================================
log "DEBUG" "Checking for root privileges..."
log "DEBUG" "EUID is $EUID"
if [[ $EUID -ne 0 ]]; then
   log "DEBUG" "Not running as root."
   log "WARNING" "This script must be run as root. Some installations may fail. Consider re-running with sudo."
else
   log "DEBUG" "Running as root."
fi

# ==============================================================================
# ARGUMENT PARSING
# ==============================================================================

# 1. Parse the flags passed from the main script
while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--verbose) VERBOSE=true; shift ;;
        --debug) DEBUG=true; VERBOSE=true; set -x; shift ;; # set -x prints every command for debug
        --headless) HEADLESS=true; shift ;;
        --cockpit-file-sharing) COCKPIT_FILE_SHARING=true; shift ;;
        *) shift ;;
    esac
done

# ==============================================================================
# ADDON LOGIC
# ==============================================================================

# Cockpit File Sharing
# A Cockpit plugin for managing Samba and NFS shares.
# https://github.com/45Drives/cockpit-file-sharing?tab=readme-ov-file#ubuntu-2004

cockpit-file-sharing() {

    log "INFO" "Adding 45Drives Repo"
    if [ "$VERBOSE" = true ]; then
        curl -sSL https://repo.45drives.com/setup | bash
    else
        curl -sSL https://repo.45drives.com/setup | bash > /dev/null 2>&1
    fi

    log "DEBUG" "Installing cockpit-file-sharing package"
    if [ "$VERBOSE" = true ]; then
        apt-get update && sudo apt install cockpit-file-sharing
    else
        apt-get update && sudo apt install cockpit-file-sharing > /dev/null 2>&1
    fi 

    log "INFO" "cockpit-file-sharing addon installed."

}

# Cockpit Navigator
# A Featureful File System Browser for Cockpit - remotely browse, manage, edit, upload, and download files on your server through your web browser.
# https://github.com/45Drives/cockpit-navigator?tab=readme-ov-file#from-45drives-repositories

cockpit-navigator() {

    log "INFO" "Adding 45Drives Repo"
    if [ "$VERBOSE" = true ]; then
        curl -sSL https://repo.45drives.com/setup | bash
    else
        curl -sSL https://repo.45drives.com/setup | bash > /dev/null 2>&1
    fi

    log "DEBUG" "Installing cockpit-navigator package"
    if [ "$VERBOSE" = true ]; then
        apt-get update && sudo apt sudo apt install cockpit-navigator
    else
        apt-get update && sudo apt sudo apt install cockpit-navigator > /dev/null 2>&1
    fi 

    log "INFO" "cockpit-navigator addon installed."

}

# ==============================================================================
# INSTALLER LOGIC
# ==============================================================================

dump_state

# Installation Instructions
# https://cockpit-project.org/running#ubuntu

log "INFO" "Installing Cockpit..." # This will be hidden by main script if silent

# 1. Source the OS info so we have access to $VERSION_CODENAME
. /etc/os-release

# 2. Update apt to ensure backports list is fresh
log "DEBUG" "Updating apt package lists..."
if [ "$VERBOSE" = true ]; then
    apt-get update
else
    apt-get update > /dev/null 2>&1
fi

# 3. Install Cockpit from backports
log "DEBUG" "Installing Cockpit from ${VERSION_CODENAME}-backports..."
if [ "$VERBOSE" = true ]; then
    apt-get install -y -t ${VERSION_CODENAME}-backports cockpit
else
    apt-get install -y -t ${VERSION_CODENAME}-backports cockpit > /dev/null 2>&1
fi

# 4. Enable the socket so it starts on boot
systemctl enable --now cockpit.socket

# 5. Addons

if [ "$COCKPIT_FILE_SHARING" = true ]; then
    cockpit-file-sharing
fi
