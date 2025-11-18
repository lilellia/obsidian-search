#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" &> /dev/null && pwd)"

# === Installation locations (FHS standards) === #
BIN_DIR="$HOME/.local/bin"                          # location of resulting executable
SHARE_DIR="$HOME/.local/share/obsidian-search"      # location of helper scripts

SCRIPT_NAME="obsidian-search"                       # long-form executable name
SCRIPT_ALIAS="os"                                   # short-form executable name

SOURCE_SCRIPT="$SCRIPT_DIR/obsidian-search.sh"      # repo location of script
SOURCE_LIB_DIR="$SCRIPT_DIR/lib"                    # repo location of helper scripts

# === Get user input for smart defaults  === #

# vault name
DEFAULT_VAULT_NAME="vault"
read -r -p "Enter Obsidian vault name (default: $DEFAULT_VAULT_NAME): " VAULT_NAME
VAULT_NAME=${VAULT_NAME:-$DEFAULT_VAULT_NAME}

# vault path
DEFAULT_VAULT_PATH="$HOME/$VAULT_NAME"
read -r -p "Enter Obsidian vault path (default: $DEFAULT_VAULT_PATH): " VAULT_PATH
VAULT_PATH=${VAULT_PATH:-$DEFAULT_VAULT_PATH}

# === Display configuration === #

echo ""
echo "Configuration Summary:"
echo "    Vault Name: $VAULT_NAME"
echo "    Vault Path: $VAULT_PATH"
echo ""
echo "    Script Install: $BIN_DIR/$SCRIPT_NAME"
echo "     Symlink Alias: $BIN_DIR/$SCRIPT_ALIAS"
echo "     Library Files: $SHARE_DIR"
echo "---"

# === Create directories  === #

mkdir -p "$BIN_DIR"
mkdir -p "$SHARE_DIR"

# === Copying library files === #

echo "Copying helper files..."

if [ -d "$SOURCE_LIB_DIR" ]; then
  cp "$SOURCE_LIB_DIR"/* "$SHARE_DIR"
else
  echo "Error: Source library directory '$SOURCE_LIB_DIR' not found. Aborting installation." &>2
  exit 1
fi

# === Installing main script === #

echo "Installing main script..."

if [ ! -f "$SOURCE_SCRIPT" ]; then
  echo "Error: Source script '$SOURCE_SCRIPT' not found. Aborting installation." &>2
  exit 1
fi

# Create a temporary file for the processed script
TEMP_SCRIPT=$(mktemp)

# Replace placeholder variables with the user's configuration from above.
sed -e "s|@@DEFAULT_VAULT_NAME@@|$VAULT_NAME|g" \
    -e "s|@@DEFAULT_VAULT_PATH@@|$VAULT_PATH|g" \
    "$SOURCE_SCRIPT" > "$TEMP_SCRIPT"

# Write this temp script to the correct location
# Also write a symlink with a short alias (os)
cp "$TEMP_SCRIPT" "$BIN_DIR/$SCRIPT_NAME"
ln -s "$BIN_DIR/$SCRIPT_NAME" "$BIN_DIR/$SCRIPT_ALIAS"
chmod +x "$BIN_DIR/$SCRIPT_NAME"

rm -f "$TEMP_SCRIPT"

# === Done === #
echo "Installation complete."
exit 0
