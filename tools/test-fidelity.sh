#!/usr/bin/env bash
# Fast native campaign regression in separate disposable profiles. No provider
# credentials or real player saves are forwarded. Import the project first.
set -euo pipefail
cd "$(dirname "$0")/.."
engine="$(command -v godot)"
tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT
run() {
    local label="$1"; shift
    local profile="$tmp/$label" log="$tmp/$label.log"
    mkdir -p "$profile"/{home,config,data,cache}
    if ! timeout 180 env -i PATH="$PATH" HOME="$profile/home" LANG=C.UTF-8 TZ=UTC \
        XDG_CONFIG_HOME="$profile/config" XDG_DATA_HOME="$profile/data" XDG_CACHE_HOME="$profile/cache" \
        "$engine" --headless --path . --fixed-fps 60 "$@" > "$log" 2>&1 || \
        grep -Eq '^(SCRIPT ERROR|ERROR|FAIL|WARNING:.*leaked)' "$log"; then
        cat "$log" >&2
        echo "FAIL $label" >&2
        return 1
    fi
    local checks
    checks="$(grep -c '^PASS' "$log" || true)"
    # Some native fixtures print only a complete explicit aggregate, not
    # one line per check. Accept only the verified zero-failure summary.
    if [ "$checks" -eq 0 ]; then
        local aggregate
        aggregate="$(sed -nE 's/^RESULT .*checks=([0-9]+) failures=0$/\1/p' "$log" | tail -1)"
        if [ -n "$aggregate" ]; then checks="$aggregate"; fi
    fi
    printf 'PASS %s · %s native checks\n' "$label" "$checks"
    grep '^RESULT' "$log" || true
    if [ "$checks" -eq 0 ]; then
        echo "No checks recorded for $label" >&2
        return 1
    fi
}
run StarterChoices res://tests/StarterChoices.tscn -- --fidelity-test
run AuthoredPurchases res://tests/AuthoredPurchases.tscn -- --fidelity-test
run AuthoredCompanions res://tests/AuthoredCompanions.tscn -- --fidelity-test
run OfflineIsolationNative res://tests/OfflineIsolationNative.tscn -- --fidelity-test
run PrayerAffordability res://tests/PrayerAffordability.tscn -- --fidelity-test
run CampaignAutomaticChecks res://tests/CampaignAutomaticChecks.tscn -- --fidelity-test
run CampaignReplayedWishes res://tests/CampaignReplayedWishes.tscn -- --fidelity-test
run CombatBlessing res://tests/CombatBlessing.tscn -- --fidelity-test
run CombatBlessingNormal res://tests/CombatBlessing.tscn -- --fidelity-test --normal-blessing
run CampaignDraftMilestones res://tests/CampaignDraftMilestones.tscn -- --fidelity-test
run NormalCampaignFlow res://tests/NormalCampaignFlow.tscn -- --fidelity-test
run NormalCampaignFlowLarge res://tests/NormalCampaignFlow.tscn -- --fidelity-test --large-flow
run HybridWaveClear res://tests/HybridWaveClear.tscn -- --fidelity-test
run ResonanceEventGateChecks --script res://tests/ResonanceEventGateChecks.gd
run MoonFerryNative res://tests/MoonFerryNative.tscn -- --fidelity-test
run LastAddressNative res://tests/LastAddressNative.tscn -- --fidelity-test
run RainPairNative res://tests/RainPairNative.tscn -- --fidelity-test
run ShrineRewards res://tests/ShrineRewards.tscn -- --fidelity-test
run RunGifts res://tests/RunGifts.tscn -- --fidelity-test
run PrayerLoadout --script res://tests/PrayerLoadout.gd
run PrayerCombat res://tests/PrayerCombat.tscn
run FidelityPrayerContext res://tests/FidelityPrayerContext.tscn -- --fidelity-test
run PrayerBindingIntent res://tests/PrayerBindingIntent.tscn -- --fidelity-test
run FidelityBalance res://tests/FidelityBalance.tscn
run FidelityCampaign res://tests/FidelityCampaign.tscn -- --fidelity-test
run CampaignProgress res://tests/CampaignProgress.tscn -- --fidelity-test
run CampaignProgressStoreChecks res://tests/CampaignProgressStoreChecks.tscn -- --fidelity-test
run CampaignProgressNativeStore res://tests/CampaignProgressNativeStore.tscn -- --fidelity-test
run PlayerSettingsChecks --script res://tests/PlayerSettingsChecks.gd
run PlayerSettingsNative res://tests/PlayerSettingsNative.tscn -- --fidelity-test
run PilgrimChronicleChecks res://tests/PilgrimChronicleChecks.tscn -- --fidelity-test
run PilgrimChronicleNative res://tests/PilgrimChronicleNative.tscn -- --fidelity-test
run RealmEnemiesTest res://tests/RealmEnemiesTest.tscn -- --fidelity-test
run RealmLayouts res://tests/RealmLayouts.tscn -- --fidelity-test
run RealmLayoutNative res://tests/RealmLayoutNative.tscn -- --fidelity-test
run DaringVigilChecks --script res://tests/DaringVigilChecks.gd
run DaringVigilNative res://tests/DaringVigilNative.tscn -- --fidelity-test
run EncounterPacing res://tests/EncounterPacing.tscn -- --fidelity-test
run EncounterDirector res://tests/EncounterDirector.tscn -- --fidelity-test
run FidelityLayout res://tests/FidelityLayout.tscn -- --fidelity-test
run MenuShellChecks res://tests/MenuShellChecks.tscn -- --fidelity-test
run PrayerCinematicChecks res://tests/PrayerCinematicChecks.tscn -- --fidelity-test
run PrayerRitualJourney res://tests/PrayerRitualJourney.tscn -- --fidelity-test
run PrayerRitualJourneyLarge res://tests/PrayerRitualJourney.tscn -- --fidelity-test --large-forge
run TitleArtChecks res://tests/TitleArtChecks.tscn -- --fidelity-test
run ExitVigilDialog res://tests/ExitVigilDialog.tscn -- --fidelity-test
run ExitVigilNative res://tests/ExitVigilNative.tscn -- --fidelity-test
run FidelityPresentation res://tests/FidelityPresentation.tscn -- --fidelity-test
run FidelityVisualFeedback res://tests/FidelityVisualFeedback.tscn -- --fidelity-test
run CombatEffectsChecks res://tests/CombatEffectsChecks.tscn -- --fidelity-test
run FidelitySoundChecks res://tests/FidelitySoundChecks.tscn -- --fidelity-test
run PracticeWaiting res://tests/PracticeWaiting.tscn -- --fidelity-test
run PrayerHUD res://tests/PrayerHUD.tscn -- --fidelity-test
echo "PASS all fidelity fixtures"
