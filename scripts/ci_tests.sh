#!/bin/bash
#
# Name::        ci_tests.sh
# Description:: Use this script to run ci tests of this repository
#
set -eou pipefail

readonly project_name=terraform-oci-audit-log
private_key_file_name=oci_private_key.pem

TEST_CASES=(
  examples/default-config
  examples/existing-group-config
  examples/multi-region
  examples/add-region-config
)

log() {
  echo "--> ${project_name}: $1"
}

warn() {
  echo "xxx ${project_name}: $1" >&2
}

export_oci_credentials() {
  # CI passes the key as one line with '%' for newlines. Without it, the OCI
  # provider falls back to its usual sources (~/.oci/config, TF_VAR_*).
  if [ -n "${OCI_PRIVATE_KEY:-}" ]; then
    echo "$OCI_PRIVATE_KEY" | sed 's/%/\r\n/g' > $private_key_file_name
    export TF_VAR_private_key_path=$(pwd)/${private_key_file_name}
  fi
  # examples/add-region-config needs the home region as well. CI only has one
  # region, which is then both the home region and the added one.
  if [ -n "${TF_VAR_region:-}" ]; then
    export TF_VAR_home_region=${TF_VAR_home_region:-$TF_VAR_region}
  fi
}

cleanup_oci_credentials() {
  rm -f ${private_key_file_name}
}

integration_tests() {
  for tcase in ${TEST_CASES[*]}; do
    log "Running tests at $tcase"
    ( cd $tcase || exit 1
      terraform init
      terraform validate
      terraform plan
    ) || exit 1
  done
}

lint_tests() {
  log "terraform fmt check"
  terraform fmt -check -recursive
}

main() {
  lint_tests
  export_oci_credentials
  trap cleanup_oci_credentials EXIT
  integration_tests
}

main || exit 99
