#!/bin/bash
#
# bootstrap_root.sh - Runs custom configuations needing root privs (called from bootstrap.sh).
#

# Make sure user running this script is root
if [[ $EUID -ne 0 ]]; then
   echo "This script must be run as root" 1>&2
   exit 1
fi

# Re-alias cp command in case it is currently aliased with "-i" option.
alias cp='cp -v'

#
# In case this script is being run from another directory or remotely, change
# to the directory this script is located in.
#
cd $(dirname ${BASH_SOURCE})


echo "****************************************************************************"
echo "Put common scripts in /usr/local/bin"
echo "****************************************************************************"
# For each file in source dir, copy it to target dir and chmod it (install)
find ./usr_local_bin -type f -exec install -v -p -m 755 {} /usr/local/bin/ \;
# Override default permission on selected files
chmod -v 644 /usr/local/bin/commonenv

echo "****************************************************************************"
echo "Put common scripts in /usr/local/sbin"
echo "****************************************************************************"
find ./usr_local_sbin -type f -exec install -v -p -m 750 {} /usr/local/sbin/ \;

echo "****************************************************************************"
echo "Put common files in /usr/local/etc"
echo "****************************************************************************"
find ./usr_local_etc -type f -exec install -v -p -m 644 {} /usr/local/etc/ \;

echo "****************************************************************************"
echo "Put custom environment scripts in /etc/profile.d"
echo "****************************************************************************"
find ./etc_profile_d -type f -exec install -v -p -m 644 {} /etc/profile.d/ \;

echo "****************************************************************************"
echo "Change timezone to EST"
echo "****************************************************************************"
timedatectl set-timezone America/New_York
# List current timezone
timedatectl


