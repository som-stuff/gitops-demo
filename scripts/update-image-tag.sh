#!/usr/bin/env bash
set -euo pipefail

# Usage: update-image-tag.sh <values-file> <image-tag>
# Updates .image.tag in a Helm values file using yq (mikefarah/yq v4).
VALUES_FILE="${1:?values file required}"
IMAGE_TAG="${2:?image tag required}"

if [[ ! -f "${VALUES_FILE}" ]]; then
  echo "values file not found: ${VALUES_FILE}" >&2
  exit 1
fi

if ! command -v yq >/dev/null 2>&1; then
  echo "yq (v4) is required but was not found in PATH" >&2
  exit 1
fi

yq -i ".image.tag = \"${IMAGE_TAG}\"" "${VALUES_FILE}"
echo "Updated ${VALUES_FILE}: image.tag=${IMAGE_TAG}"
