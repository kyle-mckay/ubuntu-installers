#!/bin/bash

# ==============================================================================
# CONFIGURATION & VARIABLES
# ==============================================================================
INSTALLER_FILE="setup.sh"

# State Variables
VERBOSE=false
DEBUG=false
SERVICES_TO_RUN=()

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

# ==============================================================================
# ARGUMENT PARSING
# ==============================================================================

while [[ $# -gt 0 ]]; do
    key="$1"
    case $key in
        -v|--verbose)
            VERBOSE=true
            shift
            ;;
        -d|--debug)
            DEBUG=true
            VERBOSE=true
            shift
            ;;
        -i|--install)
            shift # Move past the -i
            # Loop through subsequent args until we hit another flag (starts with -) or end of args
            while [[ $# -gt 0 ]] && [[ "$1" != -* ]]; do
                SERVICES_TO_RUN+=("$1")
                shift
            done
            ;;
        *)
            log "ERROR" "Unknown option: $1"
            shift
            ;;
    esac
done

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
# CORE LOGIC
# ==============================================================================

run_installer() {
    local service_name=$1
    local script_path="./${service_name}/${INSTALLER_FILE}"

    log "DEBUG" "Attempting to run installer for: $service_name"

    if [[ -d "$service_name" && -f "$script_path" ]]; then
        
        local child_flags=""
        [ "$VERBOSE" = true ] && child_flags+=" -v"
        [ "$DEBUG" = true ] && child_flags+=" --debug"

        log "INFO" "Starting installation for: $service_name"
        
        chmod +x "$script_path"
        
        # EXECUTION: Hide stdout unless Verbose/Debug is on
        if [ "$VERBOSE" = true ] || [ "$DEBUG" = true ]; then
             "$script_path" $child_flags
        else
             "$script_path" $child_flags > /dev/null
        fi

        if [ $? -eq 0 ]; then
            log "INFO" "Finished installing $service_name."
        else
            log "ERROR" "Installation of $service_name failed."
        fi
    else
        log "ERROR" "Installer not found at ${script_path}"
    fi
}

get_valid_services() {
    local services=()
    for d in */; do
        dirname="${d%/}"
        if [[ -f "./${dirname}/${INSTALLER_FILE}" ]]; then
            services+=("$dirname")
        fi
    done
    IFS=$'\n' sorted_services=($(sort <<<"${services[*]}"))
    unset IFS
    echo "${sorted_services[@]}"
}

# ==============================================================================
# EXECUTION MODES
# ==============================================================================

# MODE 1: HEADLESS (Arguments were passed)
if [ ${#SERVICES_TO_RUN[@]} -gt 0 ]; then
    log "DEBUG" "Running in headless mode for: ${SERVICES_TO_RUN[*]}"
    for service in "${SERVICES_TO_RUN[@]}"; do
        run_installer "$service"
    done
    exit 0
fi

# MODE 2: INTERACTIVE MENU (Multi-Select)
log "DEBUG" "Running in interactive menu mode"

mapfile -t options < <(get_valid_services)

if [ ${#options[@]} -eq 0 ]; then
    log "ERROR" "No services found containing '$INSTALLER_FILE'."
    exit 1
fi

echo "Available Installers:"
echo "---------------------"
# Display Menu with Indexes
for i in "${!options[@]}"; do
    echo "$((i+1)). ${options[$i]}"
done
echo "---------------------"
echo "Enter numbers separated by space to install multiple (e.g., '1 3')"
echo "Type 'q' to quit."

# Read user input
read -p "Selection: " input_str

if [[ "$input_str" == "q" || "$input_str" == "Q" ]]; then
    echo "Exiting."
    exit 0
fi

# Split input string into array
read -ra selections <<< "$input_str"

# Process selections
for sel in "${selections[@]}"; do
    # Check if input is a number
    if [[ "$sel" =~ ^[0-9]+$ ]]; then
        # Adjust for 0-based array index
        index=$((sel-1))
        
        if [[ -n "${options[$index]}" ]]; then
            run_installer "${options[$index]}"
        else
            log "ERROR" "Invalid selection number: $sel"
        fi
    else
        log "ERROR" "Invalid input (not a number): $sel"
    fi
done