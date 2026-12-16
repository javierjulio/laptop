#!/usr/bin/env bats

load test_helper

setup() {
  common_setup
}

@test "ensure HOME is now the TMP_DIR path" {
  run echo "$HOME"
  assert_equal "$TMP_DIR" "$HOME"
}

@test "first path in PATH is now TMP_DIR/.bin and it exists" {
  run echo "${PATH%%:*}"
  assert_output "${TMP_DIR}/.bin"
  assert [ -d "${lines[0]}" ]
}

@test "paths displays PATH entries in order" {
  run /usr/bin/env PATH="/first:/second:/usr/bin" /bin/bash "${SCRIPT_ROOT}/dotfiles/bin/paths"

  assert_success
  assert_line "/first"
  assert_line "/second"
  assert_line "/usr/bin"
}

@test "shift-commit-dates keeps the feature branch on its base and preserves the gaps between author dates" {
  export GIT_CONFIG_GLOBAL="$BATS_TEST_TMPDIR/gitconfig" GIT_CONFIG_NOSYSTEM=1
  git config --global user.name Test
  git config --global user.email test@example.com
  cd "$BATS_TEST_TMPDIR"
  git init --initial-branch=main upstream
  cd upstream
  echo base > shared.txt
  git add shared.txt
  git commit -m base
  base=$(git rev-parse HEAD)
  git clone . ../checkout
  echo upstream > shared.txt
  git commit -am upstream

  cd ../checkout
  git fetch origin
  git switch -c feature
  echo feature > shared.txt
  git commit -am first --date='@1000000000 -0500'
  git commit --allow-empty --date='@1000003600 +0900' -m second
  git commit --allow-empty --date='@1000090000 -0500' -m third

  original_tip=$(git show -s --format=%at HEAD)
  original_tree=$(git rev-parse 'HEAD^{tree}')
  run shift-commit-dates
  assert_success

  tip=$(git show -s --format=%at HEAD)
  assert [ "$tip" -gt "$original_tip" ]
  assert_equal "$base" "$(git rev-parse HEAD~3)"
  assert_equal "$original_tree" "$(git rev-parse 'HEAD^{tree}')"

  run git log --reverse --format='%s %at %ct %ad %cd' --date=format:%z "$base..HEAD"
  assert_success
  assert_equal 3 "${#lines[@]}"
  assert_line 0 "first $((tip - 90000)) $((tip - 90000)) -0500 -0500"
  assert_line 1 "second $((tip - 86400)) $((tip - 86400)) +0900 +0900"
  assert_line 2 "third $tip $tip -0500 -0500"
}

@test "shift-commit-dates handles signature output and an empty commit message" {
  export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
  cd "$BATS_TEST_TMPDIR"
  git init --initial-branch=main checkout
  cd checkout
  git config user.name Test
  git config user.email test@example.com
  git commit --allow-empty -m base
  git update-ref refs/remotes/origin/main HEAD
  git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  git switch -c feature

  ssh-keygen -q -t ed25519 -N '' -f .git/test-key
  printf 'test@example.com %s\n' "$(cat .git/test-key.pub)" > .git/allowed-signers
  git config gpg.format ssh
  git config user.signingKey "$PWD/.git/test-key"
  git config gpg.ssh.allowedSignersFile "$PWD/.git/allowed-signers"
  git config commit.gpgSign true
  git config log.showSignature true
  git commit --allow-empty --allow-empty-message --date='@1000000000 +0900' -m ''

  run shift-commit-dates
  assert_success
  run git show -s --no-show-signature --format='%B' HEAD
  assert_success
  assert_output ''
  assert [ "$(git show -s --no-show-signature --format=%at HEAD)" -gt 1000000000 ]
  assert_equal '+0900' "$(git show -s --no-show-signature --format=%ad --date=format:%z HEAD)"
}

@test "shift-commit-dates rewrites unpushed commits on the default branch" {
  export GIT_CONFIG_GLOBAL="$BATS_TEST_TMPDIR/gitconfig" GIT_CONFIG_NOSYSTEM=1
  git config --global user.name Test
  git config --global user.email test@example.com
  cd "$BATS_TEST_TMPDIR"
  git init --initial-branch=main checkout
  cd checkout
  git commit --allow-empty -m pushed --date='@1000000000 -0500'
  pushed=$(git rev-parse HEAD)
  git update-ref refs/remotes/origin/main HEAD
  git symbolic-ref refs/remotes/origin/HEAD refs/remotes/origin/main
  git commit --allow-empty -m first --date='@1000000000 -0500'
  git commit --allow-empty -m second --date='@1000003600 -0500'

  run shift-commit-dates
  assert_success

  assert_equal main "$(git symbolic-ref --short HEAD)"
  assert_equal "$pushed" "$(git rev-parse HEAD~2)"
  tip=$(git show -s --format=%at HEAD)
  assert [ "$tip" -gt 1000003600 ]
  assert_equal "$((tip - 3600))" "$(git show -s --format=%at HEAD~1)"
}

@test "setup-node reports usage when no version is provided" {
  run setup-node

  assert_failure
  assert_line "Error: Missing or invalid version."
  assert_line "Usage: setup-node <version>"
}

@test "setup-ruby reports usage when no version is provided" {
  run setup-ruby

  assert_failure
  assert_line "Error: Missing or invalid version."
  assert_line "Usage: setup-ruby <version>"
}

@test "urls: with no input or file, it fails with error message" {
  [ -t 0 ] || skip "requires stdin to be a terminal due to [-t 0] check"

  run urls
  assert_failure
  assert_output "urls: no file arg or pipe input provided"
}

@test "urls: with empty input, it fails with error message" {
  run bash -c 'echo "testing" | urls'
  assert_failure
  assert_output "urls: no URLs found"
}

@test "urls: with empty file, it fails with error message" {
  create_tmp_file "file.txt"
  run urls "${TMP_DIR}/file.txt"
  assert_failure
  assert_output "urls: no URLs found"
}

@test "urls: with file but no urls, it fails with error message" {
  create_tmp_file "file.txt"
  echo "first line" >> "${TMP_DIR}/file.txt"
  echo "second line" >> "${TMP_DIR}/file.txt"
  run urls "${TMP_DIR}/file.txt"
  assert_failure
  assert_output "urls: no URLs found"
}

@test "shellcheck.sh runs successfully" {
  run shellcheck.sh
  assert_success
}

@test "shellcheck.sh runs from tmp directory due to PATH" {
  run which shellcheck.sh
  assert_success
  assert_output "${TMP_DIR}/.bin/shellcheck.sh"
}

@test "local-ip displays your local IP addresses" {
  run local-ip
  assert_success
  assert [ "${#lines[@]}" -gt 0 ]
  for index in "${!lines[@]}"; do
    assert_line_match "$index" '^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$'
  done
}

@test "local-ip runs from tmp directory due to PATH" {
  run which local-ip
  assert_success
  assert_output "${TMP_DIR}/.bin/local-ip"
}

@test "remote-ip displays your remote IP address" {
  run remote-ip
  assert_success
  assert_output_match '^([0-9]+\.[0-9]+\.[0-9]+\.[0-9]+|[a-f0-9:]+)$'
}

@test "remote-ip runs from tmp directory due to PATH" {
  run which remote-ip
  assert_success
  assert_output "${TMP_DIR}/.bin/remote-ip"
}

@test "delete-ds-store deletes all .DS_Store files recursively" {
  create_tmp_file ".DS_Store"
  create_tmp_file "sub/.DS_Store"
  create_tmp_file "sub/sub/.DS_Store"

  cd "$TMP_DIR"
  run delete-ds-store

  assert_success
  assert [ -d "${TMP_DIR}" ]
  refute [ -f "${TMP_DIR}/.DS_Store" ]
  assert [ -d "${TMP_DIR}/sub" ]
  refute [ -f "${TMP_DIR}/sub/.DS_Store" ]
  assert [ -d "${TMP_DIR}/sub/sub" ]
  refute [ -f "${TMP_DIR}/sub/sub/.DS_Store" ]
}

@test "delete-ds-store runs from tmp directory due to PATH" {
  run which delete-ds-store
  assert_success
  assert_output "${TMP_DIR}/.bin/delete-ds-store"
}

@test "paths displays each path in PATH on a new line" {
  run paths
  assert_success
  assert_line_match 0 "([^\/]*[\/])*[^\/]+"
  assert_line_match 1 "([^\/]*[\/])*[^\/]+"
  assert_line_match 2 "([^\/]*[\/])*[^\/]+"
}

@test "start-development displays an error if no server related file found" {
  # Pretend foreman is installed so the test never runs gem install.
  mkdir -p "${TMP_DIR}/stubs" "${TMP_DIR}/project"
  printf '#!/bin/sh\nexit 1\n' > "${TMP_DIR}/stubs/gem"
  chmod +x "${TMP_DIR}/stubs/gem"
  export PATH="${TMP_DIR}/stubs:$PATH"
  cd "${TMP_DIR}/project"

  run start-development
  assert_failure
  assert_output "Error: No dev server found. Looking for: bin/dev-docker, Procfile.dev, Procfile or package.json."
}

@test "repeat-until-exit repeats successful commands and stops on failure" {
  run repeat-until-exit bash -c 'echo attempt >> "$1"; [ "$(wc -l < "$1")" -lt 3 ]' _ "${TMP_DIR}/attempts"

  assert_success
  assert_line "Run 1 finished."
  assert_line "Run 2 finished."
  assert_line "Exited after 2 times."
  assert_equal 3 "$(wc -l < "${TMP_DIR}/attempts" | tr -d ' ')"
}

@test "repeat-until-exit stops at the maximum iteration count" {
  run repeat-until-exit true

  assert_success
  assert_line "Run 500 finished."
  assert_line "Max iteration of 500 reached."
}

@test "search finds matching files in the current directory" {
  source "${TMP_DIR}/.profile.d/functions.sh"
  mkdir -p "${TMP_DIR}/search"
  printf 'needle\n' > "${TMP_DIR}/search/matches.txt"
  printf 'other\n' > "${TMP_DIR}/search/does-not-match.txt"
  cd "${TMP_DIR}/search"

  run search needle

  assert_success
  assert_output "./matches.txt"
}

@test "executable makes a file executable" {
  source "${TMP_DIR}/.profile.d/functions.sh"
  create_tmp_file "tool"

  run executable "${TMP_DIR}/tool"

  assert_success
  assert [ -x "${TMP_DIR}/tool" ]
}
