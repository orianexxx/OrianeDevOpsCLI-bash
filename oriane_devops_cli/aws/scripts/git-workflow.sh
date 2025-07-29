#!/bin/bash

# Git Workflow Script - Commit, Push, and Merge
# Handles the complete workflow for committing changes, pushing to remote, and merging to dev

set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Check if we're in a git repository
if ! git rev-parse --git-dir > /dev/null 2>&1; then
    print_error "Not in a git repository"
    exit 1
fi

# Get current branch
CURRENT_BRANCH=$(git branch --show-current)
print_info "Current branch: $CURRENT_BRANCH"

# Check if we're not on dev or main branches
if [[ "$CURRENT_BRANCH" == "dev" || "$CURRENT_BRANCH" == "main" || "$CURRENT_BRANCH" == "master" ]]; then
    print_error "Cannot run this workflow on $CURRENT_BRANCH branch"
    print_info "Please create a feature branch first"
    exit 1
fi

# Step 1: Add all changes
print_info "Step 1: Adding all changes to staging..."
git add -A

# Check if there are changes to commit
if git diff --cached --quiet; then
    print_warning "No changes to commit"
    exit 0
fi

# Step 2: Show what will be committed
print_info "Files to be committed:"
git diff --cached --name-only | sed 's/^/  - /'

# Step 3: Commit with a meaningful message
echo ""
read -p "Enter commit message: " COMMIT_MESSAGE

if [[ -z "$COMMIT_MESSAGE" ]]; then
    print_error "Commit message cannot be empty"
    exit 1
fi

print_info "Step 2: Committing changes..."
git commit -m "$COMMIT_MESSAGE"
print_success "Changes committed successfully"

# Step 4: Push to remote
print_info "Step 3: Pushing to remote origin/$CURRENT_BRANCH..."
git push origin "$CURRENT_BRANCH"
print_success "Changes pushed to remote successfully"

# Step 5: Merge to dev
print_info "Step 4: Switching to dev branch..."
git checkout dev

print_info "Step 5: Pulling latest changes from dev..."
git pull origin dev

print_info "Step 6: Merging $CURRENT_BRANCH into dev..."
git merge "$CURRENT_BRANCH" --no-ff -m "Merge branch '$CURRENT_BRANCH' into dev"

print_success "Successfully merged $CURRENT_BRANCH into dev"

# Step 6: Push dev
print_info "Step 7: Pushing updated dev branch..."
git push origin dev
print_success "Dev branch pushed successfully"

# Step 7: Cleanup - delete feature branch
echo ""
read -p "Delete the feature branch '$CURRENT_BRANCH'? (y/N): " DELETE_BRANCH

if [[ "$DELETE_BRANCH" =~ ^[Yy]$ ]]; then
    print_info "Deleting local branch '$CURRENT_BRANCH'..."
    git branch -d "$CURRENT_BRANCH"
    
    print_info "Deleting remote branch '$CURRENT_BRANCH'..."
    git push origin --delete "$CURRENT_BRANCH"
    
    print_success "Feature branch '$CURRENT_BRANCH' deleted successfully"
else
    print_info "Feature branch '$CURRENT_BRANCH' kept"
    print_info "You can switch back to it with: git checkout $CURRENT_BRANCH"
fi

print_success "Workflow completed successfully!"
print_info "Current branch: $(git branch --show-current)"
