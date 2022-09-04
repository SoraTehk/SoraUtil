#!/bin/bash

[[ -z $SHA ]] && SHA=${1}
MSG=$(git log -1 --pretty="%B" "${SHA}")

# Set the limit in bytes
LIMIT=$((500 * 1024 * 1024))  # 500 MB
TOTAL_SIZE=0
CHUNK_COMMIT_COUNT=0
FILES_ADDED=0

# Loop through the files that are modified or added in the specified commit
for FILE in $(git diff --name-only "${SHA}^" "${SHA}"); do
  # Ignore the specified file
  if [[ "$FILE" == "chunked-commit.sh" ]]; then
    echo "Ignoring file: $FILE"
    continue  # Skip to the next iteration of the loop
  fi

  # Get the size of the current file in the working directory
  FILE_SIZE=$(stat -c%s "${FILE}")

  # Add the file size to the total size
  TOTAL_SIZE=$((TOTAL_SIZE + FILE_SIZE))

  # Add the file to the staging area
  git add "${FILE}"
  ((FILES_ADDED++))

  # Check if the total size has reached the limit
  if (( TOTAL_SIZE >= LIMIT )); then
    ((CHUNK_COMMIT_COUNT++))
    git commit -m "${MSG} (Commit chunk $CHUNK_COMMIT_COUNT of ?)"
    # Reset total size and file count for the next batch
    TOTAL_SIZE=0
    FILES_ADDED=0
  fi
done

# Commit any remaining files that were added
if (( FILES_ADDED > 0 )); then
  ((CHUNK_COMMIT_COUNT++))
  git commit -m "${MSG} (Commit chunk $CHUNK_COMMIT_COUNT of ?)"
fi

# Now reword the commit messages to include the total number of commits
if (( CHUNK_COMMIT_COUNT > 0 )); then
  # Loop through the last CHUNK_COMMIT_COUNT commits and amend their messages
  for i in $(seq 0 $((CHUNK_COMMIT_COUNT - 1))); do
    # Get the commit hash of the commit to amend
    COMMIT_HASH=$(git rev-parse HEAD~$i)
    echo "Amending commit at HEAD~$i (${COMMIT_HASH})"
    # Create the new commit message
    NEW_MSG=git commit -m "${MSG} (Commit chunk $i of $CHUNK_COMMIT_COUNT)"
    # Amend the commit message
    git commit --amend -m "$NEW_MSG" --no-edit
  done
fi

echo "Total commits made: ${CHUNK_COMMIT_COUNT}"