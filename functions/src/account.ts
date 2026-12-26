import { getAuth } from 'firebase-admin/auth';
import { getStorage } from 'firebase-admin/storage';
import * as logger from 'firebase-functions/logger';
import { callable, db, FieldValue, logActivity, memberRef, precondition, roomRef, toRoom } from './util';

/**
 * Deletes the caller's account (Google Play requires this to be possible from
 * the app). Not allowed while they still owe or are owed money anywhere, or
 * own a room that has other members (they transfer it first).
 *
 * Rooms where they are the only member are deleted. In other rooms they leave,
 * and past bills keep their name so everyone else's history still adds up.
 */
export const deleteAccount = callable(async (uid, data) => {
  if (data.confirm !== 'DELETE') precondition('Type DELETE to confirm.');
  const rooms = await db.collection('rooms').where('memberIds', 'array-contains', uid).get();

  for (const doc of rooms.docs) {
    const room = toRoom(doc);
    const others = room.memberIds.filter((m) => m !== uid);
    if (room.ownerId === uid && others.length > 0) {
      precondition(`You own "${room.name}". Make someone else the owner first.`);
    }
    const open = await doc.ref.collection('splits').where('status', '==', 'open').get();
    for (const s of open.docs) {
      const d = s.data();
      const mine = d.shareSummary?.[uid];
      const owedToMe = d.paidBy === uid &&
        Object.entries(d.shareSummary ?? {}).some(([k, v]: [string, any]) => k !== uid && v.status !== 'paid');
      if ((mine && mine.status !== 'paid' && d.paidBy !== uid) || owedToMe) {
        precondition(`Settle up in "${room.name}" first: "${d.title}" is still open.`);
      }
    }
  }

  for (const doc of rooms.docs) {
    const room = toRoom(doc);
    if (room.memberIds.length === 1) {
      await db.collection('roomCodes').doc(room.code).delete().catch(() => undefined);
      await db.collection('inviteTokens').doc(room.inviteToken).delete().catch(() => undefined);
      await db.recursiveDelete(roomRef(room.id));
      await deleteFiles(`rooms/${room.id}/`); // receipts and payment proofs
      continue;
    }
    const me = await memberRef(room.id, uid).get();
    const batch = db.batch();
    batch.update(roomRef(room.id), {
      memberIds: FieldValue.arrayRemove(uid),
      adminIds: FieldValue.arrayRemove(uid),
    });
    batch.update(memberRef(room.id, uid), { status: 'left', role: 'member', photoUrl: null });
    logActivity(batch, room.id, {
      type: 'member_left', actorId: uid, actorName: me.data()?.displayName ?? 'Someone',
    });
    await batch.commit();
  }

  // Pending email invites they sent stay valid; invites sent to them go.
  const user = await db.collection('users').doc(uid).get();
  const email = user.data()?.emailLower as string | undefined;
  if (email) {
    const invites = await db.collection('invites').where('emailLower', '==', email).get();
    await Promise.all(invites.docs.map((d) => d.ref.delete()));
  }
  await db.recursiveDelete(db.collection('users').doc(uid));
  await deleteFiles(`users/${uid}/`); // profile photos
  await db.collection('rateLimits').doc(uid).delete().catch(() => undefined);
  await getAuth().deleteUser(uid).catch((e) => logger.warn(`deleteAccount: auth user ${uid}`, e));
  return { ok: true };
});

/** Deletes every Storage file under a prefix. Never fails the account deletion. */
async function deleteFiles(prefix: string): Promise<void> {
  try {
    await getStorage().bucket().deleteFiles({ prefix });
  } catch (e) {
    logger.warn(`deleteAccount: could not delete files under ${prefix}`, e);
  }
}
