#!/bin/bash

# Bootstrap Installer Script for Ubuntu Installers
# This script allows users to run individual service installers
# in either headless mode (via command-line arguments) or
# interactive menu mode.
# Each script is expected to be capable of standalone execution.

# ==============================================================================
# CONFIGURATION & VARIABLES
# ==============================================================================
INSTALLER_FILE="setup.sh"

# State Variables
VERBOSE=false
DEBUG=false
TRACE=false
TEST_INSTALLER=false
SERVICES_TO_RUN=()
CUSTOM_ARGS=""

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
    log "DEBUG" "TRACE MODE:      $TRACE"
    log "DEBUG" "TEST INSTALLER:  $TEST_INSTALLER"
    log "DEBUG" "CUSTOM_ARGS:     '$CUSTOM_ARGS'"
    
    if [ ${#SERVICES_TO_RUN[@]} -eq 0 ]; then
        log "DEBUG" "TARGETS:       (None - Interactive Mode)"
    else
        # Print array contents
        log "DEBUG" "TARGETS:       [${SERVICES_TO_RUN[*]}]"
    fi
    log "DEBUG" "-----------------------------"
}

help() {
    echo "Usage: $0 [options]"
    echo
    echo "Options:"
    echo "  -v, --verbose               Enable verbose output"
    echo "  -d, --debug                 Enable debug output"
    echo "  --trace                     Enable trace mode (for debugging)"
    echo "  --test-installer            Test the overhead installer without running the installation scripts"
    echo "  -c, --custom <args>         Pass custom arguments to the installer"
    echo "  -i, --install <services>    Install specified services (space-separated)"
    echo "  -h, --help                  Show this help message and exit"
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
        --trace)
            DEBUG=true
            VERBOSE=true
            TRACE=true
            set -x;
            shift
            ;;
        --test-installer)
            TEST_INSTALLER=true
            shift
            ;;
        -c|--custom)
            shift
            # Fix: We removed '|| "$1" == -*' so you can pass flags starting with hyphen
            if [[ -z "$1" ]]; then
                log "ERROR" "--custom requires an argument (e.g., --custom \"--my-flag\")"
                exit 1
            fi
            CUSTOM_ARGS="$1"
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
        -h|--help)
            help
            exit 0
            ;;
        *)
            log "ERROR" "Unknown option: $1"
            shift
            ;;
    esac
done

dump_state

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
        
        # If SERVICES_TO_RUN has items, we are in headless mode
        if [ ${#SERVICES_TO_RUN[@]} -gt 0 ]; then
            child_flags+=" --headless"
        fi

        # Remove the leading space generated by the first append
        child_flags="${child_flags# }"

        log "INFO" "Starting installation for: $service_name"
        
        chmod +x "$script_path"
        
        # EXECUTION: Hide stdout unless Verbose/Debug is on
        log "DEBUG" "Running command: $script_path $child_flags $CUSTOM_ARGS"
        if [ "$TEST_INSTALLER" = true ]; then
            log "INFO" "[TEST MODE] Would run installer for: $script_path"
        elif [ "$VERBOSE" = true ] || [ "$DEBUG" = true ]; then
             "$script_path" $child_flags $CUSTOM_ARGS
        else
             "$script_path" $child_flags $CUSTOM_ARGS > /dev/null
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

# CHECK: Prevent Custom Args with Multiple Services
if [[ -n "$CUSTOM_ARGS" ]] && [[ ${#SERVICES_TO_RUN[@]} -gt 1 ]]; then
    log "ERROR" "You cannot use --custom arguments when installing multiple services at once."
    log "ERROR" "Please run them individually to pass specific custom flags."
    exit 1
fi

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
if [[ -n "$CUSTOM_ARGS" ]]; then
    echo -e "${YELLOW}Notice: Custom arguments detected: '$CUSTOM_ARGS'${NC}"
    echo -e "${YELLOW}You may only select ONE service.${NC}"
else
    echo "Enter numbers separated by space to install multiple (e.g., '1 3')"
fi
echo "Type 'q' to quit."

# Read user input
read -p "Selection: " input_str

if [[ "$input_str" == "q" || "$input_str" == "Q" ]]; then
    echo "Exiting."
    exit 0
fi

# Split input string into array
read -ra selections <<< "$input_str"

# CHECK: Prevent Custom Args with Multiple Selections (Interactive)
if [[ -n "$CUSTOM_ARGS" ]] && [[ ${#selections[@]} -gt 1 ]]; then
    log "ERROR" "You cannot use --custom arguments when selecting multiple services."
    exit 1
fi

# Process selections
for sel in "${selections[@]}"; do
    # Check if input is a number
    if [[ "$sel" =~ ^[0-9]+$ ]]; then
        # Adjust for 0-based array index
        index=$((sel-1))
        
        if [[ -n "${options[$index]}" ]]; then
            log "DEBUG" "Selected installer for: ${options[$index]}"
            run_installer "${options[$index]}"
        else
            log "ERROR" "Invalid selection number: $sel"
        fi
    else
        log "ERROR" "Invalid input (not a number): $sel"
    fi
done