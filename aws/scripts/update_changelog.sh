#!/bin/bash

# Extract the latest commits since the CHANGELOG was last updated
git --no-pager log --pretty=format:"- %s" --since="$(git log -n 1 --format=%ci ebd5938)" > /tmp/latest_changes.txt

# Insert the new changes into the CHANGELOG
sed -i "/## \[Unreleased\]/a $(cat /tmp/latest_changes.txt)" CHANGELOG.md

# Cleanup
echo "Cleaning temporary file"
rm /tmp/latest_changes.txt

echo "CHANGELOG updated with latest changes."
