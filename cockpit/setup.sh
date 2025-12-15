#!/bin/bash

# ==============================================================================
# CONFIGURATION
# ==============================================================================

# Default to silent
VERBOSE=false
DEBUG=false
HEADLESS=false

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
    log "DEBUG" "VERBOSE:         $VERBOSE"
    log "DEBUG" "DEBUG MODE:      $DEBUG"
    log "DEBUG" "HEADLESS:        $HEADLESS"
    
    if [ ${#SERVICES_TO_RUN[@]} -eq 0 ]; then
        log "DEBUG" "TARGETS:       (None - Interactive Mode)"
    else
        # Print array contents
        log "DEBUG" "TARGETS:       [${SERVICES_TO_RUN[*]}]"
    fi
    log "DEBUG" "-----------------------------"
}

# ==============================================================================
# ARGUMENT PARSING
# ==============================================================================

# 1. Parse the flags passed from the main script
while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--verbose) VERBOSE=true; shift ;;
        --debug) DEBUG=true; VERBOSE=true; set -x; shift ;; # set -x prints every command for debug
        --headless) HEADLESS=true; shift ;;
        *) shift ;;
    esac
done

# ==============================================================================
# INSTALLER LOGIC
# ==============================================================================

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
