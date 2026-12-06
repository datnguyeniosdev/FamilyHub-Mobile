# Icon usage matrix

Implemented 2026-12-05. **done** = glyph exists in `AppIcon` and is mapped in `semantic_icons.dart`; **decision** = waiting for the Product Owner; **todo** = no glyph yet (not needed by an existing screen). Proposed glyph names are Lucide (ISC). Machine-readable: `icon-registry.json`.


## navigation

| Asset ID | `AppIcon` | Lucide ref | Status | Note |
|---|---|---|---|---|
| nav.home | home | house | done |  |
| nav.routines | calendar | calendar-days | done |  |
| nav.family | users | users-round | done |  |
| nav.settings | user | user-round | done | Decided 2026-12-05: keep the person icon |
| nav.notifications | bell | bell | done |  |
| nav.history | clock | history | done | Clock is also used for "pending" |
| nav.back | chevronLeft | chevron-left | done | App bar uses the platform back arrow; AppIcon.chevronLeft exists but is unused |
| nav.forward | chevronRight | chevron-right | done |  |
| nav.close | x | x | done | Debug panel uses Material Icons.close |

## action

| Asset ID | `AppIcon` | Lucide ref | Status | Note |
|---|---|---|---|---|
| action.add | plus | plus | done |  |
| action.edit | edit | pencil | done |  |
| action.delete | trash | trash-2 | done |  |
| action.more | more | ellipsis | done | Material Icons.more_horiz used in 2 places; AppIcon.more unused |
| action.search | - | search | todo | missing |
| action.filter | filter | sliders-horizontal | done | AppIcon.filter exists but unused; sliders used instead |
| action.share | share | share-2 | done |  |
| action.copy | copy | copy | done |  |
| action.refresh | - | refresh-cw | todo | missing |
| action.retry | repeat | rotate-cw | done |  |
| action.save | check | check | done |  |
| action.cancel | x | x | done |  |
| action.pause | pause | pause | done | AppIcon.pause exists but unused |
| action.resume | - | play | todo | missing |
| action.expand | chevronDown | chevron-down | done | AppIcon.chevronDown exists but unused |
| action.collapse | - | chevron-up | todo | missing |
| action.external | - | external-link | todo | missing |

## identity

| Asset ID | `AppIcon` | Lucide ref | Status | Note |
|---|---|---|---|---|
| identity.account | user | user-round | done |  |
| identity.organizer | userRoundCog | user-round-cog | done | missing |
| identity.caregiver | handHeart | hand-heart | done | missing |
| identity.member | user | user-round | done |  |
| identity.invite | userRoundPlus | user-round-plus | done | missing |
| identity.group | users | users-round | done |  |
| identity.device | smartphone | smartphone | done | missing |
| identity.pairing | qr | qr-code | done |  |
| identity.scan | scan | scan-line | done | Scan button reuses the QR icon; needs its own scan frame |
| identity.code | keyRound | key-round | done | missing |
| identity.logout | logout | log-out | done |  |

## settings

| Asset ID | `AppIcon` | Lucide ref | Status | Note |
|---|---|---|---|---|
| settings.appearance | - | palette | todo | missing (sliders used) |
| settings.accessibility | eye | accessibility | done | eye used today |
| settings.textSize | type | case-sensitive | done | AppIcon.type exists but unused |
| settings.language | globe | languages | done | AppIcon.globe exists but unused |
| settings.sound | vol | volume-2 | done | AppIcon.vol exists but unused |
| settings.voice | - | audio-lines | todo | missing |
| settings.haptics | - | vibrate | todo | missing |
| settings.motion | motion | activity | done | AppIcon.motion exists but unused |
| settings.notification | bell | bell-ring | done |  |
| settings.privacy | shield | shield-check | done |  |
| settings.security | lock | lock | done |  |
| settings.subscription | - | crown | todo | only if subscription exists (not in V3 scope) |
| settings.support | - | circle-help | todo | missing |
| settings.about | info | info | done |  |

## routine

| Asset ID | `AppIcon` | Lucide ref | Status | Note |
|---|---|---|---|---|
| routine.dailyCheckin | heart | heart | done | Template `health`. Hero button shows the house-heart for every routine today |
| routine.goodMorning | sun | sun | done | missing |
| routine.goodNight | moon | moon | done | Template `sleep` uses a clock: wrong meaning |
| routine.arrivedHome | home | house | done | Template `home` |
| routine.arrivedSchool | school | school | done | Template `school` uses a book |
| routine.arrivedWork | briefcase | briefcase | done | Template `work` shares the pin with `arrival`: duplicate |
| routine.arrivedSafely | mapPin | map-pin | done | Template `arrival` |
| routine.meal | utensils | utensils | done | Template `meal` uses a smile: wrong meaning |
| routine.medication | pill | pill | done | Template `medicine`. Self-reported only |
| routine.water | glassWater | glass-water | done | missing |
| routine.callMe | phone | phone | done |  |
| routine.needHelp | handHelping | hand-helping | done | sos.svg is a lifebuoy |
| routine.custom | sparkles | sparkles | done | Template `custom` uses a pencil |

## status

| Asset ID | `AppIcon` | Lucide ref | Status | Note |
|---|---|---|---|---|
| status.scheduled | calendarClock | calendar-clock | done | missing |
| status.pending | clock | clock | done |  |
| status.confirmed | circleCheck | circle-check | done | plain check today |
| status.lateConfirmed | checkCheck | check-check | done | missing |
| status.overdue | circleAlert | circle-alert | done | triangle alert today |
| status.offline | wifiOff | wifi-off | done |  |
| status.syncing | repeat | refresh-cw | done | shares retry icon |
| status.failed | circleX | circle-x | done | missing (x used) |
| status.paused | circlePause | circle-pause | done | AppIcon.pause exists but unused |
| status.skipped | skipForward | skip-forward | done | missing |
| status.cancelled | calendarX | calendar-x | done | missing |
| status.expired | timerOff | timer-off | done | missing |
| status.disabled | lock | lock | done |  |
| status.read | check | check | done |  |
| status.unread | - | dot | todo | drawn shape, not an icon |

## emergency

| Asset ID | `AppIcon` | Lucide ref | Status | Note |
|---|---|---|---|---|
| emergency.sos | sos | siren | done | Decided 2026-12-05: siren (sos.svg is now the Lucide siren) |
| emergency.call | phone | phone | done |  |
| emergency.requestHelp | handHelping | hand-helping | done | missing |
| emergency.acknowledged | shield | shield-check | done |  |
| emergency.contact | - | contact | todo | missing |
