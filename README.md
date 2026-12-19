# WSL dev setup (Ubuntu 26.04)

`setup-wsl-dev.sh` and its Ansible playbook `setup-wsl-dev.yml` bootstrap an Ubuntu 26.04 WSL dev environment, and `justfile` copies Gemini plugin skills into place for T3 Code.

## Usage

```bash
bash setup-wsl-dev.sh                 # every step
bash setup-wsl-dev.sh node just       # only selected steps
exec bash                             # reload your shell afterwards
```

Steps, in order: `base node pnpm typescript uv just ansible playbook sdkman`

Run it as your normal user from your Linux home directory (`~`), not from `/mnt/c`. It asks for your sudo password at the start, and Ansible asks once more ("BECOME password") in the `playbook` step. Every step can be rerun safely. If a step fails, the script continues and lists the failed steps at the end.

### The playbook

The `playbook` step runs `setup-wsl-dev.yml`, which installs ripgrep, .NET, age, SOPS, hcloud, the AWS CLI and Terraform. Each tool has its own tag, so you can run the playbook directly for just some of them:

```bash
ansible-playbook -i localhost, -K setup-wsl-dev.yml                    # all seven
ansible-playbook -i localhost, -K setup-wsl-dev.yml --tags sops,hcloud # only these
```

Unlike the bash steps, the playbook stops at the first failed task. Fix the cause and rerun it; tasks that already finished report `ok`.

## Tool matrix

| Tool | How it's installed | Official method? | How it updates |
|---|---|---|---|
| Base tools (curl, git, zip, build-essential…) | `apt install` (script) | Standard Ubuntu packages | `sudo apt upgrade` |
| [ripgrep](https://github.com/BurntSushi/ripgrep#installation) | `apt` (playbook) | Yes | `sudo apt upgrade` |
| [.NET SDK 10](https://learn.microsoft.com/dotnet/core/install/linux-ubuntu-install) | `apt`, `dotnet-sdk-10.0` from Ubuntu's feed (playbook) | Yes | `sudo apt upgrade` |
| [Terraform](https://developer.hashicorp.com/terraform/install) | HashiCorp's apt repo (playbook) | Yes, plus a fallback if the repo doesn't support your Ubuntu codename yet. The signing key is stored as the `.asc` file HashiCorp serves instead of being run through `gpg --dearmor` | `sudo apt upgrade` |
| [hcloud](https://github.com/hetznercloud/cli/blob/main/docs/tutorials/setup-hcloud-cli.md) | The binary from Hetzner's documented release tarball, unpacked into `/usr/local/bin` (playbook) | Yes, with Ansible's `unarchive` doing the download and `tar` | Rerun the playbook (`--tags hcloud`) |
| [AWS CLI v2](https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html) | AWS's documented installer (`awscli-exe-linux-<arch>.zip`, then `./aws/install`) (playbook) | Yes | Rerun the playbook (`--tags aws`) |
| [age](https://github.com/FiloSottile/age#installation) | `apt` (playbook) | Yes | `sudo apt upgrade` |
| [SOPS](https://github.com/getsops/sops/releases) | The release binary `sops-<version>.linux.<arch>` into `/usr/local/bin/sops`, checked against the release's `checksums.txt` (playbook) | Yes, except it looks up the newest release, and Ansible's `get_url` does the download and checksum | Rerun the playbook (`--tags sops`) |
| [SDKMAN](https://sdkman.io/install) | `curl -s "https://get.sdkman.io" \| bash` | Yes | Updates itself, or `sdk selfupdate` |
| [nvm](https://github.com/nvm-sh/nvm#installing-and-updating) + Node LTS | nvm's `install.sh`, then `nvm install --lts` | Yes, except the script looks up the newest nvm version instead of using the README's fixed one | Node: `nvm install --lts`. nvm: rerun its install script |
| [pnpm](https://pnpm.io/installation) | `get.pnpm.io` standalone script | Yes | `pnpm self-update` |
| [TypeScript](https://www.typescriptlang.org/download) | `pnpm add -g typescript` | Documented, but TypeScript recommends per-project installs. Global is a deliberate choice for convenience | `pnpm update -g` |
| [uv](https://docs.astral.sh/uv/getting-started/installation/) + Python | `astral.sh/uv` installer, then `uv python install` | Yes | `uv self update` |
| [just](https://github.com/casey/just#installation) | `uv tool install rust-just` | Yes | `uv tool upgrade --all` |
| [Ansible](https://docs.ansible.com/ansible/latest/installation_guide/index.html) | `uv tool install` on uv's own Python 3.14 (`--managed-python`), including ansible-core's commands | No (Ansible documents pipx and its PPA). uv is a deliberate choice | `uv tool upgrade --all` |

## Installed by the script

- nvm installs the current Node LTS and sets it as the default. Install other versions with `nvm install <version>`.
- uv installs the newest Python. Add others with `uv python install 3.x`.
- Ansible gets its own uv-managed Python 3.14, the newest version ansible-core supports, and runs its modules there, never on Ubuntu's `/usr/bin/python3`. The `apt` module is the one exception: it switches to `/usr/bin/python3` because `python3-apt` is only available as an Ubuntu package.
- The full `ansible` package includes the `hetzner.hcloud` collection, and the script adds `requests` and `python-dateutil`, which that collection requires.

## You install these yourself

- Java: `sdk list java`, then `sdk install java <identifier>`.
- Maven: `sdk install maven`, or `sudo apt install maven` if you want it updated by apt.
- Spring Boot CLI (optional): `sdk install springboot`. Projects don't need it: Maven downloads Spring for each project, and [start.spring.io](https://start.spring.io) generates new projects.
- TypeScript per project: `pnpm add -D typescript`, so builds don't depend on whatever global version is installed.

## One-time setup the script doesn't do

- Connect hcloud to your Hetzner project by running `hcloud context create <name>` and pasting an API token.
- Connect the AWS CLI to your account with `aws configure sso` if you use IAM Identity Center, or `aws configure` and paste an access key.
- Create an SSH key inside WSL with `ssh-keygen -t ed25519`. Don't link to your Windows `.ssh` folder; files on `/mnt/c` show up with loose permissions, and SSH refuses those keys.
- Docker isn't included. Install it separately if you want local containers.

## Agent skills

The setup script doesn't install skills. Follow the section for your tool to install [CannyBoiz/urixel](https://github.com/CannyBoiz/urixel) and these open-source companions. Each companion installs and updates from its own repo.

- [mattpocock/skills](https://github.com/mattpocock/skills): grilling, specs, tickets, `/implement`, `tdd`, code review. **`cannyboiz-eval-first` needs it.**
- [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail): the smallest change that fully solves the task.
- [blader/humanizer](https://github.com/blader/humanizer): rewrites AI-sounding prose.
- [pbakaus/impeccable](https://github.com/pbakaus/impeccable): designs and critiques frontends.
- [jakubkrehel/skills](https://github.com/jakubkrehel/skills): reviews and refines interfaces (the `better-*` skills).
- [emilkowalski/skills](https://github.com/emilkowalski/skills): animation and motion.

Urixel sets the conventions and companions set the workflow. When they disagree, follow Urixel's `cannyboiz-*` skills.

### Codex

Opening the skills checkout as a trusted project enables `urixel` there. To make its four skills available in **every repo** on this machine, register the checkout and install the plugin. Adjust the path if you cloned it elsewhere. Skip this block for repo-only use.

```bash
codex plugin marketplace add ~/swe-repos/urixel-skills-lab
codex plugin add urixel@urixel
```

Install the companions once per machine. If you already installed Matt Pocock's skills with `npx skills`, skip the two `mattpocock` commands to avoid duplicates. Impeccable's installer supplies the Codex build and `--no-hooks` skips its optional design hook.

```bash
codex plugin marketplace add mattpocock/skills
codex plugin marketplace add DietrichGebert/ponytail
codex plugin marketplace add blader/humanizer
codex plugin marketplace add jakubkrehel/skills
codex plugin marketplace add emilkowalski/skills

codex plugin add mattpocock-skills@mattpocock
codex plugin add ponytail@ponytail
codex plugin add humanizer@humanizer
codex plugin add interfaces@interfaces
codex plugin add emil@emilkowalski

npx impeccable install --providers=codex --scope=global --no-hooks
```

Start a new Codex session and check `/skills`. Matt's prototype is `$mattpocock-skills:prototype` with the plugin or `$prototype` with `npx skills`. Emil's is `$emil:prototype`. Review Ponytail's hooks in `/hooks` before enabling them.

To update, run `codex plugin marketplace upgrade` for the Git marketplaces and `npx impeccable update` for Impeccable. For a local `urixel` install, pull the skills checkout and rerun `codex plugin add urixel@urixel`. Start a new session afterwards.

### Claude Code

First install `urixel` using its [Claude Code instructions](https://github.com/CannyBoiz/urixel#claude-code), then add the companions.

```bash
claude plugin marketplace add mattpocock/skills
claude plugin marketplace add DietrichGebert/ponytail
claude plugin marketplace add blader/humanizer
claude plugin marketplace add pbakaus/impeccable
claude plugin marketplace add jakubkrehel/skills
claude plugin marketplace add emilkowalski/skills

claude plugin install mattpocock-skills@mattpocock
claude plugin install ponytail@ponytail
claude plugin install humanizer@humanizer
claude plugin install impeccable@impeccable
claude plugin install interfaces@interfaces
claude plugin install emil@emilkowalski
```

To update, run `claude plugin marketplace update`, then `claude plugin update` with each plugin's id from the list above. Restart Claude Code to apply.

### Antigravity (`agy`)

First install `urixel` using its [Antigravity instructions](https://github.com/CannyBoiz/urixel#antigravity-agy), then add the companions.

```bash
agy plugin install https://github.com/mattpocock/skills
agy plugin install https://github.com/DietrichGebert/ponytail
agy plugin install https://github.com/blader/humanizer
agy plugin install https://github.com/pbakaus/impeccable
agy plugin install https://github.com/jakubkrehel/skills
agy plugin install https://github.com/emilkowalski/skills
```

agy converts the Claude Code plugins as it installs them. To update, rerun the same commands. Both Matt's and Emil's plugins have a skill named `prototype`, so in agy, say which plugin's you mean.

### Syncing Gemini plugin skills (T3 Code)

T3 Code's Antigravity provider only loads `~/.gemini/config/skills`, and Antigravity blocks reading symlinked files that resolve into `~/.gemini/config/plugins`. Copying plugin skill folders into `~/.gemini/config/skills` works around both.

Run `justfile` to copy every plugin skill while leaving the plugin git repositories untouched:

```bash
just sync-gemini-skills   # copy plugin skills and verify frontmatter
just check-gemini-skills  # read-only check for missing files or name conflicts
```

The recipe looks for skills in each plugin's `.gemini/skills` folder (such as `impeccable`), its `plugin.json` or `.antigravity-plugin/plugin.json` manifest, its `skills/` folder or the plugin root (`humanizer`), skipping `.git` directories. Because both `emil` and `mattpocock-skills` ship a `prototype` skill, it copies `emil`'s version to `emil-prototype` and updates its frontmatter `name`. It records synced folder names in `~/.gemini/config/.synced-plugin-skills.json`, so reruns prune removed plugin skills without touching non-plugin skills like `find-skills`. Rerun it after installing or updating plugins.

To copy individual skills by hand:

```bash
# Standard plugin skill (e.g. emil, interfaces, ponytail)
cp -r ~/.gemini/config/plugins/<plugin>/skills/<skill> ~/.gemini/config/skills/<skill>

# Root-level skill (humanizer, excluding .git) or nested build (impeccable, mattpocock-skills)
cp -r ~/.gemini/config/plugins/humanizer ~/.gemini/config/skills/humanizer && rm -rf ~/.gemini/config/skills/humanizer/.git
cp -r ~/.gemini/config/plugins/impeccable/.gemini/skills/impeccable ~/.gemini/config/skills/impeccable
cp -r ~/.gemini/config/plugins/mattpocock-skills/skills/engineering/<skill> ~/.gemini/config/skills/<skill>

# Resolve a skill name conflict by copying and renaming its frontmatter name
cp -r ~/.gemini/config/plugins/emil/skills/prototype ~/.gemini/config/skills/emil-prototype
sed -i 's/^name: prototype$/name: emil-prototype/' ~/.gemini/config/skills/emil-prototype/SKILL.md
```

Start a new T3 Code session afterwards so T3 Code picks up the copied skills.

### Frontend workflow

Build a UI in three stages, and start each one by naming its skill, since these companions' triggers overlap:

1. **Find the design**: `/impeccable`.
2. **Refine it**: `better-interface` reviews the result, then the `better-*` skills its report names fix it.
3. **Bring it to life**: `find-animation-opportunities` proposes the motion, then `animate` builds it.

## Good to know

- ripgrep and .NET get security and bug fixes through `apt upgrade`, but stay on the same major/minor version for as long as you're on 26.04. Terraform is different: HashiCorp's repo ships every new release.
- Microsoft's support table for 26.04 lists only .NET 10 in Ubuntu's built-in feed. When .NET 11 comes out, check that page for how to get it on 26.04, and don't mix .NET packages from Ubuntu's and Microsoft's feeds.
- Ubuntu's .NET package adds `~/.dotnet/tools` to your PATH, so `dotnet tool install -g` works without extra setup.
- nvm installs global npm packages per Node version, so switching versions hides them. pnpm and the global TypeScript aren't affected because pnpm is installed separately from Node.
- hcloud, the AWS CLI and SOPS are the only tools that need the playbook to update. None has an apt repo or a self-update command, so rerunning the playbook downloads the latest release. Hetzner documents x86_64 only, so on aarch64 the playbook skips hcloud; AWS and SOPS work on both.
- The playbook checks the SOPS binary's SHA-256 against the release's `checksums.txt`, and skips the optional cosign check of that file's signature since cosign isn't installed.
- The AWS CLI installs to `/usr/local/aws-cli`, with `aws` and `aws_completer` linked into `/usr/local/bin`. Each update keeps the previous version's folder under `/usr/local/aws-cli/v2`, and you can delete old ones.
- SDKMAN's lines in `.bashrc` must stay at the end of the file, which is why the script runs the SDKMAN step last. If other lines end up after them, move SDKMAN's three lines (the comment, `export SDKMAN_DIR`, and the `source` line) back to the bottom.
- Keep projects in `~`, not `/mnt/c`. Builds are much slower across the Windows boundary, and Ansible ignores an `ansible.cfg` in a world-writable folder, which every `/mnt/c` folder is.
- WSL adds your Windows PATH to the end of yours. If Node, Java or .NET is also installed on Windows, check with `which <tool>` that you get the Linux version. The script's version summary warns when a tool resolves to `/mnt/c/...`.

## What the script adds beyond official instructions

A few conveniences in the script and playbook don't change how any tool is installed:

- the step runner, failure summary and end-of-run version check
- cleanup of `just` installs made by earlier versions of the script
- the Terraform codename fallback
- the nvm and SOPS newest-version lookups
- running AWS's installer from a temporary folder
- always running AWS's update command (`--update`), which also does a first install

The Terraform tab-completion line the playbook adds to `.bashrc` is the same line `terraform -install-autocomplete` writes. The hcloud completion line is the one Hetzner's docs say to add, and the AWS completion line is the one from AWS's command-completion page. Each sits between `# >>> name >>>` and `# <<< name <<<` marker lines, so reruns update it in place instead of adding it again. just's completion isn't in `.bashrc`: the script writes it to `~/.local/share/bash-completion/completions/just`, the location just's README recommends.
