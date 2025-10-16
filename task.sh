#!/bin/bash

# Define ANSI color codes for meaningful output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m' # No Color

# --- Helper Functions ---

# Function to display error messages and exit
error_exit() {
  echo -e "${RED}ERROR: $1${NC}" >&2
  exit 1
}

# Function to check if the script is run with root privileges
# or to warn about required sudo commands
check_root_or_warn() {
  if [[ "$EUID" -ne 0 ]]; then
    echo -e "${YELLOW}WARNING: This operation requires root privileges. The script will attempt to use 'sudo'.${NC}"
  fi
}

# Function to check for the correct number of arguments
validate_args() {
  local num_expected=$1
  local num_provided=$2
  local mode=$3
  local usage_text=$4

  if [[ $num_provided -lt $num_expected ]]; then
    error_exit "Incorrect number of arguments for '${mode}' mode. \nUsage: ${usage_text}"
  fi
}

# --- Main Functions (Modes of Operation) ---

# Help Menu: Prints a formatted usage menu with examples
help_menu() {
  echo -e "${CYAN}Usage: ./sys_manager.sh <mode> <arguments>${NC}"
  echo ""
  echo -e "${WHITE}Modes of Operation:${NC}"
  echo -e "${GREEN}  add_users <usernames_file>${NC}"
  echo "    Reads usernames from a file (one per line) and creates them if they don't exist."
  echo "    Example: ./sys_manager.sh add_users users.txt"
  echo ""
  echo -e "${GREEN}  setup_projects <username> <number_of_projects>${NC}"
  echo "    Creates a 'projects' folder and sub-folders for a user."
  echo "    Sets ownership and permissions."
  echo "    Example: ./sys_manager.sh setup_projects alice 5"
  echo ""
  echo -e "${GREEN}  sys_report <output_file>${NC}"
  echo "    Generates a system report (disk, memory, CPU, top processes) and saves it to a file."
  echo "    Example: ./sys_manager.sh sys_report sysinfo.txt"
  echo ""
  echo -e "${GREEN}  process_manage <username> <action>${NC}"
  echo "    Manages processes for a specific user."
  echo "    Actions: list_zombies, list_stopped, kill_zombies, kill_stopped."
  echo "    Example: ./sys_manager.sh process_manage bob list_zombies"
  echo ""
  echo -e "${GREEN}  perm_owner <username> <path> <permissions> <owner> <group>${NC}"
  echo "    Recursively changes permissions and ownership of files and folders."
  echo "    Example: ./sys_manager.sh perm_owner alice /home/alice/projects 755 alice alice"
  echo ""
  echo -e "${GREEN}  help${NC}"
  echo "    Displays this help menu."
}

# Add Multiple Users: Reads usernames from a file and creates them
add_users() {
  validate_args 1 $# "add_users" "./sys_manager.sh add_users <usernames_file>"
  local user_file="$1"
  check_root_or_warn

  if [[ ! -f "$user_file" ]]; then
    error_exit "User file not found: ${user_file}"
  fi

  echo -e "${CYAN}Starting user creation from ${user_file}...${NC}"

  while IFS= read -r username || [[ -n "$username" ]]; do
    if [[ -z "$username" ]]; then
      continue
    fi
    if id "$username" &>/dev/null; then
      echo -e "${YELLOW}User '${username}' already exists. Skipping.${NC}"
    else
      if sudo useradd -m "$username"; then
        echo -e "${GREEN}User '${username}' created successfully.${NC}"
      else
        echo -e "${RED}Failed to create user '${username}'.${NC}"
      fi
    fi
  done <"$user_file"

  echo -e "${CYAN}User creation process completed.${NC}"
}

# Setup Project Folders: Creates a project directory structure for a user
setup_projects() {
  validate_args 2 $# "setup_projects" "./sys_manager.sh setup_projects <username> <number_of_projects>"
  local username="$1"
  local num_projects="$2"
  local projects_dir="/home/${username}/projects"
  check_root_or_warn

  if ! id "$username" &>/dev/null; then
    error_exit "User '${username}' does not exist."
  fi

  # Create the main projects directory
  sudo mkdir -p "$projects_dir" || error_exit "Failed to create projects directory."
  echo -e "${BLUE}Created project directory: ${projects_dir}${NC}"

  # Loop to create individual project folders and README files
  for ((i = 1; i <= num_projects; i++)); do
    local project_path="${projects_dir}/project${i}"
    sudo mkdir -p "$project_path"
    local readme_path="${project_path}/README.txt"
    sudo touch "$readme_path"

    # Add content to the README file
    echo "Project: project${i}" | sudo tee "$readme_path" >/dev/null
    echo "Creation Date: $(date)" | sudo tee -a "$readme_path" >/dev/null
    echo "Created by: ${username}" | sudo tee -a "$readme_path" >/dev/null

    # Set ownership and permissions
    sudo chown -R "${username}:${username}" "$project_path"
    sudo chmod 755 "$project_path"
    sudo chmod 640 "$readme_path"

    echo -e "${GREEN}Created and configured: ${project_path}${NC}"
  done
  echo -e "${CYAN}Project setup completed for user '${username}'.${NC}"
}

# System Monitoring Report: Saves system info to a file
sys_report() {
  validate_args 1 $# "sys_report" "./sys_manager.sh sys_report <output_file>"
  local output_file="$1"

  echo -e "${CYAN}Generating system report...${NC}"

  {
    echo "--- System Report (Generated on $(date)) ---"
    echo ""
    echo "--- Disk Usage ---"
    df -h
    echo ""
    echo "--- Memory Information ---"
    free -h
    echo ""
    echo "--- CPU Information ---"
    lscpu | grep -E 'Model name|Architecture|CPU\(s\)|Thread\(s\) per core|Core\(s\) per socket'
    echo ""
    echo "--- Top 5 Memory-Consuming Processes ---"
    ps aux --sort=-%mem | awk 'NR<=6'
    echo ""
    echo "--- Top 5 CPU-Consuming Processes ---"
    ps aux --sort=-%cpu | awk 'NR<=6'
  } >"$output_file"

  if [[ $? -eq 0 ]]; then
    echo -e "${GREEN}System report saved successfully to ${output_file}${NC}"
  else
    error_exit "Failed to save system report to ${output_file}"
  fi
}

# Process Management: Lists or kills processes for a user
process_manage() {
  validate_args 2 $# "process_manage" "./sys_manager.sh process_manage <username> <action>"
  local username="$1"
  local action="$2"

  if ! id "$username" &>/dev/null; then
    error_exit "User '${username}' does not exist."
  fi

  echo -e "${BLUE}Action: '${action}' for user '${username}'${NC}"

  case "$action" in
    list_zombies)
      echo -e "${WHITE}Listing zombie processes for user '${username}':${NC}"
      ps -u "$username" -o pid,ppid,stat,cmd | grep ' Z '
      ;;
    list_stopped)
      echo -e "${WHITE}Listing stopped processes for user '${username}':${NC}"
      ps -u "$username" -o pid,ppid,stat,cmd | grep ' T '
      ;;
    kill_zombies)
      echo -e "${YELLOW}Warning: Zombie processes cannot be killed directly. They are already dead and are waiting for their parent to clean up.${NC}"
      echo -e "${PURPLE}You need to kill the parent process to get rid of zombies.${NC}"
      ;;
    kill_stopped)
      check_root_or_warn
      echo -e "${WHITE}Attempting to kill stopped processes for user '${username}'...${NC}"
      sudo pkill -f -u "$username" -T
      if [[ $? -eq 0 ]]; then
        echo -e "${GREEN}Stopped processes for '${username}' terminated successfully.${NC}"
      else
        error_exit "Failed to terminate stopped processes for '${username}'. Did you run with 'sudo'?"
      fi
      ;;
    *)
      error_exit "Invalid action: ${action}. Use list_zombies, list_stopped, kill_zombies, or kill_stopped."
      ;;
  esac
}

# Permission & Ownership Manager: Recursively changes permissions & ownership
perm_owner() {
  validate_args 5 $# "perm_owner" "./sys_manager.sh perm_owner <username> <path> <permissions> <owner> <group>"
  local username="$1"
  local path="$2"
  local permissions="$3"
  local owner="$4"
  local group="$5"
  check_root_or_warn

  if [[ ! -d "$path" ]] && [[ ! -f "$path" ]]; then
    error_exit "Path not found: ${path}"
  fi

  echo -e "${BLUE}Changing permissions and ownership for path: ${path}${NC}"
  sudo chmod -R "$permissions" "$path" || error_exit "Failed to change permissions."
  sudo chown -R "${owner}:${group}" "$path" || error_exit "Failed to change ownership."

  echo -e "${GREEN}Successfully changed permissions to ${permissions} and ownership to ${owner}:${group} for ${path}${NC}"
}

# --- Main Script Logic ---

# Check if at least one argument is provided
if [[ $# -eq 0 ]]; then
  help_menu
  exit 0
fi

# Use a case statement to parse the first argument (mode of operation)
case "$1" in
  add_users)
    add_users "${@:2}"
    ;;
  setup_projects)
    setup_projects "${@:2}"
    ;;
  sys_report)
    sys_report "${@:2}"
    ;;
  process_manage)
    process_manage "${@:2}"
    ;;
  perm_owner)
    perm_owner "${@:2}"
    ;;
  help)
    help_menu
    ;;
  *)
    error_exit "Invalid mode. Use 'help' to see available modes."
    ;;
esac

exit 0
