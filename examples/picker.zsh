#!/usr/bin/env zsh
#
# The grouped picker on invented data: groups, a pinned detail pane, a live
# footer, a custom key and env pills, inside the full screen.
#
#   zsh examples/picker.zsh            full screen
#   zsh examples/picker.zsh --inline   the same picker, inline
#
# Keys: ↑↓ move · space tick · a all in group · tab other values
#       v view the highlighted row · enter rotate · esc quit
#

source "${0:A:h}/../shui.zsh"

[[ "${1:-}" == --inline ]] && export SHUI_NO_SCREEN=1

# id ⇥ token ⇥ env ⇥ provider. A "—" cell is drawn blank.
rows=(
  $'STRIPE_SECRET_KEY\tSTRIPE_SECRET_KEY\t{prod:prod}\tStripe'
  $'SENTRY_AUTH_TOKEN\tSENTRY_AUTH_TOKEN\t{prod:prod}\tSentry'
  $'OPENAI_API_KEY\tOPENAI_API_KEY\t—\tOpenAI'
  $'ACME_DEPLOY_TOKEN\tACME_DEPLOY_TOKEN\t{pill:staging}\tAcme'
  $'NPM_TOKEN\tNPM_TOKEN\t—\tnpm'
  $'CLOUDFLARE_API_TOKEN\tCLOUDFLARE_API_TOKEN\t—\tCloudflare'
  $'TWILIO_AUTH_TOKEN\tTWILIO_AUTH_TOKEN\t{pill:qa}\tTwilio'
  $'ALGOLIA_ADMIN_KEY\tALGOLIA_ADMIN_KEY\t{prod:prod}\tAlgolia'
  $'MAILGUN_API_KEY\tMAILGUN_API_KEY\t—\tMailgun'
  $'DATADOG_API_KEY\tDATADOG_API_KEY\t{pill:staging}\tDatadog'
  $'SLACK_BOT_TOKEN\tSLACK_BOT_TOKEN\t—\tSlack'
  $'LINEAR_API_KEY\tLINEAR_API_KEY\t—\tLinear'
  $'POSTHOG_KEY\tPOSTHOG_KEY\t—\tPostHog'
  $'FIGMA_TOKEN\tFIGMA_TOKEN\t—\tFigma'
  $'GITHUB_TOKEN\tGITHUB_TOKEN\t—\tGitHub'
  $'VERCEL_TOKEN\tVERCEL_TOKEN\t—\tVercel'
  $'RESEND_API_KEY\tRESEND_API_KEY\t—\tResend'
)
groups=(
  open:'{warning:▲} Exposed' open:'{warning:▲} Exposed' open:'{warning:▲} Exposed'
  open:'{warning:▲} Exposed' open:'{warning:▲} Exposed' open:'{warning:▲} Exposed'
  open:'{warning:▲} Exposed' open:'{warning:▲} Exposed' open:'{warning:▲} Exposed'
  open:'{warning:▲} Exposed' open:'{warning:▲} Exposed' open:'{warning:▲} Exposed'
  collapsed:'○ Other values' collapsed:'○ Other values'
  done:'{success:✓} Done' done:'{success:✓} Done' done:'{success:✓} Done'
)

typeset -A provider=() env=()
for row in "${rows[@]}"; do
  cells=("${(@ps:\t:)row}")
  provider[${cells[1]}]="${cells[4]}"
  env[${cells[1]}]="${cells[3]}"
done

# The pane for the highlighted row: its name repeating the badge, then what it
# is and how to rotate it.
_picker_detail() {
  local id="$1" badge="${env[$1]}"
  [[ "$badge" == "—" ]] && badge=""
  print -r -- "{bold:$id}  $badge"
  print -r -- "{muted:What}  ${provider[$id]} credential used by the demo app"
  print -r -- "{muted:How}   roll it at the provider, keep the old one for 1 h, paste the new one"
  print -r -- "{muted:Page}  https://example.com/${(L)provider[$id]}/keys"
}

# The footer, with the live count.
_picker_footer() {
  print -r -- "↑↓ move  space select  a all  tab other values  v view  ⏎ rotate $#  esc quit"
}

shui screen enter --title="secrets rotate · demo" --right="1 pick · 2 rotate · 3 receipt"

state="" ticked=() picked=()
local -i rc
while true; do
  out=$(shui multiselect \
    --columns='l:*:0,l:9:1,l:12:2' \
    --header=$'Token\tEnv\tProvider' \
    --groups=groups --detail=_picker_detail --footer=_picker_footer \
    --bind=v --selected=ticked --resume="$state" \
    "Rotate which secrets?" "${rows[@]}")
  rc=$?
  if (( rc == 3 )); then
    lines=("${(@f)out}")
    state="${lines[1]}"
    ticked=("${(@)lines[2,-1]}")
    viewed="${${state#*$'\t'}%%$'\t'*}"
    shui screen clear
    shui info "Viewing ${viewed} (in a real tool: open the provider's page)"
    print -r -- "Press a key to go back to the list."
    _shui_read_key >/dev/null
    continue
  fi
  break
done

if (( rc == 0 )); then
  picked=("${(@f)out}")
  [[ -z "${picked[1]:-}" ]] && picked=()
  shui screen receipt "✓ Picked ${#picked} · ${(j:, :)picked}"
else
  shui screen receipt "○ Nothing picked"
fi
shui screen leave
