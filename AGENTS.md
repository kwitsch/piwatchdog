# Repository instructions

## Language

Keep this repository entirely in English: all text, code, identifiers, comments, log messages, documentation, commit messages, branch names, pull request titles and descriptions, issues, and review comments. This applies even when the conversation with the user is in another language.

## Project

A watchdog service for the Raspberry Pi with the PiWatcher hardware. `README.md` describes the behavior.

| Path                 | Content                                                        |
| -------------------- | -------------------------------------------------------------- |
| `piwatchdog.sh`      | the service: configures the PiWatcher, then requests its status |
| `piwatchdog.service` | systemd unit; switches the watchdog off when it stops          |
| `getwatchdog.sh`     | installer; downloads the other two files from `main`           |
| `test/`              | bats tests with stub commands in a temporary root              |

## Commands

```bash
npx --yes bats@1.13.0 test
shellcheck -x ./*.sh test/*.bash test/*.bats
actionlint
```

Never run `getwatchdog.sh`, `piwatchdog.sh` or `piwatcher` outside of the tests on a Raspberry Pi: they change the boot configuration or can cut its power.

## Behavior to preserve

- The timing: `wake 10`, `watch 30`, a status request every 15 seconds. The interval must stay well below the watchdog timeout, otherwise the PiWatcher resets a healthy system.
- `watch 0` when the service stops. Without it every stop ends in a power cut.
- A failed status request is logged and does not end the service.
- A merge to `main` is a release: the installer of every user downloads the files from `main`. Keep the file names and the download URLs.
- The installer can run repeatedly, keeps existing files and enables the service only after every step succeeded.
- The service runs as the user `piwatcher`, not as root.

## Tests

- Write the test before the logic wherever possible. A bug fix starts with a regression test that fails without the fix.
- Tests need no hardware, no root and no network. The absolute paths of the installer are rewritten to a temporary directory; a path outside `/boot`, `/etc`, `/proc` and `/usr/local` must be added in `getwatchdog.bats`. Every command that changes the system needs a stub.

## Shell

- Fix a linter finding instead of silencing it. A `disable` names the rule and gives the reason.

## CI

- `ci.yml` runs on every pull request: actionlint, shellcheck, `systemd-analyze verify` for the unit, bats. It needs no secrets, and nothing is published.
- Actions are pinned to a commit with the version as a comment; Dependabot updates them. The versions of `actionlint` and `bats` are raised by hand.

## Commits and pull requests

- Do not commit to `main`. Work on a branch and open a pull request.
- State in the description what was tried on real hardware and what was not.
- Do not add a `Co-authored-by:` trailer or a `Generated with` footer.
