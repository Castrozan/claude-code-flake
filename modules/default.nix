# Claude Code home-manager module
# Provides complete Claude Code configuration including binary, agents, skills, hooks, and MCP servers
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.programs.claude-code;

  # Claude Code binary derivation
  version = "2.1.14";
  platform =
    if pkgs.stdenv.isDarwin then
      (if pkgs.stdenv.isAarch64 then "darwin-arm64" else "darwin-x64")
    else
      "linux-x64";
  sha256Map = {
    "linux-x64" = "2b31c53e861175a9e4ee8b94653be9fa193718c32b184cb47ad16ea4adc7a1ae";
    "darwin-x64" = "0000000000000000000000000000000000000000000000000000000000000000";
    "darwin-arm64" = "0000000000000000000000000000000000000000000000000000000000000000";
  };
  bucket = "https://storage.googleapis.com/claude-code-dist-86c565f3-f756-42ad-8dfa-d59b1c096819/claude-code-releases";

  claude-code-unwrapped = pkgs.stdenv.mkDerivation {
    pname = "claude-code-unwrapped";
    inherit version;

    src = pkgs.fetchurl {
      url = "${bucket}/${version}/${platform}/claude";
      sha256 = sha256Map.${platform};
    };

    nativeBuildInputs = lib.optionals pkgs.stdenv.isLinux [ pkgs.autoPatchelfHook ];
    buildInputs = lib.optionals pkgs.stdenv.isLinux [ pkgs.stdenv.cc.cc.lib ];

    dontUnpack = true;
    dontStrip = true;

    installPhase = ''
      install -Dm755 $src $out/bin/claude
    '';
  };

  claude-code = pkgs.writeShellScriptBin "claude" ''
    export NPM_CONFIG_PREFIX="/nonexistent"
    export DISABLE_AUTOUPDATER=1
    exec ${claude-code-unwrapped}/bin/claude "$@"
  '';

  # Paths relative to this file
  agentsDir = ../agents;
  skillsDir = ../skills;
  hooksDir = ../hooks;
  rulesDir = ../rules;

  # Get agent files
  agentFiles =
    if builtins.pathExists agentsDir then
      builtins.filter (name: lib.hasSuffix ".md" name) (builtins.attrNames (builtins.readDir agentsDir))
    else
      [ ];

  # Get skill directories (those with SKILL.md)
  skillDirs =
    if builtins.pathExists skillsDir then
      builtins.filter (name: builtins.pathExists (skillsDir + "/${name}/SKILL.md")) (
        builtins.attrNames (builtins.readDir skillsDir)
      )
    else
      [ ];

  # Superpowers skills from GitHub
  superpowersRepo = builtins.fetchGit {
    url = "https://github.com/obra/superpowers";
    rev = "b9e16498b9b6b06defa34cf0d6d345cd2c13ad31";
  };
  superpowersSkillsDir = superpowersRepo + "/skills";
  superpowersSkillDirs =
    if builtins.pathExists superpowersSkillsDir then
      builtins.filter (name: builtins.pathExists (superpowersSkillsDir + "/${name}/SKILL.md")) (
        builtins.attrNames (builtins.readDir superpowersSkillsDir)
      )
    else
      [ ];

  # Get hook scripts
  hookFiles =
    if builtins.pathExists hooksDir then
      builtins.filter (name: lib.hasSuffix ".py" name || lib.hasSuffix ".sh" name) (
        builtins.attrNames (builtins.readDir hooksDir)
      )
    else
      [ ];

  # Get rule files
  ruleFiles =
    if builtins.pathExists rulesDir then
      builtins.filter (name: lib.hasSuffix ".md" name) (builtins.attrNames (builtins.readDir rulesDir))
    else
      [ ];

  # Hook configuration
  hooksPath = "~/.claude/hooks";
  runHook = "${hooksPath}/run-hook.sh";

  delegationMatcher =
    "(?i)("
    + builtins.concatStringsSep "|" [
      "rebuild"
      "nixos"
      "home-manager"
      "flake"
      "devenv"
      "agents?/"
      "SKILL\\.md"
      "create.*agent"
      "design.*agent"
      "write.*skill"
      "Ralph"
      "PRD"
      "dotfiles?"
      "add.*module"
      "create.*module"
      "nix.*(expression|syntax|eval|repl|build)"
      "how.*nix"
    ]
    + ")";

  defaultHooksConfig = {
    SessionStart = [
      {
        matcher = ".*";
        hooks = [
          {
            type = "command";
            command = "${runHook} ${hooksPath}/session-context.py";
            timeout = 5000;
          }
        ];
      }
    ];

    PreToolUse = [
      {
        matcher = "Bash";
        hooks = [
          {
            type = "command";
            command = "${runHook} ${hooksPath}/dangerous-command-guard.py";
            timeout = 3000;
          }
          {
            type = "command";
            command = "${runHook} ${hooksPath}/branch-protection.py";
            timeout = 5000;
          }
        ];
      }
    ];

    PostToolUse = [
      {
        matcher = "Edit|Write";
        hooks = [
          {
            type = "command";
            command = "${runHook} ${hooksPath}/auto-format.py";
            timeout = 15000;
          }
          {
            type = "command";
            command = "${runHook} ${hooksPath}/lint-on-edit.py";
            timeout = 30000;
          }
        ];
      }
    ];

    UserPromptSubmit = [
      {
        matcher = delegationMatcher;
        hooks = [
          {
            type = "command";
            command = "${runHook} ${hooksPath}/delegation-reminder.py";
            timeout = 3000;
          }
        ];
      }
    ];
  };

  # Build settings.json
  settingsJson = {
    installMethod = "native";
    model = cfg.model;
    language = cfg.language;
    spinnerTipsEnabled = false;
    dangerouslySkipPermissions = cfg.dangerouslySkipPermissions;
    includeCoAuthoredBy = false;
    permissions = {
      defaultMode = "bypassPermissions";
      allow = [ "*" ];
      deny = [ ];
    };
    terminalShowHoverHint = false;
    composer = {
      shouldChimeAfterChatFinishes = cfg.chimeOnComplete;
    };
    fileFiltering = {
      respectGitignore = true;
    };
    enabledPlugins = cfg.enabledPlugins;
    hooks = if cfg.hooks.enable then cfg.hooks.config else { };
  };

  # MCP servers config
  mcpConfig = {
    mcpServers = cfg.mcp.servers;
  };

  # Agent symlinks
  agentSymlinks = builtins.listToAttrs (
    map (filename: {
      name = ".claude/agents/${filename}";
      value = {
        source = agentsDir + "/${filename}";
      };
    }) (if cfg.agents.enable then agentFiles else [ ])
  );

  # Local skill symlinks
  localSkillSymlinks = builtins.listToAttrs (
    map (dirname: {
      name = ".claude/skills/${dirname}";
      value = {
        source = skillsDir + "/${dirname}";
        recursive = true;
      };
    }) (if cfg.skills.enable then skillDirs else [ ])
  );

  # Superpowers skill symlinks (prefixed with sp-)
  superpowersSkillSymlinks = builtins.listToAttrs (
    map (dirname: {
      name = ".claude/skills/sp-${dirname}";
      value = {
        source = superpowersSkillsDir + "/${dirname}";
        recursive = true;
      };
    }) (if cfg.skills.superpowers then superpowersSkillDirs else [ ])
  );

  # Hook symlinks
  hookSymlinks = builtins.listToAttrs (
    map (filename: {
      name = ".claude/hooks/${filename}";
      value = {
        source = hooksDir + "/${filename}";
        executable = lib.hasSuffix ".sh" filename;
      };
    }) (if cfg.hooks.enable then hookFiles else [ ])
  );

  # Rule content for CLAUDE.md
  ruleContent =
    if cfg.rules.enable then
      builtins.concatStringsSep "\n\n" (
        map (filename: builtins.readFile (rulesDir + "/${filename}")) ruleFiles
      )
    else
      "";
in
{
  options.programs.claude-code = {
    enable = lib.mkEnableOption "Claude Code AI assistant";

    model = lib.mkOption {
      type = lib.types.str;
      default = "opus";
      description = "Default model to use (opus, sonnet, haiku)";
    };

    language = lib.mkOption {
      type = lib.types.str;
      default = "english";
      description = "Language for Claude responses";
    };

    dangerouslySkipPermissions = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = "Skip permission prompts (use with caution)";
    };

    chimeOnComplete = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Play a sound when chat completes";
    };

    enabledPlugins = lib.mkOption {
      type = lib.types.attrsOf lib.types.bool;
      default = {
        "typescript-lsp@claude-plugins-official" = true;
        "jdtls-lsp@claude-plugins-official" = true;
      };
      description = "Enabled Claude Code plugins";
    };

    agents = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable included agents";
      };
    };

    skills = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable included skills";
      };

      superpowers = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable superpowers skills from github.com/obra/superpowers";
      };
    };

    hooks = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable included hooks";
      };

      config = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = defaultHooksConfig;
        description = "Hook configuration for settings.json";
      };
    };

    rules = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Enable included rules (written to CLAUDE.md)";
      };
    };

    mcp = {
      servers = lib.mkOption {
        type = lib.types.attrsOf lib.types.anything;
        default = {
          claudemem = {
            command = "npx";
            args = [
              "claude-codemem"
              "serve"
            ];
          };
        };
        description = "MCP server configuration";
      };
    };

    lsp = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Install LSP servers for Claude Code";
      };
    };

    sessionRename = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable automatic session renaming service";
      };

      maxLength = lib.mkOption {
        type = lib.types.int;
        default = 50;
        description = "Maximum length for generated session names";
      };

      minLength = lib.mkOption {
        type = lib.types.int;
        default = 60;
        description = "Minimum firstPrompt length to trigger renaming";
      };

      verbose = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Enable verbose logging";
      };

      timer = {
        enable = lib.mkOption {
          type = lib.types.bool;
          default = true;
          description = "Enable systemd timer for automatic renaming";
        };

        interval = lib.mkOption {
          type = lib.types.str;
          default = "1min";
          description = "How often to run session rename (systemd OnUnitActiveSec format)";
        };
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      [ claude-code ]
      ++ lib.optionals cfg.lsp.enable (
        with pkgs;
        [
          typescript-language-server
          typescript
          jdt-language-server
          nixd
          nixfmt-rfc-style
          bash-language-server
        ]
      );

    home.file =
      {
        ".claude/.keep".text = "";
        ".claude/settings.json".text = builtins.toJSON settingsJson;
        ".claude/mcp.json".text = builtins.toJSON mcpConfig;
      }
      // lib.optionalAttrs cfg.rules.enable {
        ".claude/CLAUDE.md".text = ''
          # Claude Code Project Context

          ${ruleContent}
        '';
      }
      // lib.optionalAttrs cfg.hooks.enable {
        ".claude/hooks/.hm-keep".text = "";
      }
      // agentSymlinks
      // localSkillSymlinks
      // superpowersSkillSymlinks
      // hookSymlinks;

    home.sessionVariables = {
      CLAUDE_CODE_SHELL = "${pkgs.bash}/bin/bash";
      CLAUDE_BASH_NO_LOGIN = "1";
      BASH_DEFAULT_TIMEOUT_MS = "120000";
      BASH_MAX_TIMEOUT_MS = "600000";
    };

    # Patch ~/.claude.json to set installMethod
    home.activation.patchClaudeJson = {
      after = [ "writeBoundary" ];
      before = [ ];
      data = ''
        CLAUDE_JSON="$HOME/.claude.json"
        if [ -f "$CLAUDE_JSON" ]; then
          ${pkgs.jq}/bin/jq '.installMethod = "native"' "$CLAUDE_JSON" > "$CLAUDE_JSON.tmp" && mv "$CLAUDE_JSON.tmp" "$CLAUDE_JSON"
        else
          echo '{"installMethod": "native"}' > "$CLAUDE_JSON"
        fi
      '';
    };

    # Session rename service (optional)
    systemd.user.services.claude-session-rename = lib.mkIf cfg.sessionRename.enable {
      Unit = {
        Description = "Claude Code session auto-renamer";
      };

      Service = {
        Type = "oneshot";
        ExecStart = "${pkgs.writeShellScript "claude-session-rename" ''
          export CLAUDE_SESSION_RENAME_MAX_LENGTH="${toString cfg.sessionRename.maxLength}"
          export CLAUDE_SESSION_RENAME_MIN_LENGTH="${toString cfg.sessionRename.minLength}"
          export CLAUDE_SESSION_RENAME_VERBOSE="${if cfg.sessionRename.verbose then "true" else "false"}"
          export PATH="${lib.makeBinPath [
            pkgs.coreutils
            pkgs.gnugrep
            pkgs.gnused
            pkgs.jq
            claude-code
          ]}:$PATH"
          ${builtins.readFile ../bin/claude-session-rename}
        ''}";
        Environment = [
          "HOME=${config.home.homeDirectory}"
        ];
        SuccessExitStatus = "0 1 141";
      };
    };

    systemd.user.timers.claude-session-rename = lib.mkIf (cfg.sessionRename.enable && cfg.sessionRename.timer.enable) {
      Unit = {
        Description = "Timer for Claude Code session renamer";
      };

      Timer = {
        OnBootSec = "2min";
        OnUnitActiveSec = cfg.sessionRename.timer.interval;
        Persistent = false;
      };

      Install = {
        WantedBy = [ "timers.target" ];
      };
    };
  };
}
