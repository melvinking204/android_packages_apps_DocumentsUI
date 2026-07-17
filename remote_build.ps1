$ErrorActionPreference = "Stop"
$SSH_KEY = "C:\Users\User\.ssh\fdroid_melvin"
$REMOTE = "melvin@157.180.48.159"
$REMOTE_AOSP_DIR = "~/AOSP"

Write-Host "=> Packaging local changes..."
# Archive local changes, ignoring git/IDE files to save time
tar.exe -czf local_changes.tar.gz --exclude=".git" --exclude=".idea" --exclude="local_changes.tar.gz" -C C:\Users\User\StudioProjects\DocumentsUI .

Write-Host "=> Uploading to remote server ($REMOTE)..."
scp.exe -i $SSH_KEY local_changes.tar.gz ${REMOTE}:${REMOTE_AOSP_DIR}/local_changes.tar.gz

Write-Host "=> Triggering remote build..."
$buildCmd = @'
set -e
cd ~/AOSP

echo "Extracting local changes..."
mkdir -p packages/apps/DocumentsUI
# Clean up existing files except .git to handle local deletions correctly
find packages/apps/DocumentsUI -mindepth 1 -maxdepth 1 ! -name '.git' -exec rm -rf {} +
tar -xzf local_changes.tar.gz -C packages/apps/DocumentsUI
find packages/apps/DocumentsUI -type f -exec touch {} +

echo "Initializing AOSP build environment..."
source build/envsetup.sh

echo "Selecting lunch target..."
# AOSP 16 requires product-release-variant (e.g. aosp_rpi5-trunk_staging-userdebug)
lunch aosp_rpi5-cp2a-userdebug

echo "Building DocumentsUI..."
m DocumentsUI

echo "Copying APK to staging area..."
APK_PATH="out/target/product/rpi5/system/priv-app/DocumentsUI/DocumentsUI.apk"
if [ -n "$APK_PATH" ]; then
    cp "$APK_PATH" ~/AOSP/DocumentsUI_build.apk
    echo "Successfully found and staged APK."
else
    echo "Error: APK not found in out/target/product!"
    exit 1
fi
'@

# Strip Windows carriage returns from the multiline string before sending to bash
$buildCmd = $buildCmd -replace "`r", ""

ssh.exe -o StrictHostKeyChecking=no -i $SSH_KEY $REMOTE $buildCmd

Write-Host "=> Downloading built APK..."
scp.exe -i $SSH_KEY ${REMOTE}:${REMOTE_AOSP_DIR}/DocumentsUI_build.apk .\DocumentsUI_build.apk

Write-Host "=> Installing APK to local device..."
adb install -r -d .\DocumentsUI_build.apk

Write-Host "=> Launching DocumentsUI..."
adb shell am start -n com.android.documentsui/.LauncherActivity

Write-Host "=> Deployment Complete!"