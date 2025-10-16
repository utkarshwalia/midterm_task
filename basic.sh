#!/bin/bash

SCRIPT_NAME="./sys_manager.sh"
USERS_FILE="users_test.txt"
REPORT_OUTPUT="test_report_output.txt"
TEST_USER="testuser_a"
TEST_PROJECTS=2
TEST_PATH="/tmp/test_dir_to_own"

# --- Helper Functions (No colors, simple output) ---

check_status() {
    if [ $? -eq 0 ]; then
        echo "[ OK ] $1 succeeded."
    else
        echo "[ FAIL ] $1 failed."
    fi
}

cleanup() {
    echo ""
    echo "--- CLEANUP ---"
    # Remove test users
    sudo userdel -r testuser_a 2>/dev/null
    sudo userdel -r testuser_b 2>/dev/null
    # Remove report file
    rm -f $REPORT_OUTPUT
    # Remove test directory for perm_owner
    sudo rm -rf $TEST_PATH
    echo "Cleanup complete."
}

# --- Main Tests ---

echo "--- Starting Basic Functional Tests for ${SCRIPT_NAME} ---"

# Ensure cleanup runs on exit or interrupt
trap cleanup EXIT

# 1. Test help
echo ""
echo "TEST: help"
$SCRIPT_NAME help
check_status "Help Menu"

# 2. Test add_users (Requires sudo)
echo ""
echo "TEST: add_users"
sudo $SCRIPT_NAME add_users $USERS_FILE
check_status "Add Users"

# 3. Test setup_projects (Requires sudo)
echo ""
echo "TEST: setup_projects"
sudo $SCRIPT_NAME setup_projects $TEST_USER $TEST_PROJECTS
check_status "Setup Projects"

# 4. Test sys_report
echo ""
echo "TEST: sys_report"
$SCRIPT_NAME sys_report $REPORT_OUTPUT
check_status "System Report"

# 5. Test process_manage (lis4t_zombies)
echo ""
echo "TEST: process_manage list_zombies"
$SCRIPT_NAME process_manage $TEST_USER list_zombies
check_status "Process Manage (list_zombies)"

# 6. Test perm_owner (Requires sudo)
echo ""
echo "TEST: perm_owner"
# Create a path for perm_owner to act on
sudo mkdir -p $TEST_PATH
sudo chown root:root $TEST_PATH

sudo $SCRIPT_NAME perm_owner dummy $TEST_PATH 777 $TEST_USER $TEST_USER
check_status "Permission & Ownership Manager"

echo ""
echo "--- Tests Finished ---"


