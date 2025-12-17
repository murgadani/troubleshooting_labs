#!/bin/bash

export VALUES_DIR=.
helm template \
  --set license='34VLM-H9XCZ-39Z0A' \
  --set baseUrl='observability.test' \
  --set sizing.profile='trial' \
  suse-observability-values \
  suse-observability/suse-observability-values --output-dir $VALUES_DIR

helm upgrade \
  --install \
  --namespace suse-observability \
  --values $VALUES_DIR/suse-observability-values/templates/baseConfig_values.yaml \
  --values $VALUES_DIR/suse-observability-values/templates/sizing_values.yaml \
suse-observability \
suse-observability/suse-observability
