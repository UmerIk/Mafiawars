// Created by Hamza Ali on 2026-12-01.
import {createHash} from "node:crypto";
import {initializeApp, getApps} from "firebase-admin/app";
import {FieldValue, getFirestore} from "firebase-admin/firestore";
import type {DocumentData, UpdateData} from "firebase-admin/firestore";
import {onDocumentUpdated} from "firebase-functions/v2/firestore";

if (!getApps().length) initializeApp();
const db = getFirestore();

const factions = new Map([
  ["mafia", "MAFIA"], ["snitch", "MAFIA"],
  ["civilian", "TOWN"], ["doctor", "TOWN"], ["detective", "TOWN"],
]);

export const recordMatchStats = onDocumentUpdated({
  document: "rooms/{roomId}",
  retry: true,
}, async (event) => {
  if (!event.data) return;
  const before = event.data.before.data();
  const result = event.data.after.data();
  if (before.status !== "inGame" || result.status !== "completed" ||
      !["MAFIA", "TOWN"].includes(result.winningFaction)) return;

  // Read the completion event, so a rematch or room deletion cannot change it.
  const roles = result.revealedRoles ?? {};
  const participants: unknown[] = Array.isArray(before.matchPlayerIds) ?
    before.matchPlayerIds :
    Object.keys(roles);
  const credits = [...new Set(participants)]
    .filter((uid): uid is string =>
      typeof uid === "string" && uid.length > 0 && !uid.includes("/") &&
      factions.has(roles[uid]))
    .map((uid) => ({
      ref: db.collection("users").doc(uid),
      faction: factions.get(roles[uid]),
    }));
  if (!credits.length) return;

  // For older rounds, the event ID stays stable on retry.
  const key = createHash("sha256")
    .update(JSON.stringify([event.params.roomId, before.matchId ?? event.id]))
    .digest("hex");
  const receipt = db.collection("matchStatReceipts").doc(key);
  await db.runTransaction(async (transaction) => {
    if ((await transaction.get(receipt)).exists) return;
    const refs = credits.map(({ref}) => ref);
    const profiles = await transaction.getAll(...refs);

    for (const [index, profile] of profiles.entries()) {
      if (!profile.exists) continue;
      const faction = credits[index].faction;
      const updates: UpdateData<DocumentData> = {
        gamesPlayed: FieldValue.increment(1),
      };
      if (result.winningFaction === faction) {
        updates.wins = FieldValue.increment(1);
        updates[faction === "MAFIA" ? "winsAsMafia" : "winsAsCitizen"] =
          FieldValue.increment(1);
      }
      transaction.update(profile.ref, updates);
    }

    // The receipt and profile increments commit together.
    transaction.create(receipt, {
      roomId: event.params.roomId,
      matchId: before.matchId ?? null,
      recordedAt: FieldValue.serverTimestamp(),
    });
  });
});
