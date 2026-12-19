#!/usr/bin/env zsh
#
# The record card on invented data: shui headline, shui lead, shui fields.
# Run: zsh examples/card.zsh   (or `mise run demo:card`)

source "${0:A:h}/../shui.zsh"
T=$'\t'

shui headline --pill=accent:linked --pill=warning:"expires in 9d" done ACME_API_TOKEN
print
shui lead --tag=tools.yml --hint="Rotate ACME_DEPLOY_TOKEN to change both." \
  "Linked to ACME_DEPLOY_TOKEN, reads its token"
print
shui fields \
  "schema${T}api-token${T}attribute" \
  "provider${T}acme${T}tools.yml" \
  "token_id${T}100042${T}record" \
  "" \
  "rotate${T}https://example.com/settings/tokens/100042${T}tools.yml" \
  "" \
  "expires${T}2027-01-01 · in 13d${T}attribute" \
  "access${T}" "owner${T}"
print
shui headline running ACME_API_TOKEN "Reading the vault…" -- sleep 1
shui headline skipped EMPTY_TOKEN "nothing recorded"
