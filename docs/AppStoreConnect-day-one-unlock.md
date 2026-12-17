# Seat Swarm · Day-one checklist

**For Simon · 0.7.0 · Build 7**
No purchase product, pricing, sharing, agreement or submission status was changed in App Store Connect. These are checks for the account owner before submission.

## Product and listing

- [ ] Check the existing app record and bundle identifier `ai.foxforgestudio.SeatSwarmPrototype`. Preserve its identity and save container.
- [ ] Create or verify one non-consumable named **Full Journey** with ID `ai.foxforgestudio.SeatSwarm.fullJourney`. Set the US price to **$5.99**. Compare it with [Journey.storekit](../config/Journey.storekit). StoreKit provides the price shown to players.
- [ ] Keep the [listing](AppStore.md) sentence “The first eight journey stops are free.” Explain that a single purchase opens stops 9 through 48. Daily Seat, missed dates, the album and accessibility settings remain available without buying.
- [ ] **Decide Family Sharing separately.** The local configuration remains off. Apple says enabling sharing for this purchase cannot be reversed. [Apple’s sharing instructions](https://developer.apple.com/help/app-store-connect/configure-in-app-purchase-settings/turn-on-family-sharing-for-in-app-purchases).
- [ ] Check availability, localizations and the purchase description in each intended storefront. Confirm the localized price on the real purchase sheet.
- [ ] Verify the Paid Apps Agreement, [tax information](https://developer.apple.com/help/app-store-connect/manage-tax-information/provide-tax-information) and [banking](https://developer.apple.com/help/app-store-connect/manage-banking-information/enter-banking-information) are active.
- [ ] Check [App Store Small Business Program](https://developer.apple.com/app-store/small-business-program/) enrollment. The 15% commission depends on eligibility and enrollment. This project records no account decision.

## Test and prepare the submission

- [ ] Prepare a [sandbox Apple Account](https://developer.apple.com/documentation/storekit/testing-in-app-purchases-with-sandbox) with no purchases. Keep account credentials out of test logs.
- [ ] Use a Release build on Simon’s iPhone, without an Xcode local StoreKit configuration. Complete the nine [device steps](evidence/day-one-unlock/device-pass.csv). Use a dedicated test installation. Reinstalling can remove local progress.
- [ ] Save the actual ticket screenshot and review notes with the purchase. Verify that all controls remain readable and reachable in the review build.
- [ ] Resolve any failed checks. When Simon approves the device results, [attach the first in-app purchase](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/submit-an-in-app-purchase/) to the first app version for review.

## Suggested App Review notes

Seat Swarm is a single-player seating puzzle. Finish the eight free Countryside Bus stops. After “Last Stop by the Sea,” choose Next stop and continue past the crossing. The Full Journey ticket appears before “The Window Table,” stop 9. One non-consumable purchase opens the remaining 40 stops. Choose Back to map to continue without purchasing. Restore purchases is available on the ticket and in Settings from the main menu. Daily Seat, its archive and the sticker album remain accessible without a purchase.
