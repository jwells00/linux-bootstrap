#!/bin/bash
#
# ap_create_site.sh - Provision a new Apache website.
#
# When creating a new website, this script will scaffold the new directory
# structure with a default index.html file, adjust permissions using the
# SetGID strategy, build an initial Apache VirtualHost config file, and
# finally bounce Apache.
#

# Exit immediately if a command exits with a non-zero status
set -e

USAGE="<website_name"
function show_usage {
        echo
        printf "%s\n" "Usage  : ${0##*/} $USAGE" >&2
        printf "%s\n" "Example: ${0##*/} www.mysite.com" >&2
        printf "%s\n" "Example: ${0##*/} demo.mysite.com" >&2
        exit 1
}

# Validate that exactly one argument is passed
if [ "$#" -ne 1 ]; then
    echo "Error: Invalid number of arguments."
    show_usage
fi
SITE_NAME="$1"

# Check if the environment file exists and source it.
ENV_FILE="/usr/local/etc/apache.env"
if [ ! -f "$ENV_FILE" ]; then
    echo "Error: Environment file '$ENV_FILE' not found."
    exit 1
fi
source "$ENV_FILE"

# Create the specific site root and an optional uploads directory to demonstrate
# the Principle of Least Privilege by assigning everything to strictly Read-Only
# except for specific files/dirs that should all Write by the Apache users (see
# SELinux commands further below).
# Also create sibling logs and ssl directories that are outside of the site root.
# Each of the two directories will have different SELinux rules as well.
echo "Creating directory structure for ${SITE_NAME}..."
mkdir -p ${WEBTOP}/${SITE_NAME}/html
mkdir -p ${WEBTOP}/${SITE_NAME}/html/uploads
mkdir -p ${WEBTOP}/${SITE_NAME}/logs
mkdir -p ${WEBTOP}/${SITE_NAME}/ssl

echo "Setting ownership and permissions..."
# Assign ownership to your deployment user and group
# and also turn off write access for group and world.
chown -R ${WEBUSR}:${WEBGRP} ${WEBTOP}/${SITE_NAME}
chmod go-w ${WEBTOP}/${SITE_NAME}

# Apply the SetGID bit (2) on directories so new files inherit the wcnt group
find ${WEBTOP}/${SITE_NAME} -type d -exec chmod 2775 {} \;

# Set standard permissions for existing files (wcnt read/write, others read)
find ${WEBTOP}/${SITE_NAME} -type f -exec chmod 0664 {} \;

# Grant Apache explicit write access ONLY to the uploads directory
chgrp apache ${WEBTOP}/${SITE_NAME}/html/uploads
chmod 775 ${WEBTOP}/${SITE_NAME}/html/uploads

# Grant Apache ownership of the logs directory so it can create/write logs, 
# while keeping the wcnt group so developers can read them (general system
# users outside the group are blocked from viewing them).
chown apache:${WEBGRP} ${WEBTOP}/${SITE_NAME}/logs
chmod 2750 ${WEBTOP}/${SITE_NAME}/logs

# Lock down the SSL directory to only ec2-user for acme.sh and root for httpd
# since it will contain the private SSL key file.  That file should never be
# readable by the runtime user (apache) or the content deployment user (wcnt)!
chown ${WEBSSL}:root ${WEBTOP}/${SITE_NAME}/ssl
chmod 0700 ${WEBTOP}/${SITE_NAME}/ssl

echo "Resulting directory structure:"
echo
tree ${WEBTOP}/${SITE_NAME}; echo; ls -l ${WEBTOP}/${SITE_NAME} ${WEBTOP}/${SITE_NAME}/*
echo

echo "Updating SELinux config..."
# Apply specific SELinux contexts for uploads (read/write), logs, and ssl
# directories for proper security.
# semanage  : Apply the httpd read/write context to the new web root recursively
# restorecon: Apply all SELinux contexts across the new site directory immediately
semanage fcontext -a -t var_t "${WEBTOP}/${SITE_NAME}"
semanage fcontext -a -t httpd_sys_content_t "${WEBTOP}/${SITE_NAME}/html(/.*)?"
semanage fcontext -a -t httpd_sys_rw_content_t "${WEBTOP}/${SITE_NAME}/html/uploads(/.*)?"
semanage fcontext -a -t httpd_log_t "${WEBTOP}/${SITE_NAME}/logs(/.*)?"
semanage fcontext -a -t cert_t "${WEBTOP}/${SITE_NAME}/ssl(/.*)?"
restorecon -R -v "${WEBTOP}/${SITE_NAME}"

echo
echo "Creating initial Apache conf file for ${SITE_NAME}..."
#
# Create a VirtualHost configuration file for your new site
# (assumes only HTTPS URLs will be supported)
#
cat > ${APCFG2}/${SITE_NAME}.conf << EOF
<VirtualHost *:443>
    ServerName ${SITE_NAME}
    DocumentRoot ${WEBTOP}/${SITE_NAME}/html

    Protocols h2 http/1.1

    SSLEngine on
    SSLCertificateFile    ${WEBTOP}/${SITE_NAME}/ssl/fullchain.pem
    SSLCertificateKeyFile ${WEBTOP}/${SITE_NAME}/ssl/privkey.pem

    Header always set Strict-Transport-Security "max-age=31536000; includeSubDomains"
    Header always set X-Content-Type-Options "nosniff"
    Header always set X-Frame-Options "SAMEORIGIN"
    Header always set Referrer-Policy "strict-origin-when-cross-origin"

    <Directory ${WEBTOP}/${SITE_NAME}/html>
        Options -Indexes -FollowSymLinks
        AllowOverride None
        Require all granted
    </Directory>

    # Logs are isolated per-site and accessible to the wcnt group
    ErrorLog  ${WEBTOP}/${SITE_NAME}/logs/error_log
    CustomLog ${WEBTOP}/${SITE_NAME}/logs/access_log combined
</VirtualHost>
EOF
ls -l ${APCFG2}/${SITE_NAME}.conf

echo
echo "Creating initial index.html file for ${SITE_NAME}..."
# Create a sample index.html file for quick test
cat > ${WEBTOP}/${SITE_NAME}/html/index.html << EOF
<!DOCTYPE html>
<html>
  <head>
    <title>Welcome to your website!</title>
  </head>
  <body>
    <p>Success! The <b>
      <script>
        let WebsiteName = window.location.hostname;
        document.write(WebsiteName);
      </script>
    </b> virtual host is working!</p>
  </body>
</html>
EOF

#
# Activate the Site
#
# Test the Apache configuration syntax for errors
echo "Checking Apache config syntax..."
apachectl configtest

# If the syntax is OK, gracefully reload Apache to apply the new site without downtime
echo "Bouncing Apache..."
systemctl reload httpd

echo
echo "Success!  Website ${SITE_NAME} created successfully."
echo
echo "You can test it right now from your browser (assuming DNS entries have been made)"
echo "to ensure the plumbing is working, and then publish your actual website content here:"
echo "${WEBTOP}/${SITE_NAME}/html"
echo

