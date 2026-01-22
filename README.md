# Claude Code Flake

[![CI](https://github.com/castrozan/claude-code-flake/actions/workflows/ci.yml/badge.svg)](https://github.com/castrozan/claude-code-flake/actions/workflows/ci.yml)

A Nix flake providing Claude Code configuration as a reusable home-manager module. Declaratively configure Claude Code with agents, skills, hooks, and rules using Nix and git version control.

## Features

- **Claude Code Binary**: Installs the Claude Code CLI with auto-update disabled
- **Agents**: Specialized AI agents for different domains (agent-architect, nix-expert, etc.)
- **Skills**: Workflow automations (commit, worktrees, pdf, tmux, etc.) plus superpowers from github.com/obra/superpowers
- **Hooks**: Automated behaviors (auto-format, lint-on-edit, dangerous command guard, etc.)
- **Rules**: Core behavior rules applied to all sessions
- **MCP Servers**: Model Context Protocol server configuration
- **LSP Servers**: Language servers for TypeScript, Java, Nix, and Bash
- **Session Rename**: Optional systemd service for automatic session naming

## Quick Start

Add to your `flake.nix`:

```nix
{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    home-manager.url = "github:nix-community/home-manager";
    claude-code-flake.url = "github:castrozan/claude-code-flake";
  };

  outputs = { self, nixpkgs, home-manager, claude-code-flake, ... }:
    {
      homeConfigurations."your-username" = home-manager.lib.homeManagerConfiguration {
        pkgs = nixpkgs.legacyPackages.x86_64-linux;
        modules = [
          claude-code-flake.homeManagerModules.default
          {
            programs.claude-code = {
              enable = true;
              # Optional: customize settings
              model = "opus";
              dangerouslySkipPermissions = false;
            };
          }
        ];
      };
    };
}
```

Then apply:

```bash
home-manager switch --flake .#your-username
```

## Configuration Options

### Basic Options

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `programs.claude-code.enable` | bool | false | Enable Claude Code |
| `programs.claude-code.model` | string | "opus" | Default model (opus, sonnet, haiku) |
| `programs.claude-code.language` | string | "english" | Language for responses |
| `programs.claude-code.dangerouslySkipPermissions` | bool | false | Skip permission prompts |
| `programs.claude-code.chimeOnComplete` | bool | true | Play sound when chat completes |

### Feature Toggles

| Option | Type | Default | Description |
|--------|------|---------|-------------|
| `programs.claude-code.agents.enable` | bool | true | Enable included agents |
| `programs.claude-code.skills.enable` | bool | true | Enable included skills |
| `programs.claude-code.skills.superpowers` | bool | true | Enable superpowers skills |
| `programs.claude-code.hooks.enable` | bool | true | Enable included hooks |
| `programs.claude-code.rules.enable` | bool | true | Enable behavior rules |
| `programs.claude-code.lsp.enable` | bool | true | Install LSP servers |

### MCP Servers

```nix
programs.claude-code.mcp.servers = {
  claudemem = {
    command = "npx";
    args = [ "claude-codemem" "serve" ];
  };
  # Add your own MCP servers here
};
```

### Session Rename Service

```nix
programs.claude-code.sessionRename = {
  enable = true;  # Enable the service
  maxLength = 50; # Maximum name length
  minLength = 60; # Minimum prompt length to trigger rename
  verbose = false;
  timer = {
    enable = true;
    interval = "1min";
  };
};
```

### Custom Hooks Configuration

```nix
programs.claude-code.hooks.config = {
  PreToolUse = [
    {
      matcher = "Bash";
      hooks = [
        {
          type = "command";
          command = "~/.claude/hooks/run-hook.sh ~/.claude/hooks/my-custom-hook.py";
          timeout = 5000;
        }
      ];
    }
  ];
};
```

## Included Content

### Agents

- **agent-architect**: Expert in designing AI agents, rules, skills, and prompts
- **claude-expert**: Claude Code and Claude API specialist
- **dotfiles-expert**: Expert on this dotfiles repository patterns
- **nix-expert**: Nix language and ecosystem expert
- **ralph-expert**: Product requirements document specialist

### Skills

- **commit**: High-quality git commits with conventional format
- **exit**: Safely terminate Claude Code sessions
- **pdf**: PDF processing and manipulation
- **playwright**: Browser automation
- **rename-session**: Rename sessions for easier identification
- **speed-read**: RSVP speed reading display
- **tmux**: Tmux session and process control
- **worktrees**: Git worktree management

Plus all skills from [obra/superpowers](https://github.com/obra/superpowers) (prefixed with `sp-`).

### Hooks

- **auto-format.py**: Auto-format files after editing
- **branch-protection.py**: Protect main/master branches
- **dangerous-command-guard.py**: Block dangerous commands
- **delegation-reminder.py**: Remind about agent delegation
- **lint-on-edit.py**: Run linters after file changes
- **session-context.py**: Add session context on start
- **run-hook.sh**: Hook wrapper script

### Rules

- **core.md**: Core agent behavior rules
- **autonomous-mode.md**: Autonomous operation guidelines
- **claude-code-agents.md**: Agent usage patterns
- **devenv-patterns.md**: Development environment patterns
- **evergreen-instructions.md**: Writing durable instructions
- **gnome-keybinding-debugging.md**: GNOME keybinding troubleshooting
- **merge-policy.md**: Git merge policies

## Platform Support

- Linux x86_64 (fully supported)
- Linux aarch64 (untested)
- macOS x64 (requires SHA256 update)
- macOS ARM64 (requires SHA256 update)

## Updating Claude Code Version

To update the Claude Code binary version, modify the `version` and `sha256Map` values in `modules/default.nix`:

```nix
version = "2.1.14";
sha256Map = {
  "linux-x64" = "2b31c53e861175a9e4ee8b94653be9fa193718c32b184cb47ad16ea4adc7a1ae";
  # Add other platform hashes as needed
};
```

## License

This configuration is provided as-is. Claude Code itself is subject to Anthropic's terms of service.
