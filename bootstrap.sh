#!/bin/bash
#
# bootstrap.sh - Configures a newly provisioned server to a standardized setup.
#

# In case this script is being run from another directory or remotely, change
# to the directory this script is located in.
cd $(dirname ${BASH_SOURCE})

echo "----------------------------------------------------------------------------"
echo "Apply custom configuations needing root privs"
echo "----------------------------------------------------------------------------"
sudo ./bootstrap_root.sh

echo "----------------------------------------------------------------------------"
echo "Put config/preference/hidden files in ${HOME}"
echo "----------------------------------------------------------------------------"
find ./home -type f -exec install -v -m 644 {} ~ \;

echo "----------------------------------------------------------------------------"
echo 'Create symlinks to Git "how-to" cheat sheets in ~/repos'
echo "----------------------------------------------------------------------------"
cd ..
find ./linux_bootstrap/repos -maxdepth 1 -type f -exec ln -sfv {} \;
cd -

echo "----------------------------------------------------------------------------"
echo "Create SSH keys"
echo "----------------------------------------------------------------------------"
mkdir -p ~/.ssh
chmod 0700 ~/.ssh
cd ~/.ssh
ssh-keygen -t rsa -b 2048 -N "" -C "${USER}@${HOSTNAME}"

