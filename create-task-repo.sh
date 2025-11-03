#!/bin/bash

# Inputs
CANDIDATE_USERNAME="$1"
TASK_REPO_NAME="task-${CANDIDATE_USERNAME}"
TEMPLATE_REPO="koinly-test/task-template"
ORG="koinly-test"

# 1. Create repo from template
gh repo create "$ORG/$TASK_REPO_NAME" --private --template "$TEMPLATE_REPO"

# 2. Add candidate as collaborator
gh api --method PUT "/repos/$ORG/$TASK_REPO_NAME/collaborators/$CANDIDATE_USERNAME" -f permission='push'

echo "✅ Created $TASK_REPO_NAME and invited $CANDIDATE_USERNAME"
