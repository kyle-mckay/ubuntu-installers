#!/bin/bash

# ==============================================================================
# CONFIGURATION
# ==============================================================================

# Default to silent
VERBOSE=false
DEBUG=false
HEADLESS=false
FORCE=false

# Addons
COCKPIT_FILE_SHARING=false
COCKPIT_NAVIGATOR=false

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
    log "DEBUG" "Cockpit Installation Script"
    log "DEBUG" "--- Current Configuration ---"
    log "DEBUG" "VERBOSE:              $VERBOSE"
    log "DEBUG" "DEBUG MODE:           $DEBUG"
    log "DEBUG" "HEADLESS:             $HEADLESS"
    log "DEBUG" "FORCE:                $FORCE"
    
    log "DEBUG" "--- ADDONS                ---"
    log "DEBUG" "COCKPIT_FILE_SHARING: $COCKPIT_FILE_SHARING"
    log "DEBUG" "COCKPIT_NAVIGATOR:    $COCKPIT_NAVIGATOR"

    log "DEBUG" "-----------------------------"
}

help() {
    echo -e "${GREEN}Usage: $0 [options]${NC}"
    echo -e "${GREEN}Options:${NC}"
    echo -e "  -v, --verbose          Enable verbose output"
    echo -e "  -f, --force            Force installation without prompts"
    echo -e "  --debug                Enable debug output"
    echo -e "  --trace                Enable trace output (set -x)"
    echo -e "  --headless             Run in headless mode"
    echo -e "  --cockpit-file-sharing   Install Cockpit File Sharing addon"
    echo -e "  --cockpit-navigator      Install Cockpit Navigator addon"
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
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        -f|--force)
            # Force installation and scripts without prompts. Includes headless mode.
            FORCE=true
            shift
            ;;
        --debug)
            DEBUG=true
            VERBOSE=true
            shift
            ;;
        --trace)
            DEBUG=true
            VERBOSE=true
            set -x
            shift
            ;;
        --headless)
            HEADLESS=true
            shift
            ;;
        --cockpit-file-sharing)
            COCKPIT_FILE_SHARING=true
            shift
            ;;
        --cockpit-navigator)
            COCKPIT_NAVIGATOR=true
            shift
            ;;
        -h|--help)
            help
            exit 0
            ;;
        *)
            log "ERROR" "Unknown option: $1"
            help
            exit 1
            ;;
    esac
done

# ==============================================================================
# ADDON LOGIC
# ==============================================================================

# 45Drives Repo
add_45repo() {
    # Source OS info to get VERSION_CODENAME
    . /etc/os-release
    log "DEBUG" "VERSION_CODENAME is $VERSION_CODENAME"

    # Define supported codenames based on the 45Drives script logic
    local supported_codenames="focal jammy bookworm"
    log "DEBUG" "Supported OS versions: $supported_codenames"

    # Check if current codename is supported
    if [[ ! " $supported_codenames " =~ " $VERSION_CODENAME " ]]; then
        log "WARNING" "Your OS ($VERSION_CODENAME) is not officially supported by 45Drives."
        log "WARNING" "Supported versions: $supported_codenames"
        if [ "$HEADLESS" = true ] && [ "$FORCE" = false ]; then
            log "ERROR" "Headless mode detected. Will not proceed with unsupported OS."
            log "ERROR" "Use '--force' to proceed with installation while in headless mode on unsupported OS."
            return 2
        fi
        if [ "$FORCE" = true ]; then
            log "WARNING" "User forced installation with flag '--force' on unsupported OS ($VERSION_CODENAME)."
        else
            read -p "Do you want to proceed anyway? (y/N) " -r
            echo "" # Print newline after input
            if [[ ! $REPLY =~ ^[Yy]$ ]]; then
                log "INFO" "Skipping 45Drives Repo installation."
                return 2
            fi
        fi
        log "WARNING" "User forced installation manually on unsupported OS ($VERSION_CODENAME)."
    fi

    log "INFO" "Adding 45Drives Repo"
    if [ "$VERBOSE" = true ]; then
        curl -sSL https://repo.45drives.com/setup | bash
    else
        curl -sSL https://repo.45drives.com/setup | bash > /dev/null 2>&1
    fi
}

# Cockpit File Sharing
# A Cockpit plugin for managing Samba and NFS shares.
# https://github.com/45Drives/cockpit-file-sharing?tab=readme-ov-file#ubuntu-2004

cockpit-file-sharing() {

    add_45repo
    INSTALLED=$?
    if [ "$INSTALLED" = 0 ]; then
        log "DEBUG" "45Drives Repo added successfully."
    elif [ "$INSTALLED" = 0 ]; then
        log "ERROR" "Failed to add 45Drives Repo."
        return 1
    else
        log "INFO" "cockpit-file-sharing addon installation skipped."
        return 0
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

    add_45repo
    INSTALLED=$?
    if [ "$INSTALLED" = 0 ]; then
        log "DEBUG" "45Drives Repo added successfully."
    elif [ "$INSTALLED" = 0 ]; then
        log "ERROR" "Failed to add 45Drives Repo."
        return 1
    else
        log "INFO" "cockpit-file-sharing addon installation skipped."
        return 0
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

log "INFO" "Installing Cockpit..."

# Source the OS info so we have access to $VERSION_CODENAME
. /etc/os-release

log "DEBUG" "Updating apt package lists..."
if [ "$VERBOSE" = true ]; then
    apt-get update
else
    apt-get update > /dev/null 2>&1
fi

log "DEBUG" "Installing Cockpit from ${VERSION_CODENAME}-backports..."
if [ "$VERBOSE" = true ]; then
    apt-get install -y -t ${VERSION_CODENAME}-backports cockpit
else
    apt-get install -y -t ${VERSION_CODENAME}-backports cockpit > /dev/null 2>&1
fi

# Enable the socket so it starts on boot
systemctl enable --now cockpit.socket

# Addons

if [ "$COCKPIT_FILE_SHARING" = true ]; then
    cockpit-file-sharing
fi

if [ "$COCKPIT_NAVIGATOR" = true ]; then
    cockpit-file-sharing
fi