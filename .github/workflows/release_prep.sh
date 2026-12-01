#!/usr/bin/env bash

set -o errexit -o nounset -o pipefail

# Passed by the reusable release workflow.
TAG=$1
# The prefix is chosen to match what GitHub generates for source archives
PREFIX="hash63.bzl-${TAG:1}"
ARCHIVE="hash63.bzl-$TAG.tar.gz"
git archive --format=tar --prefix="${PREFIX}/" "${TAG}" | gzip > "$ARCHIVE"

# Add generated API docs to the release, see https://github.com/bazelbuild/bazel-central-registry/issues/5593
docs="$(mktemp -d)"; targets="$(mktemp)"
bazel --output_base="$docs" query --output=label --output_file="$targets" 'kind("starlark_doc_extract rule", //...)'
bazel --output_base="$docs" build --target_pattern_file="$targets"
tar --create --auto-compress \
    --directory "$(bazel --output_base="$docs" info bazel-bin)" \
    --file "$GITHUB_WORKSPACE/${ARCHIVE%.tar.gz}.docs.tar.gz" .

cat << EOF
Add to your \`MODULE.bazel\` file:

\`\`\`starlark
bazel_dep(name = "hash63.bzl", version = "${TAG:1}")
\`\`\`
EOF
