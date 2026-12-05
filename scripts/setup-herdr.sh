#!/bin/sh
set -eu

export PATH="${XDG_STATE_HOME:-$HOME/.local/state}/nix/profile/bin:$PATH"
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export CODEX_HOME="${CODEX_HOME:-$XDG_CONFIG_HOME/codex}"
export CLAUDE_CONFIG_DIR="${CLAUDE_CONFIG_DIR:-$XDG_CONFIG_HOME/claude}"

plugins_json="$XDG_CONFIG_HOME/herdr/plugins.json"

# Clean up the retired herdr-plugin-agent-title hooks and plugin registration.
legacy_bin="$XDG_DATA_HOME/herdr/bin/herdr-plugin-agent-title"
if [ -x "$legacy_bin" ]; then
    "$legacy_bin" uninstall-hooks
fi

if [ -f "$plugins_json" ]; then
    legacy_kind="$(jq -r 'map(select(.plugin_id == "herdr-plugin-agent-title")) | .[0].source.kind // empty' "$plugins_json")"
    if [ "$legacy_kind" = "github" ]; then
        herdr plugin uninstall herdr-plugin-agent-title
    elif [ -n "$legacy_kind" ]; then
        herdr plugin unlink herdr-plugin-agent-title
    fi
fi

mkdir -p "$CODEX_HOME" "$CLAUDE_CONFIG_DIR"

integration_status="$(herdr integration status)"

for agent in codex claude antigravity-cli; do
    if ! printf '%s\n' "$integration_status" |
        grep -Eq "^${agent}: (installed|current) \("; then
        herdr integration install "$agent"
    fi
done

plugin_id="herdr.auto-title"
plugin_dir="$XDG_CONFIG_HOME/herdr/plugins/$plugin_id"

if [ -f "$plugin_dir/herdr-plugin.toml" ]; then
    # herdr plugin link canonicalizes the manifest symlink into the Nix store.
    expected_root="$(dirname "$(readlink -f "$plugin_dir/herdr-plugin.toml")")"
    current_kind=""
    current_root=""
    if [ -f "$plugins_json" ]; then
        current_kind="$(jq -r --arg id "$plugin_id" 'map(select(.plugin_id == $id)) | .[0].source.kind // empty' "$plugins_json")"
        current_root="$(jq -r --arg id "$plugin_id" 'map(select(.plugin_id == $id)) | .[0].plugin_root // empty' "$plugins_json")"
    fi

    if [ "$current_kind" != "local" ] || [ "$current_root" != "$expected_root" ]; then
        if [ "$current_kind" = "github" ]; then
            herdr plugin uninstall "$plugin_id"
        elif [ -n "$current_kind" ]; then
            herdr plugin unlink "$plugin_id"
        fi
        herdr plugin link "$plugin_dir"
        herdr plugin action invoke "${plugin_id}.restart" >/dev/null 2>&1 || true
    fi
fi
