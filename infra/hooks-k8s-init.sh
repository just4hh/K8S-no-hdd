#!/bin/bash
set -e
systemctl enable k8s-init.service || true
