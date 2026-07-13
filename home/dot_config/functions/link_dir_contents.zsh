#!/bin/zsh

# --- Function Definition ---
# This function creates symbolic links for all files from a source directory
# to a target directory.

link_dir_contents() {
  # Check if the correct number of arguments is provided to the function.
  if [ "$#" -ne 2 ]; then
    echo "Usage: link_dir_contents <source_directory> <target_directory>"
    # Return a non-zero status to indicate an error.
    return 1
  fi

  # Assign function arguments to local variables for clarity.
  # 'local' keeps these variables scoped to the function.
  local SOURCE_DIR="$1"
  local TARGET_DIR="$2"

  # Check if the source directory exists and is a directory.
  if [ ! -d "$SOURCE_DIR" ]; then
    echo "Error: Source directory '$SOURCE_DIR' not found or is not a directory."
    return 1
  fi

  # Check if the target directory exists, if not, create it.
  # The -p flag creates parent directories as needed.
  if [ ! -d "$TARGET_DIR" ]; then
    echo "Target directory '$TARGET_DIR' not found. Creating it..."
    mkdir -p "$TARGET_DIR"
    if [ $? -ne 0 ]; then
      echo "Error: Could not create target directory '$TARGET_DIR'."
      return 1
    fi
  fi

  # Loop through all files in the source directory.
  # The `(.)` glob qualifier in Zsh ensures we only match regular files.
  for FILE in "$SOURCE_DIR"/*(.); do
    # Get the base name of the file.
    local BASENAME
    BASENAME=$(basename "$FILE")

    # Create the symbolic link in the target directory.
    # -s: creates a symbolic link
    # -f: force (overwrite existing destination files/links)
    ln -sf "$FILE" "$TARGET_DIR/$BASENAME"
    echo "Created link for '$BASENAME' in '$TARGET_DIR'"
  done

  echo "---"
  echo "Done."
  # Return 0 for success.
  return 0
}
