// Created by Hamza Ali on 2026-12-01.
import {getApps, initializeApp} from "firebase-admin/app";
import {getFirestore} from "firebase-admin/firestore";
import {onDocumentUpdated} from "firebase-functions/v2/firestore";
import {HttpsError, onCall} from "firebase-functions/v2/https";
import {AccessToken, RoomServiceClient} from "livekit-server-sdk";

if (!getApps().length) initializeApp();
const db = getFirestore();
const secrets = ["LIVEKIT_URL", "LIVEKIT_API_KEY", "LIVEKIT_API_SECRET"];

const settings = () => {
  const url = process.env.LIVEKIT_URL;
  const key = process.env.LIVEKIT_API_KEY;
  const secret = process.env.LIVEKIT_API_SECRET;
  if (!url || !key || !secret) {
    throw new HttpsError("internal", "LiveKit secrets are not configured.");
  }
  return {url, key, secret};
};

const voiceState = async (roomId: string, uid: string) => {
  const room = db.collection("rooms").doc(roomId);
  const [match, player] = await Promise.all([
    room.get(), room.collection("public_players").doc(uid).get(),
  ]);
  const slots = match.get("memberSlots");
  const member = match.exists && player.exists &&
    (slots == null || Object.prototype.hasOwnProperty.call(slots, uid)) &&
    player.get("eliminationType") !== "disconnected";
  return {
    member,
    alive: player.get("isAlive") === true,
    eliminated: player.get("isAlive") === false &&
      ["killed", "eliminated"].includes(player.get("eliminationType")),
    active: match.get("status") === "inGame",
    matchId: match.get("matchId"),
  };
};

const revokeMainMic = async (
  roomId: string,
  uid: string,
  config: ReturnType<typeof settings>,
) => {
  const host = new URL(config.url);
  if (host.protocol === "wss:") host.protocol = "https:";
  if (host.protocol === "ws:") host.protocol = "http:";
  const service = new RoomServiceClient(host.origin, config.key, config.secret);
  try {
    // On LiveKit Cloud, changing permissions revokes older tokens and
    // unpublishes tracks if the participant loses publishing permission.
    await service.updateParticipant(roomId, uid, {
      permission: {canPublish: false, canSubscribe: true},
    });
  } catch (error) {
    if ((error as {code?: string}).code !== "not_found") throw error;
    // Cloud revokes tokens for a previously connected identity on removal.
    try {
      await service.removeParticipant(roomId, uid);
    } catch (removeError) {
      if ((removeError as {code?: string}).code !== "not_found") {
        throw removeError;
      }
    }
  }
};

export const generateLiveKitToken = onCall({secrets}, async (request) => {
  const auth = request.auth;
  if (!auth) throw new HttpsError("unauthenticated", "Sign in to use voice.");
  const {roomId, channel = "main"} = request.data ?? {};
  if (typeof roomId !== "string" || !roomId || roomId.includes("/") ||
      (channel !== "main" && channel !== "ghost")) {
    throw new HttpsError("invalid-argument", "Invalid room or voice channel.");
  }

  const ghost = channel === "ghost";
  // Keep the built-in audio test isolated from Firestore match rooms.
  const diagnostic = !ghost && roomId === "webrtc_test_room";
  const state = diagnostic ?
    {
      member: true, alive: true, eliminated: false,
      active: false, matchId: null,
    } :
    await voiceState(roomId, auth.uid);
  if (!state.member) {
    throw new HttpsError("permission-denied", "Join the room.");
  }
  const matchId = state.matchId;
  if (ghost && (!state.active || !state.eliminated ||
      typeof matchId !== "string" || !matchId)) {
    throw new HttpsError("permission-denied", "Ghost voice is unavailable.");
  }

  const config = settings();
  if (ghost) {
    await revokeMainMic(roomId, auth.uid, config);
    const current = await voiceState(roomId, auth.uid);
    if (!current.member || !current.active || !current.eliminated ||
        current.matchId !== matchId) {
      throw new HttpsError("permission-denied", "Ghost voice has changed.");
    }
  }

  const token = new AccessToken(config.key, config.secret, {
    identity: auth.uid,
    ttl: "10m",
  });
  token.addGrant({
    roomJoin: true,
    room: ghost ? `${roomId}--ghost--${matchId}` : roomId,
    canPublish: ghost || state.alive,
    canSubscribe: true,
    canPublishData: false,
  });
  return {token: await token.toJwt(), url: config.url, channel};
});

// Revoke even if the eliminated player never requests a Ghost token.
export const revokeEliminatedMainMic = onDocumentUpdated({
  document: "rooms/{roomId}/public_players/{uid}",
  secrets,
  retry: true,
}, async (event) => {
  const {roomId, uid} = event.params;
  const change = event.data;
  if (!change || change.before.get("isAlive") !== true ||
      change.after.get("isAlive") !== false) return;
  const state = await voiceState(roomId, uid);
  if (state.alive || (!state.active && !state.eliminated)) return;
  await revokeMainMic(roomId, uid, settings());
});
