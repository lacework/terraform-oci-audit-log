#!/bin/bash
#
# Name::        terraform-docs.sh
# Description:: Generates the docs of the root module and of every submodule.
#
set -eou pipefail

readonly module_dirs=(. modules/region)

if which terraform-docs >/dev/null; then
    for dir in "${module_dirs[@]}"; do
        terraform-docs -c .terraform-docs.yml "$dir"
    done
elif which docker >/dev/null; then
    echo "## terraform-docs not found in PATH, but docker was found"
    echo "## running terraform-docs in docker"
    terraform_docs_version=$(cat .terraform-docs.yml | grep version | cut -d\" -f 2)
    for dir in "${module_dirs[@]}"; do
        docker run --rm -v `pwd`:/data cytopia/terraform-docs:${terraform_docs_version} terraform-docs -c .terraform-docs.yml "$dir"
    done
else
    echo "## terraform-docs not found in PATH, neither was docker"
    echo "## please install terraform-docs or docker"
    exit 1
fi
