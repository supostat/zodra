# Zodra

VS Code extension for the [Zodra](https://github.com/supostat/zodra) type system DSL. Automatically exports TypeScript types from Ruby definitions, navigates between Ruby sources and generated files, and provides snippets for common DSL patterns.

## Features

### Auto-export

Watches your Zodra Ruby source files (`app/types/`, `app/contracts/`, `config/apis/`) and automatically runs `zodra:export` when changes are detected. Includes a configurable debounce delay and a status bar indicator showing export progress.

### Ruby ↔ TypeScript Navigation

Jump between Ruby DSL definitions and their generated TypeScript counterparts:

- **Zodra: Open Generated TypeScript** — from a Ruby type/contract file, open the corresponding `.ts` file
- **Zodra: Open Ruby Source** — from a generated `.ts` file, open the original Ruby definition

### Stale File Detection

Periodically compares timestamps of Ruby sources against generated TypeScript files. When sources are newer, a notification prompts you to re-export.

### Snippets

| Prefix | Description |
|--------|-------------|
| `ztype` | Define a Zodra type |
| `zenum` | Define a Zodra enum |
| `zunion` | Define a Zodra discriminated union |
| `zcontract` | Define a Zodra contract |
| `zapi` | Define a Zodra API |
| `zaction` | Define a Zodra contract action |
| `zscalar` | Define a Zodra custom scalar |

## Installation

The extension is not yet published to the VS Code Marketplace. Install from a local `.vsix` file:

```sh
# Build the package
pnpm run package

# Install in VS Code
code --install-extension zodra-vscode-0.1.0.vsix
```

## Commands

| Command | Title |
|---------|-------|
| `zodra.export` | Zodra: Export TypeScript |
| `zodra.openGeneratedTS` | Zodra: Open Generated TypeScript |
| `zodra.openRubySource` | Zodra: Open Ruby Source |

## Configuration

| Setting | Type | Default | Description |
|---------|------|---------|-------------|
| `zodra.autoExport` | `boolean` | `true` | Automatically run export when Ruby definitions change |
| `zodra.outputPath` | `string` | `app/javascript/types` | Path to generated TypeScript files (relative to workspace root) |
| `zodra.exportCommand` | `string` | `bundle exec rails zodra:export` | Shell command to run export |
| `zodra.exportDebounceMs` | `number` | `1500` | Debounce delay for auto-export (milliseconds) |
| `zodra.sourcePaths` | `string[]` | `["app/types", "app/contracts", "config/apis"]` | Paths to Zodra Ruby source directories |
| `zodra.staleCheck.enabled` | `boolean` | `true` | Show a notification when generated files may be outdated |
| `zodra.staleCheck.intervalMs` | `number` | `60000` | How often to check for stale files (milliseconds) |

## Requirements

- A Rails application with the [zodra](https://rubygems.org/gems/zodra) gem installed
- Ruby source files in the configured `sourcePaths` directories
