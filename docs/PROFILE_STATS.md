<!-- Created by Hamza Ali on 2026-12-01. -->

# Profile statistics

The shared profile dialog subscribes to the agent's Firestore profile, including when viewing your own. Completed online matches add one game to each assigned participant's total. Win credit follows the winning faction, including Snitch on Mafia and Doctor and Detective on Citizen. Eliminated players and players who disconnected retain credit for the round they joined. Abandoned rooms and in-person matches do not count. Earlier results are not backfilled. Profiles without faction counters display zero.

## Deploy the recorder

For a TypeScript Functions project, copy `firebase/record_match_stats.ts` beside `index.ts` (typically `functions/src/`) and add this export to `index.ts`:

```ts
export {recordMatchStats} from "./record_match_stats";
```

Copy `firebase/record_match_stats.cjs` alongside the entry point of your Firebase Functions project. It uses `firebase-admin` and `firebase-functions`. For a CommonJS entry point, export it with:

```js
exports.recordMatchStats = require("./record_match_stats.cjs").recordMatchStats;
```

For an ES module entry point:

```js
import matchStats from "./record_match_stats.cjs";
export const recordMatchStats = matchStats.recordMatchStats;
```

Deploy with `firebase deploy --only functions:recordMatchStats`. The trigger runs on an in-progress to completed transition and uses the event snapshot. It writes per-round receipts and increments the profile counters in one transaction. Retries and rematches are handled independently. [Firestore triggers](https://firebase.google.com/docs/functions/firestore-events)

Keep `matchStatReceipts` private to the Admin SDK and prevent clients from changing `gamesPlayed`, `wins`, `winsAsMafia`, and `winsAsCitizen` on existing profiles. Profile creation may initialize these fields to zero when present. The recorder uses the application's existing room results as its input. Enforce authorized completion transitions, round identity, participant roster, and result fields in your deployed Firestore rules. This workspace does not contain those deployed rules.

Flutter preview **Mafia Wars profile statistics**.
